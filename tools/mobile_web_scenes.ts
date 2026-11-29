import { mkdir } from "node:fs/promises";
import { join } from "node:path";

const ROOT = join(import.meta.dir, "..");
const BASE_URL = process.env.MOBILE_WEB_URL ?? "http://127.0.0.1:8796/acceptance/";
const DEBUG_PORT = Number(process.env.ANDROID_CDP_PORT ?? 9333);
const OUTPUT = process.env.MOBILE_SCREENSHOT_DIR ?? join(ROOT, "docs/screenshots/mobile-web");
const DWELL_MS = Number(process.env.MOBILE_SCENE_DWELL_MS ?? 4500);
const LOAD_TIMEOUT_MS = Number(process.env.MOBILE_SCENE_LOAD_TIMEOUT_MS ?? 45000);
const CASES = [
  "main_menu", "menu_settings", "menu_controls", "character_select", "codex", "about", "prologue", "shop",
  "pause", "result_victory", "result_defeat", "hud_standard", "hud_critical", "hud_dark", "hud_boss",
  "banner_upgrade", "banner_long", "upgrade_choices", "upgrade_long", "tutorial_page_1", "tutorial_page_4",
  "story_subtitle", "typography", "sprite_atlases",
];
const SELECTED_CASES = process.env.MOBILE_SCENES
  ? process.env.MOBILE_SCENES.split(",").map((scene) => scene.trim()).filter((scene) => CASES.includes(scene))
  : CASES;

const wait = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));
const targetsResponse = await fetch(`http://127.0.0.1:${DEBUG_PORT}/json/list`);
if (!targetsResponse.ok) throw new Error(`Chrome DevTools endpoint returned ${targetsResponse.status}`);
const targets = await targetsResponse.json() as Array<{ id: string; title: string; type: string; url: string; webSocketDebuggerUrl: string }>;
const candidates = targets.filter((target) => target.type === "page" && new URL(target.url).origin === new URL(BASE_URL).origin);
if (candidates.length === 0) throw new Error(`No open phone Chrome tab matches ${new URL(BASE_URL).origin}`);
const responsiveTargets = await Promise.all(candidates.map((candidate) => new Promise<typeof candidate | null>((resolve) => {
  const probe = new WebSocket(candidate.webSocketDebuggerUrl);
  const timeout = setTimeout(() => { probe.close(); resolve(null); }, 1800);
  probe.addEventListener("open", () => probe.send(JSON.stringify({
    id: 1,
    method: "Runtime.evaluate",
    params: { expression: "document.readyState", returnByValue: true },
  })));
  probe.addEventListener("message", (event) => {
    if (JSON.parse(String(event.data)).id !== 1) return;
    clearTimeout(timeout);
    probe.close();
    resolve(candidate);
  });
  probe.addEventListener("error", () => { clearTimeout(timeout); resolve(null); }, { once: true });
})));
const target = responsiveTargets.filter((candidate): candidate is typeof candidates[number] => candidate !== null)
  .sort((a, b) => Number(b.title.includes("DEBUG")) - Number(a.title.includes("DEBUG")))[0];
if (!target) throw new Error("No responsive Chrome page target is available; foreground the Web game tab and retry.");
console.log(`Using existing phone tab ${target.id}: ${target.url}`);
console.log(`Waiting up to ${LOAD_TIMEOUT_MS} ms for each scene, then holding ${DWELL_MS} ms before capture.`);
await mkdir(OUTPUT, { recursive: true });

let nextId = 0;
const pending = new Map<number, { resolve: (value: any) => void; reject: (reason: Error) => void }>();
const ws = new WebSocket(target.webSocketDebuggerUrl);
ws.addEventListener("message", (event) => {
  const message = JSON.parse(String(event.data));
  if (message.id === undefined) return;
  const request = pending.get(message.id);
  if (!request) return;
  pending.delete(message.id);
  if (message.error) request.reject(new Error(message.error.message));
  else request.resolve(message.result);
});
await new Promise<void>((resolve, reject) => {
  ws.addEventListener("open", () => resolve(), { once: true });
  ws.addEventListener("error", () => reject(new Error("Could not connect to phone Chrome DevTools")), { once: true });
});
const cdp = (method: string, params: Record<string, unknown> = {}) => new Promise<any>((resolve, reject) => {
  const id = ++nextId;
  pending.set(id, { resolve, reject });
  ws.send(JSON.stringify({ id, method, params }));
});

const installDebugReadySignal = async () => {
  await cdp("Runtime.evaluate", {
    expression: "window.__watchDebugReady = (id) => { window.__WATCH_DEBUG_CASE__ = id; window.__WATCH_DEBUG_READY_AT__ = performance.now(); }",
  });
};

try {
  await cdp("Page.bringToFront");
  await installDebugReadySignal();
  for (const [index, scenario] of SELECTED_CASES.entries()) {
    const route = await cdp("Runtime.evaluate", {
      expression: `typeof window.__watchSetDebugCase === 'function'`,
      returnByValue: true,
    });
    if (route.result?.value !== true) {
      const url = new URL(BASE_URL);
      url.searchParams.set("debug_case", scenario);
      await cdp("Page.navigate", { url: url.href });
    } else {
      await cdp("Runtime.evaluate", { expression: `window.__watchDebugReady('')` });
      await cdp("Runtime.evaluate", { expression: `window.__watchSetDebugCase('${scenario}')` });
    }
    let ready = false;
    for (let elapsed = 0; elapsed < LOAD_TIMEOUT_MS; elapsed += 300) {
      await wait(300);
      try {
        const state = await cdp("Runtime.evaluate", {
          expression: "({id:window.__WATCH_DEBUG_CASE__ || '', at:window.__WATCH_DEBUG_READY_AT__ || 0, ready:document.readyState, canvas:!!document.querySelector('canvas'), pixels:document.querySelector('canvas')?.width > 0 && document.querySelector('canvas')?.height > 0})",
          returnByValue: true,
        });
        if (state.result?.value?.id === scenario && state.result?.value?.at > 0 && state.result?.value?.ready === "complete" && state.result?.value?.pixels) {
          ready = true;
          break;
        }
      } catch {
        // A navigation can detach the current page briefly; rebind below on the next iteration.
      }
    }
    if (!ready) throw new Error(`Debug scenario did not report ready: ${scenario}`);
    await wait(DWELL_MS);
    const result = await cdp("Page.captureScreenshot", { format: "png", captureBeyondViewport: false, fromSurface: true });
    const filename = join(OUTPUT, `${String(index).padStart(2, "0")}-${scenario}.png`);
    await Bun.write(filename, Buffer.from(result.data, "base64"));
    console.log(`${String(index + 1).padStart(2, "0")}/${SELECTED_CASES.length} ${scenario} ${filename}`);
  }
} finally {
  ws.close();
}
