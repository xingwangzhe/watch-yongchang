import { describe, expect, test } from "bun:test";
import { createHash } from "node:crypto";
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { spawnSync } from "node:child_process";
import { create as createFont } from "fontkit";
import { CHUNK_SIZE, FALLBACK_CHUNK_KEEP, NATIVE_FONT_NAME, NATIVE_FONT_SHA256, collectRuntimeChars } from "./font_charset";

const root = join(import.meta.dir, "..");
const packageJson = JSON.parse(readFileSync(join(root, "package.json"), "utf8"));
const fontsDir = join(root, "game/assets/fonts");
const wrapperPath = join(fontsDir, "LXGWWenKai-Regular.tres");
const fontFiles = readdirSync(fontsDir).filter((name) => /^LXGWWenKai-Regular(?:-\d+)?\.woff$/.test(name)).sort();

function run(args: string[]) {
  return spawnSync("bun", args, { cwd: root, encoding: "utf8", timeout: 120_000 });
}

describe("LXGW runtime WOFF font chain", () => {
  test("all game exports regenerate font data before Godot", () => {
    for (const script of ["build", "build:web", "build:android", "build:windows", "build:macos"]) {
      expect(packageJson.scripts["pre" + script]).toBe("bun run assets:font");
      expect(packageJson.scripts[script]).not.toContain("assets:font");
    }
    expect(packageJson.scripts["prebuild:web:debug"]).toBe("bun run assets:font");
    expect(packageJson.scripts["build:web:debug"]).toBe("bun tools/build_game.ts Web --debug");
  });

  test("font build preserves runtime glyphs and the bounded fallback subset", () => {
    const first = run(["tools/optimize_font.ts"]);
    expect(first.status).toBe(0);
    const before = new Map(fontFiles.map((name) => [name, readFileSync(join(fontsDir, name))]));
    const second = run(["tools/optimize_font.ts"]);
    expect(second.status).toBe(0);
    const afterFiles = readdirSync(fontsDir).filter((name) => /^LXGWWenKai-Regular(?:-\d+)?\.woff$/.test(name)).sort();
    expect(afterFiles).toEqual([...before.keys()]);
    for (const name of afterFiles) {
      expect(createHash("sha256").update(readFileSync(join(fontsDir, name))).digest("hex")).toBe(
        createHash("sha256").update(before.get(name)!).digest("hex"),
      );
    }

    const source = createFont(readFileSync(join(root, "tools/fonts/LXGWWenKai-Regular-full.woff2")));
    const parts = afterFiles.map((name) => createFont(readFileSync(join(fontsDir, name))));
    const covered = new Set(parts.flatMap((font) => font.characterSet));
    const runtime = new Set([...collectRuntimeChars(join(root, "game"))].map((char) => char.codePointAt(0)!));
    const fallback = [...source.characterSet].filter((cp) => !runtime.has(cp)).sort((a, b) => a - b);
    for (const cp of runtime) {
      if (/\s/u.test(String.fromCodePoint(cp))) continue;
      expect(covered.has(cp), `missing U+${cp.toString(16)}`).toBe(true);
    }
    const fallbackGlyphCount = Math.min(fallback.length, CHUNK_SIZE * FALLBACK_CHUNK_KEEP);
    expect(parts).toHaveLength(1 + Math.ceil(fallbackGlyphCount / CHUNK_SIZE));
    if (fallbackGlyphCount > 0) expect(covered.has(fallback[fallbackGlyphCount - 1])).toBe(true);
    if (fallbackGlyphCount < fallback.length) expect(covered.has(fallback[fallbackGlyphCount])).toBe(false);
    for (const cp of [0x8fbe, 0x4e00]) {
      const sourcePath = source.glyphForCodePoint(cp).path.toSVG();
      const part = parts.find((font) => font.hasGlyphForCodePoint(cp));
      expect(part, `no WOFF part has U+${cp.toString(16)}`).toBeDefined();
      expect(part!.glyphForCodePoint(cp).path.toSVG()).toBe(sourcePath);
    }

    const wrapper = readFileSync(wrapperPath, "utf8");
    expect(wrapper).toContain('base_font = ExtResource("font_0")');
    expect((wrapper.match(/ExtResource\("font_\d+"\)/g) ?? []).length).toBe(afterFiles.length);
    const settings = readFileSync(join(root, "game/project.godot"), "utf8");
    expect(settings).toContain(`theme/custom_font="res://assets/fonts/${NATIVE_FONT_NAME}"`);
    expect(settings).toContain('theme/custom_font.web="res://assets/fonts/LXGWWenKai-Regular.tres"');
  }, 180_000);

  test("runtime text and dynamic code points are covered", () => {
    const fonts = fontFiles.map((name) => createFont(readFileSync(join(fontsDir, name))));
    const covered = new Set(fonts.flatMap((font) => font.characterSet));
    const runtimeSources = ["game/data/i18n/zh.json", "game/data/i18n/en.json", "game/data/credits.json", "game/data/codex.json", "game/data/upgrades.json", "game/data/jinshi_blessings.json", "game/scripts/autoload/locale.gd", "game/scripts/ui/codex.gd", "game/scripts/ui/about_roll.gd"];
    for (const path of runtimeSources) {
      const content = readFileSync(join(root, path), "utf8");
      for (const match of content.matchAll(/[\p{Script=Han}，。！？：；（）【】《》「」『』—·…]/gu)) {
        expect(covered.has(match[0].codePointAt(0)!), `${path} missing ${match[0]}`).toBe(true);
      }
    }
    for (const char of "%+-−×÷=.:,，。！？（）()[]{}<>/_·:：~～…") expect(covered.has(char.codePointAt(0)!)).toBe(true);
  });

  test("official font source is pinned and no environment secrets are scanned", () => {
    const source = readFileSync(join(import.meta.dir, "optimize_font.ts"), "utf8");
    expect(source).toContain("e82cd9cfab909e55fcc72adfa7e21eda3b3ebc0a48fe50a57adbf054fb3a0d80");
    expect(source).not.toContain('join(ROOT, ".env")');
    expect(source).toContain("targetFormat: \"woff\"");
    expect(CHUNK_SIZE).toBe(3500);
  });

  test("native presets ship the upstream TTF and Web presets ship only WOFF", () => {
    expect(createHash("sha256").update(readFileSync(join(fontsDir, NATIVE_FONT_NAME))).digest("hex")).toBe(NATIVE_FONT_SHA256);
    const presets = readFileSync(join(root, "game/export_presets.cfg"), "utf8").split(/(?=^\[preset\.\d+\]$)/m);
    for (const preset of presets.filter((section) => section.startsWith("[preset."))) {
      const exclusions = preset.match(/^exclude_filter="([^"]*)"$/m)?.[1].split(",") ?? [];
      const isWeb = preset.includes('platform="Web"');
      expect(exclusions.includes(`assets/fonts/${NATIVE_FONT_NAME}`)).toBe(isWeb);
      expect(exclusions.includes("assets/fonts/LXGWWenKai-Regular*.woff")).toBe(!isWeb);
      expect(exclusions.includes("assets/fonts/LXGWWenKai-Regular.tres")).toBe(!isWeb);
    }
  });
});
