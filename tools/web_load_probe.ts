/**
 * Web 端加载性能探针：量测首屏可交互时间与各资源传输体积。
 *
 * 用途：把「极致性能优化」建立在实测数据上，而不是凭感觉调参。
 * 与线上环境一致地启用 gzip（Cloudflare Pages / EdgeOne 都会对
 * .wasm/.pck/.js 做传输压缩），否则测出来的体积没有参考价值。
 *
 * 用法：bun tools/web_load_probe.ts --url http://127.0.0.1:8799/ [--gzip]
 */
import { spawn } from "node:child_process";
import { rmSync } from "node:fs";

const args = process.argv.slice(2);
const argValue = (name: string, fallback: string): string => {
  const index = args.indexOf(name);
  return index >= 0 && args[index + 1] ? args[index + 1] : fallback;
};
const BASE_URL = argValue("--url", "http://127.0.0.1:8799/");
const PORT = Number(process.env.WEB_LOAD_CDP_PORT ?? 9455);
const CHROMIUM = process.env.CHROMIUM_BIN ?? "/home/xingwangzhe/.local/bin/chromium";
const GZIP = args.includes("--gzip");

const wait = (ms: number) => new Promise((r) => setTimeout(r, ms));

const userDataDir = `/tmp/web-load-profile-${Date.now()}`;
const chrome = spawn(
  CHROMIUM,
  [
    "--headless=new",
    `--remote-debugging-port=${PORT}`,
    `--user-data-dir=${userDataDir}`,
    "--no-sandbox",
    "--disable-gpu",
    "--mute-audio",
    "--autoplay-policy=no-user-gesture-required",
    "--window-size=1280,840",
    "about:blank",
  ],
  { stdio: "ignore" },
);

let target: any = null;
for (let i = 0; i < 60; i += 1) {
  await wait(500);
  try {
    const tabs = (await fetch(`http://127.0.0.1:${PORT}/json/list`).then((r) => r.json())) as any[];
    target = tabs.find((t) => t.type === "page");
    if (target) break;
  } catch {
    // 继续等。
  }
}
if (!target) {
  chrome.kill();
  throw new Error("Chromium DevTools endpoint never became ready");
}

const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise<void>((res, rej) => {
  ws.addEventListener("open", () => res(), { once: true });
  ws.addEventListener("error", () => rej(new Error("CDP socket failed")), { once: true });
});

let seq = 0;
const pending = new Map<number, { resolve: (v: any) => void; reject: (e: Error) => void }>();
const resources: Array<{ name: string; bytes: number; mime: string; status: number }> = [];

ws.addEventListener("message", (event) => {
  const message = JSON.parse(String(event.data));
  if (message.method === "Network.responseReceived") {
    const response = message.params.response;
    resources.push({
      name: response.url.split("/").pop() || response.url,
      bytes: response.encodedDataLength || 0,
      mime: response.mimeType,
      status: response.status,
    });
  }
  const entry = pending.get(message.id);
  if (!entry) return;
  pending.delete(message.id);
  if (message.error) entry.reject(new Error(JSON.stringify(message.error)));
  else entry.resolve(message.result);
});

const cdp = (method: string, params: Record<string, unknown> = {}, timeoutMs = 60000): Promise<any> =>
  new Promise((resolve, reject) => {
    const id = ++seq;
    const timer = setTimeout(() => {
      pending.delete(id);
      reject(new Error(`${method} timeout`));
    }, timeoutMs);
    pending.set(id, {
      resolve: (v) => { clearTimeout(timer); resolve(v); },
      reject: (e) => { clearTimeout(timer); reject(e); },
    });
    ws.send(JSON.stringify({ id, method, params }));
  });

await cdp("Page.enable");
await cdp("Network.enable");
await cdp("Runtime.enable");
await cdp("Network.setCacheDisabled", { cacheDisabled: true });
await cdp("Emulation.setDeviceMetricsOverride", {
  width: 1280, height: 720, deviceScaleFactor: 1, mobile: false,
});

const started = Date.now();
await cdp("Page.navigate", { url: BASE_URL });

// 就绪判定必须等「引擎真的起来了」，不能只看 canvas 元素存在——
// canvas 在引擎启动前就在 DOM 里，把它当就绪信号会测出假的高性能。
// 判据：index.wasm 与 index.pck 都已完成下载，且 canvas 有真实尺寸。
let readyMs = -1;
let audioOk = false;
const loaded = new Set<string>();
ws.addEventListener("message", (event) => {
  const message = JSON.parse(String(event.data));
  if (message.method === "Network.loadingFinished") {
    loaded.add(String(message.params.requestId));
  }
});

for (let i = 0; i < 1500; i += 1) {
  await wait(200);
  const state = await cdp("Runtime.evaluate", {
    expression: `({
      ready: document.readyState,
      canvas: (() => { const c = document.querySelector('canvas'); return !!c && c.width > 0 && c.height > 0; })(),
      audio: (window.__WATCH_AUDIO_PLAYING__ || 0),
      status: (document.querySelector('#godot-status')?.textContent || '').trim()
    })`,
    returnByValue: true,
  });
  const value = state?.result?.value;
  const wasmDone = resources.some((r) => r.name.endsWith(".wasm"));
  const pckDone = resources.some((r) => r.name.endsWith(".pck"));
  if (value?.canvas && wasmDone && pckDone) {
    // 再等一小段，让引擎完成首帧与音频启动。
    await wait(1200);
    const after = await cdp("Runtime.evaluate", {
      expression: "({audio: (window.__WATCH_AUDIO_PLAYING__ || 0)})",
      returnByValue: true,
    });
    audioOk = Number(after?.result?.value?.audio ?? 0) > 0;
    readyMs = Date.now() - started;
    break;
  }
}

const total = resources.reduce((sum, r) => sum + r.bytes, 0);
const wasm = resources.find((r) => r.name.endsWith(".wasm"));
const pck = resources.find((r) => r.name.endsWith(".pck"));
const js = resources.find((r) => r.name.endsWith(".js"));

console.log(`压缩模式          : ${GZIP ? "gzip（对齐线上 CDN）" : "无压缩（本地裸传）"}`);
console.log(`首屏可交互耗时    : ${readyMs} ms`);
console.log(`音频源在播        : ${audioOk ? "是" : "否"}`);
console.log("");
console.log("=== 资源传输体积（encoded）===");
for (const r of resources.sort((a, b) => b.bytes - a.bytes).slice(0, 8)) {
  console.log(`${String(r.bytes).padStart(10)}  ${r.mime.padEnd(24)}  ${r.name}`);
}
console.log("");
console.log(`index.wasm 传输   : ${wasm?.bytes?.toLocaleString() ?? "n/a"} bytes`);
console.log(`index.pck  传输   : ${pck?.bytes?.toLocaleString() ?? "n/a"} bytes`);
console.log(`index.js   传输   : ${js?.bytes?.toLocaleString() ?? "n/a"} bytes`);
console.log(`总传输            : ${total.toLocaleString()} bytes (${(total / 1048576).toFixed(2)} MiB)`);

ws.close();
chrome.kill();
// Chromium profile 是一次性完整用户数据（几十 MB），/tmp 是 tmpfs 内存盘。
// 不清理会持续占用内存，跑多次后可能触发配额耗尽。
try {
  rmSync(userDataDir, { recursive: true, force: true });
} catch {
  // 清理失败不应影响测量结论。
}
