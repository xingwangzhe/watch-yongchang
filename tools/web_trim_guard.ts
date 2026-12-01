import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, relative } from "node:path";

/**
 * Web 模板裁剪守卫。
 *
 * CI 用自建 scons 模板裁掉了一批引擎模块（见
 * .github/actions/build-web-engine/action.yml）。裁剪本身是为了压 wasm 体积，
 * 但只要项目代码引用了被裁模块提供的类，线上就会出现
 * "Could not find type X in the current scope" 之类的解析错误——
 * 本机用官方模板完全测不出来，只有线上炸。
 *
 * 本守卫把「裁剪清单」与「项目实际引用的引擎类」做交叉检查，
 * 在 CI 与本机都跑，缺依赖时立刻失败，而不是等线上事故。
 *
 * 用法：bun tools/web_trim_guard.ts
 */

const ROOT = join(import.meta.dir, "..");
const ACTION_YML = join(ROOT, ".github/actions/build-web-engine/action.yml");

/**
 * 被裁剪的引擎模块 -> 该模块提供的引擎类。
 * 只列「会注册 ClassDB 类」的模块；纯功能型模块（音频解码、纹理压缩、
 * 网络传输等）不注册类，裁掉不影响 GDScript 类型解析。
 */
const TRIMMED_MODULE_CLASSES: Record<string, string[]> = {
  regex: ["RegEx", "RegExMatch"],
  zip: ["ZipPacker", "ZIPReader"],
  jpg: [],
  bmp: [],
  tga: [],
  hdr: [],
  mp3: [],
  theora: [],
  interactive_music: [],
  websocket: [],
  enet: [],
  upnp: [],
  jsonrpc: [],
  multiplayer: [],
  webrtc: [],
  openxr: [],
  mobile_vr: [],
  webxr: [],
  camera: [],
  csg: [],
  fbx: [],
  gltf: [],
  gridmap: [],
  navigation_2d: [],
  navigation_3d: [],
  godot_physics_2d: [],
  godot_physics_3d: [],
  jolt_physics: [],
  raycast: [],
  lightmapper_rd: [],
  vhacd: [],
  xatlas_unwrap: [],
  glslang: [],
  betsy: [],
  visual_shader: [],
  meshoptimizer: [],
  msdfgen: [],
  mbedtls: [],
  objectdb_profiler: [],
  basis_universal: [],
  astcenc: [],
  etcpak: [],
  cvtt: [],
  bcdec: [],
  ktx: [],
  dds: [],
  tinyexr: [],
};

/** 扫描范围：只扫运行时脚本与场景，排除 addons/tests/dev。 */
const SCAN_ROOTS = ["game/scripts", "game/scenes", "game/data"];
const EXCLUDED = [/[\\/]addons[\\/]/, /[\\/]tests[\\/]/, /[\\/]dev[\\/]/, /[\\/]build[\\/]/];

function listFiles(dir: string): string[] {
  const out: string[] = [];
  let entries: string[];
  try {
    entries = readdirSync(dir);
  } catch {
    return out;
  }
  for (const name of entries) {
    const path = join(dir, name);
    if (statSync(path).isDirectory()) out.push(...listFiles(path));
    else if (name.endsWith(".gd") || name.endsWith(".tscn")) out.push(path);
  }
  return out;
}

function collectReferences(): Map<string, Set<string>> {
  const refs = new Map<string, Set<string>>();
  for (const root of SCAN_ROOTS) {
    for (const file of listFiles(join(ROOT, root))) {
      const rel = relative(ROOT, file);
      if (EXCLUDED.some((re) => re.test(rel))) continue;
      const text = readFileSync(file, "utf8");
      // 类型标注、构造调用、as 转型、场景节点类型
      const patterns = [
        /([A-Z][A-Za-z0-9_]{2,})\.new\s*\(/g,
        /:\s*([A-Z][A-Za-z0-9_]{2,})/g,
        /\bas\s+([A-Z][A-Za-z0-9_]{2,})/g,
        /type="([A-Za-z][A-Za-z0-9_]{2,})"/g,
      ];
      for (const pattern of patterns) {
        for (const match of text.matchAll(pattern)) {
          const cls = match[1];
          if (!refs.has(cls)) refs.set(cls, new Set());
          refs.get(cls)!.add(rel);
        }
      }
    }
  }
  return refs;
}

/** 解析 CI action.yml 里实际被裁掉的模块。 */
export function readTrimmedModules(): Set<string> {
  const yaml = readFileSync(ACTION_YML, "utf8");
  const trimmed = new Set<string>();
  for (const match of yaml.matchAll(/module_([a-z0-9_]+)_enabled=no/g)) {
    trimmed.add(match[1]);
  }
  return trimmed;
}

export function findViolations(): { cls: string; module: string; refs: string[] }[] {
  const trimmed = readTrimmedModules();
  const refs = collectReferences();
  const violations: { cls: string; module: string; refs: string[] }[] = [];

  for (const [module, classes] of Object.entries(TRIMMED_MODULE_CLASSES)) {
    if (!trimmed.has(module)) continue;
    for (const cls of classes) {
      const used = refs.get(cls);
      if (used && used.size > 0) {
        violations.push({ cls, module, refs: [...used].sort() });
      }
    }
  }
  return violations;
}

if (import.meta.main) {
  const trimmed = readTrimmedModules();
  const violations = findViolations();
  console.log(
    `web trim guard: trimmed_modules=${trimmed.size} checked_classes=${Object.values(TRIMMED_MODULE_CLASSES).flat().length}`,
  );
  if (violations.length > 0) {
    console.error("Web 模板裁剪与项目代码依赖冲突：");
    for (const v of violations) {
      console.error(`  ${v.cls} 来自被裁模块 module_${v.module}_enabled=no`);
      for (const ref of v.refs) console.error(`      ${ref}`);
    }
    console.error(
      "修复方式二选一：1) 恢复该模块 (module_<name>_enabled=yes)；2) 改写代码去除对该类的依赖。",
    );
    process.exit(1);
  }
  console.log("WEB_TRIM_GUARD_OK");
}
