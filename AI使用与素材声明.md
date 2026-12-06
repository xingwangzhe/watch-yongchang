# 《守望 · 永昌》AI 使用与素材声明

| 项目 | 内容 |
|---|---|
| 作品 | 《守望 · 永昌》 / Watch of Yongchang |
| 作者 | xingwangzhe |
| 联系方式 | xingwangzhe@outlook.com |
| 版本 | 根 `.env` 的 `APP_VERSION` 与对应发行标签 |
| 声明更新 | 2026-12-03 |
| 赛事 | 2026 OSGJ 开源游戏开发大赛 |
| 主仓库 | [GitHub · xingwangzhe/watch-yongchang](https://github.com/xingwangzhe/watch-yongchang) |
| 镜像仓库 | [AtomGit · xingwangzhe/watch-yongchang](https://atomgit.com/xingwangzhe/watch-yongchang) |
| 代码许可 | AGPL-3.0-or-later |
| 原创非代码资产 | CC BY 4.0；明确标注的原创音频另可选 CC0 1.0 |
| 第三方内容 | 保留原许可，逐项署名 |

本声明按赛事手册「申报赛前已有代码、工具与素材；如实说明 AI 工具、用途、生成内容与人工修改」的要求编制。
逐文件来源、许可与是否随包分发以 [素材授权清单.csv](素材授权清单.csv)、
[game/data/credits.json](game/data/credits.json)、
[game/assets/audio/LICENSES.md](game/assets/audio/LICENSES.md) 与
[docs/asset-index.md](docs/asset-index.md) 为准。

## 核验速览

| 手册评审版本核验项 | 结论 | 证据 |
|---|---|---|
| 项目仓库 | 公开；GitHub 主仓库 + AtomGit 镜像仓库 | 第 1 节；仓库首页均无锁形图标 |
| 源码评审 / 运行包 | 完整 Godot 工程 + 四平台与 Web 发行版 | `game/`、Release 资产 |
| 锁定版本标识 | 以赛事提交页核验后锁定的提交与发行标签为准 | `.env`、`game/data/project_meta.json` |
| README 运行说明 | 启动、操作、构建、Dora 导入说明齐备 | `README.md`、`DORA.md` |
| 代码许可 | AGPL-3.0-or-later，英文原版全文 | `LICENSE`、`NOTICE` |
| 资产许可 | CC BY 4.0；第三方保留原许可 | `LICENSE-CC-BY-4.0.txt`、下文第 7、8 节 |
| 第三方素材与 AIGC 声明 | 本文件 + 逐项清单 + 运行时署名 | 第 3、4、6、7、10 节 |

- **第三方内容原则**：仅使用来源、作者、许可名称与链接可核验的开放许可内容；代码组件采用 MIT 等许可，
  字体采用 SIL OFL 1.1，音频与图标采用 CC0 / CC BY。未使用来源不明、仅限个人使用、禁止再分发、
  含 NC 或 ND 限制的素材，不存在需要组委会特别审核的许可例外。
- **署名与义务**：逐项列明来源、作者、许可名称及链接、使用范围与修改说明；运行时署名进入
  `credits.json` 与关于页滚幕，发行包随附许可全文。
- **AIGC 披露**：AI 工具、用途、生成内容与人工修改逐项列于第 3、4、5 节。本项目不填写无法核验的
  「AI率」百分比；不对纯模型输出主张超出法律允许范围的排他权利。
- **视听内容构成**：角色与地图图集、瓦片、程序化 UI 和 BGM/SFX 由项目原创或按开放许可取得并注明；
  第三方素材仅作为引擎、工具、字体、图标与部分音频组件，不构成核心玩法的复制来源。第三方素材比例
  以 `素材授权清单.csv` 的 `in_build` 与 `category` 字段复核，随包构成见 `docs/asset-index.md`。

## 1. 公开仓库与版本边界

- **主仓库（GitHub）**：<https://github.com/xingwangzhe/watch-yongchang>，承载源码、Issue、CI 与 Release，
  是开发主线与版本发布的权威来源。
- **镜像仓库（AtomGit）**：<https://atomgit.com/xingwangzhe/watch-yongchang>，用于赛事仓库核验与国内访问，
  内容由 Release 工作流从主仓库同步，包含同样的源码标签与发行版资产。
- 两处均为公开仓库。官网「01 仓库提交」按手册要求填写公开仓库地址或发行版链接；
  若提交后继续推送代码或重新发版，队长须回官网点「重新读取」并重新确认提交，以更新锁定的 Commit 标识。
- 手册明确禁止在锁定评审版本后强制推送、变基、删除重建分支/仓库或覆盖 Release Tag。
  本项目的发版以新版本号、新 Tag 的正常推送为原则；镜像同步不得使已锁定的旧版本不可读取。

## 2. 申报概要

1. **赛前已有内容**：没有赛前完成的游戏本体、私有游戏代码或换皮素材。项目于 2026-11-22 从空目录开始开发。
   Godot、GUT、Pixel Art Studio、Pillow、ffmpeg、OpenGameArt 音频与 game-icons.net 图标属于赛前已有的开源工具
   或第三方素材，按各自原许可使用，已在第 7 节逐项登记。
2. **原创范围**：玩法、数据结构、GDScript 代码、关卡与数值、CharacterForge 角色配方与烘焙代码、
   像素图集生成代码、UI 编排、文案与双语文本均由本项目制作。
3. **AI 参与**：AI 用于代码与文档起草、测试辅助、数据整理、图像后处理和条件性位图 UI 生成；
   最终方向、范围、视觉验收、文化边界、数值取舍与发布检查由作者完成。
4. **未使用内容**：没有把未授权网络图片、商业素材、他人角色图集、生成式音乐或
   未核实输出权利的生成语音放入发行包。

## 3. AI 工具与实际用途

| 工具 | 用途 | 生成或处理内容 | 人工介入 |
|---|---|---|---|
| OpenAI Codex / WorkBuddy 会话助手 | 编程、重构、测试与文档起草 | GDScript 实现、数据表结构、GUT 用例、构建与部署文档、双语文本草稿、HUD 状态图标原创 SVG 路径 | 作者确定玩法与架构，逐项审查代码、修正实现、运行测试并验收界面；不以模型输出替代人工确认 |
| WorkBuddy ImageGen | 位图 UI 素材 | UI 图标与面板底图；具体文件以 `素材授权清单.csv` 的生成工具字段为准 | 作者设计风格与提示词，筛掉不合格结果，去背、裁切、缩放并统一接入 UI |
| OpenAI ImageGen | 完整角色与地图分类图集 | 6 组完整人物图（含王陆六种守夜阵位的独立装备姿态）、地貌与环境图集、正俯视屋顶/箭塔/方向河岸图；原始输入和整格裁切哈希见 `pixel-art/full_composed_atlas/clean/manifest.json` 与 `pixel-art/overhead_buildings/manifest.json` | 作者筛选生成结果；Pillow 仅按整帧/整格边界裁切、统一锚点、去除洋红背景与孤立噪点并压缩；不拆分人体部件，不叠装身体、武器、马匹 |
| Google Gemini（Neon 高） | 王陆龙灯位战场动作参考生成 | 龙灯位行走与双手龙灯攻击条带；通过已登录网页会话生成，页面 canvas 直接取图，不使用下载按钮 | 作者提供单格参考图与动作提示；逐帧检查白布裹头、黑发髻、短须、藏青袍、红腰带、米白裤、深棕靴、红金龙首、彩色纸鳞、木杆与两个红灯笼；色键去底、保留主体连通域、剔除跨格残片、统一缩放与脚底锚点，再无损 WebP 组装 |
| Google Gemini（网页会话） | 王陆藤牌、火铳、远射与旗令位战场图集补充 | 四阵位 8 列 × 3 行完整人物图集；旗令位另由两条 4×1 前刺条补成第 3 行；全部通过已登录网页会话生成并由页面 canvas 直接取回 | 逐帧核对白布裹头、短须、袍服、持物和像素画风；色键去底、连通域清理、缩放与脚底锚点统一；火铳与远射位统一到 112px 高；旗令位枪尖、红缨与蓝白令旗全程同杆。藤牌位攻击暂用甲盾戒备，已在映射表标注待补 |
| Google Gemini（网页会话） | 倭寇旗手与倭将战场图集补充 | 两个独立 8 列 × 1 行完整人物图集：旗手持长枪和撕裂暗红军旗；倭将为刀疤脸、铁盔红缨、暗紫褐甲袍、破损披风与完整长戟 | 逐帧核对旗手发髻、头巾、破损衣装、长枪与残旗连续性，以及倭将魁梧体型、刀疤、铁盔红缨、披风和长戟月刃；色键去底、连通域清理、统一缩放与 124px 脚底锚点后无损 WebP 组装 |
| Pixel Art Studio（MIT） | 程序化像素美术工具链 | 角色、瓦片、主菜单夜景、光标与 UI 控件的确定性绘制脚本和导出图集 | 作者确定画布、调色板、轮廓、帧数与文化取向；每轮看图检查并修改 `build.py`，不手改导出的 PNG |
| Python / Pillow | 图像生成与图集烘焙 | CharacterForge 部件、待机/行走条、瓦片、UI 控件与验收合图 | 作者检查关节、握持、阵营隔离、帧连续性和实际 Godot 场景显示 |
| tesseract、trafilatura、pdftotext | 文化资料检索与文本化 | 仅用于地方史、汤和信俗与永昌堡资料的本地研究 | 作者核对人物、年代、地点与叙事边界；原始 PDF、OCR、缩略图和联系表不随仓库或发行版分发 |
| Bun / TypeScript、ffmpeg、ffprobe | 构建辅助与媒体检查 | JSON 数据校验、音频转码、响度/时长/帧数检查 | 作者确定转换参数与验收标准，逐项复核产物 |
| CodeGraph | 代码侧索引与检索 | 重建 `tools/`、`pixel-art/`、`dora/`、`.github/` 等代码的符号关系图，用于改动影响与检索 | 作者执行全量重建并核对状态；索引不进仓库；GDScript 与 `.tscn` 不在其覆盖范围，另用 `rg` / `gda` 检索 |
| 生成式语音实验 | 历史本地实验 | 未分发任何生成语音；运行时剧情使用双语定时字幕 | 输出权利未核实，18 个 OGG 已全部移除；模型权重与推理运行时不在发行包 |

AI 辅助不改变以下事实：项目代码与原创资产由作者选择、编排、修改和验收；
第三方素材保留原作者署名与原许可；AI 生成内容的权利状态按适用法律处理，
本项目不对纯模型输出主张超出法律允许范围的排他权利。

## 4. AI 相关产物逐项披露

### 4.1 图像与像素资产

- `game/assets/ui/`：位图 UI 图标与面板底图。ImageGen 产物经过人工筛选、去背、裁切与缩放；
  按钮、滑条、开关和滚动条另由 `pixel-art/ui_kit/build.py` 程序化绘制。
- `game/data/character_templates.json` 与角色 JSON：保留阵营与合法配装数据，供随机配装校验；
  它们不再驱动人物图层绘制。
- `game/assets/units/full_sheets/`：正式主角、友军、敌军、骑兵与攻击动作的完整人物多帧分类图。
  每格都含完整人物；骑兵每格含骑手与坐骑；攻击姿势包含人物和手持武器。运行时只裁切整帧，
  不做骨骼、身体部件、马匹或武器叠层。输入与切片映射见 `pixel-art/full_composed_atlas/clean/manifest.json`。
- `game/assets/units/full_sheets/amei_dragon.webp`：王陆龙灯位独立战场图集，8 列 × 3 行、每格 128×128；
  行走与攻击均为同一白布裹头、短青黑胡须、藏青袍王陆，红金龙首、彩色纸鳞、木杆和两个红灯笼全程连续。
  第三行收势暂用已生成的 4 帧循环，运行时另取收势行第 4 格作为独立待机。源图为 Gemini 网页生成，
  经页面 canvas 取回后由项目完成色键、连通域清理、缩放与锚点统一；未使用浏览器下载按钮，也未触发系统文件管理器。
- `game/assets/units/full_sheets/ashi_watchpost.webp`、`achong_hand_cannon.webp`、`agong_ranged.webp`、
  `aqi_banner.webp`：王陆藤牌、火铳、远射与旗令位独立战场图集，均 8 列 × 3 行、每格 128×128。
  四者均使用上传的单格或上一段完整人物参考图约束人物身份；火铳位已含行走、端铳攻击和装填回位，
  远射位已含行走和弓攻击（第 5 帧由同候选第 6 帧同姿态持弓修复，并清除分离箭矢与跨格残片），
  藤牌位已含行走、8 帧盾撞腰刀横斩和甲盾戒备（圆藤牌始终在左臂、腰刀始终在右手），
  旗令位已含行走和 8 帧长枪前刺（红缨与蓝白令旗全程同杆）。仍缺的整人行在
  `pixel-art/full_composed_atlas/MAPPING_AUDIT.csv` 标为 `reuse` 或 `missing`，不得当作已完成独立动作。
- 2026-12-06 阵位动画复核：藤牌、龙灯、旗令各使用一张 OpenAI ImageGen 大图生成 8 个完整人物步行帧，经人工逐帧核对后，用 `build.py --watchpost-motion` 去底、裁切、统一脚底锚点，再输出正式图集；旧攻击行保留。火铳位复核并恢复同一 Gemini 候选图的抬铳、击发和回位完整帧，未换人物或拆分部件。新源图与哈希列于图集清单，项目整理与后处理按 CC BY 4.0 发布。
- `game/assets/units/full_sheets/enemy_banner_walk.webp` 与 `enemy_general_walk.webp`：倭寇旗手与倭将各
  8 列 × 1 行、每格 128×128 的独立完整人物图集。旗手在全部 8 帧保持同一瘦削倭寇脸、发髻、头巾、
  破损衣装、长枪和撕裂暗红军旗，不混入藤牌武士或刀；倭将在全部 8 帧保持魁梧刀疤脸、铁盔红缨、
  暗紫褐甲袍、破损披风与完整长戟月刃。图鉴头像、行走与攻击均读取对应图集；攻击暂复用完整行走行，
  映射状态明确标为 `reuse`，不再标成缺失或指向旧兵种行。
- `game/assets/tiles/full_sheets/`：地貌 8×5、建筑 8×6、透明场景道具 8×3、环境动效 4×4 分类图，
  瓦片为 32×32。河岸八方向瓦片由专用俯视岸线图切分。建筑区域直接显示完整屋顶精灵，保留瓦片网格碰撞；
  来源和哈希见 `pixel-art/overhead_buildings/manifest.json`。箭塔三档采用同批正俯视图，中央留白供运行时旋转连弩叠绘。
- `game/assets/units/towers/tower_crossbow.*`：塔顶连弩不再取自生成的武器道具图集。
  原素材是 `weapon_props.png` 第 10 格的 3/4 视角物件图标，与正俯视屋顶视角冲突，且 168px 细密图案被
  最近邻采样到约 60px 运行尺寸后只剩斑块。现由 `pixel-art/towers/build.py` 在 56×56 像素网格上直接绘制
  俯视连弩（弩臂、弓弦、上弦弩矢、弩机、木托与铜箍），原生朝上，运行时补四分之一圈即对齐瞄准角；
  属项目原创非代码资产 CC BY 4.0。评估过但未采用的第三方包（ORHstudio《Wuxia Weapon Icons》CC0、
  donnie9171 像素武器包 CC-BY-SA 3.0）与原因记录在 `pixel-art/towers/README.md`。
  `tower_crossbow.png` 为受管源图，不随包分发；运行时使用同目录无损 WebP。
- `game/assets/ui/menu_*.png`、`watch_cursor.png`：原创主菜单分层夜景与游戏光标。
- `game/assets/ui/generated/aim_pointer.png`：OpenAI ImageGen 生成的透明金色像素瞄准新月弧；
  作者按透明边界裁切为 360×520 像素并接入战斗 HUD，替换原程序化弧形指示器。
- `game/assets/**/*.webp` 与 `game/assets/tiles/full_sheets/*.png`：运行时纹理。完整人物图集与瓦片图集由
  `pixel-art/full_composed_atlas/build.py` 从登记输入图确定性派生。
- `game/assets/icons/game_icons/`：武器与卡牌继续使用 game-icons.net SVG 图标集；HUD 状态行新增原创 SVG
  线框图标，并保持透明底和一致笔画。武器图标仍不混用自制图标。

角色、坐骑和装备以完整人物图格生成，不再通过身体层、装备层或武器层拼装。地图分类图以完整地块裁切并缩放；
正式运行图由 `pixel-art/full_composed_atlas/build.py` 与 `pixel-art/overhead_buildings/build.py` 从登记输入图确定性生成。
2026-11-27 新增正俯视建筑、箭塔与方向岸线图，替换屋顶拼块/侧俯视塔体并修正河岸八方向素材。
2026-11-27 已复查友军、倭寇、主角、攻击、骑兵与瓦片预览：友军造型端正整洁，倭寇衣甲粗粝破损、神情凶狠；
所有角色保持完整，武器与手部遮挡关系未拆层。骑兵攻击暂复用完整骑乘行，因此保持人与马连续，
但没有独立攻击姿势。随机配装只影响战斗数据，不改变分类图集中的固定外观。

### 4.2 文本、数据与剧情

- `game/data/*.json` 的卡牌、兵器、敌兵、地图、波次、军市、图鉴与剧情结构由 AI 辅助起草，
  作者完成文化核查、数值取舍与运行时验证。
- 剧情每句包含 `category`（史实/制度/民俗/演绎）和 `source_ref`。没有公开史料支撑的台词明确标为
  「演绎」，不冒充史料。
- 1386 序章主角为汤和；1559 正篇唯一可操作人物为虚构守灯乡勇王陆（乳名阿六）。
  六张选择卡是王陆的守夜阵位，不是六名独立人物。

### 4.3 音频

- 18 条运行时音效均来自 CC0 音效包，作者完成选取、截短、响度归一化与 OGG 转码；
  3 支 BGM 分别为 CC BY 4.0、CC BY 3.0 与 CC0 1.0，均保留原作者署名。
- 不使用生成式音乐。历史生成语音实验的 18 个 OGG 因输出权利未核实全部移除，剧情改为双语定时字幕。
- 逐文件来源与许可见 `game/assets/audio/LICENSES.md` 与 `docs/asset-index.md` 第 2 节。

### 4.4 代码与构建

- GDScript、测试、构建工具和文档在 AI 辅助下编写，由作者确定架构、审查差异、运行 GUT、
  检查场景与导出产物。
- `RuntimeLoadout` 在运行时按种子、阵营、档位、角色、地图与波次生成配装快照；
  人物外观读取完整分类动作帧，不把配装部件叠加到人物上。
- 瓦片、UI 和菜单背景的生成器可由对应 `build.py` 重建；导出的运行时图不手工修改。
- Web 构建使用 Godot 4.7.2 官方导出模板；引擎 WASM 与 JS 由官方工具链生成，不另行编写 wasm 编码器。
  当 `index.pck` 超过单文件 24 MB 上限时，构建脚本按确定性规则拆分为分片并生成 SHA-256 清单，
  页面按清单重组后预载；该拼接只处理本项目打包数据，不改动引擎产物。
- 代码侧索引由 `codegraph index` 全量重建；其边界与统计见 `docs/asset-index.md` 第 1 节。

## 5. 人工修改与质量控制

1. **方向与范围**：作者确定 16 分钟割草生存、灯火风险收益、双堡叙事、角色阵营隔离和 Web 单文件产物策略。
2. **代码审查**：逐项检查 AI 生成的 GDScript 接口、节点连接、存档迁移、输入锁、空间哈希、渲染批次与导出过滤。
3. **美术验收**：每轮导出后查看角色、敌兵、瓦片、UI 和菜单图集；修正关节、握持、阵营混装、瓦片接缝、
   可读性和缩放伪影。
4. **叙事核查**：按公开史实桥「洪武十九年汤和筑宁村所 → 嘉靖三十七年王德移师宁村策应 →
   次日殉国金岙 → 王氏筑永昌堡 → 1559 守灯」检查台词与图鉴边界。
5. **构建验证**：在 Godot 4.7.2-stable 上运行 GUT、场景预检与导出；检查 PCK/ZIP 法律文件、禁止路径、
   Web 单线程配置、wasm/PCK 文件大小和 EdgeOne 生产环境。
6. **媒体验收**：封面与演示视频由作者确定脚本、画面顺序与字幕；检查解码、帧数、音视频时长、响度和首尾画面。
   媒体不进入 Git 仓库。

## 6. 音美素材与代码索引

- 音美素材逐项索引：`docs/asset-index.md`（从 `credits.json` 与 `素材授权清单.csv` 提取，
  含随包/开发源边界、许可构成与复核命令）。
- 代码索引：`codegraph index` 全量重建，67 个文件 / 1,541 个节点 / 5,024 条边；
  CodeGraph 不解析 GDScript 与 `.tscn`，这部分使用 `rg`、`Read` 与 `gda` 检索。
- 逐文件许可台账：`素材授权清单.csv`（324 行，含 `in_build`、`category`、`generation_tool`、
  `human_postprocess`、`license`、`source_url`、`license_url` 字段）。
- 运行时署名源：`game/data/credits.json` 的 `music`、`sfx`、`art`、`icons`、`fonts`、`tools` 区块，
  由关于页滚幕读取；新增或改动美术不得绕过该台账。

## 7. 第三方素材与组件

| 素材 | 作者 | 许可 | 用途与修改 |
|---|---|---|---|
| Godot Engine | Godot contributors | MIT | 游戏引擎；项目锁定 4.7.2-stable |
| GUT 9.7.1 | Bitwes 与贡献者 | MIT | 仅测试，不进入发行包 |
| Pixel Art Studio | Gamezxz | MIT | 开发期像素工具；不进入发行包 |
| CodeGraph | 开源社区 | 依上游许可 | 开发期代码索引工具；索引库不进仓库或发行包 |
| game-icons.net SVG 98 个 | Delapouite、Lorc、Skoll、Willdabeast、Faithtoken、Caro Asercion | CC BY 3.0 | 武器、UI 与卡牌图标统一使用该图标集；逐项来源见 `素材授权清单.csv` 和 `credits.json` |
| LXGW WenKai / 霞鹜文楷 | LXGW / Klee Project | SIL OFL 1.1 | 原生包分发官方 v1.530 完整 TTF。Godot Web 分发 WOFF 子集，保留原作者署名与 OFL 文本。 |
| Samurai Nights | Maik Hoffmann (Majadroid) | CC BY 4.0 | 主菜单/选择页 BGM；MP3 转 OGG |
| Views From Atop the Jade Kings Throne | Hitctrl | CC BY 3.0 | 关于页 BGM；原始 OGG |
| Hard Battle 1 | MintoDog | CC0 1.0 | 正篇战斗 BGM；原始 OGG |
| OpenGameArt 与 Kenney 音效 | 逐项见 `game/assets/audio/LICENSES.md` | CC0 1.0 | 18 个运行时 SFX；响度归一化、截短与 OGG 转码 |
| Jeff-FX-forge 1.1 | Jeff Studio | 代码 MIT；预设特效 CC0 1.0 | 战斗特效图集；帧矩形和锚点接入项目数据 |
| golden-ui / Free UI Asset Pack 1 | buch / ctatz | CC0 1.0 | 面板裁切与符号染色 |
| godot-tilemap-mastery Skill | bgrenat | LGPL-3.0 | 开发期地图分层参考；仅本地 Skill，不进入运行时包或发行版 |
| 2026 OSGJ 组委会文化资料 | 各原作者 | 原权利保留 | 仅本地考据；原始包、OCR、图片和主题密钥不进入仓库、发行包或演示视频 |

完整来源链接、修改说明、逐文件许可和是否入包见
[素材授权清单.csv](素材授权清单.csv)、[NOTICE](NOTICE)、
[game/data/credits.json](game/data/credits.json) 与
[game/assets/audio/LICENSES.md](game/assets/audio/LICENSES.md)。

## 8. 许可与分发

- **代码**：AGPL-3.0-or-later，全文见 [LICENSE](LICENSE)。分发修改版或提供网络交互时，按 AGPL 提供对应源码。
- **原创非代码资产**：CC BY 4.0，全文见 [LICENSE-CC-BY-4.0.txt](LICENSE-CC-BY-4.0.txt)。
  转载须署名 xingwangzhe、链接许可并注明修改。
- **原创音频**：明确标注的原创母版可选 CC0 1.0 或 CC BY 4.0；既有 CC0 奉献保留。
- **第三方内容**：保留原许可。不得把整个仓库或发行包重新许可为单一许可。
- **字体**：OFL 1.1；保留字体名 `霞鹜`、`霞鶩`、`落霞孤鹜`、`落霞孤鶩`、`LXGW`。

## 9. 公开仓库边界

以下内容只在本地保留，不进入公开仓库或发行包：

- 设计稿、内部数值表、评审记录、调研草稿与一次性脚本；
- 赛事官网抓取缓存、主题载荷、密钥、站点图片和榜单原始数据；
- 授权未明的 PDF、DOCX、OCR、缩略图、联系表与第三方参考包；
- 截图、演示视频、导出包、调试日志、缓存和本地验收产物。

具体忽略规则见 [.gitignore](.gitignore)。公开文化索引只保留可公开复述的结论与来源，
不包含研究过程或未授权原文。`.codegraph/` 为本地索引缓存，同样不进入仓库。

## 10. 赛事手册逐章合规对照

手册全文（2026-11-29 版，2026-12-01 浏览器滚动抓取）逐章整理见
[docs/2026osgj-manual-notes.md](docs/2026osgj-manual-notes.md)。本项目的对应情况：

| 章节 | 手册要求 | 本项目状态 |
|---|---|---|
| 第一章 赛程与基本规则 | 开源引擎；赛题后立项；≤6 人；队长四步提交 | Godot 4.7.2；2026-11-22 从空目录开始；公开开发日志 3 篇；符合 |
| 第二章 Dora SSR 适配 | 可外部 Agent 协作；Godot 4.7 纯 GDScript + `init` 入口 + 实测；≥3 篇日志并登记素材/AI 工具 | 仓库根 `init.lua` 是唯一入口，`.dora/repo.json` 与 `.dora/banner.png` 齐备；GDScript 无 C#。2026-12-01 在本机 Dora SSR 1.10.2.7 用 CLI 实测通过：日志出现 `[Dora] Godot project ready`，2 秒抓帧显示主菜单。日志与工具登记见本文件与 `docs/`；同时提供 Windows 发行版 |
| 第三章 仓库规范性 | 公开仓库；README 七项；Windows 10/11 运行包上传发行版；第三方与 AIGC 声明 | GitHub 主仓 + AtomGit 镜像均公开；Release 含 Windows 运行包；声明见本文件与 `docs/asset-index.md`。README 顶部赛事横幅与引擎/协议徽标须按手册保持原样，属提交前最后核对项 |
| 第四章 正式提交 | 四步流程、锁定 Commit、提交后回官网「重新读取」；禁止强推与覆盖 Tag | 版本与 Tag 按新版本号正常推送，不使用 `git push -f` 覆盖已锁定标签；镜像同步以不破坏既有版本为原则 |
| 第五章 评审与奖项 | 专家 30% / 大众 30% / 互评 40%；五维评分；未完成互评取消资格 | 评分侧重与赛道在官网表单按实际填写；互评、集赞与平台状态只能由队长在官网完成，不能用本地结果推定 |
| 附录 A/B/C | Dora 根目录识别、提交页报错速查、Atom Router | `dora/` 构建与 README 说明覆盖识别要点；报错按速查表处理；Atom Router 仅作可选算力平台，非本项目依赖 |

外部平台事项（B 站视频、原子派 20 个点赞、赛事互评、官网提交与版本重新读取）需在对应平台实际完成后填写，
不能用本地构建结果推定完成。
