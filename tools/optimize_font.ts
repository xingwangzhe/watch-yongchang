import { createHash } from "node:crypto";
import { existsSync, readFileSync, readdirSync, rmSync, mkdirSync } from "node:fs";
import { extname, join } from "node:path";
import subsetFont from "subset-font";
import { create as createFont } from "fontkit";

const ROOT = join(import.meta.dir, "..");
const GAME = join(ROOT, "game");
const SOURCE_FONT = join(import.meta.dir, "fonts/LXGWWenKai-Regular-full.woff2");
const FONT_DIR = join(GAME, "assets/fonts");
const MAIN_FONT = join(FONT_DIR, "LXGWWenKai-Regular.woff");
const FONT_WRAPPER = join(FONT_DIR, "LXGWWenKai-Regular.tres");
const SOURCE_SHA256 = "e82cd9cfab909e55fcc72adfa7e21eda3b3ebc0a48fe50a57adbf054fb3a0d80";
const CHUNK_SIZE = 3500;
const CHECK = process.argv.includes("--check");
const DYNAMIC_GLYPHS = "\u3000\u3001\u3002\u300c\u300d\u300e\u300f\u3010\u3011\u2014\u2018\u2019\u201c\u201d\u2026\u00b7\u00d7\u00f7\u2264\u2265\u2260\u2190\u2191\u2192\u2193\u25c6\u25c7\u25cb\u25cf\u25a0\u25a1\u25b2\u25b3\u25bc\u25bd\u2605\u2606\u00a9\u00ae\u2122\u00b0\u00b1\u2212\uff01\uff08\uff09\uff0c\uff0e\uff1a\uff1b\uff1f\uff5eABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789繁體測試數字門後顯示島嶼臺灣裏面著作權龍燈陣營戰鬥勝利敗北選擇裝備經驗等級暫停繼續結束返回設定圖鑑說明關閉下一頁上一頁敵人頭目稀有屬性攻擊擊破衝刺傷害獲得經歷時間分鐘第幾隊將軍鄉勇築衛海門風雲這裏為什麼裡發現沒有還與並對於來說後臺畫面軟體網絡隨機變數數據資料訊息遊戲玩家";
const EXTRA_TEXT = [
  "守望·永昌", "WATCH · YONGCHANG", "xingwangzhe",
  "https://github.com/xingwangzhe/watch-yongchang",
  "https://2026shouwang.needhelp.icu",
  "－×÷＝≤≥≠→←↑↓◆◇○●■□▲△▼▽★☆©®™°％＋",
];
const SCAN_ROOTS = [GAME];
const EXCLUDED_PATHS = [
  /[\\/]addons[\\/]/, /[\\/]tests[\\/]/, /[\\/]\.godot[\\/]/,
  /[\\/]build[\\/]/, /[\\/]\.import$/, /\.uid$/, /preview\.tscn$/,
];

const chars = new Set<string>([...EXTRA_TEXT.join(""), ...DYNAMIC_GLYPHS]);
for (let code = 32; code <= 126; code += 1) chars.add(String.fromCodePoint(code));

function addString(value: string): void { for (const char of value) chars.add(char); }

function decodeEscapes(value: string): string {
  return value.replace(/\\(u[0-9a-fA-F]{4}|U[0-9a-fA-F]{8}|x[0-9a-fA-F]{2}|n|r|t|\\|\"|')/g, (_m, escape: string) => {
    if (escape[0] === "u" || escape[0] === "U" || escape[0] === "x") return String.fromCodePoint(Number.parseInt(escape.slice(1), 16));
    if (escape === "n") return "\n";
    if (escape === "r") return "\r";
    if (escape === "t") return "\t";
    return escape;
  });
}

function collectQuotedStrings(text: string): void {
  const source = text.split("\n").map((line) => {
    let quote = "";
    for (let i = 0; i < line.length; i += 1) {
      const char = line[i];
      if (quote) {
        if (char === "\\") i += 1;
        else if (char === quote) quote = "";
      } else if (char === "\"" || char === "'") quote = char;
      else if (char === "#") return line.slice(0, i);
    }
    return line;
  }).join("\n");
  for (const match of source.matchAll(/"((?:\\.|[^"\\])*)"|'((?:\\.|[^'\\])*)'/gs)) addString(decodeEscapes(match[1] ?? match[2] ?? ""));
  for (const match of text.matchAll(/\\(?:u([0-9a-fA-F]{4})|U([0-9a-fA-F]{8})|x([0-9a-fA-F]{2}))/g)) {
    const cp = Number.parseInt(match[1] ?? match[2] ?? match[3], 16);
    if (cp <= 0x10ffff && !(cp >= 0xd800 && cp <= 0xdfff)) chars.add(String.fromCodePoint(cp));
  }
  addString("0123456789%+-−×÷=.:,，。！？（）()[]{}<>/\\_·：~～… #");
}

function collectJsonStrings(value: unknown): void {
  if (typeof value === "string") { addString(value); return; }
  if (Array.isArray(value)) { for (const item of value) collectJsonStrings(item); return; }
  if (value && typeof value === "object") for (const item of Object.values(value)) collectJsonStrings(item);
}

function collectFile(path: string): void {
  const text = readFileSync(path, "utf8");
  if (extname(path) === ".json") {
    try { collectJsonStrings(JSON.parse(text)); } catch { collectQuotedStrings(text); }
  } else collectQuotedStrings(text);
}

function walk(path: string): void {
  if (EXCLUDED_PATHS.some((pattern) => pattern.test(path))) return;
  for (const entry of readdirSync(path, { withFileTypes: true })) {
    const child = join(path, entry.name);
    if (EXCLUDED_PATHS.some((pattern) => pattern.test(child))) continue;
    if (entry.isDirectory()) walk(child);
    else if (/\.(gd|tscn|tres|json|cfg|translation|csv|txt|md|ts|tsx|js|jsx|mjs|cjs)$/.test(entry.name)) collectFile(child);
  }
}
for (const root of SCAN_ROOTS) walk(root);

if (!existsSync(SOURCE_FONT)) throw new Error(`Missing full font source: ${SOURCE_FONT}`);
const source = readFileSync(SOURCE_FONT);
const sourceHash = createHash("sha256").update(source).digest("hex");
if (sourceHash !== SOURCE_SHA256) throw new Error(`LXGW source checksum mismatch: ${sourceHash}`);
const fullFont = createFont(source);
const fullCharset = [...fullFont.characterSet].sort((a, b) => a - b);
const missingRequested = [...chars].filter((char) => !/\s/u.test(char) && !fullFont.hasGlyphForCodePoint(char.codePointAt(0)!));
if (missingRequested.length) throw new Error(`LXGW full source lacks ${missingRequested.length} requested glyphs: ${missingRequested.slice(0, 40).join("")}`);

// Godot 4.7 imports WOFF fonts but does not register WOFF2 as a FontFile source.
// Keep game strings first and split remaining glyphs into small, engine-importable WOFFs.
const runtimeCodePoints = new Set([...chars].map((char) => char.codePointAt(0)!));
const primary = fullCharset.filter((cp) => runtimeCodePoints.has(cp));
const remaining = fullCharset.filter((cp) => !runtimeCodePoints.has(cp));
const chunks: number[][] = [primary];
for (let i = 0; i < remaining.length; i += CHUNK_SIZE) chunks.push(remaining.slice(i, i + CHUNK_SIZE));
const fontBytes: Uint8Array[] = [];
const outlineSamples = [0x8fbe, 0x8fbe, 0x4e00, 0x9fff].filter((cp, i, all) => fullFont.hasGlyphForCodePoint(cp) && all.indexOf(cp) === i);
for (let index = 0; index < chunks.length; index += 1) {
  const text = chunks[index].map((cp) => String.fromCodePoint(cp)).join("");
  const bytes = await subsetFont(source, text, { targetFormat: "woff", preserveNameIds: [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14] });
  const part = createFont(bytes);
  for (const cp of chunks[index]) {
    if (!part.hasGlyphForCodePoint(cp)) throw new Error(`WOFF2 part ${index} dropped U+${cp.toString(16)}`);
  }
  for (const cp of outlineSamples.filter((value) => chunks[index].includes(value))) {
    if (part.glyphForCodePoint(cp).path.toSVG() !== fullFont.glyphForCodePoint(cp).path.toSVG()) throw new Error(`WOFF2 part ${index} changed outline U+${cp.toString(16)}`);
  }
  fontBytes.push(bytes);
}

const filenames = fontBytes.map((_bytes, index) => index === 0 ? "LXGWWenKai-Regular.woff" : `LXGWWenKai-Regular-${String(index).padStart(2, "0")}.woff`);
const wrapper = [
  `[gd_resource type="FontVariation" load_steps=${filenames.length + 1} format=3]`,
  ...filenames.map((name, index) => `[ext_resource type="FontFile" path="res://assets/fonts/${name}" id="font_${index}"]`),
  "", "[resource]", 'base_font = ExtResource("font_0")',
  `fallbacks = Array[Font]([${filenames.slice(1).map((_name, index) => `ExtResource("font_${index + 1}")`).join(", ")}])`, "",
].join("\n");

if (CHECK) {
  for (const [index, name] of filenames.entries()) {
    const path = join(FONT_DIR, name);
    if (!existsSync(path) || !readFileSync(path).equals(fontBytes[index])) throw new Error(`Generated font part stale or missing: ${path}`);
  }
  if (!existsSync(FONT_WRAPPER) || readFileSync(FONT_WRAPPER, "utf8") !== wrapper) throw new Error(`Generated font wrapper stale: ${FONT_WRAPPER}`);
} else {
  mkdirSync(FONT_DIR, { recursive: true });
  for (const entry of readdirSync(FONT_DIR)) if (/^LXGWWenKai-Regular(?:-\d+)?\.(?:woff2|woff|ttf)$/.test(entry) && !filenames.includes(entry)) rmSync(join(FONT_DIR, entry));
  for (const [index, name] of filenames.entries()) await Bun.write(join(FONT_DIR, name), fontBytes[index]);
  await Bun.write(FONT_WRAPPER, wrapper);
}

console.log(`LXGW split WOFF ${CHECK ? "check" : "build"}: parts=${filenames.length} glyphs=${fullCharset.length} requested=${chars.size} bytes=${fontBytes.reduce((sum, item) => sum + item.length, 0)}`);
