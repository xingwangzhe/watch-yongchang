# 《守望 · 永昌》 / Watch of Yongchang

一款以明代沿海卫所文化为背景的 2D 割草生存 Roguelite。

玩家扮演虚构守灯乡勇王陆，在永昌堡度过 16 分钟守夜：移动、自动或手动攻击、升级三选一、管理灯火风险，并击败敌兵与 Boss。作品参加 2026 OSGJ 开源游戏开发大赛。

- 当前版本：`1.15.0`
- 引擎：Godot `4.7.2-stable`
- 主场景：`res://scenes/main_menu.tscn`
- AtomGit：<https://atomgit.com/xingwangzhe/watch-yongchang>
- 在线版：<https://2026shouwang.needhelp.icu>
- 原子派作品：<https://atompie.osgame.org/assets/1082>
- 赛事：<https://2026gamejam.osgame.org/>

## 玩法

- 单局 16 分钟，自动攻击与手动攻击并存。
- 升级三选一，七种兵器、十二种被动与灯火风险收益。
- 王陆六种守夜阵位、三张地图、双堡图鉴与完整结算流程。
- 手机与掌机横屏使用紧凑 HUD、双列菜单、阵位格栅与滚动式长文本排版。
- 1386 年汤和序章与 1559 年王陆正篇分开叙事；选择页六张卡是阵位，不是六名独立人物。
- 箭塔连发/并发与塔内经验、外围奇遇、RTS 式流场寻路、敌兵与精英随机配装。

## 公开仓库范围

按 2026 OSGJ 开源奖要求，本仓库公开可运行工程、构建说明、授权材料与可复核的文化索引。

公开树保留：

- `game/`：Godot 工程、运行资产、测试与导出预设。
- `pixel-art/`、`assets/`、`dora/`、`docs/`、`design/`：可复现素材脚本、原始音频与字体源、Dora 适配、文化来源、部署说明与开发者日志、设计文档。
- `.github/`、根目录许可、授权清单、`README.md` 与 `DORA.md`。
- 根 `.env`：公开构建配置与唯一版本源，不含密钥。

只在本地保留，不进入公开仓库或源码包：开发助手工作区与会话记忆、设计过程稿与数值表、赛事解密载荷与密钥、授权未明的第三方原始语料、导出包、截图、日志与演示视频。新文件只有确认可再分发后才会显式加入公开树。公开文化来源见 [`docs/文化来源.md`](docs/文化来源.md)，游戏运行不依赖本地研究档案。

## 快速运行

### Godot 工程

```bash
# Linux / macOS
./game/launch.sh

# Windows
game\launch.bat
```

直接打开工程时，工程根目录为 `game/`，主场景为 `res://scenes/main_menu.tscn`。启动器支持 Vulkan / OpenGL 选择，不可用时回退 OpenGL Compatibility。

根 `.env` 是 `APP_VERSION`、`GODOT_VERSION`、名称、作者、仓库、Web 地址、图标与 Cloudflare Pages 项目的唯一版本源。修改后同步并校验生成文件：

```bash
bun run env:sync
bun run verify:env
```

`env:sync` 写入 `game/.godot-version`、`game/project.godot`、`game/export_presets.cfg` 与 `game/data/project_meta.json`；关于页从生成元数据读取版本、作者与链接。

### Web

在线版：<https://2026shouwang.needhelp.icu>

Web 构建为单线程导出，不要求 COOP/COEP 响应头。PCK 超过单文件 24 MB 上限时会拆分为多个分片；页面以 `GODOT_CONFIG.executable` 为 base path 初始化引擎，随后按清单重组分片并校验 SHA-256，预载 `index.pck` 后启动。CI 对生成的 `index.html` 有对应检查，防止该初始化回归。

## 操作

| 按键 | 功能 |
|---|---|
| `WASD` / 方向键 | 八向移动 |
| 鼠标左键长按 | 持续攻击 |
| `X` | 开关自动攻击 |
| `Space` | 灯影步冲刺 |
| `1` / `2` / `3` | 选择升级 |
| `Esc` | 暂停 |
| `C` | 双堡图鉴 |
| 手柄 | 左摇杆/十字键移动，A 攻击或确认，B 冲刺或返回，X 互动，Y 图鉴，Back 自动攻击，Start 暂停 |

首次进入会显示操作、文化背景与游戏系统三页教程，可从主菜单或暂停菜单重播。
连接手柄时，触屏摇杆与动作键默认隐藏；轻触屏幕可临时唤回，设置页可关闭自动隐藏。

## Dora SSR 导入

Dora 适配入口和静态构建器位于仓库根目录：

- `dora/init.lua`：Dora 入口，打包后位于源码包根目录。
- `dora/build.py`：源码包构建器。
- [`DORA.md`](DORA.md)：完整适配说明与官方参考。

### 1. 构建源码包

在仓库根目录执行：

```bash
python3 dora/build.py --check
python3 dora/build.py
```

产物：

```text
artifacts/watch-yongchang-dora.zip
```

包内结构为：

```text
watch-yongchang-dora.zip
├── init.lua
├── watch-yongchang/
│   └── project.godot
├── DORA.md
├── LICENSE
├── NOTICE
├── AI使用与素材声明.md
└── 素材授权清单.csv
```

### 2. 导入 Dora Web IDE

1. 打开 Dora SSR Web IDE。
2. 新建 Lua 项目。
3. 导入 `artifacts/watch-yongchang-dora.zip`。
4. 确认 `init.lua` 在项目根目录，且与 `watch-yongchang/` 同级。
5. 运行项目，等待日志出现 `[Dora] Godot project ready`。
6. 出现 `Godot error:` 时，以 Dora 日志和 `game.lastError` 为准。

### 3. 导入 Go Mode

1. 打开 Go Mode。
2. 选择「本地」→「+ 新建」→「导入游戏包」。
3. 选择 `artifacts/watch-yongchang-dora.zip`。
4. 点击「导入并游玩」。

### 4. 使用 Dora CLI

先启动 Dora SSR，并确认 Web IDE 可连接：

```bash
Dora cli status
```

解压源码包：

```bash
mkdir -p artifacts/dora-source
python3 -m zipfile -e artifacts/watch-yongchang-dora.zip artifacts/dora-source
```

运行：

```bash
Dora cli run -p "$PWD/artifacts/dora-source" --entry init.lua
```

停止：

```bash
Dora cli stop
```

### 5. Dora 运行依赖

Dora 适配使用 `Dora.GodotNode`。目标环境必须提供与平台、后端、ABI 匹配的 Godot 4 运行库；这些运行库不随本项目源码包分发。

当前只完成源码兼容、静态检查和包结构检查；真实 Dora 运行、输入、音频、存档与性能仍需在目标 Dora SSR 环境验收。Dora 不参与 GitHub Release 发布路径。

## 测试与构建

```bash
# GUT 单元测试
"$GDA_GODOT" --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit

# 环境检查
bun run verify:env

# Dora 静态检查
python3 dora/build.py --check
```

当前 GUT 基线：`289 tests / 289 passed / 237174 asserts`。

CI 与发版：

- 每次 `push` 与 PR 运行 Quality Guards、Godot Verify；GUT 作为单次质量门禁。
- Linux、Windows、macOS、Web 分别构建与 smoke；Web 额外校验分片 PCK 清单与引擎初始化参数。
- 推送 `v*.*.*` 标签触发 Release：校验标签与 `.env` 版本一致，发布桌面/Web/Android/源码资产与构建报告，部署 Web 到 Cloudflare Pages 与 EdgeOne Pages，并镜像源码与标签到 AtomGit。
- Dora 只做静态检查，不参与 GitHub Release 发布路径。

## 仓库结构

```text
game/           Godot 工程、运行资产、测试与导出预设
design/         游戏设计文档
docs/           文化资料、部署说明与开发者日志
pixel-art/      像素素材构建脚本与导出
assets/         原始音频与字体源
dora/           Dora SSR 适配入口与构建器
skills/         项目内 Agent Skills
```

导出包、截图、日志、演示视频、测试产物、授权未明的原始研究资料和一次性脚本由 `.gitignore` 排除。

## 第三方素材

本项目使用 Godot、GUT、Pixel Art Studio、Pillow、ffmpeg、OpenGameArt 音频、game-icons.net 图标、LXGW WenKai 字体及 Dora SSR 参考接口。

- 第三方内容保留原许可，逐项来源见 [`素材授权清单.csv`](素材授权清单.csv)。
- 运行时署名见 [`credits.json`](game/data/credits.json)、[`NOTICE`](NOTICE) 与 [`LICENSES.md`](game/assets/audio/LICENSES.md)。
- 字体使用 SIL OFL 1.1；第三方音频与图标保留 CC0、CC BY 等原始许可。

## AI 使用声明

本项目不填写无法核验的“AI率”百分比。AI 参与按工具、用途、生成内容和人工修改逐项披露。

AI 用于代码与文档起草、测试辅助、数据整理、图像后处理和条件性位图 UI 生成。作者负责玩法方向、架构、视觉验收、文化边界、数值取舍、发布检查与最终责任。

- 完整工具与用途见 [`AI使用与素材声明.md`](AI使用与素材声明.md)。
- 正式人物图集按完整帧裁切，不做身体部件、武器、马匹图层拼装。
- MOSS-TTS-Nano 生成语音输出权利未核实，18 个 OGG 已移除；剧情保留双语字幕回退。
- 未把未授权网络图片、商业素材或权利未核实的生成语音放入发行包。

## 许可

- 项目代码：AGPL-3.0-or-later，见 [`LICENSE`](LICENSE)。
- 原创非代码资产：CC BY 4.0，见 [`LICENSE-CC-BY-4.0.txt`](LICENSE-CC-BY-4.0.txt)。
- 特定原创音频：CC0 1.0 或 CC BY 4.0，逐项见 [`LICENSES.md`](game/assets/audio/LICENSES.md)。
- 第三方内容：保留原许可。
- 字体：LXGW WenKai / 霞鹜文楷，SIL OFL 1.1，见 [`OFL.txt`](game/assets/fonts/OFL.txt)。

## 文档

- [游戏设计文档](design/游戏设计文档-GDD.md)
- [Godot 工程说明](game/README.md)
- [Dora SSR 适配说明](DORA.md)
- [AI 使用与素材声明](AI使用与素材声明.md)
- [素材授权清单](素材授权清单.csv)
- [完整署名数据](game/data/credits.json)
- [文化来源](docs/文化来源.md)
- [开发者日志 01：核心玩法与文化](docs/开发者日志-01-核心玩法与文化.md)
- [开发者日志 02：战斗表现与操作手感](docs/开发者日志-02-战斗表现与操作手感.md)
- [开发者日志 03：音频确权与 Dora 发布](docs/开发者日志-03-音频确权与Dora发布.md)

作者：xingwangzhe · <xingwangzhe@outlook.com>
