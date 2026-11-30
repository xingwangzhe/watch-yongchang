import { MAX_SINGLE_FILE_BYTES } from "./split_large_files";

export function installChunkedPckLoader(html: string): string {
  const marker = "const engine = new Engine(GODOT_CONFIG);";
  if (!html.includes(marker)) {
    throw new Error("Godot Web shell engine initialization marker is missing");
  }
  const loader = `
engine.startGame = async function (overrides = {}) {
  await this.init(GODOT_CONFIG.executable);
  const manifestResponse = await fetch("index.pck.parts.json");
  if (!manifestResponse.ok) throw new Error("Unable to load split game data manifest.");
  const manifest = await manifestResponse.json();
  if (manifest.file_name !== "index.pck" || !Array.isArray(manifest.parts) || manifest.parts.length < 2) {
    throw new Error("Invalid split game data manifest.");
  }
  const pieces = await Promise.all(manifest.parts.map(async (part) => {
    if (!Number.isSafeInteger(part.size_bytes) || part.size_bytes < 1 || part.size_bytes > ${MAX_SINGLE_FILE_BYTES}) {
      throw new Error("A game data part exceeds the 24 MB upload limit.");
    }
    const response = await fetch(part.name);
    if (!response.ok) throw new Error("Unable to load game data part: " + part.name);
    const bytes = new Uint8Array(await response.arrayBuffer());
    if (bytes.byteLength !== part.size_bytes) throw new Error("Incomplete game data part: " + part.name);
    return bytes;
  }));
  const joined = new Uint8Array(manifest.size_bytes);
  let offset = 0;
  for (const piece of pieces) {
    joined.set(piece, offset);
    offset += piece.byteLength;
  }
  if (offset !== manifest.size_bytes) throw new Error("Reassembled game data has an invalid size.");
  if (globalThis.crypto?.subtle) {
    const digest = await crypto.subtle.digest("SHA-256", joined.buffer);
    const actual = Array.from(new Uint8Array(digest), (value) => value.toString(16).padStart(2, "0")).join("");
    if (actual !== manifest.sha256) throw new Error("Reassembled game data failed SHA-256 verification.");
  }
  await this.preloadFile(joined.buffer, "index.pck");
  const args = ["--main-pack", "index.pck", ...(GODOT_CONFIG.args || []), ...(overrides.args || [])];
  return this.start({ ...overrides, args });
};
`;
  return html.replace(marker, `${marker}${loader}`);
}

export function replaceServiceWorkerPckCacheList(
  serviceWorker: string,
  partNames: string[],
): string {
  const marker = /const CACHEABLE_FILES = \["index\.wasm","index\.pck"\];/;
  if (!marker.test(serviceWorker)) {
    throw new Error("Godot service worker cache list marker is missing");
  }
  const cached = ["index.wasm", "index.pck.parts.json", ...partNames];
  return serviceWorker.replace(
    marker,
    `const CACHEABLE_FILES = ${JSON.stringify(cached)};`,
  );
}
