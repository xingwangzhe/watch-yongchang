/**
 * 字体覆盖守卫（CI 必跑）。
 *
 * 回答两个问题：
 *   1. 源码里出现的每一个字符，运行时是否都有字形可渲染？
 *   2. 打包进 PCK 的字体资产是否在预算内、且没有残留的旧分片？
 *
 * 背景：LXGW WenKai 全字库有 46926 个字形，全部打包会让 Web PCK 多出 ~11.8 MiB。
 * 现在只发布「源码实际用到的字符 + 前 3 个兜底分片」。一旦有人新增文案却没重跑
 * 字体子集化，字符就会缺失（豆腐块）。这个守卫让问题在 CI 里红灯，而不是线上。
 */

import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { createHash } from "node:crypto";
import { join } from "node:path";
import { create as createFont } from "fontkit";
import { FALLBACK_CHUNK_KEEP, NATIVE_FONT_NAME, NATIVE_FONT_SHA256, collectRuntimeChars } from "./font_charset";

const ROOT = join(import.meta.dir, "..");
const GAME = join(ROOT, "game");
const FONT_DIR = join(GAME, "assets/fonts");
const WRAPPER = join(FONT_DIR, "LXGWWenKai-Regular.tres");

/** 字体资产打包进 PCK 后的字节预算（Godot 导入后略大于 WOFF 源文件）。 */
const FONT_BUDGET_BYTES = 6 * 1024 * 1024;

const failures: string[] = [];
const nativePath = join(FONT_DIR, NATIVE_FONT_NAME);
if (!existsSync(nativePath)) {
  failures.push(`missing upstream font: ${NATIVE_FONT_NAME}`);
} else if (createHash("sha256").update(readFileSync(nativePath)).digest("hex") !== NATIVE_FONT_SHA256) {
  failures.push(`native font differs from the upstream v1.530 file: ${NATIVE_FONT_NAME}`);
}

// 1. 源码字符集 → 已发布字体是否覆盖
const chars = collectRuntimeChars(GAME);
const shipped = readdirSync(FONT_DIR)
  .filter((name) => /^LXGWWenKai-Regular(?:-\d+)?\.woff$/.test(name))
  .sort((a, b) => {
    const index = (name: string) => (name === "LXGWWenKai-Regular.woff" ? 0 : Number.parseInt(name.slice(-7, -5), 10));
    return index(a) - index(b);
  });

if (shipped.length === 0) failures.push("no LXGW WOFF parts found in game/assets/fonts");
if (shipped.length !== FALLBACK_CHUNK_KEEP + 1) {
  failures.push(
    `expected ${FALLBACK_CHUNK_KEEP + 1} font parts (primary + ${FALLBACK_CHUNK_KEEP} fallbacks), found ${shipped.length}`,
  );
}

const covered = new Set<number>();
for (const name of shipped) {
  const path = join(FONT_DIR, name);
  if (!existsSync(path)) {
    failures.push(`missing font part: ${name}`);
    continue;
  }
  const font = createFont(readFileSync(path));
  for (const cp of font.characterSet) covered.add(cp);
}

const missing = [...chars]
  .filter((char) => !/\s/u.test(char))
  .filter((char) => !covered.has(char.codePointAt(0)!));
if (missing.length) {
  failures.push(
    `${missing.length} runtime characters are not covered by the shipped font parts: ${missing.slice(0, 40).join("")}`,
  );
}

// 2. 残留旧分片（.woff / .woff.import）会被一并打进 PCK
const expected = new Set(shipped);
const stale = readdirSync(FONT_DIR).filter((entry) => {
  const base = entry.replace(/\.import$/, "");
  if (base === NATIVE_FONT_NAME) return false;
  if (!/^LXGWWenKai-Regular(?:-\d+)?\.(?:woff2|woff|ttf)$/.test(base)) return false;
  return !expected.has(base);
});
if (stale.length) {
  failures.push(`stale font files would be packed into the PCK: ${stale.join(", ")}`);
}

// 3. 体积预算
let bytes = 0;
for (const name of shipped) {
  const path = join(FONT_DIR, name);
  if (existsSync(path)) bytes += statSync(path).size;
}
if (bytes > FONT_BUDGET_BYTES) {
  failures.push(`font assets ${bytes} bytes exceed budget ${FONT_BUDGET_BYTES}`);
}

// 4. 包装资源的 fallback 链必须指向已发布的分片
if (existsSync(WRAPPER)) {
  const wrapper = readFileSync(WRAPPER, "utf8");
  const referenced = [...wrapper.matchAll(/res:\/\/assets\/fonts\/([^\"]+)/g)].map((match) => match[1]);
  for (const name of referenced) {
    if (!existsSync(join(FONT_DIR, name))) {
      failures.push(`font wrapper references a missing part: ${name}`);
    }
  }
  const fallbackCount = (wrapper.match(/ExtResource\("font_\d+"\)/g) ?? []).length - 1;
  if (fallbackCount !== shipped.length - 1) {
    failures.push(`font wrapper declares ${fallbackCount} fallbacks but ${shipped.length - 1} parts are shipped`);
  }
} else {
  failures.push(`missing font wrapper: ${WRAPPER}`);
}

if (failures.length > 0) {
  console.error("FONT_COVERAGE_GUARD_FAILED");
  for (const failure of failures) console.error(`  - ${failure}`);
  process.exit(1);
}

console.log(
  `FONT_COVERAGE_GUARD_OK parts=${shipped.length} requested=${chars.size} covered_glyphs=${covered.size} bytes=${bytes}`,
);
