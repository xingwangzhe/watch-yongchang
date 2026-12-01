import { spawnSync } from "node:child_process";
import { join } from "node:path";
import { buildWeb } from "./build_web";

const root = join(import.meta.dir, "..");
const preset = process.argv[2] ?? "Linux";
const debug = process.argv.includes("--debug");
const env: Record<string, string> = { ...process.env } as Record<string, string>;

const godot = env.GDA_GODOT ?? env.GODOT_BIN;
if (!godot) {
  throw new Error("Set GDA_GODOT or GODOT_BIN to the pinned Godot executable.");
}

// Web 走唯一的权威链路（tools/build_web.ts），与 CI 共用，
// 保证本机验证的产物与线上发布产物同源。
if (preset.toLowerCase() === "web") {
  buildWeb({ godot, debug });
  process.exit(0);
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
