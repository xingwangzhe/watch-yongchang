/** Shows the rules immediately while Godot downloads and initializes. */
export function injectStartupGuide(html: string): string {
  const splash = /<img\b[^>]*\bid="status-splash"[^>]*>\s*<progress id="status-progress"><\/progress>/;
  const visibility = "statusOverlay.style.visibility = 'visible';";
  if (!splash.test(html) || !html.includes(visibility) || !html.includes("</style>")) {
    throw new Error("Godot startup guide anchors are missing");
  }
  return html
    .replace("</style>", `
#status {
  box-sizing: border-box;
  overflow: auto;
  padding: max(env(safe-area-inset-top),44px) max(env(safe-area-inset-right),20px)
    max(env(safe-area-inset-bottom),86px) max(env(safe-area-inset-left),20px);
  background: radial-gradient(ellipse at 50% 10%, #344638, #121c1e 66%);
  color: #f8eed9;
  visibility: visible;
}
#startup-guide { max-width: 28rem; margin: auto; font: 16px/1.55 serif; }
#startup-guide h1 { color: #f1c575; font-size: clamp(27px, 7vw, 40px); margin: 0 0 .35rem; }
#startup-guide p { margin: 0 0 .65rem; }
#status-progress { position: static; margin: .3rem 0 0; width: 100%; accent-color: #d4a85b; }
#status-notice { margin: 0; }
#status[data-mode="notice"] #startup-guide { display: none; }
</style>`)
    .replace(
      splash,
      `<section id="startup-guide" aria-label="游戏玩法与加载进度">
  <h1>守望·永昌</h1>
  <p>守住灯火，在永昌堡撑过十六分钟。击败首领，即可迎来黎明。</p>
  <p>触屏用左侧摇杆走位，右侧按键攻击或冲刺。键盘用 WASD 移动。</p>
  <p>升级时从三张卡中选一张。灯油耗尽后，视野缩小，敌人加速。</p>
  <p>正在准备战场，加载完成后自动进入主菜单。</p>
  <progress id="status-progress" aria-label="战场加载进度"></progress>
</section>`,
    )
    .replace(visibility, "statusOverlay.dataset.mode = mode;");
}
