import { spawnSync } from "node:child_process";
import { join } from "node:path";

const root = join(import.meta.dir, "..");
const preset = process.argv[2] ?? "Linux";
const debug = process.argv.includes("--debug");
const env: Record<string, string> = { ...process.env } as Record<string, string>;

const godot = env.GDA_GODOT ?? env.GODOT_BIN;
if (!godot) {
  throw new Error("Set GDA_GODOT or GODOT_BIN to the pinned Godot executable.");
}

const result = spawnSync(
  godot,
  [
    "--headless",
    "--path",
    "game",
    debug ? "--export-debug" : "--export-release",
    preset,
  ],
  { cwd: root, env, stdio: "inherit" },
);
if (result.error) throw result.error;
if (result.status !== 0) process.exit(result.status ?? 1);

if (preset.toLowerCase() === "web") {
  const enhance = spawnSync("bun", ["tools/enhance_web_export.ts"], {
    cwd: root,
    env,
    stdio: "inherit",
  });
  if (enhance.error) throw enhance.error;
  if (enhance.status !== 0) process.exit(enhance.status ?? 1);
}
