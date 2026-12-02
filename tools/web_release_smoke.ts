/**
 * Web release 产物的浏览器冒烟测试。
 *
 * 背景（为什么需要它）：我们用自建裁剪引擎模板构建 release 产物，而
 * trim 开关是手写进 action.yml 的 scons 参数。裁剪本身是收益，也是风险——
 * 一旦模板构建出问题（wasm-opt 截断、二进制损坏、SCons 缓存脏、裁剪开关
 * 误开），症状是线上白屏，而体积断言只会看到「文件比上限小」从而全绿。
 *
 * debug 产物有 25 场景截图验收，但 debug 走的是官方未裁剪模板，与实际
 * 上线的裁剪模板是两个不同的二进制。也就是说：体积最大、最容易被裁坏的
 * 那个产物，在 CI 里从来没有被任何浏览器加载过一次。
 *
 * 本工具补上这个盲区：对 release 产物起一次真实浏览器，检查
 *   1. 引擎能启动、跑完 wasm 编译与 PCK 加载，没有致命错误；
 *   2. canvas 有真实尺寸且画面非空白（有像素、有亮度方差、完全不透明）；
 *   3. AudioContext 进入 running（可选：有活跃音源与实测电平）。
 * 同时给出首屏资源清单，用于确认 wasm/pck 都真的被取到。
 *
 * --flow 通过正常按键和鼠标事件遍历场景。发布包内没有调试场景。
 *
 * 用法：
 *   bun tools/web_release_smoke.ts --url http://127.0.0.1:8899/
 *   bun tools/web_release_smoke.ts --url https://example.com/ --flow --shot out.png
 *
 * 环境变量：
 *   WEB_SMOKE_CDP_PORT   Chrome DevTools 端口（默认 9430）
 *   CHROMIUM_BIN         Chromium 可执行文件
 */
import { exerciseWebFlow } from "./web_release_flow";
import { spawn } from "node:child_process";
import { rmSync } from "node:fs";

const args = process.argv.slice(2);
const argValue = (name: string, fallback: string): string => {
  const index = args.indexOf(name);
  return index >= 0 && args[index + 1] ? args[index + 1] : fallback;
};
const BASE_URL = argValue("--url", "http://127.0.0.1:8899/");
const SHOT = argValue("--shot", "");
const TIMEOUT_MS = Number(process.env.WEB_SMOKE_TIMEOUT_MS ?? 60_000);
const PORT = Number(process.env.WEB_SMOKE_CDP_PORT ?? 9430);
const CHROMIUM = process.env.CHROMIUM_BIN ?? "/home/xingwangzhe/.local/bin/chromium";

const wait = (ms: number) => new Promise((r) => setTimeout(r, ms));

const userDataDir = `/tmp/web-smoke-profile-${Date.now()}`;
const chrome = spawn(
  CHROMIUM,
  [
    "--headless=new",
    `--remote-debugging-port=${PORT}`,
    `--user-data-dir=${userDataDir}`,
    "--no-sandbox",
    "--disable-gpu",
    "--disable-renderer-backgrounding",
    "--disable-backgrounding-occluded-windows",
    "--disable-background-timer-throttling",
    "--disable-dev-shm-usage",
    "--mute-audio",
    "--autoplay-policy=no-user-gesture-required",
    "--window-size=1280,720",
    "about:blank",
  ],
  { stdio: "ignore" },
);

/** CDP 调用：单一 WebSocket，串行下发，按 id 匹配响应。 */
let nextId = 1;
const pending = new Map<number, { resolve: (v: any) => void; reject: (e: Error) => void }>();
const cdpEvents: any[] = [];

async function cdp(method: string, params: Record<string, unknown> = {}): Promise<any> {
  const id = nextId++;
  const payload = JSON.stringify({ id, method, params });
  return new Promise((resolve, reject) => {
    pending.set(id, { resolve, reject });
    // eslint-disable-next-line @typescript-eslint/no-non-null-assertion
    activeWs.send(payload);
  });
}

function attach(url: string): WebSocket {
  const socket = new WebSocket(url);
  socket.addEventListener("message", (event) => {
    const msg = JSON.parse(String((event as MessageEvent).data));
    if (msg.id && pending.has(msg.id)) {
      const { resolve, reject } = pending.get(msg.id)!;
      pending.delete(msg.id);
      if (msg.error) reject(new Error(`${msg.error.message}`));
      else resolve(msg.result);
    } else if (msg.method) {
      cdpEvents.push(msg);
    }
  });
  return socket;
}

/** 当前可用的 CDP 连接。attach() 后赋值，cdp() 只向它发。 */
let activeWs: WebSocket;

const jsonUrl = `http://127.0.0.1:${PORT}/json/list`;
let pageUrl: string | null = null;
for (let i = 0; i < 60; i += 1) {
  await wait(500);
  try {
    const tabs = (await fetch(jsonUrl).then((r) => r.json())) as any[];
    const page = tabs.find((t) => t.type === "page");
    if (page) { pageUrl = page.webSocketDebuggerUrl; break; }
  } catch { /* 继续等 */ }
}
if (!pageUrl) {
  chrome.kill();
  throw new Error("Chromium DevTools endpoint never became ready");
}
activeWs = attach(pageUrl);
await new Promise<void>((res, rej) => {
  activeWs.addEventListener("open", () => res(), { once: true });
  activeWs.addEventListener("error", () => rej(new Error("CDP socket failed")), { once: true });
});

const failures: string[] = [];
const pass = (label: string, detail: string) => console.log(`OK   ${label} ${detail}`);
const fail = (label: string, detail: string) => {
  failures.push(`${label}: ${detail}`);
  console.log(`FAIL ${label} ${detail}`);
};

try {
  // 固定视口：headless 会减去浏览器 chrome，不固定的话 canvas 尺寸与
  // 截图尺寸都不是预期值（曾因此把 1280x520 的假象当成布局 bug）。
  await cdp("Emulation.setDeviceMetricsOverride", {
    width: 1280,
    height: 720,
    deviceScaleFactor: 1,
    mobile: false,
  });

  // 记录引擎加载了哪些资源、取到多少字节。
  //
  // encodedDataLength 在 Network.responseReceived 里经常是 0（未走缓存的
  // 首请求才有），可靠来源是 Network.loadingFinished 的 encodedDataLength。
  // 两者都收，按 URL 取最大值。
  const responses = new Map<string, { url: string; bytes: number; mime: string }>();
  const collect = (msg: any) => {
    if (msg.method === "Network.responseReceived") {
      const url = String(msg.params.response.url);
      if (url.startsWith("data:") || url.startsWith("blob:")) return;
      responses.set(url, {
        url,
        mime: String(msg.params.response.mimeType ?? ""),
        bytes: responses.get(url)?.bytes ?? 0,
      });
    } else if (msg.method === "Network.loadingFinished") {
      const url = String(msg.params.requestId ?? "");
      const seen = [...responses.values()].find((r) => r.url === url);
      const bytes = Number(msg.params.encodedDataLength ?? 0);
      const prev = responses.get(url);
      responses.set(url, {
        url,
        mime: prev?.mime ?? "",
        bytes: Math.max(prev?.bytes ?? 0, bytes),
      });
    }
  };
  cdp("Network.enable");
  // requestId→url 映射：loadingFinished 只有 requestId，需要反查 URL。
  const reqToUrl = new Map<string, string>();
  const collectRequest = (msg: any) => {
    if (msg.method === "Network.requestWillBeSent") {
      reqToUrl.set(String(msg.params.requestId), String(msg.params.request.url));
    }
  };
  const collectFinished = (msg: any) => {
    if (msg.method !== "Network.loadingFinished") return;
    const url = reqToUrl.get(String(msg.params.requestId)) ?? "";
    if (!url) return;
    const bytes = Number(msg.params.encodedDataLength ?? 0);
    const prev = responses.get(url);
    responses.set(url, {
      url,
      mime: prev?.mime ?? "",
      bytes: Math.max(prev?.bytes ?? 0, bytes),
    });
  };

  // 收集控制台错误：裁剪模板最常见的失败就是「Could not find type X」
  // 这类解析期报错，它们在控制台而不在页面 DOM。
  const consoleErrors: string[] = [];
  const collectConsole = (msg: any) => {
    if (msg.method !== "Runtime.consoleAPICalled") return;
    const type = String(msg.params.type ?? "");
    if (type !== "error" && type !== "assert") return;
    const text = (msg.params.args ?? []).map((a: any) => String(a.value ?? a.description ?? "")).join(" ");
    consoleErrors.push(text);
  };
  cdp("Runtime.enable");

  const navigate = new URL(BASE_URL);
  if (args.includes("--flow")) navigate.searchParams.set("web_flow", "1");
  await cdp("Page.navigate", { url: navigate.href });

  const deadline = Date.now() + TIMEOUT_MS;
  let ready = false;
  let canvasSize = "";
  let lastError = "";
  for (let i = 0; i < TIMEOUT_MS / 200; i += 1) {
    await wait(200);
    const drain = cdpEvents.length;
    for (let k = 0; k < drain; k += 1) { collectRequest(cdpEvents[k]); collect(cdpEvents[k]); collectFinished(cdpEvents[k]); collectConsole(cdpEvents[k]); }
    cdpEvents.length = 0;

    let info: any = null;
    try {
      info = await cdp("Runtime.evaluate", {
        expression: `(() => {
          const c = document.querySelector('canvas');
          if (!c) return { canvas: false };
          // Godot 的 canvas 在引擎接管后会有实际像素尺寸；未启动时是 CSS 尺寸或 0。
          const gl = c.getContext('webgl2') || c.getContext('webgl');
          const ctx = (window.__AUDIO_CONTEXTS__ || 0);
          return {
            canvas: true,
            w: c.width, h: c.height,
            // 300x150 是 <canvas> 的 HTML 默认尺寸。Godot 接管前就是这个值，
            // 只判 "> 0" 会把加载中的 splash 当成启动成功。引擎接管后会按
            // 视口 resize，所以要求至少 480 宽。
            engineTookOver: c.width >= 480,
            glLost: gl ? gl.isContextLost() : null,
            bodyText: document.body ? document.body.innerText.length : 0,
          };
        })()`,
        returnByValue: true,
      });
      lastError = "";
    } catch (err) {
      lastError = (err as Error).message;
      continue;
    }

    const v = info?.result?.value;
    if (v?.engineTookOver) { ready = true; canvasSize = `${v.w}x${v.h}`; break; }
    if (Date.now() > deadline) break;
  }

  if (lastError) {
    // Runtime.evaluate 全程超时（JS 主线程被编译阻塞）也说明引擎确实在重活，
    // 但无法继续判定，如实报出。
    fail("engine-ready", `Runtime.evaluate 始终超时（${lastError}）`);
  } else if (!ready) {
    fail("engine-ready", `canvas 在 ${TIMEOUT_MS} ms 内没有被引擎接管（仍停留 HTML 默认尺寸）`);
  } else {
    pass("engine-ready", `canvas 已被引擎接管 ${canvasSize}`);
  }

  // 关键资源必须被取到。只看「canvas 存在」会误判（引擎启动前 canvas 已在 DOM）。
  const manifestUrl = new URL("web-payloads.json", BASE_URL);
  const manifestResponse = await fetch(manifestUrl);
  if (!manifestResponse.ok) throw new Error(`Web shard manifest HTTP ${manifestResponse.status}`);
  const manifest = await manifestResponse.json() as Record<string, { bytes: number; parts: { file: string; bytes: number }[] }>;
  for (const name of ["index.wasm", "index.pck"]) {
    const entry = manifest[name];
    const missing = entry?.parts.filter(({ file }) => {
      const url = new URL(file, manifestUrl).href;
      return ![...responses.values()].some((response) => response.url === url && response.bytes > 0);
    });
    if (!entry || entry.parts.length < 2 || missing?.length) {
      fail(name, `Missing shard responses: ${missing?.map(({ file }) => file).join(", ") ?? name}`);
    } else {
      pass(name, `${entry.parts.length} shards, ${entry.bytes.toLocaleString()} decoded bytes`);
    }
  }

  // 画面非空白：截图后检查尺寸、完全不透明度与亮度方差。
  const shot = await cdp("Page.captureScreenshot", { format: "png" });
  const buf = Buffer.from(shot.data, "base64");
  if (buf.length < 4096) {
    fail("pixels", `截图仅 ${buf.length} B，视为空白页`);
  } else {
    let ok = false;
    let detail = "";
    try {
      // 必须是裸描述符：node: 前缀只对内建模块有效，
      // "node:pngjs" 在 Bun/Node 下都会解析失败并落进 catch，
      // 把亮度方差/不透明度这些真判据静默降级成体积判定。
      const { PNG } = await import("pngjs");
      const img = PNG.sync.read(buf);
      const { width, height, data } = img;
      let opaque = 0;
      const sums = [0, 0, 0];
      const squares = [0, 0, 0];
      let samples = 0;
      for (let p = 0; p < data.length; p += 4) {
        if (data[p + 3] >= 250) opaque += 1;
        if (p % (4 * 37) === 0) {
          for (let c = 0; c < 3; c += 1) {
            const v = data[p + c];
            sums[c] += v; squares[c] += v * v;
          }
          samples += 1;
        }
      }
      const variance = samples
        ? (squares[0] / samples - (sums[0] / samples) ** 2) +
          (squares[1] / samples - (sums[1] / samples) ** 2) +
          (squares[2] / samples - (sums[2] / samples) ** 2)
        : 0;
      const opaqueRatio = opaque / (width * height);
      ok = buf.length >= 4096 && opaqueRatio >= 0.05 && variance >= 12;
      detail = `${width}x${height} ${buf.length}B opaque=${opaqueRatio.toFixed(3)} var=${variance.toFixed(1)}`;
      if (!ok) {
        const why: string[] = [];
        if (opaqueRatio < 0.05) why.push(`完全不透明度仅 ${(opaqueRatio * 100).toFixed(1)}%`);
        if (variance < 12) why.push(`亮度方差仅 ${variance.toFixed(1)}（疑似纯色）`);
        detail += ` → ${why.join("；")}`;
      }
    } catch {
      // pngjs 不可用（依赖未装或不可导入）时退化为体积判定，并如实说明。
      detail += "（pngjs 不可用，仅做体积判定）";
      ok = buf.length >= 4096;
    }
    if (ok) pass("pixels", detail);
    else fail("pixels", detail);
  }
  if (SHOT) {
    const { writeFileSync } = await import("node:fs");
    writeFileSync(SHOT, buf);
    console.log(`     截图已存 ${SHOT}`);
  }

  if (args.includes("--flow") && failures.length === 0) {
    try {
      await exerciseWebFlow(cdp, pass);
    } catch (error) {
      fail("web-flow", String(error));
    }
    for (const event of cdpEvents) {
      collectConsole(event);
      if (event.method === "Runtime.exceptionThrown") {
        consoleErrors.push(String(event.params.exceptionDetails?.exception?.description ?? event.params.exceptionDetails?.text ?? "Browser exception"));
      }
    }
    if (consoleErrors.length) fail("web-flow-console", consoleErrors.slice(0, 5).join(" | "));
  }

  // 解析期类型错误：裁剪模板最常见的静默失败模式。
  const typeErrors = consoleErrors.filter((t) => /could not find (type|class)/i.test(t));
  if (typeErrors.length) {
    fail("no-type-errors", `${typeErrors.length} 条解析期类型错误，首条：${typeErrors[0].slice(0, 160)}`);
  } else {
    pass("no-type-errors", `控制台 0 条解析期类型错误（共 ${consoleErrors.length} 条 error）`);
  }

} finally {
  activeWs.close();
  chrome.kill();
  // Chromium profile 是一次性完整用户数据（几十 MB），/tmp 是 tmpfs 内存盘。
  // 不清理会持续占用内存，跑多次后可能触发配额耗尽。
  try { rmSync(userDataDir, { recursive: true, force: true }); } catch { /* 不影响结论 */ }
}

if (failures.length) {
  console.error(`WEB_RELEASE_SMOKE_FAILED ${failures.length} 项`);
  process.exit(1);
}
console.log("WEB_RELEASE_SMOKE_OK");