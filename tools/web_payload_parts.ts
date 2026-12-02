import { createHash } from "node:crypto";
import { readFileSync, writeFileSync, unlinkSync } from "node:fs";
import { join } from "node:path";

const partBytes = 4 * 1024 * 1024;
const payloads = { "index.wasm": "application/wasm", "index.pck": "application/octet-stream" };

export function splitWebPayloads(directory: string): void {
  const htmlPath = join(directory, "index.html");
  const html = readFileSync(htmlPath, "utf8");
  const engineScript = '<script src="index.js"></script>';
  if (!html.includes(engineScript)) throw new Error("Godot engine script anchor is missing");

  const manifest = Object.fromEntries(Object.entries(payloads).map(([name, mime]) => {
    const source = readFileSync(join(directory, name));
    if (!source.length) throw new Error(`Empty Web payload: ${name}`);
    const parts = [];
    for (let offset = 0; offset < source.length; offset += partBytes) {
      const bytes = source.subarray(offset, offset + partBytes);
      const digest = createHash("sha256").update(bytes).digest("hex");
      const file = `${name}.part-${parts.length}-${digest}.${name.split(".").at(-1)}`;
      const path = join(directory, file);
      writeFileSync(path, bytes);
      if (!readFileSync(path).equals(bytes)) throw new Error(`Invalid written shard: ${file}`);
      parts.push({ file, bytes: bytes.length });
    }
    return [name, { mime, bytes: source.length, parts }];
  }));

  const loader = `<script>
  (() => {
    const payloads = ${JSON.stringify(manifest)};
    const originalFetch = window.fetch.bind(window);
    const byUrl = new Map(Object.entries(payloads).map(([file, entry]) => [
      new URL(file, document.baseURI).href, entry,
    ]));
    window.fetch = async (resource, options) => {
      const url = new URL(typeof resource === "string" || resource instanceof URL ? resource : resource.url, document.baseURI);
      const payload = byUrl.get(url.href);
      const method = options?.method ?? resource?.method ?? "GET";
      if (!payload || method.toUpperCase() !== "GET") return originalFetch(resource, options);
      const buffers = await Promise.all(payload.parts.map(async ({ file, bytes }) => {
        const response = await originalFetch(new URL(file, document.baseURI), options);
        if (!response.ok) throw new Error(\`Failed loading \${file}: HTTP \${response.status}\`);
        const body = await response.arrayBuffer();
        if (body.byteLength !== bytes) throw new Error(\`Truncated Web payload: \${file}\`);
        return body;
      }));
      return new Response(new Blob(buffers), { headers: {
        "Content-Type": payload.mime,
        "Content-Length": String(payload.bytes),
      } });
    };
  })();
</script>`;
  const preloadLinks = Object.values(manifest).flatMap(({ parts }) =>
    parts.map(({ file }) => `<link rel="preload" href="${file}" as="fetch" crossorigin="anonymous">`))
    .join("\n");
  if (!html.includes("<head>")) throw new Error("Godot HTML head is missing");
  const output = html.replace(/^.*<link rel="preload" href="index\.(?:wasm|pck)".*\n/gm, "")
    .replace("<head>", () => `<head>\n${preloadLinks}`)
    .replace(engineScript, () => `${loader}\n${engineScript}`);
  writeFileSync(htmlPath, output);
  const workerPath = join(directory, "index.service.worker.js");
  const worker = readFileSync(workerPath, "utf8");
  for (const name of Object.keys(payloads)) {
    if (!worker.includes(JSON.stringify(name))) throw new Error(`Missing service worker cache entry: ${name}`);
  }
  writeFileSync(workerPath, worker.replace(/"index\.(?:wasm|pck)"/g,
    (name) => manifest[JSON.parse(name)].parts.map(({ file }) => JSON.stringify(file)).join(",")));
  writeFileSync(join(directory, "web-payloads.json"), JSON.stringify(manifest, null, 2) + "\n");
  for (const name of Object.keys(payloads)) unlinkSync(join(directory, name));
}
