import { copyFileSync } from "node:fs";
import { join } from "node:path";
import { splitWebPayloads } from "./web_payload_parts";
import { localizeShellText } from "./web_shell_text";
import { injectStartupGuide } from "./web_startup_guide";

const directory = process.argv[2];
if (!directory) throw new Error("Usage: bun tools/prepare_baidu_export.ts <fresh Baidu H5 export directory>");
const htmlPath = join(directory, "index.html");
const jsPath = join(directory, "index.js");
let html = await Bun.file(htmlPath).text();
let script = await Bun.file(jsPath).text();

function replaceOnce(source: string, anchor: string, replacement: string): string {
  if (source.split(anchor).length !== 2) throw new Error("Unexpected export layout near " + anchor);
  return source.replace(anchor, () => replacement);
}

html = html.replace(/<meta name="viewport"[^>]+>\s*/g, "");
html = replaceOnce(html, '<meta charset="utf-8">', [
  '<meta charset="utf-8">',
  '<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, minimum-scale=1, user-scalable=no, viewport-fit=cover">',
].join("\n"));
html = html.replace(/<html\b[^>]*>/i, '<html lang="zh-CN">');
html = replaceOnce(html, 'Your browser does not support the canvas tag.', '当前浏览器无法绘制游戏画面。');
html = replaceOnce(html, 'Your browser does not support JavaScript.', '请在支持 JavaScript 的浏览器中游玩《守望·永昌》。');
html = injectStartupGuide(localizeShellText(html));

// Remove the generated shell's browser input paths that Baidu disallows.
script = replaceOnce(script, 'g.contentEditable="true";', '');
script = replaceOnce(script,
  'globalThis.window?.prompt&&(a=window.prompt("Input: "),null!==a&&(a+="\\n"));',
  '',
);
script = replaceOnce(script, 'T=e;e.onstatechange=', `T=e;
let resumeWhenVisible = false;
document.addEventListener("visibilitychange", () => {
  if (e.state === "closed") return;
  if (document.hidden) {
    resumeWhenVisible = e.state === "running";
    if (resumeWhenVisible) e.suspend().catch(console.error);
  } else if (resumeWhenVisible) {
    resumeWhenVisible = false;
    e.resume().catch(console.error);
  }
});
e.onstatechange=`);

await Bun.write(htmlPath, html);
await Bun.write(jsPath, script);

const fallback = await Bun.build({
  entrypoints: [join(import.meta.dir, "web_gunzip.ts")],
  format: "esm",
  minify: true,
  target: "browser",
});
if (!fallback.success || fallback.outputs.length !== 1) {
  throw new Error("Could not build the gzip fallback", { cause: fallback.logs });
}
await Bun.write(join(directory, "gunzip.js"), fallback.outputs[0]);
const fflatePath = import.meta.resolve("fflate/package.json");
copyFileSync(new URL("LICENSE", fflatePath), join(directory, "fflate-LICENSE.txt"));
copyFileSync(join(import.meta.dir, "../game/data/i18n/zh.json"), join(directory, "game-text-zh.json"));
splitWebPayloads(directory, "baidu");
