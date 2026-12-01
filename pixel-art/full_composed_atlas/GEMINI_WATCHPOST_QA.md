# Gemini 王陆六阵位原图 QA

日期：2026-12-01

## 状态

这六张图是 Gemini 页面生成的原始概念稿，不是可直接入库的运行时图集。
早期版本没有修改运行时；2026-12-01 午间已把通过 QA 的龙灯位 8×3 图集接入
`game/assets/units/full_sheets/amei_dragon.webp`，并同步更新 `manifest.json`、
`credits.json`、`素材授权清单.csv`、`characters.json` 与本文。未修改任何 `.gd`
代码。同轮还把修复后的远射位攻击行接入 `agong_ranged.webp`，并把旗令位
8 帧长枪前刺接入 `aqi_banner.webp` 第 2 行；同日随后又把藤牌位第 1 行
替换为独立的 8 帧盾撞腰刀横斩，运行时为 `ashi_watchpost.webp`。两套攻击行
均按各自单格或上一段完整人物参考图约束人物、服装、武器和画风。

文件来自 Gemini 页面内 canvas 转 PNG，经原始 blob 的 `img.naturalWidth ×
img.naturalHeight` 画布提取，再由本机 Bun 写盘。未使用浏览器“下载完整尺寸的
图片”按钮，未触发系统文件管理器或下载管理器。

## 文件

目录：`pixel-art/full_composed_atlas/source/gemini_watchposts/`

### 当前运行时图集 SHA-256

| 文件 | SHA-256 |
| --- | --- |
| `player_actions.webp` | `181e71f4539505dd549854495edb25ccadc26c101ba0dc60726f6252cf69a86a` |
| `wanglu_watchposts.webp` | `3ca07f7f58efc9c2a2e75698cc9b82c83da43e9e2a946b3a8400628b77b7b298` |
| `amei_dragon.webp` | `84c1a9a45915a5647731543907b8d6800dbaad0d98e79458cff1e428d2b02b3f` |
| `ashi_watchpost.webp` | `bff1728d690c70b627f499770ac3be9a5084cfc3598dc3ec871dba1258bb6e9d` |
| `achong_hand_cannon.webp` | `ed191ba21692d53e81c470cfa9e92574540c5a71b83a9f10a82c5093bc330ff9` |
| `agong_ranged.webp` | `63ffa0d336dfd87b061ce0d241b87e8ee215b9a919d44ed8b507d43b64078542` |
| `aqi_banner.webp` | `7f69efdf9a323503965c732555e065034a5377143c64419227c92750c2483e90` |

| 文件 | 尺寸 | SHA-256 |
| --- | --- | --- |
| `01_wanglu_balanced.png` | 1584×672 RGBA | `79afef6bbbd8ba0c58ec865fb28b297a65f26ab80e692efc15d41e205f82b8bc` |
| `02_wanglu_dragon_lantern.png` | 1584×672 RGBA | `9a27b9e2148465bc5c0a2162f733bb0d1edba34f484ff5cfbccf53cfab7f52eb` |
| `03_wanglu_rattan_shield.png` | 1584×672 RGBA | `6c84287f0544ee59454f563bade5462f4a204fa0054a5fcf0c247c6abe2836c6` |
| `04_wanglu_hand_cannon.png` | 1584×672 RGBA | `c137b81bde62185cc285ca4082d09a6158eb9e6478dc1039650117832eac2eb4` |
| `05_wanglu_ranged.png` | 1584×672 RGBA | `0e5aa6bfbf744afe267bd1a612e0e4ac95aeabb1df74507505020df2aaf6b339` |
| `06_wanglu_banner.png` | 1584×672 RGBA | `f901526c1b091a48b489ce8db2a34fd5325e6178ac81708b6b58c0769a60b186` |

目标规格是 `2048×768`，8 列 × 3 行，单格最终为 128×128。当前文件实际单格
约为 `198×224`，因此也不能按目标图集的固定 UV 直接裁切。

## 逐张问题

| 文件 | QA 结论 | 阻断入库的问题 |
| --- | --- | --- |
| `01_wanglu_balanced.png` | 不能直接入库 | 攻击行刀身横跨相邻格；部分帧脚底贴格底，边界不干净。 |
| `02_wanglu_dragon_lantern.png` | 不能直接入库 | 龙灯和龙首多次越格、顶部截断；攻击行持物越格并贴底。 |
| `03_wanglu_rattan_shield.png` | 不能直接入库 | 攻击行武器越格；第三行全部脚底贴底；部分帧胸甲和装束不一致。 |
| `04_wanglu_hand_cannon.png` | 不能直接入库 | 背景不是纯 `#FF00FF`；四角采样曾得到约 `RGBA(229,105,251,255)`；逐格检测均触边，色键不能稳定使用。 |
| `05_wanglu_ranged.png` | 不能直接入库 | 攻击行弓身越格；第二戒备行部分帧弓消失，装备不连续。 |
| `06_wanglu_banner.png` | 不能直接入库 | 第一行脚底全部贴底；第二攻击行长枪向左右大量越格；第三行部分帧长枪消失。 |

## 2026-12-01 参考图重试

已从 `wanglu_watchposts.webp` 第 2 格裁出龙灯位单格参考图，并把它作为唯一
人物身份来源重新生成。参考图和六阵位单格副本保存在
`source/gemini_watchposts/refs/`。用户明确要求不得改画风、不得换人物形象。

| 文件 | 尺寸 | 结论 | QA |
| --- | --- | --- | --- |
| `07_wanglu_dragon_lantern_walk.png` | 597 B | 坏文件 | 实际是 ASCII 文本，不是 PNG。 |
| `07a_wanglu_dragon_lantern_walk.png` | 1696×624 | 废弃 | 实际 10×3，不是 8 列。 |
| `07b_wanglu_dragon_lantern_walk.png` | 1696×624 | 废弃 | 同上。 |
| `08_wanglu_dragon_lantern_walk_8frames.png` | 2928×352 | 废弃 | 8 格，但长须、单灯笼、粉白渐变，人物不一致。 |
| `09_wanglu_dragon_lantern_walk_refmatch.png` | 2928×352 | 仅参考 | 白布头、短须、双灯笼已对上；多帧贴边，龙首和布带被裁。 |
| `10_wanglu_dragon_lantern_walk_margin.png` | 2928×352 | 废弃 | 出现灰紫色块，背景不合格。 |
| `11_wanglu_dragon_walk_single.png` | 1024×1024 | 废弃 | 单帧人物可辨，但腿被拉长，偏离参考 Q 版比例。 |
| `12_wanglu_dragon_walk_proportion.png` | 1024×1024 | 废弃 | 比例收紧指令未生效，仍偏瘦长。 |
| `13_wanglu_dragon_walk_4x2.png` | 1264×848 | 部分可用 | 上排 4 帧完整；下排左缘裁到龙尾。 |
| `14_wanglu_dragon_walk_frames5_8.png` | 2064×512 | 可用候选 | 4 帧完整，人物、双灯笼和脚底基线一致。 |

### 龙灯位行走候选

- `qa/wanglu_dragon_walk_8frames_candidate.png`：`1024×128`，8 格 × 128px。
- `qa/wanglu_dragon_walk_8frames_preview.png`：深色背景预览，便于检查透明边缘。
- 来源：`13` 上排 4 帧 + `14` 4 帧。逐格按内容包围盒缩放，脚底统一落在
  `y=120`，四周保留透明边。
- 通过项：白色布裹头、黑色发髻、短须、藏青袍、红腰带、米白裤、深棕靴、
  红金龙首、彩色纸鳞、木杆、两个红灯笼；8 帧完整，没有跨格。
- 未通过项：仍只有行走行，缺攻击行和收势行；还没有替换运行时图集。
- 候选 SHA-256：`82b11403d796a0200e3a311ba810dc8242691c3135845f27fb4e63cafdfaeac0`

参考图重试全程只通过页面 canvas 提取，没有点击“下载完整尺寸的图片”，
没有触发系统文件管理器或下载管理器，也没有关闭现有浏览器标签页。

### 2026-12-01 12:33 取图链路修正

- 本地 HTTP 接收端已废弃：Gemini CSP 会拦截页面 `fetch` 到
  `http://127.0.0.1`，不可作为稳定通道。
- 当前稳定链路：通过浏览器控制层对生成图执行
  `canvas.drawImage(img) → toDataURL("image/png")`，返回 PNG 数据，再由 Bun
  以 `fs.writeFile` 写盘。
- 已用龙灯位攻击第 5–8 帧复验：提取尺寸 `2064×512`，SHA-256 为
  `a48662afc5fff64cc46db40675ec532a694776884797175697c47409355edbfb`，
  与 `16_wanglu_dragon_attack_5_8.png` 完全一致。
- 参考图上传由 Playwright `filechooser` 接管后调用 `chooser.setFiles()`；
  不点击系统文件管理器，不触发下载按钮。

### 龙灯位攻击、收势与运行时接入

- `qa/wanglu_dragon_attack_8frames_clean.png`：攻击 8 帧。已逐格只保留主体
  连通域，清除第 6、7 帧从相邻格串入的龙首、火焰和极小残片。
- `qa/wanglu_dragon_recovery_1_4_candidate.png`：收势前 4 帧；白布裹头、
  短须、藏青袍、红腰带、米白裤、深棕靴和两个红灯笼均连续。
- 第三行暂由这 4 帧收势循环铺满 8 格；Gemini 额度重置后应替换为后 4 帧
  独立戒备动作，当前不影响运行时，因为代码只读取第 0 行走行和第 1 攻击行。
- 正式运行时图集：`game/assets/units/full_sheets/amei_dragon.webp`，
  `1024×384`，8 列 × 3 行，每格 `128×128`，RGBA 无损 WebP。
- `game/data/characters.json` 的 `amei` 已改为读取该图集：
  `sprite_rows=3`、`sprite_row=0`、`attack_rows=3`、`attack_row=1`，
  战斗 tint 改为 `#ffffff`，避免再次偏色。
- 运行时 SHA-256：`84c1a9a45915a5647731543907b8d6800dbaad0d98e79458cff1e428d2b02b3f`。
- 源图 `source/gemini_watchposts/17_wanglu_dragon_recovery_1_4.png` 已补入
  `manifest.json`，SHA-256 为
  `6673b1aa1f0f6e5616f9aef7a6f3f903d281d03dbfaa0657eab2d8c075e7a712`。
- 第三行当前仍是 4 帧循环，`manifest.json` 记录 24 帧总布局；截图预览已改为
  `qa/amei_dragon_atlas_2x_preview.png` 的真实 `2048×768` 三行视图。

### 远射位攻击行修复

原始 `05_wanglu_ranged.png` 的攻击行在第 5 帧丢失角弓，第 6 帧左缘带有
上一帧箭矢残片，不能直接视为装备连续。已用同一候选第 6 帧的同姿态持弓区域
修复第 5 帧，并清除第 6 帧左缘残片、第 5 帧右缘分离箭矢。

- 候选：`qa/agong_ranged_candidate_v2_repaired.webp`，`1024×384`，8×3，
  每格 `128×128`，RGBA 无损 WebP。
- 候选 SHA-256：`63ffa0d336dfd87b061ce0d241b87e8ee215b9a919d44ed8b507d43b64078542`。
- 预览：`qa/agong_ranged_candidate_v2_repaired_preview.png`。
- 运行时：`game/assets/units/full_sheets/agong_ranged.webp`，同一 SHA-256。
- 视觉验收：白色布裹头、黑色发髻、短须、藏青袍、红腰带、米白裤、深棕靴、
  背部箭囊、右腰葫芦和同一把角弓均连续；第 5/6 帧持弓不消失，脚底基线一致，
  无跨格武器、无额外角色、无分离箭矢。

### 旗令位长枪攻击行接入

旗令位原先三行都复用同一行走条，虽保留长枪、红缨与蓝白令旗，但没有真实前刺。
本轮改用两条 Gemini `4×1` 横条合成运行时第 2 行：

- 第一段：`source/gemini_watchposts/18_aqi_attack_01_04.png`，
  `2064×512`，SHA-256 `4754c1ac6d3c996abb7f62c7b6a14d989c2a56a355a083e1a8f885a6fb877b8a`。
- 第二段：`source/gemini_watchposts/19_aqi_attack_05_08.png`，
  `2064×512`，SHA-256 `1826fcdff6c10bb6ba5fd9303028f8a9cf887a3ad99c23ab1439a8065c4ef5eb`。
- 合成记录：`qa/aqi_attack_row_candidate.json`；
  预览：`qa/aqi_attack_row_candidate_preview.png`。
- 运行时：`game/assets/units/full_sheets/aqi_banner.webp`，`1024×384`，
  8 列 × 3 行，每格 `128×128`，无损 WebP。
- 运行时 SHA-256：`7f69efdf9a323503965c732555e065034a5377143c64419227c92750c2483e90`。

最终 8 帧顺序：竖直戒备、压低枪头蓄力、上步前刺、完整刺出、完整刺出停顿、
抽枪、退步抽枪、回到竖直戒备。第一段第 4 帧在冲刺时丢失蓝白旗面，已废弃；
因此用第二段第 1 帧的完整刺出姿态重复一次作为停顿帧。运行时仍保持
`attack_row=2`，未改 `.gd` 代码。

视觉验收：8 帧都只有一根长枪；银白枪尖、红缨、蓝白波纹令旗始终同杆并靠近
枪尖；白布裹头、黑色发髻、短青黑胡须、藏青交领宽袍、红腰带、米白灯笼裤、
深棕布靴连续。每帧连通域完整，脚底统一在 `y=124` 基线，8 个包围盒均在
`128×128` 格内，无跨格残片；第 0、1 行与接入前逐像素一致。

明确废弃的 Gemini 输出：

- `qa/rejected/aqi_attack_8f_double_pole_20261201.png`：
  第一版 8 帧出现独立旗杆与第二支枪，冲刺帧丢旗，上下两行动作重复。
- `qa/rejected/aqi_attack_8f_broken_cells_20261201.png`：
  要求删除第二根杆后，模型把人物某些格删空或跨格切断，出现漂浮枪。
- `qa/rejected/aqi_attack_4f_flag_at_butt_20261201.png`：
  4 帧版前刺有旗，但第 2、4 帧旗面跑到枪尾，第 3 帧丢旗；后续已用最小修改
  把旗面移回枪尖下方。

### 藤牌位盾撞腰刀攻击行接入

藤牌位原先第 1、2 行都是甲盾戒备。本轮以第一段生成图的完整 4 帧作为人物、
服装、武器和画风唯一参考，继续生成后 4 帧，并把两段合成为运行时第 1 行：

- 第一段：`source/gemini_watchposts/20_ashi_attack_01_04.png`，
  `2064×512`，SHA-256
  `9d769b4a63d4230c9d133e772c899888feaab6b41cbe415f2bee4777e59db7a3`。
- 第二段：`source/gemini_watchposts/21_ashi_attack_05_08.png`，
  `2064×512`，SHA-256
  `5ed842b9ab18982c5d87e7354b1b50412c861fe0f5f39ad5b09ae588d80e7a0d`。
- 合成记录：`qa/ashi_attack_row_candidate.json`；
  预览：`qa/ashi_attack_row_candidate_preview.png`。
- 运行时：`game/assets/units/full_sheets/ashi_watchpost.webp`，`1024×384`，
  8 列 × 3 行，每格 `128×128`，无损 WebP。
- 运行时 SHA-256：
  `bff1728d690c70b627f499770ac3be9a5084cfc3598dc3ec871dba1258bb6e9d`。

最终 8 帧顺序：甲盾戒备、举盾、盾撞、盾推到最前并停顿、继续压盾、右手腰刀
收至腰侧蓄力、跨身横斩、收势回甲盾戒备。生成图中的细黑格线已在组件提取前
清除；第一段和后一段各保留 4 个完整人物。

视觉验收：8 帧都只有一个主体连通域；白布裹头、黑色发髻、短青黑胡须、
棕褐皮札甲、藏青内袍、红腰带、米白灯笼裤、深棕布靴连续；圆木藤牌始终在
左臂，木纹与中心金属圆钉完整；腰刀始终在右手，刀柄、护手和刀身连续。
每帧脚底统一在 `y=124`，8 个运行时包围盒均在 `128×128` 格内，未跨格。
第 0 行逐像素未变；第 2 行 alpha 与可见像素未变，仅透明区域的隐藏 RGB
被无损 WebP 重编码归一化。本轮两段生成图均直接采用，没有废弃输出。

### 新发现：`unit_attacks` 八行身份错配

逐行对照 `allies_walk`、`enemies_walk` 后确认，`unit_attacks` 的 8 行攻击图
都不是对应行走行的同一角色：

- `ally_spear`：红袍笠帽枪兵 vs 深蓝帽红缨枪兵；
- `ally_shield`：浅衣龙纹椭圆盾 vs 棕衣圆木盾乡兵；
- `ally_archer`：红袍笠帽弓手 vs 深蓝帽弓手；
- `ally_banner`：黄衣黄旗 vs 深蓝衣红旗；
- `enemy_ronin`：笠帽长发蓝袍 vs 光头髻深色甲浪人；
- `enemy_shield`：白头巾浅衣龙纹盾 vs 长发深肤圆盾武士；
- `enemy_gunner`：白头巾蓝袍鸟铳手 vs 斗笠破损衣火枪倭；
- `enemy_archer`：白头巾蓝袍弓手 vs 赤裸上身头带弓手。

因此这些攻击行不能直接接入。已把可数据修复的盟友攻击暂指向同一完整人物
行走行，避免攻击时突然换脸换装；攻击动作本身仍待逐角色生成。鸟铳手暂用
`unit_attacks` 行 6 的同一鸟铳身份行，戚家军客兵改为步战藤牌完整行，不再
显示骑兵。完整记录见 `MAPPING_AUDIT.csv`。

### 已跑验证

- 2026-12-01 复跑 `test_generated_character_sheets.gd`：4/4 通过，612 asserts。
- `test_shop_mercenary.gd`：7/7 通过。
- `test_runtime_battlefield.gd`：7/7 通过，含 1 个已知 GUT orphan UI 节点提示。
- 每次测试后已核对后台进程为 `clean`。

## 结论与下一步

- 原六张 `01`–`06` 和 `07`–`12` 仍只作参考稿，不作为正式运行时资产。
- 龙灯位已使用 `13` 上排、`14`、`15`、`16` 和收势前 4 帧拼成可运行
  `8×3` 图集并已接入；收势后 4 帧待额度恢复后替换第三行重复段。
- 旗令位第 2 行已由两条 `4×1` 前刺条补成独立 8 帧，运行时
  `attack_row=2` 不变；第一段第 4 帧因丢旗废弃，用第二段完整刺出帧作停顿。
- 藤牌位第 1 行已换成独立 8 帧盾撞腰刀横斩；早期掉甲、换袍的候选仍废弃，
  不得接入。
- `unit_attacks` 的 8 行均存在身份错配，不能按旧映射视为已完成；盟友攻击
  已暂回退到同一人物行走行，后续需按各自参考图重做 8 帧攻击。
- 六阵位提示词已修正：藤牌位不再写铁盔，远射位不再写侦察帽，旗令位不再写
  明帽和蓝札甲；统一使用各自单格参考图。详见
  `WATCHPOST_SPRITE_PROMPTS.md`。
- 新图必须通过：纯透明或纯净洋红背景、每格完整角色、武器不越格、脚底基线
  一致、24 帧身份和装备连续、128px 缩放下可辨认阵位。
- 只有 QA 通过并完成 `build.py`、运行时行映射、授权清单和 credits 登记后，
  才能进入 `game/assets/units/full_sheets/`。
