/**
 * 静态服务器：模拟线上 CDN 的传输压缩行为。
 *
 * Cloudflare Pages 与 EdgeOne Pages 都会对 .wasm / .pck / .js 做
 * gzip 或 Brotli 传输压缩。本地验收若用裸传，测出来的体积与加载时间
 * 没有参考价值，所以这里提供与线上一致的压缩开关。
 *
 * 用法：bun tools/web_static_server.ts --dir game/build/web --port 8799 [--gzip]
 */
import { existsSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { gzipSync } from "node:zlib";

const args = process.argv.slice(2);
const argValue = (name: string, fallback: string): string => {
  const index = args.indexOf(name);
  return index >= 0 && args[index + 1] ? args[index + 1] : fallback;
};
const DIR = join(import.meta.dir, "..", argValue("--dir", "game/build/web"));
const PORT = Number(argValue("--port", "8799"));
const GZIP = args.includes("--gzip");

const MIME: Record<string, string> = {
  ".html": "text/html; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".mjs": "application/javascript; charset=utf-8",
  ".wasm": "application/wasm",
  ".pck": "application/octet-stream",
  ".png": "image/png",
  ".json": "application/json; charset=utf-8",
  ".webmanifest": "application/manifest+json",
  ".txt": "text/plain; charset=utf-8",
  ".md": "text/markdown; charset=utf-8",
};

Bun.serve({
  hostname: "127.0.0.1",
  port: PORT,
  async fetch(request) {
    const url = new URL(request.url);
    let path = decodeURIComponent(url.pathname);
    if (path === "/" || path.endsWith("/")) path += "index.html";
    const filePath = join(DIR, path);
    if (!existsSync(filePath) || !statSync(filePath).isFile()) {
      return new Response("Not found", { status: 404 });
    }
    const ext = filePath.slice(filePath.lastIndexOf("."));
    const body = readFileSync(filePath);
    const headers: Record<string, string> = {
      "content-type": MIME[ext] ?? "application/octet-stream",
      "cache-control": "no-store",
    };
    // .wasm 必须以 application/wasm 返回，否则浏览器无法流式编译，
    // 只能整包下载后再编译，白白多一次内存拷贝。
    if (GZIP && ["wasm", "pck", "js", "html", "json"].includes(ext.slice(1))) {
      headers["content-encoding"] = "gzip";
      return new Response(gzipSync(body, { level: 9 }), { headers });
    }
    return new Response(body, { headers });
  },
});

console.log(
  `Serving ${DIR} at http://127.0.0.1:${PORT}/ (${GZIP ? "gzip 压缩" : "裸传"})`,
);
