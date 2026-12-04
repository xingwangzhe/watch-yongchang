import { copyFileSync, existsSync, readFileSync, readdirSync, statSync, unlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import sharp from "sharp";
import { MOBILE_WEB_ORIENTATION, injectMobileOrientationShell } from "./web_mobile";
import { localizeShellText } from "./web_shell_text";
import { injectStartupGuide } from "./web_startup_guide";
import { writeDeployConfig } from "./web_deploy_config";

type ProjectMeta = {
  app: {
    version: string;
    slug: string;
    icon: string;
    names: { zh: string; en: string };
  };
  author: { name: string; email: string };
  links: { repository: string; web: string };
  legal: { copyright_notice: string };
};

const ROOT = join(import.meta.dir, "..");
/**
 * 产物目录。release 走 game/build/web；debug 走 game/build/web-debug，
 * 两者必须隔离，否则 debug 产物会覆盖可发布产物（或反之）。
 */
const WEB_DIR = process.env.WEB_EXPORT_DIR
  ? join(ROOT, process.env.WEB_EXPORT_DIR)
  : join(ROOT, "game/build/web");
const INDEX_PATH = join(WEB_DIR, "index.html");
const META_PATH = join(ROOT, "game/data/project_meta.json");
const BACKDROP_PATH = join(ROOT, "game/assets/ui/menu_backdrop.png");
const ICON_PATH = join(ROOT, "game/assets/ui/icon_app_512.png");
const PCK_PATH = join(WEB_DIR, "index.pck");

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

if (!existsSync(INDEX_PATH)) {
  throw new Error(`Missing exported Web HTML: ${INDEX_PATH}`);
}
if (!existsSync(META_PATH)) {
  throw new Error(`Missing generated metadata: ${META_PATH}`);
}

const meta = JSON.parse(readFileSync(META_PATH, "utf8")) as ProjectMeta;
if (!existsSync(PCK_PATH)) throw new Error(`Missing exported Web PCK: ${PCK_PATH}`);
// 社区通行方案：PCK 保持单个文件，靠「裁剪模板 + 压缩资源」把体积压到托管上限内，
// 不做自研的分片/重组加载器。若 PCK 超限，构建阶段就应当红灯，而不是在这里偷偷拆分。
const pckBytesTotal = statSync(PCK_PATH).size;
// 清理上一轮构建可能残留的分片产物，避免与整包同时发布。
for (const name of readdirSync(WEB_DIR)) {
  if (name.startsWith("index.pck.part-") || name === "index.pck.parts.json") {
    unlinkSync(join(WEB_DIR, name));
  }
}
const title = `${meta.app.names.zh} / ${meta.app.names.en}`;
const description =
  "《守望·永昌》是一款以明代沿海卫所文化为背景的 2D 割草生存 Roguelite，参加 2026 OSGJ 开源游戏开发大赛。";
const canonical = meta.links.web;

copyFileSync(ICON_PATH, join(WEB_DIR, "icon-512.png"));
await sharp(BACKDROP_PATH)
  .resize(1200, 675, { kernel: "nearest", fit: "fill" })
  .extract({ left: 0, top: 22, width: 1200, height: 630 })
  .png({ compressionLevel: 9, adaptiveFiltering: true })
  .toFile(join(WEB_DIR, "social-card.png"));

const manifest = {
  name: meta.app.names.zh,
  short_name: "守望·永昌",
  description,
  lang: "zh-CN",
  start_url: "./",
  display: "standalone",
  orientation: MOBILE_WEB_ORIENTATION,
  background_color: "#081014",
  theme_color: "#081014",
  icons: [
    { src: "index.icon.png", sizes: "128x128", type: "image/png" },
    { src: "icon-512.png", sizes: "512x512", type: "image/png", purpose: "any maskable" },
  ],
};
writeFileSync(join(WEB_DIR, "site.webmanifest"), `${JSON.stringify(manifest, null, 2)}\n`);

const jsonLd = {
  "@context": "https://schema.org",
  "@type": "VideoGame",
  name: meta.app.names.zh,
  alternateName: meta.app.names.en,
  description,
  url: canonical,
  image: `${canonical}/social-card.png`,
  softwareVersion: meta.app.version,
  applicationCategory: "Game",
  operatingSystem: "Web, Linux, Windows, macOS",
  author: {
    "@type": "Person",
    name: meta.author.name,
    email: meta.author.email,
    url: meta.links.repository,
  },
  codeRepository: meta.links.repository,
  license: `${meta.links.repository}/blob/main/LICENSE`,
  copyrightNotice: meta.legal.copyright_notice,
};

const tags = `
\t\t<meta name="description" content="${escapeHtml(description)}">
\t\t<meta name="author" content="${escapeHtml(meta.author.name)}">
\t\t<meta name="copyright" content="${escapeHtml(meta.legal.copyright_notice)}">
\t\t<meta name="application-name" content="${escapeHtml(meta.app.names.zh)}">
\t\t<meta name="theme-color" content="#081014">
\t\t<meta name="robots" content="index,follow">
\t\t<link rel="canonical" href="${escapeHtml(canonical)}/">
\t\t<link rel="manifest" href="site.webmanifest">
\t\t<link rel="icon" type="image/png" sizes="512x512" href="icon-512.png">
\t\t<meta property="og:type" content="website">
\t\t<meta property="og:site_name" content="${escapeHtml(meta.app.names.zh)}">
\t\t<meta property="og:title" content="${escapeHtml(title)}">
\t\t<meta property="og:description" content="${escapeHtml(description)}">
\t\t<meta property="og:url" content="${escapeHtml(canonical)}/">
\t\t<meta property="og:image" content="${escapeHtml(canonical)}/social-card.png">
\t\t<meta property="og:image:width" content="1200">
\t\t<meta property="og:image:height" content="630">
\t\t<meta property="og:locale" content="zh_CN">
\t\t<meta name="twitter:card" content="summary_large_image">
\t\t<meta name="twitter:title" content="${escapeHtml(title)}">
\t\t<meta name="twitter:description" content="${escapeHtml(description)}">
\t\t<meta name="twitter:image" content="${escapeHtml(canonical)}/social-card.png">
\t\t<script type="application/ld+json">${JSON.stringify(jsonLd)}</script>
`;

let html = readFileSync(INDEX_PATH, "utf8");
html = html.replace(/<html\b[^>]*>/i, '<html lang="zh-CN">');
// 提前并行下载启动资源。as 和 crossorigin 要与 Godot 加载器的 fetch() 匹配，
// 浏览器才能复用请求。保留 WASM 流式编译和原有的加载进度。
const startupPreloads = `\t\t<link rel="preload" href="index.wasm" as="fetch" type="application/wasm" crossorigin="anonymous">
\t\t<link rel="preload" href="index.pck" as="fetch" crossorigin="anonymous">`;
if (!html.includes(startupPreloads)) {
  html = html.replace("<head>", `<head>\n${startupPreloads}`);
}
html = localizeShellText(html);
html = injectStartupGuide(html);
html = html.replace(/<title>[\s\S]*?<\/title>/i, `<title>${escapeHtml(title)}</title>`);
html = html.replace("</head>", `${tags}\t</head>`);
html = injectMobileOrientationShell(html);
html = html.replace(/<meta name="description"[^>]*>\s*/gi, (match, offset) =>
  offset < html.indexOf(tags) ? "" : match,
);
writeFileSync(INDEX_PATH, html);

// 部署响应头配置随产物一起走：Cloudflare 读 _headers，EdgeOne 读 edgeone.json。
// 写在导出目录里，部署命令不需要额外参数，产物与配置永远同版本。
const deployConfig = writeDeployConfig(WEB_DIR);

console.log(`enhanced ${INDEX_PATH}; index.pck=${pckBytesTotal} bytes (raw Godot export)`);
console.log(`deploy config written: ${deployConfig.headersFile}, ${deployConfig.edgeoneFile}`);
