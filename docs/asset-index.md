# 音美素材与代码索引（2026-12-01 重建）

本文件是《守望 · 永昌》提交评审时的可核验索引：代码侧由 `codegraph` 全量重建，
音美素材侧从 `game/data/credits.json` 与 `素材授权清单.csv` 逐项提取。
生成时间是 2026-12-01（北京时间）；版本源为根 `.env` 的 `APP_VERSION=1.17.1`。

## 1. 代码索引（codegraph）

在项目根目录执行 `codegraph index` 全量重建后的结果：

| 指标 | 值 |
|---|---|
| 索引文件 | 67 |
| 符号节点 | 1,541 |
| 关系边 | 5,024 |
| 语言分布 | Python 30、TypeScript 29、YAML 5、Lua 2、JavaScript 1 |
| 节点类型 | function 450、variable 320、constant 311、import 230、method 104、file 62、property 41、type_alias 15、class 7、interface 1 |
| 状态 | `codegraph status` 报 `Index is up to date` |

**边界**：CodeGraph 不解析 GDScript 与 `.tscn`，其 67 个文件覆盖 `tools/`、`pixel-art/`、`dora/`、
仓库根 `init.lua`、`.github/` 等构建、工具、适配与 CI 代码。运行时 GDScript / 场景使用 `rg`、`Read` 与 `gda` 检索，
不通过 codegraph 推断；索引不进入仓库（`.codegraph/` 已在 `.gitignore` 中）。

## 2. 运行时音频（21 个文件 = 3 支 BGM + 18 条 SFX）

| 类别 | 条目 | 作者 | 许可 |
|---|---|---|---|
| BGM | Samurai Nights | Maik Hoffmann (Majadroid) | CC BY 4.0 |
| BGM | Views From Atop the Jade Kings Throne | Hitctrl | CC BY 3.0 |
| BGM | Hard Battle 1 | MintoDog | CC0 1.0 |
| SFX | Kenney UI Audio | Kenney | CC0 1.0 |
| SFX | Kenney Impact Sounds | Kenney | CC0 1.0 |
| SFX | Battle Sound Effects: Bow | ogrebane | CC0 1.0 |
| SFX | 3 Melee Sounds | remaxim | CC0 1.0 |
| SFX | RPG Audio: Chop | Kenney | CC0 1.0 |
| SFX | Sound Pack 01 | wobbleboxx | CC0 1.0 |

逐文件来源、修改说明与许可见 `game/assets/audio/LICENSES.md` 与 `game/data/credits.json` 的
`music` / `sfx` 区块。`sfx_merge`、`sfx_spawn` 被 `export_presets.cfg` 排除，不随包分发。
18 个历史生成语音 OGG 因输出权利未核实已移除，剧情使用双语定时字幕。

## 3. 运行时美术（199 个图像文件）

`credits.json` 的 `art` 区块共 13 组、101 条路径登记；`icons` 区块 99 条；合计随包图像 199 个
（含图标展开与 UI 功能图）。许可构成：

| 来源 | 组数 | 许可 | 用途 |
|---|---:|---|---|
| OpenAI ImageGen（整人图集、俯视建筑/地形、箭塔贴图） | 4 | 原创非代码资产 CC BY 4.0 | 主角/友军/敌军/骑兵动作、地图分类图、建筑与箭塔 |
| Google Gemini 网页会话（龙灯位、四阵位、旗手与倭将） | 3 | 项目整理与后处理部分 CC BY 4.0 | 完整人物动作图集，逐格整人、不拆层 |
| 本项目程序化像素绘制（连弩、UI 皮肤、UI 图标、菜单背景、应用图标） | 5 | 原创非代码资产 CC BY 4.0 | 运行时视觉与图标 |
| 本项目原创 SVG | 1 | 原创非代码资产 CC BY 4.0 | HUD 状态图标 |
| jeff_fx 插件特效 | 1 | 插件代码 MIT、特效 CC0 1.0，集成保留署名 | 战斗特效图集 |
| game-icons.net | 98 | CC BY 3.0 | 武器、卡牌与 UI 图标，逐项署名 |
| 项目原创 HUD 图标 | 1 | CC BY 4.0 | 灯火等 HUD 标识 |

字体：LXGW WenKai / 霞鹜文楷，SIL OFL 1.1，运行时按字符串子集切分为 14 个 WOFF 分片；
保留字体名霞鹜、霞鶩、落霞孤鹜、落霞孤鶩、LXGW，许可全文见 `game/assets/fonts/OFL.txt`。

## 4. 随包与开发源边界

按 `game/export_presets.cfg` 的 `exclude_filter` 区分：

- 随包分发：234 个文件 = 音频 21 + 字体分片 14 + 图像 199，约 24 MB。
- 仅开发源：50 个 = UI 控件源 PNG 21、特效源 PNG 16、菜单与面板源 PNG 7、箭塔源 PNG 4、
  未启用的 2 条音效；另有受管源图与构建脚本只用于确定性重建。
- `素材授权清单.csv` 共 324 行，其中 `in_build` 为「是」或「已使用」的登记条目 215 行；
  该表按来源条目登记，与导出后按文件展开的 234 个文件口径不同，不是同一计数维度。

## 5. 索引的可复核入口

```bash
codegraph status                     # 代码索引状态
codegraph query "<symbol>"           # 代码符号检索
rg -n 'in_build|license' 素材授权清单.csv
python3 -m json.tool game/data/credits.json > /dev/null
```

AI 工具、用途、生成内容与人工修改的完整披露见根目录 `AI使用与素材声明.md`；
运行时逐项署名由 `game/data/credits.json` 驱动关于页滚幕。
