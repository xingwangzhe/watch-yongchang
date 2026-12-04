import { expect, test } from "bun:test";
import { createHash } from "node:crypto";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { gunzipSync } from "node:zlib";
import { splitWebPayloads } from "./web_payload_parts";

test("both Web payloads reconstruct losslessly from ordered, bounded shards", async () => {
  const directory = mkdtempSync(join(tmpdir(), "watch-web-parts-"));
  try {
    const max = 4 * 1024 * 1024;
    const wasm = Buffer.concat([Buffer.alloc(max, 1), Buffer.alloc(12, 2)]);
    const pck = Buffer.concat([Buffer.alloc(max, 3), Buffer.alloc(19, 4)]);
    for (const [file, bytes] of [["index.wasm", wasm], ["index.pck", pck]] as const) {
      writeFileSync(join(directory, file), bytes);
    }
    const html = '<head>\n<link rel="preload" href="index.pck" as="fetch">\n</head>\n<script src="index.js"></script>\n<script>const missing = Engine.getMissingFeatures({});</script>';
    writeFileSync(join(directory, "index.html"), html);
    writeFileSync(join(directory, "index.service.worker.js"), 'const files=["index.wasm","index.pck"];');
    splitWebPayloads(directory);

    const manifest = JSON.parse(readFileSync(join(directory, "web-payloads.json"), "utf8"));
    const worker = readFileSync(join(directory, "index.service.worker.js"), "utf8");
    for (const [name, source] of [["index.wasm", wasm], ["index.pck", pck]] as const) {
      const entry = manifest[name];
      expect(entry.bytes).toBe(source.length);
      expect(entry.parts).toHaveLength(2);
      expect(existsSync(join(directory, name))).toBe(false);
      const rebuilt = Buffer.concat(entry.parts.map(({ file, bytes }) => {
        const contents = readFileSync(join(directory, file));
        expect(contents.length).toBe(bytes);
        expect(bytes).toBeLessThanOrEqual(max);
        expect(file).toContain(createHash("sha256").update(contents).digest("hex"));
        expect(worker).toContain(JSON.stringify(file));
        return contents;
      }));
      expect(rebuilt.equals(source)).toBe(true);
    }
    const shell = readFileSync(join(directory, "index.html"), "utf8");
    expect(shell).not.toContain('href="index.pck"');
    expect(shell.indexOf("window.fetch")).toBeLessThan(shell.indexOf('src="index.js"'));
    expect(shell).toContain('window.addEventListener("watch-payload-error"');

    const loader = shell.match(/<script>\n([\s\S]+?)<\/script>/)?.[1];
    expect(loader).toBeDefined();
    const baseURI = "http://localhost:8899/game/";
    const lastPart = manifest["index.wasm"].parts[1].file;
    const lastResponse = Promise.withResolvers<Response>();
    const fixtureWindow = Object.assign(new EventTarget(), {
      async fetch(url: URL) {
        const file = url.pathname.split("/").at(-1)!;
        if (file === lastPart) return lastResponse.promise;
        return new Response(readFileSync(join(directory, file)));
      },
    });
    const failure = new Promise<Error>((resolve) => {
      fixtureWindow.addEventListener("watch-payload-error", (event) => resolve((event as CustomEvent<Error>).detail), { once: true });
    });
    const installLoader = new Function("window", "document", loader!);
    installLoader(fixtureWindow, { baseURI });
    const response = await fixtureWindow.fetch(new URL("index.wasm", baseURI));
    expect(response.headers.get("content-type")).toBe("application/wasm");
    const reader = response.body!.getReader();
    const first = await reader.read();
    expect(first.value?.[0]).toBe(1);
    let received = first.value!.byteLength;
    while (received < max) {
      const next = await reader.read();
      expect(next.value?.[0]).toBe(1);
      received += next.value!.byteLength;
    }
    expect(received).toBe(max);
    lastResponse.resolve(new Response(new Uint8Array(1)));
    await expect(reader.read()).resolves.toMatchObject({ done: false });
    await expect(reader.read()).rejects.toThrow("Truncated Web payload");
    await expect(failure).resolves.toHaveProperty("message", `Truncated Web payload: ${lastPart}`);
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
});

test("Baidu emits smaller gzip assets and leaves the splash free of shard preloads", () => {
  const directory = mkdtempSync(join(tmpdir(), "watch-baidu-parts-"));
  try {
    const wasm = Buffer.alloc(4 * 1024 * 1024 + 12, 1);
    const pck = Buffer.alloc(4096, 2);
    writeFileSync(join(directory, "index.wasm"), wasm);
    writeFileSync(join(directory, "index.pck"), pck);
    writeFileSync(join(directory, "index.html"), [
      '<head>',
      '<link rel="preload" href="index.pck" as="fetch">',
      '</head>',
      '<script src="index.js"></script>',
      '<script>const missing = Engine.getMissingFeatures({});</script>',
    ].join("\n"));
    splitWebPayloads(directory, "baidu");

    const shell = readFileSync(join(directory, "index.html"), "utf8");
    expect(shell).not.toContain('rel="preload"');
    expect(shell).toContain('new DecompressionStream("gzip")');
    expect(shell).toContain('import("./gunzip.js")');
    expect(existsSync(join(directory, "index.service.worker.js"))).toBe(false);
    for (const [name, source] of [["index.wasm", wasm], ["index.pck", pck]] as const) {
      const files = Array.from(shell.matchAll(new RegExp(`"${name.replace(".", "\\.")}\\.part-[^"]+\\.gz"`, "g")),
        ([file]) => JSON.parse(file) as string);
      expect(files.length).toBeGreaterThan(0);
      const chunks = files.map((file) => {
        const compressed = readFileSync(join(directory, file));
        expect(compressed.length).toBeLessThan(10 * 1024 * 1024);
        return gunzipSync(compressed);
      });
      expect(Buffer.concat(chunks).equals(source)).toBe(true);
    }
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
});
