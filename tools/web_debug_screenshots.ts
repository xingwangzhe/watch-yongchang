/**
 * Web 端场景截图验收（自包含，不依赖预开的浏览器标签）。
 *
 * 目的：debug 导出后逐场景实机截图，「有渲染」才算通过。
 * 判定标准（缺一即判失败）：
 *   1. 场景通过 ?debug_case=<id> 打开，页面进入 debug_component_lab 并回报 ready；
 *   2. 画布尺寸非 0（引擎真的起来了，不是白屏）；
 *   3. 截图 PNG 体积 > 阈值（排除纯黑/纯色空图）；
 *   4. 截图像素方差足够（排除「整屏同一个颜色」这种假渲染）。
 *
 * 用法：
 *   bun tools/web_debug_screenshots.ts [--url http://127.0.0.1:8799/] [--out docs/screenshots/web-debug]
 * 需要环境变量：
 *   CHROMIUM_BIN  Chromium 可执行文件路径（默认 /home/xingwangzhe/.local/bin/chromium）
 */
import { mkdir, writeFile } from "node:fs/promises";
import { existsSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const ROOT = join(import.meta.dir, "..");
const args = process.argv.slice(2);
const argValue = (name: string, fallback: string): string => {
  const index = args.indexOf(name);
  return index >= 0 && args[index + 1] ? args[index + 1] : fallback;
};

const BASE_URL = argValue("--url", process.env.WEB_DEBUG_URL ?? "http://127.0.0.1:8799/");
const OUTPUT = argValue("--out", join(ROOT, "docs/screenshots/web-debug"));
const CHROMIUM = process.env.CHROMIUM_BIN ?? "/home/xingwangzhe/.local/bin/chromium";
const PORT = Number(process.env.WEB_DEBUG_CDP_PORT ?? 9444);
const LOAD_TIMEOUT_MS = Number(process.env.WEB_DEBUG_LOAD_TIMEOUT_MS ?? 60000);
const DWELL_MS = Number(process.env.WEB_DEBUG_DWELL_MS ?? 2500);
const MIN_PNG_BYTES = 4096;

/** 与 game/scripts/dev/debug_component_lab.gd 的 SCENARIOS 一一对应。 */
const CASES = [
  "main_menu", "menu_settings", "menu_controls", "character_select", "codex", "about",
  "prologue", "shop", "pause", "result_victory", "result_defeat", "hud_standard",
  "battlefield_live", "hud_critical", "hud_dark", "hud_boss", "banner_upgrade",
  "banner_long", "upgrade_choices", "upgrade_long", "tutorial_page_1", "tutorial_page_4",
  "story_subtitle", "typography", "sprite_atlases",
];

/**
 * 视口尺寸。必须用 CDP 精确设定，不能依赖浏览器窗口尺寸：
 * headless Chromium 的窗口会减去浏览器 chrome，实际视口比 --window-size 小，
 * 导致 HUD 按更矮的视口布局，截出「元素被裁切」的假象。
 */
const VIEWPORT_WIDTH = Number(process.env.WEB_DEBUG_VIEWPORT_WIDTH ?? 1280);
const VIEWPORT_HEIGHT = Number(process.env.WEB_DEBUG_VIEWPORT_HEIGHT ?? 720);
const SELECTED = process.env.WEB_DEBUG_CASES
  ? process.env.WEB_DEBUG_CASES.split(",").map((c) => c.trim()).filter((c) => CASES.includes(c))
  : CASES;

const wait = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

if (!existsSync(CHROMIUM)) throw new Error(`Chromium not found: ${CHROMIUM}`);

// ── 启动 Chromium（远程调试端口）────────────────────────────────────────
const userDataDir = mkdtempSync(join(tmpdir(), "watch-web-debug-"));
const chrome = Bun.spawn(
  [
    CHROMIUM,
    "--headless=new",
    `--remote-debugging-port=${PORT}`,
    `--user-data-dir=${userDataDir}`,
    "--no-sandbox",
    "--disable-gpu",
    "--hide-scrollbars",
    "--mute-audio",
    "--autoplay-policy=no-user-gesture-required",
    `--window-size=${VIEWPORT_WIDTH},${VIEWPORT_HEIGHT + 120}`,
    "about:blank",
  ],
  { stdout: "ignore", stderr: "ignore" },
);

let target: any = null;
for (let attempt = 0; attempt < 60; attempt += 1) {
  await wait(500);
  try {
    const tabs = (await fetch(`http://127.0.0.1:${PORT}/json/list`).then((r) => r.json())) as Array<{
      id: string; type: string; url: string; webSocketDebuggerUrl: string;
    }>;
    target = tabs.find((tab) => tab.type === "page");
    if (target) break;
  } catch {
    // Chromium 还没起来，继续等。
  }
}
if (!target) {
  await cleanBrowser();
  throw new Error("Chromium DevTools endpoint never became ready");
}

const socket = new WebSocket(target.webSocketDebuggerUrl);
await new Promise<void>((resolve, reject) => {
  socket.addEventListener("open", () => resolve(), { once: true });
  socket.addEventListener("error", () => reject(new Error("CDP socket failed")), { once: true });
});

let sequence = 0;
const pending = new Map<number, { resolve: (v: any) => void; reject: (e: Error) => void }>();
const consoleErrors: string[] = [];

socket.addEventListener("message", (event) => {
  const message = JSON.parse(String(event.data));
  if (message.method === "Runtime.consoleAPICalled" && message.params.type === "error") {
    consoleErrors.push(
      (message.params.args ?? [])
        .map((a: { value?: unknown; description?: string }) => String(a.value ?? a.description ?? ""))
        .join(" "),
    );
  }
  if (message.method === "Runtime.exceptionThrown") {
    consoleErrors.push(
      String(message.params?.exceptionDetails?.exception?.description ?? "exception"),
    );
  }
  const entry = pending.get(message.id);
  if (!entry) return;
  pending.delete(message.id);
  if (message.error) entry.reject(new Error(JSON.stringify(message.error)));
  else entry.resolve(message.result);
});

const cdp = (method: string, params: Record<string, unknown> = {}, timeoutMs = 60000): Promise<any> =>
  new Promise((resolve, reject) => {
    const id = ++sequence;
    const timer = setTimeout(() => {
      pending.delete(id);
      reject(new Error(`${method} timeout after ${timeoutMs}ms`));
    }, timeoutMs);
    pending.set(id, {
      resolve: (v) => { clearTimeout(timer); resolve(v); },
      reject: (e) => { clearTimeout(timer); reject(e); },
    });
    socket.send(JSON.stringify({ id, method, params }));
  });

await cdp("Page.enable");
await cdp("Runtime.enable");

// ready 钩子必须在页面脚本执行前注入。页面自己的 Godot 启动脚本会调用
// window.__watchDebugReady(id)；若注入太晚（导航完成后再 evaluate），
// 首屏就会错过该回调，导致每个场景都白等一轮超时。
await cdp("Page.addScriptToEvaluateOnNewDocument", {
  source: `
    window.__WATCH_DEBUG_CASE__ = '';
    window.__WATCH_DEBUG_READY_AT__ = 0;
    window.__watchDebugReady = function (id) {
      window.__WATCH_DEBUG_CASE__ = id;
      window.__WATCH_DEBUG_READY_AT__ = performance.now();
    };

    // 音频探针：记录所有 AudioContext 与正在播放的 buffer source，
    // 用于判定「音乐真的在响」而不是「代码调用过 play()」。
    //
    // 注意：不能在 AudioContext 构造函数里才给 AudioBufferSourceNode.prototype
    // 打补丁 —— Godot 的音频引擎会在更早的阶段拿到原生原型并缓存，
    // 补丁不会生效。必须在页面脚本执行前就把原型换掉。
    window.__WATCH_AUDIO_CONTEXTS__ = [];
    window.__WATCH_AUDIO_PLAYING__ = 0;
    window.__WATCH_AUDIO_STARTED__ = 0;
    window.__WATCH_AUDIO_ANALYSERS__ = [];
    const NativeAudioContext = window.AudioContext || window.webkitAudioContext;
    if (NativeAudioContext && window.AudioBufferSourceNode) {
      const nativeStart = AudioBufferSourceNode.prototype.start;
      const nativeStop = AudioBufferSourceNode.prototype.stop;
      AudioBufferSourceNode.prototype.start = function (...a) {
        window.__WATCH_AUDIO_STARTED__ += 1;
        window.__WATCH_AUDIO_PLAYING__ += 1;
        this.addEventListener('ended', () => {
          window.__WATCH_AUDIO_PLAYING__ = Math.max(0, window.__WATCH_AUDIO_PLAYING__ - 1);
        });
        return nativeStart.apply(this, a);
      };
      AudioBufferSourceNode.prototype.stop = function (...a) {
        window.__WATCH_AUDIO_PLAYING__ = Math.max(0, window.__WATCH_AUDIO_PLAYING__ - 1);
        return nativeStop.apply(this, a);
      };
      class WatchedAudioContext extends NativeAudioContext {
        constructor(...args) {
          super(...args);
          window.__WATCH_AUDIO_CONTEXTS__.push(this);
        }
      }
      window.AudioContext = WatchedAudioContext;
      window.webkitAudioContext = WatchedAudioContext;

      // 把接向 destination 的音源同时接到 AnalyserNode 上，
      // 用来量测真实输出电平（Analyser 不接回 destination，不会二次播放）。
      if (window.AudioNode) {
        const nativeConnect = AudioNode.prototype.connect;
        AudioNode.prototype.connect = function (target, ...rest) {
          try {
            const ctx = this.context;
            if (ctx && target === ctx.destination) {
              let analyser = window.__WATCH_AUDIO_ANALYSERS__.find((a) => a.__ctx === ctx);
              if (!analyser) {
                analyser = ctx.createAnalyser();
                analyser.fftSize = 2048;
                analyser.__ctx = ctx;
                window.__WATCH_AUDIO_ANALYSERS__.push(analyser);
              }
              nativeConnect.call(this, analyser);
            }
          } catch (e) {
            // 探测失败不应影响游戏运行。
          }
          return nativeConnect.call(this, target, ...rest);
        };
      }
    }
  `,
});

await mkdir(OUTPUT, { recursive: true });

// 固定视口尺寸：让截图反映真实的 1280x720 布局，而不是被浏览器 chrome
// 压缩后的视口。这直接决定 HUD 元素会不会被误判为「溢出裁切」。
await cdp("Emulation.setDeviceMetricsOverride", {
  width: VIEWPORT_WIDTH,
  height: VIEWPORT_HEIGHT,
  deviceScaleFactor: 1,
  mobile: false,
});

/** 读取画布像素的粗略统计：非透明像素占比与亮度方差，用于识别「假渲染」。 */
const canvasStats = async (): Promise<{ opaque: number; variance: number }> => {
  const result = await cdp("Runtime.evaluate", {
    expression: `(() => {
      const canvas = document.querySelector('canvas');
      if (!canvas || !canvas.width || !canvas.height) return { opaque: 0, variance: 0 };
      const off = document.createElement('canvas');
      off.width = 160; off.height = 90;
      const ctx = off.getContext('2d');
      ctx.drawImage(canvas, 0, 0, 160, 90);
      const data = ctx.getImageData(0, 0, 160, 90).data;
      let sum = 0; let sumSq = 0; let opaque = 0; const n = 160 * 90;
      for (let i = 0; i < data.length; i += 4) {
        const lum = 0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2];
        sum += lum; sumSq += lum * lum;
        if (data[i + 3] > 8) opaque += 1;
      }
      const mean = sum / n;
      return { opaque: opaque / n, variance: Math.max(0, sumSq / n - mean * mean) };
    })()`,
    returnByValue: true,
  });
  const value = result?.result?.value;
  return { opaque: Number(value?.opaque ?? 0), variance: Number(value?.variance ?? 0) };
};

/**
 * 探测 Web Audio 是否真的有声音在播。
 *
 * 不靠「调用了 play()」这类间接证据，而是直接看浏览器 AudioContext 里
 * 是否存在正在运行的 AudioBufferSourceNode——这是「音乐真的在响」的唯一硬证据。
 * 注意：headless Chromium 需 --autoplay-policy=no-user-gesture-required，
 * 否则 AudioContext 停在 suspended，任何音频都不会真正解码播放。
 */
const probeAudio = async (): Promise<{ contexts: number; playing: number; state: string }> => {
  const result = await cdp("Runtime.evaluate", {
    expression: `(() => {
      const states = [];
      let playing = 0;
      // 遍历所有 AudioContext 实例：通过 performance 无关，这里改用
      // 在页面加载时挂钩的计数器（见 addScriptToEvaluateOnNewDocument）。
      const contexts = window.__WATCH_AUDIO_CONTEXTS__ || [];
      for (const ctx of contexts) {
        states.push(ctx.state);
        // 已连接的节点无法从 AudioContext 直接枚举，但可以统计
        // 钩子记录的 createBufferSource().start() 调用后仍活跃的数量。
      }
      playing = window.__WATCH_AUDIO_PLAYING__ || 0;
      return { contexts: contexts.length, playing, state: states.join(',') || 'none' };
    })()`,
    returnByValue: true,
  });
  const value = result?.result?.value;
  return {
    contexts: Number(value?.contexts ?? 0),
    playing: Number(value?.playing ?? 0),
    state: String(value?.state ?? "none"),
  };
};

/**
 * 用 AnalyserNode 量测实际音频输出电平。
 *
 * 「有活跃音源」只说明节点在跑，可能是静音；量到非零 RMS 才说明
 * 真的有声音被解码并输出。这一步是「音乐真的在播放」的最终证据。
 *
 * 做法：挂钩 AudioNode.prototype.connect，当引擎把音源接到
 * ctx.destination 时，额外接到一个 AnalyserNode 上采样。
 * AnalyserNode 不接回 destination，所以不会产生二次播放。
 */
const probeAudioLevel = async (): Promise<{ rms: number; peak: number }> => {
  const result = await cdp("Runtime.evaluate", {
    expression: `(() => {
      const analysers = window.__WATCH_AUDIO_ANALYSERS__ || [];
      if (analysers.length === 0) return { rms: 0, peak: 0 };
      let bestRms = 0;
      let bestPeak = 0;
      for (const analyser of analysers) {
        const size = analyser.fftSize;
        const buf = new Float32Array(size);
        analyser.getFloatTimeDomainData(buf);
        let sum = 0;
        let peak = 0;
        for (let i = 0; i < buf.length; i++) {
          const v = buf[i];
          sum += v * v;
          const a = Math.abs(v);
          if (a > peak) peak = a;
        }
        const rms = Math.sqrt(sum / buf.length);
        if (rms > bestRms) bestRms = rms;
        if (peak > bestPeak) bestPeak = peak;
      }
      return { rms: bestRms, peak: bestPeak };
    })()`,
    returnByValue: true,
  });
  const value = result?.result?.value;
  return { rms: Number(value?.rms ?? 0), peak: Number(value?.peak ?? 0) };
};

const failures: string[] = [];
const captured: Array<{
  case: string; file: string; bytes: number; opaque: number; variance: number;
  audio: { contexts: number; playing: number; state: string };
}> = [];

try {
  // ── 音乐播放验证 ────────────────────────────────────────────────
  // debug 场景走的是 component_state_lab（主菜单 _ready 早返回），
  // 不会触发 AudioBus.resume_bgm()。要验证「音乐真的在响」，
  // 必须加载不带 debug_case 的真实首页，让主菜单正常启动 BGM。
  {
    await cdp("Page.navigate", { url: BASE_URL });
    let audioReady = false;
    let audio: { contexts: number; playing: number; state: string } = { contexts: 0, playing: 0, state: "none" };
    let level = { rms: 0, peak: 0 };
    for (let elapsed = 0; elapsed < LOAD_TIMEOUT_MS; elapsed += 500) {
      await wait(500);
      try {
        const state = await cdp("Runtime.evaluate", {
          expression: `({
            ready: document.readyState,
            canvas: (() => { const c = document.querySelector('canvas'); return !!c && c.width > 0 && c.height > 0; })()
          })`,
          returnByValue: true,
        });
        if (state?.result?.value?.ready === "complete" && state?.result?.value?.canvas) {
          audio = await probeAudio();
          level = await probeAudioLevel();
          // 必须等到真的有音源在播、且输出电平非零才算数：
          // AudioContext 建立 ≠ 音乐在响；有节点在跑也可能是静音。
          if (audio.contexts > 0 && audio.playing > 0 && level.rms > 0.0005) {
            audioReady = true;
            break;
          }
        }
      } catch {
        // 页面可能仍在加载，继续等。
      }
    }
    if (!audioReady) {
      failures.push(
        `音乐验证：首页未产生可听音频（ctx=${audio.contexts} state=${audio.state} ` +
          `playing=${audio.playing} rms=${level.rms.toFixed(5)}）`,
      );
      console.error(
        `FAIL audio: ctx=${audio.contexts} state=${audio.state} playing=${audio.playing} rms=${level.rms.toFixed(5)}`,
      );
    } else {
      console.log(
        `OK   音乐播放 ctx=${audio.contexts} playing=${audio.playing} state=${audio.state} ` +
          `rms=${level.rms.toFixed(5)} peak=${level.peak.toFixed(5)}`,
      );
    }
    const shot = await cdp("Page.captureScreenshot", { format: "png", fromSurface: true });
    await writeFile(join(OUTPUT, "99-main-menu-live.png"), Buffer.from(shot.data, "base64"));
  }

  // 首屏用 URL 参数进入 debug 入口（主菜单的 _open_scripted_debug_case 会
  // 依据 ?debug_case= 载入 component_state_lab）。之后所有场景改用
  // window.__watchSetDebugCase 原地切换，避免每张图都重新下载并编译
  // 38MB wasm —— 那会让 24 个场景耗时以小时计。
  const firstUrl = new URL(BASE_URL);
  firstUrl.searchParams.set("debug_case", SELECTED[0]);
  await cdp("Page.navigate", { url: firstUrl.href });

  let switchAvailable = false;

  for (const [index, scenario] of SELECTED.entries()) {
    if (index > 0) {
      if (!switchAvailable) {
        // 等引擎注入 __watchSetDebugCase 后才能原地切换。
        for (let elapsed = 0; elapsed < LOAD_TIMEOUT_MS; elapsed += 400) {
          await wait(400);
          const probe = await cdp("Runtime.evaluate", {
            expression: "typeof window.__watchSetDebugCase === 'function'",
            returnByValue: true,
          });
          if (probe?.result?.value === true) {
            switchAvailable = true;
            break;
          }
        }
        if (!switchAvailable) {
          failures.push(`${scenario}: __watchSetDebugCase 不可用，无法原地切换场景`);
          console.error(`FAIL ${scenario}: switch hook unavailable`);
          break;
        }
      }
      await cdp("Runtime.evaluate", {
        expression: `window.__watchSetDebugCase(${JSON.stringify(scenario)})`,
      });
    }

    let ready = false;
    let lastState: any = null;
    for (let elapsed = 0; elapsed < LOAD_TIMEOUT_MS; elapsed += 400) {
      await wait(400);
      try {
        const state = await cdp("Runtime.evaluate", {
          expression: `({
            id: (window.__WATCH_DEBUG_CASE__ || ''),
            at: (window.__WATCH_DEBUG_READY_AT__ || 0),
            ready: document.readyState,
            canvas: (() => { const c = document.querySelector('canvas'); return !!c && c.width > 0 && c.height > 0; })(),
            error: (document.querySelector('#godot-status')?.textContent || '').trim()
          })`,
          returnByValue: true,
        });
        lastState = state?.result?.value;
        if (lastState?.id === scenario && lastState?.at > 0 && lastState?.ready === "complete" && lastState?.canvas) {
          ready = true;
          break;
        }
      } catch {
        // 导航期间页面可能短暂失联，下一轮重试。
      }
    }
    if (!ready) {
      failures.push(`${scenario}: 未在 ${LOAD_TIMEOUT_MS}ms 内回报 ready（state=${JSON.stringify(lastState)}）`);
      console.error(`FAIL ${scenario}: not ready ${JSON.stringify(lastState)}`);
      continue;
    }

    await wait(DWELL_MS);
    const stats = await canvasStats();
    const audio = await probeAudio();
    const shot = await cdp("Page.captureScreenshot", { format: "png", fromSurface: true });
    const bytes = Buffer.from(shot.data, "base64");
    const file = join(OUTPUT, `${String(index).padStart(2, "0")}-${scenario}.png`);
    await writeFile(file, bytes);

    const problems: string[] = [];
    if (bytes.length < MIN_PNG_BYTES) problems.push(`截图过小(${bytes.length}B)，疑似空白`);
    if (stats.opaque < 0.05) problems.push(`画布几乎无可见像素(opaque=${stats.opaque.toFixed(3)})`);
    if (stats.variance < 12) problems.push(`画布亮度方差过低(${stats.variance.toFixed(1)})，疑似纯色`);
    if (problems.length > 0) {
      failures.push(`${scenario}: ${problems.join("；")}`);
      console.error(`FAIL ${scenario}: ${problems.join("；")}`);
    } else {
      console.log(
        `OK   ${scenario} ${bytes.length}B opaque=${stats.opaque.toFixed(3)} ` +
          `var=${stats.variance.toFixed(1)} audio(ctx=${audio.contexts},playing=${audio.playing},${audio.state})`,
      );
    }
    captured.push({
      case: scenario, file, bytes: bytes.length,
      opaque: stats.opaque, variance: stats.variance, audio,
    });
  }
} finally {
  socket.close();
  await cleanBrowser();
}

async function cleanBrowser() {
  chrome.kill();
  await chrome.exited;
  // Chromium 的临时 profile 有几十 MB，进程退出后再移除。
  try {
    rmSync(userDataDir, { recursive: true, force: true });
  } catch {
    // 清理失败不应影响验收结论。
  }
}

await writeFile(
  join(OUTPUT, "report.json"),
  `${JSON.stringify({ baseUrl: BASE_URL, captured, failures, consoleErrors: consoleErrors.slice(0, 50) }, null, 2)}\n`,
);

console.log(`\n截图 ${captured.length}/${SELECTED.length}，失败 ${failures.length}`);
if (failures.length > 0) {
  for (const failure of failures) console.error(` - ${failure}`);
  process.exit(1);
}
