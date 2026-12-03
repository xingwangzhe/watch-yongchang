import { createHash } from "node:crypto";
import { existsSync, readFileSync, readdirSync, rmSync, mkdirSync } from "node:fs";
import { join } from "node:path";
import subsetFont from "subset-font";
import { create as createFont } from "fontkit";
import {
  CHUNK_SIZE,
  FALLBACK_CHUNK_KEEP,
  NATIVE_FONT_NAME,
  buildWrapper,
  chunkFilename,
  collectRuntimeChars,
  splitChunks,
} from "./font_charset";

const ROOT = join(import.meta.dir, "..");
const GAME = join(ROOT, "game");
const SOURCE_FONT = join(import.meta.dir, "fonts/LXGWWenKai-Regular-full.woff2");
const FONT_DIR = join(GAME, "assets/fonts");
const FONT_WRAPPER = join(FONT_DIR, "LXGWWenKai-Regular.tres");
const SOURCE_SHA256 = "e82cd9cfab909e55fcc72adfa7e21eda3b3ebc0a48fe50a57adbf054fb3a0d80";
const CHECK = process.argv.includes("--check");

const chars = collectRuntimeChars(GAME);

if (!existsSync(SOURCE_FONT)) throw new Error(`Missing full font source: ${SOURCE_FONT}`);
const source = readFileSync(SOURCE_FONT);
const sourceHash = createHash("sha256").update(source).digest("hex");
if (sourceHash !== SOURCE_SHA256) throw new Error(`LXGW source checksum mismatch: ${sourceHash}`);
const fullFont = createFont(source);
const fullCharset = [...fullFont.characterSet].sort((a, b) => a - b);
const missingRequested = [...chars].filter(
  (char) => !/\s/u.test(char) && !fullFont.hasGlyphForCodePoint(char.codePointAt(0)!),
);
if (missingRequested.length) {
  throw new Error(
    `LXGW full source lacks ${missingRequested.length} requested glyphs: ${missingRequested.slice(0, 40).join("")}`,
  );
}

// Godot 4.7 imports WOFF fonts but does not register WOFF2 as a FontFile source.
// Keep game strings first, then a bounded number of fallback chunks covering the
// lowest code points (the common-hanzi range) for runtime-composed text.
const runtimeCodePoints = new Set([...chars].map((char) => char.codePointAt(0)!));
const chunks = splitChunks(fullCharset, runtimeCodePoints, FALLBACK_CHUNK_KEEP);
const fontBytes: Uint8Array[] = [];
const outlineSamples = [0x8fbe, 0x8fbe, 0x4e00, 0x9fff].filter(
  (cp, i, all) => fullFont.hasGlyphForCodePoint(cp) && all.indexOf(cp) === i,
);
for (let index = 0; index < chunks.length; index += 1) {
  const text = chunks[index].map((cp) => String.fromCodePoint(cp)).join("");
  const bytes = await subsetFont(source, text, {
    targetFormat: "woff",
    preserveNameIds: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14],
  });
  const part = createFont(bytes);
  for (const cp of chunks[index]) {
    if (!part.hasGlyphForCodePoint(cp)) throw new Error(`WOFF part ${index} dropped U+${cp.toString(16)}`);
  }
  for (const cp of outlineSamples.filter((value) => chunks[index].includes(value))) {
    if (part.glyphForCodePoint(cp).path.toSVG() !== fullFont.glyphForCodePoint(cp).path.toSVG()) {
      throw new Error(`WOFF part ${index} changed outline U+${cp.toString(16)}`);
    }
  }
  fontBytes.push(bytes);
}

const filenames = fontBytes.map((_bytes, index) => chunkFilename(index));
const wrapper = buildWrapper(filenames);

/** 会被清掉的旧分片（.woff 及其 .import），避免残留导入记录指向不存在的产物。 */
function staleFontFiles(): string[] {
  const expected = new Set(filenames);
  return readdirSync(FONT_DIR).filter((entry) => {
    if (entry === "OFL.txt" || entry === "LXGWWenKai-Regular.tres") return false;
    const base = entry.replace(/\.import$/, "");
    if (base === NATIVE_FONT_NAME) return false;
    if (!/^LXGWWenKai-Regular(?:-\d+)?\.(?:woff2|woff|ttf)$/.test(base)) return false;
    return !expected.has(base);
  });
}

if (CHECK) {
  for (const [index, name] of filenames.entries()) {
    const path = join(FONT_DIR, name);
    if (!existsSync(path) || !readFileSync(path).equals(fontBytes[index])) {
      throw new Error(`Generated font part stale or missing: ${path}`);
    }
  }
  if (!existsSync(FONT_WRAPPER) || readFileSync(FONT_WRAPPER, "utf8") !== wrapper) {
    throw new Error("Generated font wrapper stale");
  }
  const stale = staleFontFiles();
  if (stale.length) {
    throw new Error(
      `Stale font files still present (they would be packed into the PCK): ${stale.join(", ")}`,
    );
  }
} else {
  mkdirSync(FONT_DIR, { recursive: true });
  for (const entry of staleFontFiles()) rmSync(join(FONT_DIR, entry));
  for (const [index, name] of filenames.entries()) await Bun.write(join(FONT_DIR, name), fontBytes[index]);
  await Bun.write(FONT_WRAPPER, wrapper);
}

const totalBytes = fontBytes.reduce((sum, item) => sum + item.length, 0);
console.log(
  `LXGW split WOFF ${CHECK ? "check" : "build"}: parts=${filenames.length} ` +
    `glyphs=${fullCharset.length} requested=${chars.size} ` +
    `covered_glyphs=${chunks.reduce((sum, chunk) => sum + chunk.length, 0)} ` +
    `fallback_chunks=${FALLBACK_CHUNK_KEEP} bytes=${totalBytes}`,
);
