<a href="https://2026gamejam.osgame.org/"><img src="https://atompie.osgame.org/api/v1/promotions/9/revisions/14/image?file_id=2963" alt="2026 开源游戏开发大赛" width="100%" /></a>

# 《守望 · 永昌》 / Watch of Yongchang

![Dora SSR 1.10.2](https://img.shields.io/badge/Dora%20SSR-1.10.2-526D82?style=for-the-badge)
![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?style=for-the-badge)
[![代码许可 AGPL-3.0-or-later](https://img.shields.io/badge/License-AGPL--3.0--or--later-527A35?style=for-the-badge)](LICENSE)
[![原创资产 CC BY 4.0](https://img.shields.io/badge/Assets-CC%20BY%204.0-647B36?style=for-the-badge)](LICENSES/CC-BY-4.0.txt)

## 游戏介绍

《守望 · 永昌》是一款以明代沿海卫所文化为背景的 2D 割草生存 Roguelite，呼应本届赛题「守 · 望」：玩家扮演虚构守灯乡勇王陆，在永昌堡度过 16 分钟守夜，移动、自动或手动攻击、升级三选一、管理灯火风险，并击败敌兵与 Boss。

1386 年汤和序章与 1559 年王陆正篇分开叙事；选择页六张卡是王陆的守夜阵位，不是六名独立人物。七种兵器、十二种被动、双堡图鉴、龙灯清屏、局内军市与 RTS 式流场寻路构成本作核心玩法。

- 版本以根 [`.env`](.env) 的 `APP_VERSION` 和对应发行标签为准。
- 引擎：Godot `4.7.2-stable`；Dora SSR 兼容入口：`init.lua`
- 主场景：`res://scenes/main_menu.tscn`
- GitHub 主仓库：<https://github.com/xingwangzhe/watch-yongchang>
- AtomGit 镜像仓库：<https://atomgit.com/xingwangzhe/watch-yongchang>
- 在线版：<https://2026shouwang.needhelp.icu>
- 原子派作品：<https://atompie.osgame.org/assets/1082>

## OSGAME 2026 评审版本

`v1.18.19` 修正王陆六个阵位的待机、移动和攻击切换。藤牌、龙灯和旗令更新完整步行帧，火铳恢复端铳开火；副武器不再误播本阵位武器动作。新版「非常简单」沿用旧「困难」的数值和刷怪节奏，「简单」成为默认档，已有难度设置不覆盖。

Dora SSR 评审：从 AtomGit 导入本仓库，运行根目录 `init.lua`；从普通 Godot 编辑器运行则打开 `game/project.godot`。安卓与 KTR 掌机请从 AtomGit 的同版本发行页下载相应 APK。

## 操作说明

**Windows 10 / 11 启动**：从 GitHub 或 AtomGit 发行版下载对应平台的 `.zip` 压缩包，完整解压到任意空目录，双击其中的可执行文件启动。正常退出：在主菜单选择「结束游戏」或按 `Esc` 返回后退出；战斗内按 `Esc` 暂停并选择退出。

| 动作 | 按键、按钮或手势 |
|---|---|
| 移动 | `WASD` / 方向键；手柄左摇杆或十字键 |
| 持续攻击 | 鼠标左键长按；手柄 `A` |
| 开关自动攻击 | `X`；手柄 `Back` |
| 冲刺 | `Space`；手柄 `B` |
| 选择升级 / 军市购买 | `1` / `2` / `3` |
| 双堡图鉴 | `C`；手柄 `Y` |
| 暂停 / 返回 | `Esc`；手柄 `Start` |
| 手机与掌机 | 屏幕触屏摇杆与动作键，连接手柄时默认隐藏触屏键 |

首次进入会显示操作、文化背景与游戏系统三页教程，可从主菜单或暂停菜单重播；连接手柄时触屏摇杆与动作键默认隐藏，设置页可关闭自动隐藏。

## 开源协议

| 范围 | 适用许可 | 署名 |
|---|---|---|
| 项目原创代码（GDScript、构建工具、Dora 入口） | [AGPL-3.0-or-later](LICENSE) | xingwangzhe；修改版或网络交互须按 AGPL 提供对应源码 |
| 团队原创非代码资产（像素图集、UI、文案与实机截图 `.dora/banner.png`） | [CC BY 4.0](LICENSES/CC-BY-4.0.txt) | xingwangzhe；转载须署名、链接许可并注明修改 |
| 字体 LXGW WenKai / 霞鹜文楷 | [SIL OFL 1.1](LICENSES/OFL-1.1-LXGW-WenKai.txt) | Copyright 2021-2026 LXGW；Copyright 2020 The Klee Project Authors；保留字体名霞鹜、霞鶩、落霞孤鹜、落霞孤鶩、LXGW |
| 第三方内容 | 保留原许可 | 逐项见「第三方素材与组件」及 `素材授权清单.csv` |

代码许可采用 AGPL-3.0-or-later；赛事 Dora 开源社区奖的徽标规则要求 AGPL-3.0-only，若申报该奖须先完成许可范围变更，不得以本徽标替代。

## 第三方素材与组件

**第三方素材使用比例**：按已登记的随包文件数估算，原生包约 `136 / 221`，Godot Web 包约 `139 / 224`，均约 62%。第三方来源含 game-icons.net 图标 98 枚、音频 21 条、jeff_fx 特效 16 张和霞鹜文楷。核心人物、地图、玩法与代码为项目原创或 AI 生成后人工整理。本作未申报最佳视听奖。

| 素材或组件 | 作者与来源 | 许可与授权依据 | 使用位置及修改 |
|---|---|---|---|
| Godot Engine | [Godot contributors](https://godotengine.org/) | MIT | 游戏引擎，锁定 4.7.2-stable |
| Dora SSR | [IppClub / Dora SSR](https://atomgit.com/IppClub/Dora-SSR) | MIT | 兼容入口 `init.lua`，需单独安装引擎 |
| GUT 9.7.1 | [Bitwes 与贡献者](https://github.com/bitwes/Gut) | MIT | 仅测试，不进入发行包 |
| Pixel Art Studio | [Gamezxz](https://github.com/Gamezxz/pixel-art-studio) | MIT | 开发期像素工具，不进入发行包 |
| CodeGraph | 开源社区 | 依上游许可 | 开发期代码索引，索引库不进仓库 |
| game-icons.net SVG | [game-icons.net](https://game-icons.net/) | CC BY 3.0 | 武器、卡牌与 UI 图标；逐项来源见 `素材授权清单.csv` |
| LXGW WenKai / 霞鹜文楷 | [LXGW v1.530](https://github.com/lxgw/LxgwWenKai/releases/tag/v1.530) | [SIL OFL 1.1](LICENSES/OFL-1.1-LXGW-WenKai.txt) | 全局字体。Linux、Windows、macOS、Android 使用上游原版完整 TTF。Godot Web 使用 4 个按界面字符切分的 WOFF。 |
| Samurai Nights | Maik Hoffmann (Majadroid) | CC BY 4.0 | 主菜单 / 选择页 BGM，MP3 转 OGG |
| Views From Atop the Jade Kings Throne | Hitctrl | CC BY 3.0 | 关于页 BGM，原始 OGG |
| Hard Battle 1 | MintoDog | CC0 1.0 | 正篇战斗 BGM，原始 OGG |
| OpenGameArt 与 Kenney 音效 | 逐项见 [`LICENSES.md`](game/assets/audio/LICENSES.md) | CC0 1.0 | 18 条运行时 SFX；截短、响度归一化与 OGG 转码 |
| Jeff-FX-forge 1.1 | Jeff Studio | 代码 MIT；特效 CC0 1.0 | 战斗特效图集，帧矩形与锚点接入项目数据 |
| golden-ui / Free UI Asset Pack 1 | buch / ctatz | CC0 1.0 | 面板裁切与符号染色 |
| godot-tilemap-mastery Skill | bgrenat | LGPL-3.0 | 开发期地图分层参考，不进入发行版 |

逐文件来源、作者、许可、修改说明与是否随包分发见 [`素材授权清单.csv`](素材授权清单.csv)、[`credits.json`](game/data/credits.json)、[`docs/asset-index.md`](docs/asset-index.md) 与 [`game/assets/audio/LICENSES.md`](game/assets/audio/LICENSES.md)。

## AIGC 声明

本项目使用生成式 AI 辅助开发；不填写无法核验的「AI率」百分比，也不对纯模型输出主张超出法律允许范围的排他权利。

| 工具或模型 | 生成或辅助的内容 | 人工修改与核对 |
|---|---|---|
| OpenAI Codex / WorkBuddy 会话助手 | GDScript 实现、数据表、GUT 用例、构建与部署文档、双语文本草稿 | 作者确定架构与玩法，逐项审查代码、运行测试、验收界面 |
| OpenAI ImageGen | 完整人物与地图分类图集、俯视建筑/箭塔/河岸图、UI 图标 | 逐帧筛选；Pillow 只按整格裁切、统一锚点、去底与压缩；不拆身体部件 |
| Google Gemini（网页会话） | 王陆龙灯位与四阵位、倭寇旗手与倭将完整人物图集 | canvas 取图；色键去底、连通域清理、脚底锚点统一；逐帧核对服饰与持物 |
| WorkBuddy ImageGen / Pixel Art Studio / Pillow | 位图 UI、程序化像素图集与瓦片 | 作者定画布、调色板、帧数；看图自检后改 `build.py`，不手改导出 PNG |
| CodeGraph / ffmpeg / ffprobe / tesseract / trafilatura / pdftotext | 代码索引、媒体检查、文化资料本地文本化 | 作者确定参数与验收标准；原始调研资料不分发 |
| 生成式语音实验 | 历史本地实验，未分发 | 输出权利未核实，18 个 OGG 已移除；剧情改双语定时字幕 |

完整逐项披露见 [`AI使用与素材声明.md`](AI使用与素材声明.md)。

## 快速运行

### Godot 工程

```bash
# Linux / macOS
./game/launch.sh

# Windows
game\launch.bat
```

直接打开工程时，工程根目录为 `game/`，主场景为 `res://scenes/main_menu.tscn`。启动器支持 Vulkan / OpenGL 选择，不可用时回退 OpenGL Compatibility。

根 `.env` 是 `APP_VERSION`、`GODOT_VERSION`、名称、作者、仓库、Web 地址、图标与 Cloudflare Pages 项目的唯一版本源：

```bash
bun run env:sync
bun run verify:env
```

`env:sync` 写入 `game/.godot-version`、`game/project.godot`、`game/export_presets.cfg` 与 `game/data/project_meta.json`；关于页从生成元数据读取版本、作者与链接。

### Web

在线版：<https://2026shouwang.needhelp.icu>

Web 构建采用单线程导出，无需 COOP/COEP 响应头。发行流程将 WASM 和 PCK 拆成带内容哈希的分片。页面并发下载分片，按清单顺序流式读取并校验每片长度。浏览器可在下载期间编译 WASM。

## Dora SSR 导入

仓库根目录的 `init.lua` 是唯一的 Dora 启动入口；`dora/build.py` 将同一个文件放在 ZIP 根目录。`.dora/repo.json` 保存中英文标题与简介，`.dora/banner.png` 为实机封面。

```bash
python3 dora/build.py --check
python3 dora/build.py
```

产物为 `artifacts/watch-yongchang-dora.zip`，结构为：

```text
watch-yongchang-dora.zip
├── init.lua
├── watch-yongchang/
│   └── project.godot
├── DORA.md
├── LICENSE
├── NOTICE
├── LICENSES/CC-BY-4.0.txt
├── LICENSES/OFL-1.1-LXGW-WenKai.txt
├── AI使用与素材声明.md
└── 素材授权清单.csv
```

在 Dora SSR Web IDE 导入该 ZIP，确认 `init.lua` 与 `watch-yongchang/` 同级；运行后等待日志出现 `[Dora] Godot project ready`。出现 `Godot error:` 时以 Dora 日志与 `game.lastError` 为准。Go Mode 可选择「本地 → + 新建 → 导入游戏包」。

2026-12-01 已在本机 Dora SSR 1.10.2.7（AppImage）用 CLI 实测：`cli run -p <解压目录> --entry init.lua` 启动成功，日志出现 `[Dora] Godot project ready`，`agent preview` 的 2 秒抓帧显示主菜单正常。输入链路、音频、存档、性能与其他平台仍需在目标环境验收；Dora 不参与 GitHub Release 发布路径。完整说明见 [`DORA.md`](DORA.md)。

## 测试与构建

```bash
# GUT 单元测试
"$GDA_GODOT" --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit

# 环境检查
bun run verify:env

# Dora 手册静态检查
python3 dora/build.py --check
```

`v1.18.12` 的 Linux GUT 本地基线为 `358 tests / 358 passed / 243298 asserts`。发布包的核验结果随发行版构建报告提供。

每次 `push` 与 PR 运行 Quality Guards、Godot Verify；推送 `v*.*.*` 标签触发 Release：校验标签与 `.env` 版本一致，发布桌面/Web/Android/源码资产与构建报告，部署 Web 到 Cloudflare Pages 与 EdgeOne Pages，并以不覆盖既有 Tag 的方式镜像源码与标签到 AtomGit。

## 仓库结构

```text
game/           Godot 工程、运行资产、测试与导出预设
design/         游戏设计文档
docs/           文化资料、部署说明、手册笔记与开发者日志
pixel-art/      像素素材构建脚本与导出
assets/         原始音频与字体源
dora/           Dora SSR 适配入口与构建器
LICENSES/       第三方许可全文
init.lua        赛事手册要求的 Dora 根目录入口
.dora/          Dora 项目配置与实机封面
skills/         项目内 Agent Skills
```

导出包、截图、日志、演示视频、测试产物、授权未明的原始研究资料和一次性脚本由 `.gitignore` 排除。

## 公开仓库范围

按 2026 OSGJ 开源奖要求，本仓库公开可运行工程、构建说明、授权材料与可复核的文化索引。公开树保留 `game/`、`pixel-art/`、`assets/`、`dora/`、`docs/`、`design/`、`.github/`、根目录许可、授权清单、`README.md` 与 `DORA.md`。根 `.env` 为公开构建配置与唯一版本源，不含密钥。

只在本地保留：开发助手工作区与会话记忆、设计过程稿与数值表、赛事解密载荷与密钥、授权未明的第三方原始语料、导出包、截图、日志与演示视频。`.codegraph/` 为本地索引缓存，同样不进入仓库。

## 文档

- [游戏设计文档](design/游戏设计文档-GDD.md)
- [Godot 工程说明](game/README.md)
- [Dora SSR 适配说明](DORA.md)
- [赛事手册逐章笔记](docs/2026osgj-manual-notes.md)
- [音美素材与代码索引](docs/asset-index.md)
- [AI 使用与素材声明](AI使用与素材声明.md)
- [素材授权清单](素材授权清单.csv)
- [完整署名数据](game/data/credits.json)
- [文化来源](docs/文化来源.md)
- [开发者日志 01：核心玩法与文化](docs/开发者日志-01-核心玩法与文化.md)
- [开发者日志 02：战斗表现与操作手感](docs/开发者日志-02-战斗表现与操作手感.md)
- [开发者日志 03：音频确权与 Dora 发布](docs/开发者日志-03-音频确权与Dora发布.md)

作者：xingwangzhe · <xingwangzhe@outlook.com>
