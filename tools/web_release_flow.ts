import type { Page } from "playwright-core";
type Button = { id: string; text: string; x: number; y: number };
type Flow = {
  scene: string;
  size: [number, number];
  buttons: Button[];
  position?: [number, number];
  patrol?: number;
  done?: Record<string, boolean>;
};

export async function exerciseWebFlow(page: Page, output: (label: string, detail: string) => void) {
  const wait = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));
  const read = async (): Promise<Flow | undefined> =>
    page.evaluate(() => (window as Window & { __watchFlow?: Flow }).__watchFlow);
  const until = async (description: string, accepts: (flow: Flow) => boolean, timeout = 12_000) => {
    const deadline = Date.now() + timeout;
    let current: Flow | undefined;
    do {
      current = await read();
      if (current && accepts(current)) return current;
      await wait(120);
    } while (Date.now() < deadline);
    throw new Error(`${description} not reached on ${current?.scene}; visible buttons: ${current?.buttons.map(({ text }) => text).join(", ")}`);
  };
  const scene = (name: string) => until(name, (flow) => flow.scene === name + ".tscn");
  const matches = (button: Button, value: string) => button.id === value || button.text === value;
  const visible = (value: string) => until(value, (flow) => flow.buttons.some((button) => matches(button, value)));
  const click = async (value: string) => {
    const flow = await visible(value);
    const button = flow.buttons.find((entry) => matches(entry, value))!;
    const box = await page.locator("canvas").boundingBox();
    if (!box) throw new Error("Game canvas is hidden");
    const x = box.x + button.x / flow.size[0] * box.width;
    const y = box.y + button.y / flow.size[1] * box.height;
    output("input", `${value} at ${x.toFixed(0)},${y.toFixed(0)}`);
    await page.mouse.click(x, y, { delay: 120 });
  };
  const key = async (value: string, ms = 60) => {
    await page.keyboard.down(value);
    try { await wait(ms); } finally { await page.keyboard.up(value); }
  };
  // Retry only while the source control is still visible. A slow scene load
  // must finish without a second click falling through to the destination.
  const transition = async (button: string, description: string, accepts: (flow: Flow) => boolean) => {
    for (let attempt = 0; attempt < 3; attempt++) {
      const current = await read();
      if (current && accepts(current)) return;
      if (attempt && !current?.buttons.some((entry) => matches(entry, button))) {
        await until(description, accepts);
        return;
      }
      await click(button);
      try {
        await until(description, accepts, 2_000);
        return;
      } catch (error) {
        if (attempt === 2) throw error;
      }
    }
  };
  const has = (value: string) => (flow: Flow) => flow.buttons.some((button) => matches(button, value));
  const clickTo = (button: string, marker: string) => transition(button, marker, has(marker));
  const clickScene = (button: string, name: string) =>
    transition(button, name, (flow) => flow.scene === name + ".tscn");
  const walkTo = async (target: [number, number]) => {
    for (const axis of [0, 1]) {
      for (let attempt = 0; attempt < 5; attempt++) {
        const state = await until("prologue position", (flow) => !!flow.position);
        const distance = target[axis] - state.position![axis];
        if (Math.abs(distance) < 20) break;
        const keys = axis ? ["w", "s"] : ["a", "d"];
        await key(keys[distance < 0 ? 0 : 1], Math.min(1450, Math.abs(distance) / 218 * 1000));
        await wait(160);
      }
    }
  };

  await page.locator("canvas").focus();
  await scene("main_menu");
  for (const [open, marker] of [["设置", "ControlsButton"], ["守夜教程", "TutorialReplayPrologue"], ["关于", "AboutBackButton"]]) {
    await clickTo(open, marker);
    if (open === "设置") {
      await clickTo("ControlsButton", "ControlsCloseButton");
      await transition("ControlsCloseButton", "controls closed", (flow) => !has("ControlsCloseButton")(flow));
    }
    await key("Escape");
    await until(`${open} closed`, (flow) => !flow.buttons.some((button) => matches(button, marker)));
    output("web-flow", `menu → ${open} → menu`);
  }
  await clickTo("守望图鉴", "返回望楼");
  await key("Escape");
  await until("codex closed", (flow) => !flow.buttons.some((button) => matches(button, "返回望楼")));
  output("web-flow", "menu → codex → menu");
  await clickTo("LanguageButton", "Language: English");
  await clickTo("LanguageButton", "语言：中文");
  output("web-flow", "menu → English → 中文");
  await clickScene("开始游戏", "prologue");
  await visible("下一句");
  await key("Escape");
  await walkTo([886, 218]);
  await key("e");
  await until("lamp", (flow) => !!flow.done?.lamp);
  await walkTo([926, 278]);
  await until("first patrol beacon", (flow) => (flow.patrol ?? 0) >= 1);
  await walkTo([988, 335]);
  await until("second patrol beacon", (flow) => flow.patrol === 2);
  await walkTo([1058, 410]);
  await key("e");
  await until("stake", (flow) => !!flow.done?.stake);
  await walkTo([504, 486]);
  await key("e");
  await until("banner", (flow) => !!flow.done?.banner);
  await key("Enter");
  await scene("character_select");
  output("web-flow", "menu → prologue lamp, two patrol beacons, stake, banner → character select");
  await clickScene("BeginButton", "run");
  await visible("下一句");
  await key("Escape");
  await until("story closed", (flow) => !flow.buttons.some((button) => matches(button, "下一句")));
  const frameProbe = await page.evaluateHandle(() => {
    const intervals: number[] = [];
    let previous: number | undefined;
    let request = requestAnimationFrame(function sample(now) {
      if (previous !== undefined) intervals.push(now - previous);
      previous = now;
      request = requestAnimationFrame(sample);
    });
    return { stop: () => { cancelAnimationFrame(request); return intervals; } };
  });
  let intervals: number[];
  try {
    for (const [direction, axis, sign] of [["d", 0, 1], ["a", 0, -1], ["s", 1, 1], ["w", 1, -1]] as const) {
      const before = (await until("battle player", (flow) => !!flow.position)).position!;
      await key(direction, 650);
      await until(`battle player moved ${direction.toUpperCase()}`, (flow) =>
        !!flow.position && sign * (flow.position[axis] - before[axis]) > 12);
    }
  } finally {
    intervals = await frameProbe.evaluate((probe) => probe.stop());
    await frameProbe.dispose();
  }
  intervals.sort((a, b) => a - b);
  if (intervals.length === 0) throw new Error("No browser frame samples during WASD movement");
  const percentile = (p: number) => intervals[Math.floor((intervals.length - 1) * p)].toFixed(2);
  output("web-movement", `WASD verified, ${intervals.length} rAF intervals, p50 ${percentile(0.50)} ms, p95 ${percentile(0.95)} ms, p99 ${percentile(0.99)} ms, >50 ms ${intervals.filter((ms) => ms > 50).length}`);
  await key("Escape");
  await visible("继续守夜");
  await clickTo("重播守夜教程", "跳过教程");
  await clickTo("跳过教程", "继续守夜");
  await transition("继续守夜", "battle resumed", (flow) => !has("继续守夜")(flow));
  await key("Escape");
  await clickScene("返回望楼", "main_menu");
  output("web-flow", "character select → battle → movement → pause tutorial → resume → menu");
  await clickScene("StartButton", "character_select");
  await clickScene("BackButton", "main_menu");
  output("web-flow", "saved prologue completion → character select → menu");
}
