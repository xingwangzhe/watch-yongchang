import { writeFileSync } from "node:fs";
import { join } from "node:path";

/**
 * Web 部署响应头配置：随产物一起生成、一起上传。
 *
 * 产出两个文件（都写在 Web 导出目录的根）：
 *   - `_headers`     Cloudflare Pages 专用（Direct Upload 时上传整个目录）。
 *   - `edgeone.json` EdgeOne Pages 专用（官方约定放在项目根目录）。
 *
 * 为什么要「随产物走」：响应头是部署配置，写在仓库里的文档或 CI 脚本里都容易
 * 与实际产物脱节（改了源码没重新导出、或换平台忘了改）。写进产物目录后，
 * 部署命令不需要额外参数，产物与配置永远同版本。
 *
 * ── 两个头是什么 ────────────────────────────────────────────────────────────
 * Cross-Origin-Opener-Policy: same-origin
 *   顶层文档与打开它的文档隔离到不同的浏览上下文组。
 * Cross-Origin-Embedder-Policy: require-corp
 *   跨源子资源必须自带 CORP 才允许加载。
 * 两者同时生效时，浏览器里的 `crossOriginIsolated` 才为 true，
 * SharedArrayBuffer 与高性能计时器才可用。
 *
 * ── 为什么当前单线程也要写 ──────────────────────────────────────────────────
 * 1. 当前不需要：Web 导出预设 `Web` 的 `variant/thread_support=false`，
 *    产物 index.html 里是 `GODOT_THREADS_ENABLED = false`，
 *    所以这两个头现在只是「预置」，不是运行依赖。
 * 2. 将来要开多线程时，这两个头是**必要条件**：Godot 官方 threads 模板需要
 *    SharedArrayBuffer，浏览器在缺少 COOP/COEP 时不会暴露它。
 * 3. 但现在**不开**多线程：Godot 4.7.2 官方的 threads Web 模板是 wasm64
 *    （`arch=wasm64`），会直接排除 Safari / iOS，兼容性倒退；
 *    且本项目是 2D 割草生存 Roguelite，单线程已够用。
 *    所以这两个头是「一键开多线程」的前置件，不是现在就打开的开关。
 * 4. 官方另有兜底开关 `progressive_web_app/ensure_cross_origin_isolation_headers`，
 *    本项目保持它为 `false`：由托管平台发头更可控（EdgeOne 用 edgeone.json，
 *    Cloudflare 用 _headers，两边都要发），不必让 Godot 往 HTML 里再注入一遍。
 *
 * ── 边界（不要误读成「开了就一定跨源隔离」）────────────────────────────────
 * COOP 只对**顶层文档**生效。若页面被跨源 iframe 嵌入（例如 itch.io 嵌入页），
 * iframe 内部的 `crossOriginIsolated` 恒为 false，哪怕我们的响应头齐全。
 * 想在 iframe 里也拿到隔离能力，必须让**顶层页面**（itch.io 的页面）也发同样的头，
 * 或让玩家直接访问独立域名。
 *
 * ── 不要加 Cross-Origin-Resource-Policy: same-origin ───────────────────────
 * 自有资源全部同源（已核对：产物 index.html / index.js / service worker
 * 没有任何跨源子资源，只有 og:image、canonical 这类非子资源的元数据），
 * 所以不需要 CORP。反而如果给自有资源发 `CORP: same-origin`，
 * 会把跨源 iframe 嵌入整个堵死。
 * 将来若引入 CDN 字体 / 图片 / 脚本，则必须由**资源侧**发
 * `Cross-Origin-Resource-Policy: cross-origin`，否则在 COEP 生效时会被浏览器
 * **静默拦截**（字体不生效、图片裂开，控制台不一定报错）。
 *
 * ── 平台约束（官方文档，写在这里以免后人改坏）──────────────────────────────
 * Cloudflare Pages `_headers`
 *   - 放在静态资源目录的根部；最多 100 条规则；每行 2000 字符上限。
 *   - 支持以 `#` 开头的整行注释（官方示例即含 `# This is a comment`），
 *     所以下面的中文说明可以安全写进文件。
 *   - 规则语法为「路径 + 缩进的 Header: Value」，路径用 URL 通配符。
 * EdgeOne Pages `edgeone.json`
 *   - 官方原文：「您还可以在项目根目录下创建 edgeone.json 文件」。
 *   - `headers[].source` 是 **URL 路径匹配**（不是文件系统 Glob），
 *     `*` 匹配任意内容，`source` 中最多包含一个 `*`。
 *   - header 数量上限 30 条；key 1–100 字符；value 1–1000 字符且**不支持中文**。
 *   - JSON 没有注释语法，且官方只文档化了固定的一批设置项
 *     （buildCommand / installCommand / outputDirectory / nodeVersion /
 *      buildMachine / redirects / rewrites / headers / caches / cloudFunctions /
 *      schedules / agents）。塞入未文档化的字段有被平台拒绝的风险，
 *     而配置文件一旦解析失败，**COOP/COEP 头会全部失效**——代价远大于
 *     「注释没写进去」。因此 edgeone.json 保持严格合法（只有 headers），
 *     **不要**用 "//" / "_comment" 这类字段夹带说明。
 *   - 说明并没有丢：本文件（`_headers`）的注释块同样随产物上传到 EdgeOne，
 *     加上工具源码 doc comment 与 docs/ 共三处，运维查得到。
 *
 * ── 为什么不再单独放一个 README-headers.md ─────────────────────────────────
 * 说明已经有三处（_headers 注释块 / 工具源码 / docs），再放第四份只是重复；
 * 而产物目录里的每个文件都会被公开部署成静态资源，多一个 Markdown 就多一个
 * 无功能收益的公开面。机器可读的需求由下面两行满足：
 *   - `_headers` 注释块里的 `deploy-headers-version: N`（可直接 grep）；
 *   - 写盘前自校验两份配置声明的响应头一致（见 verifyDeployConfigConsistency）。
 */

/** Cloudflare Pages 的响应头文件名（静态资源目录根部）。 */
export const CLOUDFLARE_HEADERS_FILE = "_headers";
/** EdgeOne Pages 的配置文件名（项目根目录）。 */
export const EDGEONE_CONFIG_FILE = "edgeone.json";

/** 覆盖所有请求的路径通配（两个平台都支持 `/*` 这种 URL 通配）。 */
export const HEADERS_SOURCE = "/*";

/**
 * 跨源隔离响应头。顺序固定，便于两侧 diff 一致。
 * 值全部是 ASCII，不含中文（EdgeOne 官方明确 value 不支持中文）。
 */
export const CROSS_ORIGIN_ISOLATION_HEADERS: { key: string; value: string }[] = [
  { key: "Cross-Origin-Opener-Policy", value: "same-origin" },
  { key: "Cross-Origin-Embedder-Policy", value: "require-corp" },
];

/** EdgeOne 的 header 条数上限（官方：最多 30 条）。 */
export const EDGEONE_MAX_HEADERS = 30;

/**
 * 部署响应头配置的版本号。
 * 写进 `_headers` 的注释块里，便于脚本直接 grep 判断产物用的是哪一版说明
 * （例如「线上还是旧版头」这类排查）。
 */
export const DEPLOY_HEADERS_VERSION = 1;

const CLOUDFLARE_COMMENT = `# 跨源隔离（Cross-Origin Isolation）响应头 —— 随 Web 产物一起部署。
#
# deploy-headers-version: ${DEPLOY_HEADERS_VERSION}
#
# 现状：Godot Web 导出为单线程（预设「Web」的 variant/thread_support=false，
# 产物 index.html 内 GODOT_THREADS_ENABLED = false），当前运行不依赖这两个头。
#
# 为什么仍然预置：
#   1. 将来一键开多线程时，浏览器要求顶层文档同时满足 COOP 与 COEP，
#      否则 crossOriginIsolated 为 false，SharedArrayBuffer 不可用；
#   2. 但现在暂不开多线程：Godot 4.7.2 官方 threads 模板是 wasm64
#      （arch=wasm64），会直接排除 Safari / iOS，兼容性倒退；
#      且本项目是 2D 割草生存 Roguelite，单线程已够用。
#      所以这两个头是「一键开多线程」的前置条件，不是当前运行的依赖；
#   3. Godot 官方另有兜底开关
#      progressive_web_app/ensure_cross_origin_isolation_headers，
#      本项目保持它为 false：由托管平台发头更可控（Cloudflare 用本文件，
#      EdgeOne 用同目录的 edgeone.json，两边都要发），
#      不必让 Godot 往 HTML 里再注入一遍。
#
# 边界：COOP/COEP 是开多线程的必要非充分条件。COOP 只作用于顶层文档，
# 若页面被跨源 iframe 嵌入（如 itch.io），iframe 内的 crossOriginIsolated
# 恒为 false；需要让顶层页面也发同样的头，或让玩家直接访问独立域名。
#
# 不要给自有资源加 Cross-Origin-Resource-Policy: same-origin，
# 那会堵死跨源 iframe 嵌入。将来若引入 CDN 字体/图片/脚本，
# 必须由资源侧发 Cross-Origin-Resource-Policy: cross-origin，
# 否则在 COEP 生效时会被浏览器静默拦截（字体不生效、图片裂，
# 控制台不一定报错）。
#
# Cloudflare Pages 官方文档：_headers 支持以 # 开头的整行注释，
# 最多 100 条规则，每行 2000 字符上限。
#
# EdgeOne Pages 的等价配置是同目录的 edgeone.json（headers 上限 30 条，
# header 的 value 不支持中文），两者的头内容保持一致。
#
# 本文件同时随产物上传到 EdgeOne（EdgeOne 不读 _headers），
# 因此上面的说明对两个平台都可见。
`;

/** 生成 Cloudflare Pages 的 `_headers` 内容。 */
export function renderCloudflareHeaders(): string {
  const rules = HEADERS_SOURCE + "\n" + CROSS_ORIGIN_ISOLATION_HEADERS.map(
    (h) => `  ${h.key}: ${h.value}`,
  ).join("\n");
  return `${CLOUDFLARE_COMMENT}\n${rules}\n`;
}

/** 生成 EdgeOne Pages 的 `edgeone.json` 内容（严格合法 JSON，无注释）。 */
export function renderEdgeOneConfig(): string {
  const headers = CROSS_ORIGIN_ISOLATION_HEADERS.map((h) => ({ key: h.key, value: h.value }));
  if (headers.length > EDGEONE_MAX_HEADERS) {
    throw new Error(
      `edgeone.json header count ${headers.length} exceeds platform limit ${EDGEONE_MAX_HEADERS}`,
    );
  }
  const config = {
    headers: [{ source: HEADERS_SOURCE, headers }],
  };
  return `${JSON.stringify(config, null, 2)}\n`;
}

/**
 * 把两个平台的响应头配置写进 Web 产物目录。
 *
 * 写完立刻自校验：重新读回两个文件，比较它们声明的响应头集合是否一致。
 * 两份配置由同一个常量生成，理论上不可能漂移；这个自校验是为了把
 * 「不可能漂移」从口头保证变成**被检查过的事实**——万一以后有人手改
 * 其中一个文件（或者渲染函数被改坏），构建当场报错，而不是等到线上
 * 发现两个平台的头不一样。
 *
 * @param dir Web 导出目录（release 与 debug 各自独立，由 WEB_EXPORT_DIR 决定）
 * @returns 写入的两个文件的绝对路径
 */
export function writeDeployConfig(dir: string): { headersFile: string; edgeoneFile: string } {
  const headersFile = join(dir, CLOUDFLARE_HEADERS_FILE);
  const edgeoneFile = join(dir, EDGEONE_CONFIG_FILE);
  const headersText = renderCloudflareHeaders();
  const edgeoneText = renderEdgeOneConfig();
  // 写盘之前先自校验：两份配置声明的响应头必须一致。
  verifyDeployConfigConsistency(headersText, edgeoneText);
  writeFileSync(headersFile, headersText, "utf8");
  writeFileSync(edgeoneFile, edgeoneText, "utf8");
  return { headersFile, edgeoneFile };
}

/**
 * 自校验：两个平台配置文件声明的响应头集合必须完全一致。
 *
 * 两份配置由同一个常量渲染出来，理论上不可能漂移；这个校验把「不可能漂移」
 * 从口头保证变成**被检查过的事实**——万一以后有人只改了其中一个渲染函数
 * （比如给 Cloudflare 多加一个头、忘了同步 EdgeOne），构建当场报错，
 * 而不是等到线上发现两个平台的头不一样。
 *
 * @param headersText `_headers` 的完整文本
 * @param edgeoneText `edgeone.json` 的完整文本
 */
export function verifyDeployConfigConsistency(headersText: string, edgeoneText: string): void {
  const fromHeaders = parseHeaderLines(headersText);
  const fromEdgeOne = parseEdgeOneHeaders(edgeoneText);
  if (fromHeaders.join("|") !== fromEdgeOne.join("|")) {
    throw new Error(
      "部署响应头配置不一致（Cloudflare _headers 与 EdgeOne edgeone.json）：\n" +
        `  _headers:     ${fromHeaders.join(", ") || "(无)"}\n` +
        `  edgeone.json: ${fromEdgeOne.join(", ") || "(无)"}`,
    );
  }
}

/** 从 `_headers` 文本里读出「Header: Value」行（忽略注释与规则路径行）。 */
function parseHeaderLines(text: string): string[] {
  const out: string[] = [];
  for (const raw of text.split("\n")) {
    const line = raw.trim();
    if (!line || line.startsWith("#") || line.startsWith("/*")) continue;
    if (!line.includes(":")) continue;
    out.push(line.replace(/\s+/g, " "));
  }
  return out.sort();
}

/** 从 `edgeone.json` 文本里读出全部「Header: Value」。 */
function parseEdgeOneHeaders(text: string): string[] {
  const config = JSON.parse(text) as {
    headers?: { source?: string; headers?: { key: string; value: string }[] }[];
  };
  const out: string[] = [];
  for (const group of config.headers ?? []) {
    for (const header of group.headers ?? []) {
      out.push(`${header.key}: ${header.value}`.replace(/\s+/g, " "));
    }
  }
  return out.sort();
}

if (import.meta.main) {
  const dir = process.argv[2];
  if (!dir) {
    console.error("usage: web_deploy_config.ts <web export dir>");
    process.exit(2);
  }
  const written = writeDeployConfig(dir);
  console.log(`deploy config written: ${written.headersFile}, ${written.edgeoneFile}`);
}
