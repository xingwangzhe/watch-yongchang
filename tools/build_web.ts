import { splitWebPayloads } from "./web_payload_parts";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync } from "node:fs";
import { join } from "node:path";
import {
  findConvertedArtifactsFor,
  findPrefixViolations,
  readPckContents,
} from "./pck_contents";

/**
 * Web 构建链路的唯一权威实现。
 *
 * CI (release.yml / verify.yml) 与本机 (`bun run build:web`) 必须共用本脚本，
 * 否则本机验证出的产物与线上发布产物可能不同源，出现"本机能跑、线上崩"。
 *
 * 步骤与 CI 原有 web job 严格对齐：
 *   1. 裁剪守卫（裁掉的引擎模块不能砍掉项目依赖的类）
 *   2. 资源字体子集化 (assets:font) + 字体覆盖守卫
 *   3. Godot --import（保证 .godot 导入缓存与引擎版本一致）
 *   4. Godot --export-release Web
 *   5. 清理 *.import（这些是导入缓存，不是运行时资源）
 *   6. enhance_web_export.ts（shell 增强 + 本地化 + 部署响应头配置）
 *   7. 全量产物校验（体积上限 / 回归预算 / shell 关键标记 / PCK 无调试内容）
 *
 * 大文件策略（Godot 社区通行方案）：
 *   - 引擎 wasm：自建裁剪模板 + wasm-opt -Oz，压到托管单文件上限内
 *   - 资源 PCK：保持单个文件，靠字体子集化 / 音频重编码 / 纹理压缩把体积压下去
 *   - 超出上限时构建直接红灯，不做自研的分片重组加载器
 */

const ROOT = join(import.meta.dir, "..");
/** release 产物目录（唯一可发布目录）。 */
const WEB_DIR = join(ROOT, "game/build/web");
/** debug 产物目录，仅用于本机实机截图验收，绝不发布。 */
const WEB_DEBUG_DIR = join(ROOT, "game/build/web-debug");

/** debug 导出使用的预设名：单独的预设，避免覆盖 release 产物。 */
const DEBUG_PRESET = "Web Debug Scenes";

/**
 * 托管商单文件硬上限，CI 与本机必须用完全相同的数值。
 *
 * Cloudflare Pages / EdgeOne Pages 的单文件上限是 25 MiB（26,214,400 字节），
 * 但 CI 里的断言写的是十进制 25,000,000 字节。若这里按 MiB 取值，
 * 就会出现「本机红灯、CI 绿灯」的分裂——同一份产物两套标准。
 * 因此统一取更严格的十进制值，两边都用它。
 */
export const MAX_UPLOAD_FILE_BYTES = 25_000_000;
/** 引擎 wasm 上限，与 PCK 同口径。 */
export const MAX_WASM_BYTES = 25_000_000;

/**
 * 回归预算：比硬上限更紧，用于在体积意外膨胀时立刻发现。
 * 比硬上限小 2 MB，避免产物贴着上限走却没触发红灯。
 * 调整预算前先确认确实需要，理由写进 commit。
 */
export const WEB_SIZE_BUDGETS: Record<string, number> = {
  "index.wasm": 23_000_000,
  "index.pck": 23_000_000,
};

/**
 * release PCK 里不得出现的路径前缀（相对项目根，不带 res://）。
 *
 * 前缀匹配天然覆盖全部后缀形态：Godot 二进制导出后，同一份脚本在包内可能是
 * `scripts/dev/foo.gd.remap`（存根）、`scripts/dev/foo.gdc`（编译产物），
 * 文本导出时则是 `scripts/dev/foo.gd`；三者都以 `scripts/dev/` 开头。
 *
 * `tools/` 是仓库里的开发辅助脚本（不是运行时资源），同样不应进发行包。
 */
export const FORBIDDEN_PCK_PREFIXES = ["scripts/dev/", "scenes/debug/", "tools/"];

/**
 * 这些目录下的场景被排除时，转换出来的二进制产物也必须一起消失。
 * Godot 把 .tscn 转成 .scn 后放在 .godot/exported/<hash>/export-<md5>-<名字>.scn，
 * 原路径只留一个 .remap 存根。
 *
 * 说明（依据 Godot 4.7.2 的 editor/export/editor_export_platform.cpp）：
 *   - 转换产物与 .remap 存根的写盘都在「遍历 paths 的那个循环」里，
 *     而 paths 已经过 include/exclude 过滤 → 源路径被排除时两者一起消失；
 *   - 但转换产物**不匹配任何 exclude_filter**（它不是 paths 里的项目路径，
 *     只是由源资源派生出来的），所以「只排源路径、产物留在包里」这种孤儿
 *     不会由排除规则引发；
 *   - 唯一能绕过 paths 与过滤、直接把文件塞进包的是导出插件的 extra_files。
 *
 * 所以这条断言是**防御性**的：它防的是插件/未来改动带来的孤儿数据。
 * 留着它的理由是——调试场景数据留在包里不会有任何运行时报错
 * （remap 存根已删，运行时也加载不到那个场景），只有构建期扫才能发现。
 * 场景名从工程目录现场读出，避免硬编码。
 */
const FORBIDDEN_SCENE_DIRS = ["scenes/debug"];

export type WebBuildResult = {
  ok: boolean;
  files: { name: string; bytes: number }[];
  wasmBytes: number;
  pckBytes: number;
};


function run(command: string, args: string[], env: NodeJS.ProcessEnv = process.env): void {
  const result = spawnSync(command, args, { cwd: ROOT, env, stdio: "inherit" });
  if (result.error) throw result.error;
  if (result.status !== 0) {
    throw new Error(`${command} ${args.join(" ")} exited with ${result.status ?? 1}`);
  }
}

function readHtml(dir: string): string {
  const path = join(dir, "index.html");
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
 * 收集被排除目录下的场景 stem（不含扩展名），用于反查 PCK 里残留的
 * 转换产物（.godot/exported/<hash>/export-<md5>-<名字>.scn）。
 * 目录不存在时返回空数组，不报错。
 */
function forbiddenSceneStems(dirs: string[]): string[] {
  const stems: string[] = [];
  for (const dir of dirs) {
    const abs = join(ROOT, "game", dir);
    if (!existsSync(abs)) continue;
    for (const name of readdirSync(abs)) {
      if (!name.endsWith(".tscn")) continue;
      stems.push(name.slice(0, -".tscn".length));
    }
  }
  return stems;
}

/**
 * 校验导出产物。CI 与本机都必须通过，避免把坏产物发到线上。
 * 返回各项字节数供调用方记录。
 *
 * @param dir 产物目录
 * @param enforceSizeLimits 是否执行托管单文件上限与回归预算断言。
 *        debug 产物用官方未裁剪模板，体积天然更大，只做结构性校验。
 * @param options.assertNoDebugContent 是否断言 PCK 里没有调试内容。
 *        release 必须为 true；debug 产物**故意**带调试场景，必须为 false。
 */
export function verifyWebExport(
  dir: string = WEB_DIR,
  enforceSizeLimits = true,
  options: { assertNoDebugContent?: boolean } = {},
): WebBuildResult {
  const failures: string[] = [];

  for (const required of ["index.html", "index.js", "index.wasm"]) {
    const path = join(dir, required);
    if (!existsSync(path) || statSync(path).size === 0) {
      failures.push(`missing or empty: ${required}`);
    }
  }

  const html = readHtml(dir);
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
    const path = join(dir, required);
    if (!existsSync(path) || statSync(path).size === 0) {
      failures.push(`missing or empty: ${required}`);
    }
  }

  const wasmPath = join(dir, "index.wasm");
  const wasmBytes = existsSync(wasmPath) ? statSync(wasmPath).size : 0;
  if (enforceSizeLimits && wasmBytes >= MAX_WASM_BYTES) {
    failures.push(`index.wasm ${wasmBytes} bytes exceeds limit ${MAX_WASM_BYTES}`);
  }

  // 必须在拆成发布分片前检查 Godot 生成的完整 PCK。
  const pckPath = join(dir, "index.pck");
  if (!existsSync(pckPath) || statSync(pckPath).size === 0) {
    failures.push("missing or empty: index.pck");
  }
  const pckBytes = existsSync(pckPath) ? statSync(pckPath).size : 0;
  if (enforceSizeLimits && pckBytes >= MAX_UPLOAD_FILE_BYTES) {
    failures.push(`index.pck ${pckBytes} bytes exceeds limit ${MAX_UPLOAD_FILE_BYTES}`);
  }
  const splitResidue = readdirSync(dir).filter(
    (name) => name.startsWith("index.pck.part-") || name === "index.pck.parts.json",
  );
  if (splitResidue.length > 0) {
    failures.push(`stale split PCK artifacts must not be published: ${splitResidue.join(", ")}`);
  }

  const contents = pckBytes > 0 ? readPckContents(pckPath) : null;
  if (contents) {
    const fontPaths = contents.files.map(({ path }) => path);
    const nativeFont = fontPaths.find((path) => path.includes("LXGWWenKai-Regular.ttf"));
    if (nativeFont) failures.push(`index.pck contains the native-only font: ${nativeFont}`);
    if (!fontPaths.some((path) => path.includes("LXGWWenKai-Regular.woff"))) {
      failures.push("index.pck is missing the Web font");
    }
  }

  // release 包不得携带调试内容。debug 产物（--debug）故意保留调试场景，
  // 因此这条断言只对 release 生效。
  if (options.assertNoDebugContent && contents) {
    // 用 PCK 目录表精确读取，不靠 grep 扫二进制内容：
    // grep 会在「漏」（字符串被切在缓冲区边界）与「误」（a.gd 命中 a.gd.uid）两个方向出错。
    const violations = findPrefixViolations(contents, FORBIDDEN_PCK_PREFIXES);
    for (const entry of violations) {
      failures.push(`index.pck must not contain debug content: ${entry.path} (${entry.size} bytes)`);
    }
    // 转换产物（.godot/exported/…）不匹配任何 exclude_filter，只能由源资源派生；
    // 正常路径下排除源路径时它会一起消失，但导出插件的 extra_files 可以绕过
    // paths 直接塞文件进包。这类残留不会有任何运行时报错（remap 存根已删），
    // 所以单独扫一遍，作为防御性断言。
    const stems = forbiddenSceneStems(FORBIDDEN_SCENE_DIRS);
    for (const entry of findConvertedArtifactsFor(contents, stems)) {
      failures.push(
        `index.pck must not contain converted debug scene: ${entry.path} (${entry.size} bytes)`,
      );
    }
  }

  const files: { name: string; bytes: number }[] = [];
  for (const name of listFiles(dir)) {
    const bytes = statSync(join(dir, name)).size;
    files.push({ name, bytes });
    if (enforceSizeLimits && bytes >= MAX_UPLOAD_FILE_BYTES) {
      failures.push(`single file exceeds upload limit: ${name} (${bytes} bytes)`);
    }
  }

  // 回归预算：比硬上限更紧，用来发现体积异常增长。
  if (enforceSizeLimits) {
    for (const [name, budget] of Object.entries(WEB_SIZE_BUDGETS)) {
      const bytes = files.find((file) => file.name === name)?.bytes ?? 0;
      if (bytes > budget) {
        failures.push(`${name} ${bytes} bytes exceeds regression budget ${budget}`);
      }
    }
  }

  if (failures.length > 0) {
    throw new Error(`Web export verification failed:\n  - ${failures.join("\n  - ")}`);
  }

  return { ok: true, files, wasmBytes, pckBytes };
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
  // 字体子集化后必须仍覆盖源码里出现的每一个字符，否则线上会出现豆腐块。
  run("bun", ["tools/font_coverage_guard.ts"]);

  if (!skipImport) {
    run(godot, ["--headless", "--path", "game", "--import"]);
  }

  // debug 与 release 必须完全隔离：不同预设、不同输出目录。
  // 否则 debug 产物会覆盖可发布产物（或反之），造成"本机过了、线上崩了"。
  const outDir = debug ? WEB_DEBUG_DIR : WEB_DIR;
  const preset = debug ? DEBUG_PRESET : "Web";

  // 导出前先清空产物目录。
  //
  // Godot 的导出不会删除上一轮遗留、而本轮已不再产出的文件。若资源流水线
  // 有变动（例如字体分片从 14 片重划为 4 片、某个纹理被删除），旧文件会
  // 留在发布目录里被一起上传——它们不在 PCK 内，运行时不会被引用，
  // 但会白占下载量与托管配额，且没有任何断言能发现。
  // 本次就实测到 fontcheck/ 下残留 12.6 MB 的旧版 14 片字体。
  //
  // 之所以在导出前而不是导出后删：导出后删需要一份"本轮应该产出什么"的
  // 清单来判干净，那份清单本身会随流水线漂移；而"目录应当是空的"是无条件
  // 成立的。整个目录都是构建产物，源码只存在于 game/ 与 tools/ 下。
  rmSync(outDir, { recursive: true, force: true });
  // Godot 导出器要求目标目录已存在（"目标文件夹不存在或无法访问"），
  // 所以删完必须立刻建回来，不能只删不建。
  mkdirSync(outDir, { recursive: true });

  run(godot, [
    "--headless",
    "--path",
    "game",
    debug ? "--export-debug" : "--export-release",
    preset,
  ]);

  // 导入缓存不属于运行时资源，必须在打包后删除。
  run("bash", ["-c", `find ${outDir} -name '*.import' -delete`]);

  run("bun", ["tools/enhance_web_export.ts"], {
    ...process.env,
    WEB_EXPORT_DIR: debug ? "game/build/web-debug" : "game/build/web",
  });

  // 防误部署：根目录 build/ 是早期遗留的未拆分产物，无任何工具引用。
  // 若有人误把它当成可发布目录，PCK 分片与 loader 会缺失。
  const legacy = join(ROOT, "build/web");
  if (existsSync(legacy)) {
    console.warn(
      `warning: legacy build directory exists at ${legacy} (untracked, unreferenced). ` +
        "The publishable output is game/build/web.",
    );
  }

  // debug 产物用官方未裁剪模板，体积天然超限，只做结构性校验；
  // 调试内容断言也只对 release 生效（debug 产物必须带调试场景才能验收）。
  const result = verifyWebExport(outDir, !debug, { assertNoDebugContent: !debug });
  if (!debug) {
    splitWebPayloads(outDir);
    result.files = listFiles(outDir).map((name) => ({ name, bytes: statSync(join(outDir, name)).size }));
  }
  console.log(
    `web build verified: mode=${debug ? "debug" : "release"} dir=${outDir} ` +
      `files=${result.files.length} wasm=${result.wasmBytes} pck=${result.pckBytes}`,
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
