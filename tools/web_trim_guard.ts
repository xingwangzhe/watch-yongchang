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

/**
 * scons 的 disable_* 开关与 module_*_enabled=no 是两套独立的裁剪机制，
 * 但都会移除引擎类。原守卫只解析后者，等于对前者完全没有防护：
 * 一旦有人把 disable_physics_2d=yes 改成 no 再改回 yes（或反过来），
 * 项目里用到的 PhysicsBody2D 就会在线上炸而本机无感。
 * 这里把两者合并到同一张类清单里。
 */
const DISABLE_SWITCH_CLASSES: Record<string, string[]> = {
  // disable_physics_2d=yes 会移除 2D 物理相关类
  disable_physics_2d: [
    "PhysicsBody2D", "CharacterBody2D", "StaticBody2D", "RigidBody2D", "Area2D",
    "CollisionShape2D", "CollisionPolygon2D", "RectangleShape2D", "CircleShape2D",
    "CapsuleShape2D", "SegmentShape2D", "SeparationRayShape2D", "WorldBoundaryShape2D",
    "ConvexPolygonShape2D", "PhysicsRayQueryParameters2D", "PhysicsDirectSpaceState2D",
    "PhysicsServer2D", "PhysicsShapeQueryParameters2D", "PhysicsPointQueryParameters2D",
  ],
  // disable_physics_3d=yes 会移除 3D 物理相关类
  disable_physics_3d: [
    "PhysicsBody3D", "CharacterBody3D", "StaticBody3D", "RigidBody3D", "Area3D",
    "CollisionShape3D", "CollisionPolygon3D", "BoxShape3D", "SphereShape3D",
    "CapsuleShape3D", "CylinderShape3D", "ConvexPolygonShape3D", "WorldBoundaryShape3D",
    "PhysicsRayQueryParameters3D", "PhysicsDirectSpaceState3D", "PhysicsServer3D",
  ],
  // disable_navigation_* 移除导航类
  disable_navigation_2d: ["NavigationAgent2D", "NavigationRegion2D", "NavigationServer2D"],
  disable_navigation_3d: ["NavigationAgent3D", "NavigationRegion3D", "NavigationServer3D"],
  // disable_xr=yes 会移除 XR 类
  disable_xr: ["XROrigin3D", "XRCamera3D", "XRNode3D", "XRController3D"],
};

/**
 * 永不允许打开的 scons 开关。
 *
 * disable_3d 会连带砍掉 gltf / fbx / csg / gridmap / meshoptimizer 五个模块
 * （见各模块 config.py 的 `not env["disable_3d"]`），并移除 QuadMesh 等
 * 核心 3D 资源类——本项目的 battlefield.gd / map_renderer.gd / minimap.gd
 * 都在用 QuadMesh。一旦打开，线上会在解析期直接报
 * "Could not find type QuadMesh in the current scope"，本机却完全正常。
 *
 * 与其维护一份必然随 Godot 版本漂移的「哪些类会被裁」清单，
 * 不如直接禁止这个开关本身：省下的 wasm 体积远小于冒线上崩溃的风险。
 */
const FORBIDDEN_DISABLE_SWITCHES = ["disable_3d"];

/**
 * disable_advanced_gui 的实际裁剪范围。
 *
 * 已按 Godot 4.7.2 上游源码逐字核对：
 * scene/register_scene_types.cpp 的 ADVANCED_GUI_DISABLED 块会移除下列
 * 类的注册。因此这个开关一旦打开，本项目用到的 OptionButton / Tree /
 * TextEdit / RichTextLabel 全部会消失，属于绝对不能打开的开关。
 */
const ADVANCED_GUI_DISABLED_CLASSES = [
  "AcceptDialog", "ConfirmationDialog", "FileDialog", "PopupMenu", "Tree",
  "TextEdit", "CodeEdit", "SyntaxHighlighter", "CodeHighlighter", "TreeItem",
  "MenuBar", "MenuButton", "OptionButton", "SpinBox", "ColorPicker",
  "ColorPickerButton", "RichTextLabel", "RichTextEffect", "CharFXTransform",
  "SubViewportContainer", "SplitContainer", "HSplitContainer", "VSplitContainer",
  "GraphElement", "GraphNode", "GraphFrame", "GraphEdit", "FoldableGroup",
  "FoldableContainer", "VirtualJoystick",
];

/**
 * Godot SConstruct 的隐式联动：disable_3d=yes 会强制打开
 * disable_physics_3d / disable_navigation_3d / disable_xr。
 * 守卫必须复刻这层联动，否则「只改了 disable_3d」时 3D 物理与 XR 类
 * 会被连带裁掉而守卫毫无察觉。
 */
const DISABLE_SWITCH_IMPLICATIONS: Record<string, string[]> = {
  disable_3d: ["disable_physics_3d", "disable_navigation_3d", "disable_xr"],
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
  const yaml = readYamlWithoutComments();
  const trimmed = new Set<string>();
  for (const match of yaml.matchAll(/module_([a-z0-9_]+)_enabled=no/g)) {
    trimmed.add(match[1]);
  }
  return trimmed;
}

/**
 * 读 YAML 时先剥掉注释行。
 *
 * 否则「先把某个开关注释掉再改配置」这种常见操作会让守卫读到
 * 一个实际上并未生效的开关值，产生误判（曾经就因为注释里的
 * disable_3d=yes 导致计数与实际开关数对不上）。
 */
function readYamlWithoutComments(): string {
  return readFileSync(ACTION_YML, "utf8")
    .split("\n")
    .map((line) => {
      // 只剥离行首空白后的 # 注释，保留字符串字面量里的 # （本文件没有，但保持通用）。
      const trimmed = line.trimStart();
      if (trimmed.startsWith("#")) return "";
      return line;
    })
    .join("\n");
}

/**
 * 解析 CI action.yml 里被打开的 scons disable_* 开关。
 * 这些开关同样会移除引擎类，必须和 module_*_enabled 一起进守卫。
 * 同时复刻 Godot SConstruct 的隐式联动（disable_3d -> 3D 物理/导航/XR）。
 */
export function readDisabledSwitches(): Set<string> {
  const yaml = readYamlWithoutComments();
  const disabled = new Set<string>();
  for (const match of yaml.matchAll(/(disable_[a-z0-9_]+)=yes/g)) {
    disabled.add(match[1]);
  }
  // 展开隐式联动（与 Godot SConstruct 行为一致）。
  let changed = true;
  while (changed) {
    changed = false;
    for (const [source, implied] of Object.entries(DISABLE_SWITCH_IMPLICATIONS)) {
      if (!disabled.has(source)) continue;
      for (const target of implied) {
        if (!disabled.has(target)) {
          disabled.add(target);
          changed = true;
        }
      }
    }
  }
  return disabled;
}

export function findViolations(): { cls: string; module: string; refs: string[] }[] {
  const trimmed = readTrimmedModules();
  const disabled = readDisabledSwitches();
  const refs = collectReferences();
  const violations: { cls: string; module: string; refs: string[] }[] = [];

  const check = (classes: string[], module: string) => {
    for (const cls of classes) {
      const used = refs.get(cls);
      if (used && used.size > 0) {
        violations.push({ cls, module, refs: [...used].sort() });
      }
    }
  };

  for (const [module, classes] of Object.entries(TRIMMED_MODULE_CLASSES)) {
    if (!trimmed.has(module)) continue;
    check(classes, module);
  }
  for (const [switchName, classes] of Object.entries(DISABLE_SWITCH_CLASSES)) {
    if (!disabled.has(switchName)) continue;
    check(classes, switchName);
  }
  // disable_advanced_gui 的类清单与上面分表管理（上游列表较长）。
  if (disabled.has("disable_advanced_gui")) {
    check(ADVANCED_GUI_DISABLED_CLASSES, "disable_advanced_gui");
  }
  // 永不允许打开的开关：只要开了就直接判失败，不依赖类清单是否完备。
  for (const forbidden of FORBIDDEN_DISABLE_SWITCHES) {
    if (disabled.has(forbidden)) {
      violations.push({
        cls: `<${forbidden}>`,
        module: forbidden,
        refs: ["（该开关已被列入禁止清单：它会连带裁掉多个必需模块与核心资源类）"],
      });
    }
  }
  return violations;
}

if (import.meta.main) {
  const trimmed = readTrimmedModules();
  const disabled = readDisabledSwitches();
  const violations = findViolations();
  console.log(
    `web trim guard: trimmed_modules=${trimmed.size} disabled_switches=${[...disabled].join(",") || "none"} ` +
      `checked_classes=${Object.values(TRIMMED_MODULE_CLASSES).flat().length + Object.values(DISABLE_SWITCH_CLASSES).flat().length}`,
  );
  if (violations.length > 0) {
    console.error("Web 模板裁剪与项目代码依赖冲突：");
    for (const v of violations) {
      console.error(`  ${v.cls} 来自被裁剪的 ${v.module}`);
      for (const ref of v.refs) console.error(`      ${ref}`);
    }
    console.error(
      "修复方式二选一：1) 恢复该模块/开关；2) 改写代码去除对该类的依赖。",
    );
    process.exit(1);
  }
  console.log("WEB_TRIM_GUARD_OK");
}
