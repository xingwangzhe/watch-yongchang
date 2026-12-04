import { createHash } from "node:crypto";
import { readFileSync, writeFileSync, unlinkSync } from "node:fs";
import { join } from "node:path";
import { gzipSync } from "node:zlib";

const partBytes = 4 * 1024 * 1024;
const payloads = { "index.wasm": "application/wasm", "index.pck": "application/octet-stream" };

export function splitWebPayloads(directory: string, target: "web" | "baidu" = "web"): void {
  const htmlPath = join(directory, "index.html");
  const html = readFileSync(htmlPath, "utf8");
  const engineScript = '<script src="index.js"></script>';
  const startupCheck = 'const missing = Engine.getMissingFeatures(';
  if (!html.includes(engineScript)) throw new Error("Godot engine script anchor is missing");
  if (!html.includes(startupCheck)) throw new Error("Godot startup check anchor is missing");

  const manifest = Object.fromEntries(Object.entries(payloads).map(([name, mime]) => {
    const source = readFileSync(join(directory, name));
    if (!source.length) throw new Error(`Empty Web payload: ${name}`);
    const parts = [];
    for (let offset = 0; offset < source.length; offset += partBytes) {
      const bytes = source.subarray(offset, offset + partBytes);
      const stored = target === "baidu" ? gzipSync(bytes, { level: 9 }) : bytes;
      const digest = createHash("sha256").update(stored).digest("hex");
      const suffix = target === "baidu" ? "gz" : name.split(".").at(-1);
      const file = `${name}.part-${parts.length}-${digest}.${suffix}`;
      const path = join(directory, file);
      writeFileSync(path, stored);
      if (!readFileSync(path).equals(stored)) throw new Error(`Invalid written shard: ${file}`);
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
      const controller = new AbortController();
      const signal = options?.signal ?? resource?.signal;
      const abort = () => controller.abort(signal.reason);
      if (signal?.aborted) abort();
      else signal?.addEventListener("abort", abort, { once: true });
      const stop = (reason) => {
        signal?.removeEventListener("abort", abort);
        if (reason !== undefined) controller.abort(reason);
      };
      // Start every request now, but publish decoded chunks in manifest order.
      // WASM can compile during download, without assembling all shards into a Blob first.
      const requests = payload.parts.map(({ file }) => originalFetch(new URL(file, document.baseURI), {
        ...options, signal: controller.signal,
      }).then((response) => ({ response }), (error) => ({ error })));
      const chunks = (async function* () {
        for (const [index, { file, bytes }] of payload.parts.entries()) {
          const { response, error } = await requests[index];
          if (!response) throw error;
          if (!response.ok || !response.body) throw new Error(\`Failed loading \${file}: HTTP \${response.status}\`);
${target === "baidu" ? `          if (typeof DecompressionStream !== "function") {
            const { gunzipSync } = await import("./gunzip.js");
            const compressed = await response.arrayBuffer();
            if (compressed.byteLength < 18 ||
                new DataView(compressed).getUint32(compressed.byteLength - 4, true) !== bytes) {
              throw new Error(\`Invalid gzip size: \${file}\`);
            }
            const decoded = gunzipSync(new Uint8Array(compressed));
            if (decoded.byteLength !== bytes) throw new Error(\`Invalid Web payload: \${file}\`);
            yield decoded;
            continue;
          }
          const reader = response.body.pipeThrough(new DecompressionStream("gzip")).getReader();`
        : `          const reader = response.body.getReader();`}
          let received = 0;
          try {
            for (;;) {
              const { done, value } = await reader.read();
              if (done) break;
              received += value.byteLength;
              if (received > bytes) throw new Error(\`Oversized Web payload: \${file}\`);
              yield value;
            }
          } finally {
            reader.releaseLock();
          }
          if (received !== bytes) throw new Error(\`Truncated Web payload: \${file}\`);
        }
      })();
      const body = new ReadableStream({
        async pull(output) {
          try {
            const { done, value } = await chunks.next();
            if (done) {
              stop();
              output.close();
            } else {
              output.enqueue(value);
            }
          } catch (error) {
            stop(error);
            // Godot's progress wrapper can leave startup pending if a stream fails mid-read.
            window.dispatchEvent(new CustomEvent("watch-payload-error", { detail: error }));
            output.error(error);
          }
        },
        cancel(reason) {
          stop(reason ?? new DOMException("Web payload canceled", "AbortError"));
          return chunks.return();
        },
      });
      return new Response(body, { headers: {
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
    .replace("<head>", () => target === "web" ? `<head>\n${preloadLinks}` : "<head>")
    .replace(engineScript, () => `${loader}\n${engineScript}`)
    .replace(startupCheck, () => `window.addEventListener("watch-payload-error", (event) => displayFailureNotice(event.detail), { once: true });\n\t${startupCheck}`);
  writeFileSync(htmlPath, output);
  if (target === "web") {
    const workerPath = join(directory, "index.service.worker.js");
    const worker = readFileSync(workerPath, "utf8");
    for (const name of Object.keys(payloads)) {
      if (!worker.includes(JSON.stringify(name))) throw new Error(`Missing service worker cache entry: ${name}`);
    }
    writeFileSync(workerPath, worker.replace(/"index\.(?:wasm|pck)"/g,
      (name) => manifest[JSON.parse(name)].parts.map(({ file }) => JSON.stringify(file)).join(",")));
    writeFileSync(join(directory, "web-payloads.json"), JSON.stringify(manifest, null, 2) + "\n");
  }
  for (const name of Object.keys(payloads)) unlinkSync(join(directory, name));
}
