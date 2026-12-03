/**
 * 运行时字形字符集扫描与分片策略。
 *
 * 供 optimize_font.ts（生成产物）与 font_coverage_guard.ts（CI 校验）共用，
 * 保证「生成时算的字符集」与「校验时算的字符集」永远是同一套规则。
 */

import { readFileSync, readdirSync } from "node:fs";
import { extname, join } from "node:path";

export const NATIVE_FONT_NAME = "LXGWWenKai-Regular.ttf";
export const NATIVE_FONT_SHA256 = "2d73eea94ad808999d90c0000c239a84a33b09d4bc6ab6c5b8bbf1eda8a7fc8b";

/** 全字库切分粒度：每个 WOFF 分片包含的码位数。 */
export const CHUNK_SIZE = 3500;

/**
 * 兜底分片保留数量。
 *
 * 分片 0（primary）只含源码里真实出现过的字符；分片 1..N 是按码位升序排列的
 * 常用汉字区间，作为运行时拼接文本的兜底。全字库共 46926 个字形，若全部打包
 * 会让 Web PCK 多出 ~11.8 MiB（其中 45000+ 个字形从未被任何脚本引用）。
 * 社区通行做法是「只做子集化，不把全字库塞进包」，因此这里只保留前几个分片。
 * 可用环境变量 FONT_FALLBACK_CHUNKS 覆盖。
 */
export const FALLBACK_CHUNK_KEEP = (() => {
  const raw = process.env.FONT_FALLBACK_CHUNKS;
  if (!raw) return 3;
  const parsed = Number.parseInt(raw, 10);
  if (!Number.isInteger(parsed) || parsed < 0) {
    throw new Error(`Invalid FONT_FALLBACK_CHUNKS: ${raw}`);
  }
  return parsed;
})();

/** 运行时可能动态出现、但源码里未必逐字写出的字符。 */
export const DYNAMIC_GLYPHS =
  "\u3000\u3001\u3002\u300c\u300d\u300e\u300f\u3010\u3011\u2014\u2018\u2019\u201c\u201d\u2026\u00b7\u00d7\u00f7\u2264\u2265\u2260\u2190\u2191\u2192\u2193\u25c6\u25c7\u25cb\u25cf\u25a0\u25a1\u25b2\u25b3\u25bc\u25bd\u2605\u2606\u00a9\u00ae\u2122\u00b0\u00b1\u2212\uff01\uff08\uff09\uff0c\uff0e\uff1a\uff1b\uff1f\uff5eABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789繁體測試數字門後顯示島嶼臺灣裏面著作權龍燈陣營戰鬥勝利敗北選擇裝備經驗等級暫停繼續結束返回設定圖鑑說明關閉下一頁上一頁敵人頭目稀有屬性攻擊擊破衝刺傷害獲得經歷時間分鐘第幾隊將軍鄉勇築衛海門風雲這裏為什麼裡發現沒有還與並對於來說後臺畫面軟體網絡隨機變數數據資料訊息遊戲玩家";

/** 固定出现在 UI/关于页的文本。 */
export const EXTRA_TEXT = [
  "守望·永昌", "WATCH · YONGCHANG", "xingwangzhe",
  "https://github.com/xingwangzhe/watch-yongchang",
  "https://2026shouwang.needhelp.icu",
  "－×÷＝≤≥≠→←↑↓◆◇○●■□▲△▼▽★☆©®™°％＋",
];

const EXCLUDED_PATHS = [
  /[\\/]addons[\\/]/, /[\\/]tests[\\/]/, /[\\/]\.godot[\\/]/,
  /[\\/]build[\\/]/, /[\\/]\.import$/, /\.uid$/, /preview\.tscn$/,
];

const SCANNED_EXTENSIONS =
  /\.(gd|tscn|tres|json|cfg|translation|csv|txt|md|ts|tsx|js|jsx|mjs|cjs)$/;

function decodeEscapes(value: string): string {
  return value.replace(
    /\\(u[a-fA-F0-9]{4}|U[a-fA-F0-9]{8}|x[a-fA-F0-9]{2}|n|r|t|\\|"|')/g,
    (_m, escape: string) => {
      if (escape[0] === "u" || escape[0] === "U" || escape[0] === "x") {
        return String.fromCodePoint(Number.parseInt(escape.slice(1), 16));
      }
      if (escape === "n") return "\n";
      if (escape === "r") return "\r";
      if (escape === "t") return "\t";
      return escape;
    },
  );
}

function addString(chars: Set<string>, value: string): void {
  for (const char of value) chars.add(char);
}

function collectQuotedStrings(chars: Set<string>, text: string): void {
  const source = text
    .split("\n")
    .map((line) => {
      let quote = "";
      for (let i = 0; i < line.length; i += 1) {
        const char = line[i];
        if (quote) {
          if (char === "\\") i += 1;
          else if (char === quote) quote = "";
        } else if (char === '"' || char === "'") quote = char;
        else if (char === "#") return line.slice(0, i);
      }
      return line;
    })
    .join("\n");
  for (const match of source.matchAll(/"((?:\\.|[^"\\])*)"|'((?:\\.|[^'\\])*)'/gs)) {
    addString(chars, decodeEscapes(match[1] ?? match[2] ?? ""));
  }
  for (const match of text.matchAll(
    /\\(?:u([a-fA-F0-9]{4})|U([a-fA-F0-9]{8})|x([a-fA-F0-9]{2}))/g,
  )) {
    const cp = Number.parseInt(match[1] ?? match[2] ?? match[3], 16);
    if (cp <= 0x10ffff && !(cp >= 0xd800 && cp <= 0xdfff)) {
      chars.add(String.fromCodePoint(cp));
    }
  }
  addString(chars, "0123456789%+-−×÷=.:,，。！？（）()[]{}<>/\\_·：~～… #");
}

function collectJsonStrings(chars: Set<string>, value: unknown): void {
  if (typeof value === "string") {
    addString(chars, value);
    return;
  }
  if (Array.isArray(value)) {
    for (const item of value) collectJsonStrings(chars, item);
    return;
  }
  if (value && typeof value === "object") {
    for (const item of Object.values(value)) collectJsonStrings(chars, item);
  }
}

function collectFile(chars: Set<string>, path: string): void {
  const text = readFileSync(path, "utf8");
  if (extname(path) === ".json") {
    try {
      collectJsonStrings(chars, JSON.parse(text));
    } catch {
      collectQuotedStrings(chars, text);
    }
  } else {
    collectQuotedStrings(chars, text);
  }
}

function walk(chars: Set<string>, path: string): void {
  if (EXCLUDED_PATHS.some((pattern) => pattern.test(path))) return;
  for (const entry of readdirSync(path, { withFileTypes: true })) {
    const child = join(path, entry.name);
    if (EXCLUDED_PATHS.some((pattern) => pattern.test(child))) continue;
    if (entry.isDirectory()) walk(chars, child);
    else if (SCANNED_EXTENSIONS.test(entry.name)) collectFile(chars, child);
  }
}

/** 扫描项目源码，得出运行时实际需要的字符集合。 */
export function collectRuntimeChars(gameDir: string): Set<string> {
  const chars = new Set<string>([...EXTRA_TEXT.join(""), ...DYNAMIC_GLYPHS]);
  for (let code = 32; code <= 126; code += 1) chars.add(String.fromCodePoint(code));
  walk(chars, gameDir);
  return chars;
}

/**
 * 分片策略：分片 0 = 源码实际用到的字符；分片 1..keep = 按码位升序的兜底常用字。
 */
export function splitChunks(
  fullCharset: number[],
  runtimeCodePoints: Set<number>,
  keepFallbackChunks: number,
): number[][] {
  const primary = fullCharset.filter((cp) => runtimeCodePoints.has(cp));
  const remaining = fullCharset.filter((cp) => !runtimeCodePoints.has(cp));
  const chunks: number[][] = [primary];
  for (let i = 0; i < remaining.length && chunks.length <= keepFallbackChunks; i += CHUNK_SIZE) {
    chunks.push(remaining.slice(i, i + CHUNK_SIZE));
  }
  return chunks;
}

/** 分片文件名：分片 0 为基字体，其余为 `-NN` 序号分片。 */
export function chunkFilename(index: number): string {
  return index === 0
    ? "LXGWWenKai-Regular.woff"
    : `LXGWWenKai-Regular-${String(index).padStart(2, "0")}.woff`;
}

/** 生成 FontVariation 包装资源（base_font + fallbacks 链）。 */
export function buildWrapper(filenames: string[]): string {
  return [
    `[gd_resource type="FontVariation" load_steps=${filenames.length + 1} format=3]`,
    ...filenames.map(
      (name, index) => `[ext_resource type="FontFile" path="res://assets/fonts/${name}" id="font_${index}"]`,
    ),
    "",
    "[resource]",
    'base_font = ExtResource("font_0")',
    `fallbacks = Array[Font]([${filenames
      .slice(1)
      .map((_name, index) => `ExtResource("font_${index + 1}")`)
      .join(", ")}])`,
    "",
  ].join("\n");
}
