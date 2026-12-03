import { closeSync, existsSync, openSync, readFileSync, readSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";

/**
 * UI 矩阵遍历守卫。
 *
 * ui_matrix_probe.gd 会在多种分辨率下渲染 HUD、菜单、图鉴、序章、
 * 升级、暂停、结算等界面并截图。本守卫检查：
 *   1. 每个「分辨率 × 用例」都产出了截图；
 *   2. 截图为有效 PNG，且实际尺寸与矩阵一致；
 *   3. 关键用例（关于页、主菜单、HUD）确实被覆盖。
 *
 * 用法：bun tools/ui_matrix_guard.ts <截图输出目录>
 */

const MATRIX_CASES = [
  "main_menu", "menu_settings", "menu_controls", "character_select", "codex", "about",
  "prologue", "shop", "pause", "result_victory", "result_defeat", "hud_standard",
  "hud_critical", "hud_dark", "hud_boss", "banner_upgrade", "banner_long",
  "upgrade_choices", "upgrade_long", "tutorial_page_1", "tutorial_page_4",
  "story_subtitle", "typography", "sprite_atlases",
  "battlefield_touch", "battlefield_gamepad", "battlefield_edge_hud",
];
const MATRIX_SIZES = [
  "1920x1080", "1280x720", "1280x800", "1200x800", "1024x768", "844x390",
  "640x360", "480x320", "390x270", "390x844", "320x568", "768x1024",
];
/** 必须存在且内容非平凡的用例（覆盖核心界面）。 */
const REQUIRED_CASES = ["main_menu", "about", "hud_standard", "hud_boss", "codex", "prologue"];
/** PNG 小于该字节数视为空白/无效渲染。 */
const MIN_PNG_BYTES = 1024;

function pngSize(path: string): string | null {
  const fd = openSync(path, "r");
  try {
    const header = Buffer.alloc(24);
    if (readSync(fd, header, 0, header.length, 0) !== header.length ||
        !header.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) ||
        header.toString("ascii", 12, 16) !== "IHDR") return null;
    return `${header.readUInt32BE(16)}x${header.readUInt32BE(20)}`;
  } finally {
    closeSync(fd);
  }
}

function main(): void {
  const dir = process.argv[2] ?? "/tmp/ui_matrix";
  if (!existsSync(dir)) {
    throw new Error(`UI matrix output directory not found: ${dir}`);
  }

  const failures: string[] = [];
  const present = new Set(readdirSync(dir).filter((n) => n.endsWith(".png")));

  for (const size of MATRIX_SIZES) {
    for (const name of MATRIX_CASES) {
      const file = `${size}-${name}.png`;
      if (!present.has(file)) {
        failures.push(`missing screenshot: ${file}`);
        continue;
      }
      const path = join(dir, file);
      const bytes = statSync(path).size;
      if (bytes < MIN_PNG_BYTES) {
        failures.push(`suspiciously small screenshot (${bytes} bytes): ${file}`);
        continue;
      }
      const actual = pngSize(path);
      if (actual === null) failures.push(`not a valid PNG: ${file}`);
      else if (actual !== size) failures.push(`wrong dimensions: ${file} is ${actual}; expected ${size}`);
    }
  }

  // A capture can have valid PNG metadata yet still show an old frame.
  for (const size of MATRIX_SIZES) {
    const groups = [["main_menu", "character_select", "about"], ["battlefield_touch", "battlefield_gamepad"]];
    for (const group of groups) {
      const files = group.map((name) => `${size}-${name}.png`);
      if (!files.every((file) => present.has(file))) continue;
      const frames = files.map((file) => readFileSync(join(dir, file)));
      if (frames.some((frame, index) => frames.slice(0, index).some((other) => frame.equals(other)))) {
        failures.push(`duplicate screenshots in ${files.join(", ")}`);
      }
    }
  }

  for (const name of REQUIRED_CASES) {
    const covered = MATRIX_SIZES.some((size) => present.has(`${size}-${name}.png`));
    if (!covered) failures.push(`required case not covered at any size: ${name}`);
  }

  const total = MATRIX_SIZES.length * MATRIX_CASES.length;
  console.log(
    `ui matrix guard: dir=${dir} expected=${total} present=${present.size} ` +
      `cases=${MATRIX_CASES.length} sizes=${MATRIX_SIZES.length}`,
  );
  if (failures.length > 0) {
    console.error("UI matrix verification failed:");
    for (const f of failures) console.error(`  - ${f}`);
    process.exit(1);
  }
  console.log("UI_MATRIX_GUARD_OK");
}

main();
