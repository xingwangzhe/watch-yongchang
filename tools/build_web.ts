import { spawnSync } from "node:child_process";
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";

/**
 * Web 构建链路的唯一权威实现。
 *
 * CI (release.yml / verify.yml) 与本机 (`bun run build:web`) 必须共用本脚本，
 * 否则本机验证出的产物与线上发布产物可能不同源，出现"本机能跑、线上崩"。
 *
 * 步骤与 CI 原有 web job 严格对齐：
 *   1. 资源字体子集化 (assets:font)
 *   2. Godot --import（保证 .godot 导入缓存与引擎版本一致）
 *   3. Godot --export-release Web
 *   4. 清理 *.import（这些是导入缓存，不是运行时资源）
 *   5. enhance_web_export.ts（PCK 拆分 + shell 增强 + 本地化）
 *   6. 全量产物校验（体积上限 / 单文件上限 / shell 关键标记）
 */

const ROOT = join(import.meta.dir, "..");
const WEB_DIR = join(ROOT, "game/build/web");

/**
 * Cloudflare Pages 单文件硬上限，CI 与本机共用。
 * 注意：index.wasm 必须靠 CI 模板构建里的 `wasm-opt -Oz` 压到该上限内；
 * 未做 wasm-opt 的手工模板（约 25.8MB）会在这里被拦下。
 */
export const MAX_UPLOAD_FILE_BYTES = 25_000_000;
/** 引擎 wasm 上限。 */
export const MAX_WASM_BYTES = 25 * 1024 * 1024;

export type WebBuildResult = {
  ok: boolean;
  files: { name: string; bytes: number }[];
  wasmBytes: number;
  pckParts: number;
};

function run(command: string, args: string[], env: NodeJS.ProcessEnv = process.env): void {
  const result = spawnSync(command, args, { cwd: ROOT, env, stdio: "inherit" });
  if (result.error) throw result.error;
  if (result.status !== 0) {
    throw new Error(`${command} ${args.join(" ")} exited with ${result.status ?? 1}`);
  }
}

function readHtml(): string {
  const path = join(WEB_DIR, "index.html");
  if (!existsSync(path)) throw new Error(`Missing exported Web HTML: ${path}`);
  return readFileSync(path, "utf8");
}

function listFiles(dir: string): string[] {
  const out: string[] = [];
  for (const name of readdirSync(dir)) {
    const path = join(dir, name);
    const info = statSync(path);
    if (info.isDirectory()) out.push(...listFiles(path).map((n) => `${name}/${n}`));
    else out.push(name);
  }
  return out;
}

/**
 * 校验导出产物。CI 与本机都必须通过，避免把坏产物发到线上。
 * 返回各项字节数供调用方记录。
 */
export function verifyWebExport(): WebBuildResult {
  const failures: string[] = [];

  for (const required of ["index.html", "index.js", "index.wasm"]) {
    const path = join(WEB_DIR, required);
    if (!existsSync(path) || statSync(path).size === 0) {
      failures.push(`missing or empty: ${required}`);
    }
  }

  const html = readHtml();
  if (!html.includes("const GODOT_THREADS_ENABLED = false;")) {
    failures.push("shell does not declare GODOT_THREADS_ENABLED = false");
  }
  if (!html.includes('"ensureCrossOriginIsolationHeaders":false')) {
    failures.push("shell does not disable cross-origin isolation requirement");
  }
  if (!html.includes('property="og:title"')) {
    failures.push("social metadata missing og:title");
  }
  for (const required of ["social-card.png", "icon-512.png"]) {
    const path = join(WEB_DIR, required);
    if (!existsSync(path) || statSync(path).size === 0) {
      failures.push(`missing or empty: ${required}`);
    }
  }

  const wasmPath = join(WEB_DIR, "index.wasm");
  const wasmBytes = existsSync(wasmPath) ? statSync(wasmPath).size : 0;
  if (wasmBytes >= MAX_WASM_BYTES) {
    failures.push(`index.wasm ${wasmBytes} bytes exceeds limit ${MAX_WASM_BYTES}`);
  }

  // 拆分后的 PCK：不得同时存在整包与分片，且加载器必须带 base path。
  const partsJson = join(WEB_DIR, "index.pck.parts.json");
  const pckPath = join(WEB_DIR, "index.pck");
  let pckParts = 0;
  if (existsSync(partsJson)) {
    pckParts = readdirSync(WEB_DIR).filter((n) => n.startsWith("index.pck.part-")).length;
    if (existsSync(pckPath)) {
      failures.push("split PCK build still contains the unsplit index.pck");
    }
    if (!html.includes("index.pck.parts.json")) {
      failures.push("split PCK build does not reference index.pck.parts.json");
    }
    if (!html.includes("await this.init(GODOT_CONFIG.executable)")) {
      failures.push("split PCK loader calls init without a base path");
    }
    if (html.includes("await this.init();")) {
      failures.push("split PCK loader calls init without a base path");
    }
  }

  const files: { name: string; bytes: number }[] = [];
  for (const name of listFiles(WEB_DIR)) {
    const bytes = statSync(join(WEB_DIR, name)).size;
    files.push({ name, bytes });
    if (bytes >= MAX_UPLOAD_FILE_BYTES) {
      failures.push(`single file exceeds upload limit: ${name} (${bytes} bytes)`);
    }
  }

  if (failures.length > 0) {
    throw new Error(`Web export verification failed:\n  - ${failures.join("\n  - ")}`);
  }

  return { ok: true, files, wasmBytes, pckParts };
}

export function buildWeb(options: { godot: string; debug?: boolean; skipImport?: boolean }): WebBuildResult {
  const { godot, debug = false, skipImport = false } = options;

  if (!existsSync(godot)) {
    throw new Error(`Godot executable not found: ${godot}`);
  }

  // 裁剪守卫：本机用的可能是官方模板（类齐全），线上用的是裁剪模板。
  // 构建前先确认裁剪清单不会砍掉项目依赖的类，避免"本机能跑、线上崩"。
  run("bun", ["tools/web_trim_guard.ts"]);

  run("bun", ["run", "assets:font"]);

  if (!skipImport) {
    run(godot, ["--headless", "--path", "game", "--import"]);
  }

  run(godot, [
    "--headless",
    "--path",
    "game",
    debug ? "--export-debug" : "--export-release",
    "Web",
  ]);

  // 导入缓存不属于运行时资源，必须在打包后删除。
  run("bash", ["-c", "find game/build/web -name '*.import' -delete"]);

  run("bun", ["tools/enhance_web_export.ts"]);

  // 防误部署：根目录 build/ 是早期遗留的未拆分产物，无任何工具引用。
  // 若有人误把它当成可发布目录，PCK 分片与 loader 会缺失。
  const legacy = join(ROOT, "build/web");
  if (existsSync(legacy)) {
    console.warn(
      `warning: legacy build directory exists at ${legacy} (untracked, unreferenced). ` +
        "The publishable output is game/build/web.",
    );
  }

  const result = verifyWebExport();
  console.log(
    `web build verified: files=${result.files.length} wasm=${result.wasmBytes} pck_parts=${result.pckParts}`,
  );
  return result;
}

if (import.meta.main) {
  const godot = process.env.GDA_GODOT ?? process.env.GODOT_BIN;
  if (!godot) {
    throw new Error("Set GDA_GODOT or GODOT_BIN to the pinned Godot executable.");
  }
  const debug = process.argv.includes("--debug");
  const skipImport = process.argv.includes("--skip-import");
  buildWeb({ godot, debug, skipImport });
} else {
  // 被 build_game.ts 等模块导入时不执行主流程，仅导出函数。
  // 断言入口判定正确：若 import.meta.main 的比较写错（例如与路径字符串
  // 比较），脚本会静默不执行，CI 也会「假通过」。
  if (typeof import.meta.main !== "boolean") {
    throw new Error("import.meta.main must be a boolean for the entrypoint guard to work.");
  }
}
