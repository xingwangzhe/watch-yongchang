import { expect, test } from "bun:test";
import { createHash } from "node:crypto";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { splitWebPayloads } from "./web_payload_parts";

test("both Web payloads reconstruct losslessly from ordered, bounded shards", () => {
  const directory = mkdtempSync(join(tmpdir(), "watch-web-parts-"));
  try {
    const max = 4 * 1024 * 1024;
    const wasm = Buffer.concat([Buffer.alloc(max, 1), Buffer.alloc(12, 2)]);
    const pck = Buffer.concat([Buffer.alloc(max, 3), Buffer.alloc(19, 4)]);
    for (const [file, bytes] of [["index.wasm", wasm], ["index.pck", pck]] as const) {
      writeFileSync(join(directory, file), bytes);
    }
    const html = '<head>\n<link rel="preload" href="index.pck" as="fetch">\n</head>\n<script src="index.js"></script>';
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
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
});
