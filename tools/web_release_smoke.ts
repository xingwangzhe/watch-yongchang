// Validate a shipped Web build in the system Chromium, including its split downloads.
import { chromium } from "playwright-core";
import { PNG } from "pngjs";
import { exerciseWebFlow } from "./web_release_flow";

const args = process.argv.slice(2);
const option = (name: string, fallback: string) => {
  const index = args.indexOf(name);
  return index >= 0 ? args[index + 1] ?? fallback : fallback;
};

const url = new URL(option("--url", "http://127.0.0.1:8899/"));
const withFlow = args.includes("--flow");
if (withFlow) url.searchParams.set("web_flow", "1");
const timeout = Number(process.env.WEB_SMOKE_TIMEOUT_MS ?? 60_000);
const shot = option("--shot", "");
const chromeCommand = process.env.CHROMIUM_BIN ?? "/home/xingwangzhe/.local/bin/chromium";
const browser = await chromium.launch({
  executablePath: Bun.which(chromeCommand) ?? chromeCommand,
  args: ["--no-sandbox", "--disable-gpu", "--enable-unsafe-swiftshader", "--autoplay-policy=no-user-gesture-required"],
});

function checkPixels(bytes: Buffer): string {
  const { width, height, data } = PNG.sync.read(bytes);
  let opaque = 0;
  let sum = 0;
  let squares = 0;
  let samples = 0;
  for (let i = 0; i < data.length; i += 4) {
    if (data[i + 3] >= 250) opaque++;
    if (i % (37 * 4) !== 0) continue;
    const gray = (data[i] + data[i + 1] + data[i + 2]) / 3;
    sum += gray;
    squares += gray * gray;
    samples++;
  }
  const coverage = opaque / (width * height);
  const variance = squares / samples - (sum / samples) ** 2;
  if (width < 480 || bytes.length < 4096 || coverage < 0.05 || variance < 12) {
    throw new Error(`Blank frame: ${width}x${height}, ${bytes.length} B, coverage ${coverage}, variance ${variance}`);
  }
  return `${width}x${height}, ${bytes.length} B, variance ${variance.toFixed(1)}`;
}

try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  const errors: string[] = [];
  const downloads = new Map<string, Promise<number>[]>();
  page.on("pageerror", (error) => errors.push(error.message));
  page.on("console", (msg) => { if (msg.type() === "error" || msg.type() === "assert") errors.push(msg.text()); });
  page.on("requestfinished", (request) => {
    const path = request.url();
    if (!/index\.(wasm|pck)\.part-/.test(path)) return;
    const received = downloads.get(path) ?? [];
    received.push(request.sizes().then((sizes) => sizes.responseBodySize, () => 0));
    downloads.set(path, received);
  });

  await page.goto(url.href, { waitUntil: "domcontentloaded", timeout });
  await page.waitForFunction(() => {
    const canvas = document.querySelector("canvas");
    return canvas && canvas.width >= 480 && canvas.height >= 200 && !document.querySelector("#status");
  }, undefined, { timeout });

  const manifestUrl = new URL("web-payloads.json", page.url());
  const manifestResponse = await fetch(manifestUrl);
  if (!manifestResponse.ok) throw new Error(`Web shard manifest HTTP ${manifestResponse.status}`);
  const manifest = await manifestResponse.json() as Record<string, { bytes: number; parts: { file: string; bytes: number }[] }>;
  for (const name of ["index.wasm", "index.pck"]) {
    const entry = manifest[name];
    if (!entry?.parts.length || entry.parts.reduce((sum, part) => sum + part.bytes, 0) !== entry.bytes) {
      throw new Error(`Invalid shard manifest entry: ${name}`);
    }
    for (const part of entry.parts) {
      const sizes = await Promise.all(downloads.get(new URL(part.file, manifestUrl).href) ?? []);
      if (!sizes.some((bytes) => bytes > 0)) throw new Error(`Missing shard response: ${part.file}`);
    }
    console.log(`OK   ${name} ${entry.parts.length} shards, ${entry.bytes} decoded bytes`);
  }
  if (withFlow) await exerciseWebFlow(page, (label, detail) => console.log(`OK   ${label} ${detail}`));
  const screenshot = await page.screenshot({ timeout });
  console.log("OK   pixels", checkPixels(screenshot));
  if (shot) await Bun.write(shot, screenshot);
  if (errors.length) throw new Error(errors.slice(0, 6).join(" | "));
  console.log("OK   console 0 errors");
} finally {
  await browser.close();
}
console.log("WEB_RELEASE_SMOKE_OK");
