import { describe, expect, test } from "bun:test";
import { partName, sha256Bytes, splitBytes } from "./split_large_files";
import { installChunkedPckLoader, replaceServiceWorkerPckCacheList } from "./web_pck_loader";

describe("large file splitting", () => {
  test("parts stay within the byte limit and reconstruct the source exactly", () => {
    const source = Uint8Array.from({ length: 37 }, (_value, index) => index % 251);
    const parts = splitBytes(source, 12);

    expect(parts.map((part) => part.byteLength)).toEqual([12, 12, 12, 1]);
    expect(Buffer.concat(parts.map((part) => Buffer.from(part)))).toEqual(Buffer.from(source));
    expect(sha256Bytes(Buffer.concat(parts.map((part) => Buffer.from(part))))).toBe(sha256Bytes(source));
    expect(parts.map((_part, index) => partName("bundle.zip", index))).toEqual([
      "bundle.zip.part-001",
      "bundle.zip.part-002",
      "bundle.zip.part-003",
      "bundle.zip.part-004",
    ]);
  });

  test("rejects invalid chunk limits", () => {
    expect(() => splitBytes(new Uint8Array([1]), 0)).toThrow("Invalid maximum part size");
  });
});

describe("Godot Web split PCK loader", () => {
  test("preloads reconstructed PCK and caches every split part", () => {
    const html = installChunkedPckLoader("<script>const engine = new Engine(GODOT_CONFIG);</script>");
    const worker = replaceServiceWorkerPckCacheList(
      'const CACHEABLE_FILES = ["index.wasm","index.pck"];',
      ["index.pck.part-001", "index.pck.part-002"],
    );

    expect(html).toContain('fetch("index.pck.parts.json")');
    expect(html.indexOf("this.init(GODOT_CONFIG.executable)")).toBeLessThan(html.indexOf('fetch("index.pck.parts.json")'));
    expect(html.indexOf("this.preloadFile(joined.buffer")).toBeLessThan(html.indexOf("return this.start("));
    expect(html).toContain('this.preloadFile(joined.buffer, "index.pck")');
    expect(html).toContain('"--main-pack", "index.pck"');
    expect(html).not.toContain("await this.init();");
    expect(worker).toContain('"index.pck.parts.json"');
    expect(worker).toContain('"index.pck.part-002"');
  });

  test("fails when generated shell or service worker shape changes", () => {
    expect(() => installChunkedPckLoader("<script></script>")).toThrow("engine initialization marker");
    expect(() => replaceServiceWorkerPckCacheList("const CACHEABLE_FILES = [];", [])).toThrow(
      "service worker cache list marker",
    );
  });
});
