type Cdp = (method: string, params?: Record<string, unknown>) => Promise<any>;
type Button = { id: string; text: string; x: number; y: number };
type Flow = {
  scene: string;
  size: [number, number];
  buttons: Button[];
  position?: [number, number];
  patrol?: number;
  done?: Record<string, boolean>;
};

export async function exerciseWebFlow(cdp: Cdp, output: (label: string, detail: string) => void) {
  const wait = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));
  const read = async (): Promise<Flow | undefined> =>
    (await cdp("Runtime.evaluate", { expression: "window.__watchFlow", returnByValue: true })).result.value;
  const until = async (description: string, accepts: (flow: Flow) => boolean) => {
    const deadline = Date.now() + 12_000;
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
  const canvas = async () => (await cdp("Runtime.evaluate", {
    expression: `(() => {
      const { x, y, width, height } = document.querySelector("canvas").getBoundingClientRect();
      return { x, y, width, height, loading: !!document.getElementById("status") };
    })()`,
    returnByValue: true,
  })).result.value;
  const click = async (value: string) => {
    const flow = await visible(value);
    const button = flow.buttons.find((entry) => matches(entry, value))!;
    const box = await canvas();
    const x = box.x + button.x / flow.size[0] * box.width;
    const y = box.y + button.y / flow.size[1] * box.height;
    output("input", `${value} at ${x.toFixed(0)},${y.toFixed(0)}`);
    await cdp("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
    await cdp("Input.dispatchMouseEvent", { type: "mousePressed", button: "left", buttons: 1, clickCount: 1, x, y });
    await wait(120);
    await cdp("Input.dispatchMouseEvent", { type: "mouseReleased", button: "left", buttons: 0, clickCount: 1, x, y });
  };
  const key = async (value: string, ms = 60) => {
    const code = value.length === 1 ? `Key${value.toUpperCase()}` : value;
    const virtual = value === "Escape" ? 27 : value === "Enter" ? 13 : value.toUpperCase().charCodeAt(0);
    const input = { key: value, code, windowsVirtualKeyCode: virtual, nativeVirtualKeyCode: virtual };
    await cdp("Input.dispatchKeyEvent", { type: "keyDown", ...input });
    try { await wait(ms); } finally {
      await cdp("Input.dispatchKeyEvent", { type: "keyUp", ...input });
    }
  };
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

  await cdp("Page.bringToFront");
  await cdp("Emulation.setFocusEmulationEnabled", { enabled: true });
  await scene("main_menu");
  for (let attempt = 0; attempt < 30 && (await canvas()).loading; attempt++) await wait(120);
  await wait(750);
  for (const [open, marker] of [["设置", "返回望楼"], ["守夜教程", "TutorialReplayPrologue"], ["关于", "AboutBackButton"]]) {
    await click(open);
    await visible(marker);
    if (open === "设置") {
      await click("ControlsButton");
      await click("ControlsCloseButton");
      await until("controls closed", (flow) => !flow.buttons.some(({ id }) => id === "ControlsCloseButton"));
    }
    await key("Escape");
    await until(`${open} closed`, (flow) => !flow.buttons.some((button) => matches(button, marker)));
    output("web-flow", `menu → ${open} → menu`);
  }
  await click("守望图鉴");
  await visible("返回望楼");
  await key("Escape");
  await until("codex closed", (flow) => !flow.buttons.some((button) => matches(button, "返回望楼")));
  output("web-flow", "menu → codex → menu");
  await click("LanguageButton");
  await visible("Language: English");
  await click("LanguageButton");
  await visible("语言：中文");
  output("web-flow", "menu → English → 中文");
  await click("开始游戏");
  await scene("prologue");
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
  await click("BeginButton");
  await scene("run");
  await visible("下一句");
  await key("Escape");
  await until("story closed", (flow) => !flow.buttons.some((button) => matches(button, "下一句")));
  const beforeMove = await until("battle player", (flow) => !!flow.position);
  await key("d", 850);
  await until("battle player moved", (flow) => !!flow.position && Math.abs(flow.position[0] - beforeMove.position![0]) > 12);
  await key("Escape");
  await visible("继续守夜");
  await click("重播守夜教程");
  await visible("跳过教程");
  await click("跳过教程");
  await click("继续守夜");
  await until("battle resumed", (flow) => !flow.buttons.some((button) => matches(button, "继续守夜")));
  await key("Escape");
  await click("返回望楼");
  await scene("main_menu");
  output("web-flow", "character select → battle → movement → pause tutorial → resume → menu");
  await click("StartButton");
  await scene("character_select");
  await click("BackButton");
  await scene("main_menu");
  output("web-flow", "saved prologue completion → character select → menu");
}
