# 王陆六阵位战场图生图提示词

## 强制人物一致性（2026-12-01 修订）

生成前必须上传对应的单格参考图。文字只描述动作，不能替代参考图。

- 参考图目录：`pixel-art/full_composed_atlas/source/gemini_watchposts/refs/`
- 人物必须是同一名王陆：白色布裹头，黑色发髻露在布上方，短青黑胡须，
  相同脸型、眉眼和肤色；藏青交领宽袖长袍，红色宽腰带，米白灯笼裤，深棕布靴。
- 参考图是矮壮 Q 版像素立绘。禁止拉长腿、改成年比例、换脸、换发式、
  改衣色或改描边粗细。
- 不得一次生成 `8×1` 窄长图。优先每次 `4×1` 续接帧，或每次只生成 1 帧；
  只有逐格完整时才允许拼成 8 帧。
- 纯洋红背景只允许 `#FF00FF` 单色。禁止灰块、紫块、渐变、棋盘、文字、
  网格、边框、额外角色、地面阴影和裁切。
- 龙灯位必须保留同一根木杆、红金龙首、彩色纸鳞龙身、横杆和两个红灯笼；
  禁止改成单灯笼或重新设计龙首。
- 藤牌位禁止加铁盔；远射位禁止加侦察帽；旗令位禁止加明帽或蓝札甲。

### 可直接使用的 `4×1` 续接提示词

```text
继续使用已上传的单格参考图，人物、服装、脸、武器和像素画风完全不变，
不要重新设计。只生成 4 个连续动作帧，恰好 4 列 × 1 行横排，画布约 4:1。
每格只放 1 个完整人物和完整持物，整体缩小到格子的 70%，四周至少留 40 像素
纯 #FF00FF 空白；任何部件不碰边、不跨格、不被裁切。4 帧脚底同一基线，
统一朝右。背景只允许纯 #FF00FF，不能有灰块、紫块、渐变、文字、网格、
边框、额外角色或阴影。直接输出图片，不要解释。
```

龙灯位行走续接提示词：

```text
继续使用已上传的龙灯位单格参考图。只生成 4 个后续行走步态，4 列 × 1 行，
每格 1 个完整王陆和 1 根完整龙灯。严格保留白色布裹头、黑色发髻、短青黑胡须、
藏青长袍、红腰带、米白裤、深棕靴、红金龙首、彩色纸鳞、木杆和两个红灯笼。
人物和龙灯缩小到格子的 70%，四周至少留 40 像素纯 #FF00FF 空白，不裁切、
不跨格。4 帧步态连续，脚底同一基线，统一朝右。纯 #FF00FF 背景，无灰块、
渐变、文字、网格、边框、额外角色或阴影。直接输出图片。
```

## 目标规格

- 用途：补充 `game/assets/units/full_sheets/` 中的战场动画图，不再让六个阵位共用
  `player_actions.webp`。
- 画布：优先 `2048×768`，8 个等宽列 × 3 个等高行；每一格最终压缩为 128×128。
- 行定义：第 1 行行走，第 2 行主武器攻击，第 3 行收势/戒备。
- 每行 8 帧，每帧一个完整角色，持物直接绘入角色帧。
- 背景：透明。若生成器不支持透明，使用纯洋红 `#FF00FF` 纯色背景，不要棋盘格。
- 朝向：角色统一朝右，运行时由引擎水平翻转。
- 禁止：文字、网格线、边框、分镜标号、额外角色、场景、地面阴影、裁切肢体、
  分离武器图层、骨骼/纸片人拼装、透视俯视。

## 参考图

- 唯一人物身份与装备参考：`refs/01_balanced.png` 到 `refs/06_banner.png`
- 六格总览：`refs/all_six_upscaled.png`
- 原图集：`game/assets/units/full_sheets/wanglu_watchposts.webp`
- `player_actions.webp` 只参考动作节奏和行布局，不得参考其人物服装或武器。
- 六格从左到右依次为：均衡位、龙灯位、藤牌位、火铳位、远射位、旗令位。

## 通用负面提示词

```text
photorealistic, 3D render, painterly blur, isometric, top-down view, extra
characters, background scenery, floor, cast shadow, UI, text, letters, numbers,
watermark, grid lines, frame borders, cropped feet, cropped weapon, detached
limbs, separate body parts, floating props, inconsistent costume, inconsistent
face, duplicate frames, motion smear, magenta spill on the character
```

## 1. 均衡位（可选，已有旧版战场图）

```text
Use case: stylized-concept. Asset type: game character battle sprite atlas.
Create Wang Lu's Balanced Post as one complete full-character sprite sheet.
Canvas: 2048x768, exactly 8 equal columns and 3 equal rows, transparent
background. Each of the 24 cells contains one complete character facing right,
full body, consistent scale, identical identity, with both feet on the same
baseline and held equipment inside its own cell.

Identity: use `refs/01_balanced.png` as the sole identity reference. A compact
chibi Wang Lu with the exact same face, white cloth headwrap, black topknot,
short blue-black beard, navy crossed-collar long robe, red sash, cream balloon
trousers and dark brown cloth boots.
Equipment: one single saber in the right hand. No shield, no bow, no firearm.

Row 1, walk, 8 frames: grounded patrol walk; saber held low but controlled;
clear alternating steps, shoulder counter-rotation, short bob.
Row 2, primary attack, 8 frames: advance, wind up, horizontal saber slash,
follow-through and recovery; whole-body motion, readable crescent arc, no
detached slash effect.
Row 3, brace/recovery, 8 frames: low guard, measured breath, blade ready,
return to neutral stance.

Style: crisp 2D pixel art, dark ink outline, limited flat colors, slightly
chibi but anatomically coherent, readable silhouette at 128px. No text, no grid,
no frame borders, no watermark, no background.

Avoid: photorealism, 3D, same pose repeated, extra weapon, shield, scene,
cast shadow, cropped limbs, cropped blade.
```

## 2. 龙灯位

```text
Use case: stylized-concept. Asset type: game character battle sprite atlas.
Create Wang Lu's Dragon-Lantern Post as one complete full-character sprite sheet.
Canvas: 2048x768, exactly 8 equal columns and 3 equal rows, transparent
background. Each of the 24 cells contains one complete character plus the held
dragon lantern, facing right, full body, consistent scale, identical identity,
same ground baseline, no overlap into neighboring cells.

Identity: use `refs/02_dragon.png` as the sole identity reference. Preserve the
same face, white cloth headwrap, black topknot, short blue-black beard, navy
crossed-collar long robe, red sash, cream balloon trousers and dark brown cloth
boots.
Equipment: one tall wooden pole with one red-gold dragon head, one serpentine
colorful paper-scale body, one crossbar and exactly two red lanterns with red
tassels. The entire lantern assembly is carried in the hands and must remain
fully visible and attached in every frame.

Row 1, walk, 8 frames: steady lantern-bearer gait; the pole sways slightly with
the steps; the dragon head stays upright and readable.
Row 2, primary attack, 8 frames: two-handed lantern sweep/thrust; dragon head
leads, paper scales flare and ribbon-like streamers follow the motion without
detaching.
Row 3, brace/recovery, 8 frames: planted heels, lantern raised, sweeping back to
a controlled guard while preserving the full dragon silhouette.

Style: crisp 2D pixel art, dark ink outline, limited flat colors, expressive but
clean, readable at 128px. Keep one consistent face, costume and lantern design
across all 24 frames. No text, no grid, no borders, no background.

Avoid: tiny unreadable prop, multiple lanterns, smoke covering the body,
photorealism, 3D, isometric, detached dragon parts, cropped lantern, extra
characters, floor shadow, motion blur.
```

## 3. 藤牌位

```text
Use case: stylized-concept. Asset type: game character battle sprite atlas.
Create Wang Lu's Rattan-Shield Post as one complete full-character sprite sheet.
Canvas: 2048x768, exactly 8 equal columns and 3 equal rows, transparent
background. Each of the 24 cells contains one complete character, facing right,
full body, consistent scale, identical identity and equipment, same ground
baseline.

Identity: use `refs/03_rattan.png` as the sole identity reference. Preserve the
same face, white cloth headwrap and black topknot. Do not add an iron helmet.
Equipment: brown leather/scale lamellar chest armor with shoulder guards over
the navy robe, red sash, cream balloon trousers, dark brown boots, one round
wooden/rattan shield with a metal boss in the left hand, and one saber in the
right hand.

Row 1, walk, 8 frames: heavy shield-forward patrol; shield covers torso; saber
held low; weighty, deliberate steps.
Row 2, primary attack, 8 frames: short shield check followed by a compact saber
slash; shield and saber remain in separate hands and stay attached; readable
guard-to-strike arc.
Row 3, brace/recovery, 8 frames: crouched shield guard, absorbing impact,
breathing and returning to a stable defensive stance.

Style: crisp 2D pixel art, dark ink outline, limited flat colors, slightly chibi
but strong and grounded, readable at 128px. No text, no grid, no borders, no
background. Keep headwrap, armor, shield pattern, face and proportions identical
in every frame.

Avoid: two shields, floating shield, shield merged into the body, oversized
weapon, photorealistic armor, 3D, isometric, extra characters, floor shadow,
cropped shield, cropped boots.
```

## 4. 火铳位

```text
Use case: stylized-concept. Asset type: game character battle sprite atlas.
Create Wang Lu's Hand-Cannon Post as one complete full-character sprite sheet.
Canvas: 2048x768, exactly 8 equal columns and 3 equal rows, transparent
background. Each of the 24 cells contains one complete character, facing right,
full body, consistent scale, identical identity and equipment, same ground
baseline.

Identity: use `refs/04_hand_cannon.png` as the sole identity reference. Preserve
the same face, white cloth headwrap, black topknot, short blue-black beard,
navy crossed-collar robe, red sash, cream balloon trousers and dark brown cloth
boots. Do not add armor, a helmet or a hat.
Equipment: one Ming bird-gun / hand cannon, a long wooden stock with a short
metal barrel, carried with both hands.

Row 1, walk, 8 frames: cautious advance with the hand cannon held diagonally
across the chest, muzzle up and away from the body.
Row 2, primary attack, 8 frames: shoulder the weapon, aim, fire with a compact
recoil, recover while retaining the same gun; no detached fireball or text.
Row 3, brace/recovery, 8 frames: reloading/venting gesture summarized without
small unreadable parts, then return to a low ready stance.

Style: crisp 2D pixel art, dark ink outline, limited flat colors, slightly chibi
but anatomically coherent, readable at 128px. Keep the exact same gun silhouette
and costume in every frame. No text, no grid, no borders, no background.

Avoid: modern rifle, pistol, cannon on wheels, extra firearm, floating muzzle
flash, smoke covering the body, photorealistic metal, 3D, isometric, cropped
barrel, extra characters, floor shadow.
```

## 5. 远射位

```text
Use case: stylized-concept. Asset type: game character battle sprite atlas.
Create Wang Lu's Ranged Post as one complete full-character sprite sheet.
Canvas: 2048x768, exactly 8 equal columns and 3 equal rows, transparent
background. Each of the 24 cells contains one complete character, facing right,
full body, consistent scale, identical identity and equipment, same ground
baseline.

Identity: use `refs/05_ranged.png` as the sole identity reference. Preserve the
same face, white cloth headwrap and black topknot. Do not add a scout cap,
helmet or hat. Equipment: one traditional bow held in the left hand, one brown
back quiver filled with arrows, and one small gourd at the right waist; navy
robe, red sash, cream balloon trousers and dark brown boots.

Row 1, walk, 8 frames: light archer patrol; bow carried low in the left hand,
quiver steady on the back, clear alternating steps.
Row 2, primary attack, 8 frames: nock arrow, draw to cheek, hold, release,
follow through and recover; bowstring and arms remain connected; no detached
arrow effect.
Row 3, brace/recovery, 8 frames: bow raised, scanning, nocking a new arrow and
returning to readiness.

Style: crisp 2D pixel art, dark ink outline, limited flat colors, slightly chibi
but anatomically coherent, readable at 128px. Keep the same white headwrap,
costume, bow, quiver and gourd in all frames. No text, no grid, no borders, no
background.

Avoid: crossbow, gun, extra arrows in the hand, floating quiver, broken
bowstring, impossible arm pose, photorealistic material, 3D, isometric,
cropped bow, extra characters, floor shadow.
```

## 6. 旗令位

```text
Use case: stylized-concept. Asset type: game character battle sprite atlas.
Create Wang Lu's Banner Post as one complete full-character sprite sheet.
Canvas: 2048x768, exactly 8 equal columns and 3 equal rows, transparent
background. Each of the 24 cells contains one complete character, facing right,
full body, consistent scale, identical identity and equipment, same ground
baseline.

Identity: use `refs/06_banner.png` as the sole identity reference. Preserve the
same face, white cloth headwrap, black topknot, navy crossed-collar robe, red
sash, cream balloon trousers and dark brown boots. Do not add a Ming hat or
blue brigandine armor.
Equipment: one tall spear with a metal spearhead, red tassel and attached
blue-white wave-pattern command pennant near the head; keep the pennant and
spear attached to the character in every frame.

Row 1, walk, 8 frames: standard-bearer march; spear held upright, pennant
fluttering, composed posture and measured steps.
Row 2, primary attack, 8 frames: lower the pole, brace, powerful forward spear
thrust, hold, then withdraw; red pennant follows the motion but does not hide
the body.
Row 3, brace/recovery, 8 frames: raise the spear again, command stance,
strong planted feet, pennant settling.

Style: crisp 2D pixel art, dark ink outline, limited flat colors, slightly chibi
but upright and authoritative, readable at 128px. Keep the same armor, hat,
spear, red pennant and tassel in all frames. No text, no grid, no borders, no
background.

Avoid: multiple spears, banner larger than the character, detached pennant,
extra shield, gun, bow, photorealistic armor, 3D, isometric, cropped spear,
extra characters, floor shadow.
```

## 生成器无法稳定输出 8×3 时

把每套拆成 3 张图，每张固定 `2048×256`、8 帧横排。文件名约定：

```text
amei_walk.png
amei_attack.png
amei_recover.png
ashi_walk.png
ashi_attack.png
ashi_recover.png
achong_walk.png
achong_attack.png
achong_recover.png
agong_walk.png
agong_attack.png
agong_recover.png
aqi_walk.png
aqi_attack.png
aqi_recover.png
```

每张只保留对应表单中的一行动作描述，并加一句：

```text
Exactly 8 equal cells in one horizontal row, 2048x256 total, transparent
background, one complete character per cell, consistent identity and equipment,
same scale and baseline, no grid lines, no text, no cropping.
```

## 交付检查

1. 每套是 24 个完整角色帧，或三张各 8 帧的横排。
2. 所有帧中脸部、服装、颜色、武器、持物方向一致。
3. 脚底基线稳定，角色高度不忽大忽小。
4. 手与兵器连接完整，武器不穿到相邻帧。
5. 透明背景；若为洋红底，边缘不能残留大面积洋红。
6. 128px 缩放下仍能看出阵位差异。

## 额度恢复后的 `4×2` 行走队列

以下五次请求按顺序执行。每次只上传对应单格参考图，生成一张 `2048×1024`
横排图；若生成器仍输出方形画布，仍必须保持 4 列 × 2 行、8 帧完整人物。
播放顺序统一为左上、右上、左下、右下。只生成行走，不生成攻击。

### 藤牌位

参考图：`refs/03_rattan.png`

```text
继续使用已上传的藤牌位单格参考图，人物、脸、白布裹头、黑色发髻、短青黑胡须、
棕褐皮札甲、藏青内袍、红腰带、米白灯笼裤、深棕布靴、圆木藤牌和腰刀完全不变，
禁止重新设计。只生成 8 个连续行走帧，恰好 4 列 × 2 行横排，画布 2048×1024，
播放顺序为左上、右上、左下、右下。每格只放 1 个完整人物；左手圆藤牌始终在
身体前方，右手腰刀始终可见，盾与刀不得交换手、消失、合并或跨格。8 帧步态
连续，盾面随步伐轻微起伏，脚底同一基线，朝向与参考图一致。人物整体缩小到
格高的 70%，四周至少留 48 像素纯 #FF00FF 空白，任何部件不碰边、不跨格、不被
裁切。纯 #FF00FF 单色背景，无灰块、紫块、渐变、文字、网格、边框、额外角色、
地面阴影或特效。直接输出图片，不要解释。
```

### 火铳位

参考图：`refs/04_hand_cannon.png`

```text
继续使用已上传的火铳位单格参考图，人物、脸、白布裹头、黑色发髻、短青黑胡须、
藏青交领宽袖长袍、红腰带、米白灯笼裤、深棕布靴和明代鸟铳完全不变，禁止重新
设计。只生成 8 个连续行走帧，恰好 4 列 × 2 行横排，画布 2048×1024，播放顺序
为左上、右上、左下、右下。每格只放 1 个完整人物；同一把长木托短金属管鸟铳
始终由双手斜持在胸前，枪口朝右上，枪身、手和身体连接完整，不得消失、换枪、
断管、变成现代步枪或火炮。8 帧步态连续，脚底同一基线，朝向与参考图一致。
人物整体缩小到格高的 70%，四周至少留 48 像素纯 #FF00FF 空白，任何部件不碰边、
不跨格、不被裁切。纯 #FF00FF 单色背景，无灰块、紫块、渐变、文字、网格、边框、
额外角色、地面阴影、枪口烟或火焰特效。直接输出图片，不要解释。
```

### 远射位

参考图：`refs/05_ranged.png`

```text
继续使用已上传的远射位单格参考图，人物、脸、白布裹头、黑色发髻、短青黑胡须、
藏青交领宽袖长袍、红腰带、米白灯笼裤、深棕布靴、背部箭囊、右腰小葫芦和传统
角弓完全不变，禁止重新设计。不要添加侦察帽、头盔或帽子。只生成 8 个连续行走
帧，恰好 4 列 × 2 行横排，画布 2048×1024，播放顺序为左上、右上、左下、右下。
每格只放 1 个完整人物；角弓始终由左手低持在身侧，箭囊始终贴在背上，葫芦始终
在右腰，任何装备不得消失、换手或跨格。8 帧步态连续，不搭箭、不拉弦，脚底同一
基线，朝向与参考图一致。人物整体缩小到格高的 70%，四周至少留 48 像素纯
#FF00FF 空白，任何部件不碰边、不跨格、不被裁切。纯 #FF00FF 单色背景，无灰块、
紫块、渐变、文字、网格、边框、额外角色、地面阴影或箭矢特效。直接输出图片，
不要解释。
```

### 旗令位

参考图：`refs/06_banner.png`

```text
继续使用已上传的旗令位单格参考图，人物、脸、白布裹头、黑色发髻、短青黑胡须、
藏青交领宽袖长袍、红腰带、米白灯笼裤、深棕布靴、长枪、红缨和蓝白波纹令旗完全
不变，禁止重新设计。不要添加明帽、铁盔或蓝札甲。只生成 8 个连续行走帧，恰好
4 列 × 2 行横排，画布 2048×1024，播放顺序为左上、右上、左下、右下。每格只放
1 个完整人物；同一根长枪竖直持在左手，红缨和蓝白令旗始终连接在枪头附近并随
步伐轻微飘动，不得出现第二根枪、第二面旗、旗面脱杆或装备跨格。8 帧步态连续，
脚底同一基线，朝向与参考图一致。人物整体缩小到格高的 70%，四周至少留 48 像素
纯 #FF00FF 空白，任何部件不碰边、不跨格、不被裁切。纯 #FF00FF 单色背景，无
灰块、紫块、渐变、文字、网格、边框、额外角色、地面阴影或特效。直接输出图片，
不要解释。
```

### 汤和临时行走替换（可选，优先度低于四阵位）

参考图：`refs/07_tanghe_red_spear.png`

```text
继续使用已上传的汤和红札甲枪兵单格参考图，人物、脸、黑色锥形铁盔、红缨、
朱红札甲、藏青内衬、长枪和复古像素画风完全不变，禁止重新设计成王陆。
只生成 8 个连续行走帧，恰好 4 列 × 2 行横排，画布 2048×1024，播放顺序为
左上、右上、左下、右下。每格只放 1 个完整人物，同一根长枪始终持在双手，
枪头与枪杆连续，不得跨格。8 帧步态连续，脚底同一基线，朝向与参考图一致。
人物整体缩小到格高的 70%，四周至少留 48 像素纯 #FF00FF 空白。纯 #FF00FF
单色背景，无灰块、紫块、渐变、文字、网格、边框、额外角色、地面阴影或特效。
直接输出图片，不要解释。
```

## 额度恢复后的缺失动作队列

以下请求都必须上传对应参考图。每次生成 `4 列 × 2 行`，播放顺序为
左上、右上、左下、右下；只描述动作，不重新设计人物。

### 旗令位长枪攻击

参考图：`refs/06_banner.png`

不要一次生成 8 帧。先做前 4 帧，再用同一会话生成后 4 帧；两段都是
`4 列 × 1 行`，避免模型把两行画成重复动作或漏掉整格人物。

```text
只以这张上传的单格图为唯一身份、比例、服装和武器参考。生成恰好 4 帧横向攻击
条，4 列 × 1 行，画布 2048×512，播放顺序从左到右。动作：第 1 帧竖直持枪戒备；
第 2 帧压低枪头、重心下沉蓄力；第 3 帧右脚上步、双手开始前刺；第 4 帧向右前方
完全刺出、枪尖到达最远点。

核心武器规则：全图只有一根木杆，就是同一支长枪。枪杆顶端是银白枪尖，枪尖下方
依次绑着红缨和蓝白波纹令旗；旗面通过很短的横杆固定在枪杆上，向角色后方飘。
整张图绝对不能出现第二根旗杆、第二支枪、双杆或漂浮武器。4 帧里这根枪杆、枪尖、
红缨、旗面必须始终连接；冲刺帧旗面可向后收拢但不得消失。

人物严格照参考图的矮壮 Q 版比例：头大、腿短、躯干粗；白布裹头、黑色发髻、
短青黑胡须、藏青交领宽袖长袍、红腰带、米白灯笼裤、深棕布靴完全一致。不要换脸、
换头巾、换色、换画风，不要明帽或铁甲。

每帧一个完整人物，人物高度一致，脚底同一基线，统一朝右；每格四周至少留 48 像素
纯 #FF00FF 空白，任何部件不碰格边、不跨格。纯 #FF00FF 背景，无网格、边框、文字、
阴影、特效、额外角色。直接输出图片，不要解释。
```

```text
以刚才这张修正后的 4 帧图为唯一人物、比例、服装和武器参考，生成后 4 帧横向
攻击条，4 列 × 1 行，画布 2048×512，播放顺序从左到右。动作接第一段第 4 帧：
第 1 帧保持完全刺出、枪尖最远并短暂停顿；第 2 帧开始抽枪，重心后移；第 3 帧继续
抽枪并退步，枪杆回到斜向戒备；第 4 帧回到第一段第 1 帧的竖直持枪戒备姿态。

人物、脸、白布裹头、黑色发髻、短青黑胡须、藏青交领宽袖长袍、红腰带、米白灯笼裤、
深棕布靴必须与刚才这张图完全一致，不要换脸、换头巾、换色、换画风，不要明帽或铁甲。

全图仍然只有一根木杆。枪尖在枪杆顶端，红缨紧贴枪尖下方，蓝白波纹令旗紧接红缨
下方，都靠近枪尖的一端，不是枪尾。4 帧里这根枪杆、枪尖、红缨、旗面始终连接；
抽枪时旗面沿枪杆向后收拢但不得消失。绝对不能出现第二根旗杆、第二支枪、双杆或
漂浮武器。

每帧一个完整人物，人物高度一致，脚底同一基线，统一朝右；每格四周至少留 48 像素
纯 #FF00FF 空白，任何部件不碰格边、不跨格。纯 #FF00FF 背景，无网格、边框、文字、
阴影、特效、额外角色。直接输出图片，不要解释。
```

### 藤牌位盾撞刀斩

参考图：`refs/03_rattan.png`

状态：已完成。运行时使用
`source/gemini_watchposts/20_ashi_attack_01_04.png` 与
`21_ashi_attack_05_08.png`，合成记录见
`qa/ashi_attack_row_candidate.json`。不要再使用旧版一次生成 `4×2` 的提示词。

第一段：

```text
只以这张上传的单格图为唯一身份、比例、服装和武器参考。生成恰好 4 帧横向攻击
条，4 列 × 1 行，画布 2048×512，播放顺序从左到右。动作：第 1 帧甲盾戒备，
圆藤牌在前、腰刀在右手低位；第 2 帧举盾格挡，身体略后坐；第 3 帧盾牌向前撞击，
肩膀顶住盾背；第 4 帧身体随盾压上，盾牌到达最前，腰刀仍在右手后侧准备横斩。

人物严格照参考图：白布裹头、黑色发髻、短青黑胡须、棕褐皮札甲（胸背、肩甲、
前裙完整）、藏青内袍、红腰带、米白灯笼裤、深棕布靴。4 帧中皮札甲绝不能消失、
变藏青袍或换装；不要铁盔、明帽、蓝札甲。

武器：左手圆木藤牌始终在左臂，盾面木纹、中心金属圆钉和边缘藤编完整；右手
腰刀始终在右手，刀柄、护手、刀身连续。盾与刀不得换手、消失、合并或跨格。

每帧一个完整人物，人物高度一致，脚底同一基线，统一朝右；每格四周至少留 48 像素
纯 #FF00FF 空白，任何部件不碰边、不跨格。纯 #FF00FF 背景，无网格、边框、文字、
阴影、刀光或额外角色。直接输出图片，不要解释。
```

第二段：

```text
只以刚上传的 4 帧横条为唯一身份、比例、服装、武器和画风参考；它是上一段动作，
不要重复或拼回参考图。生成紧接参考图最右帧的后 4 帧，横向 4 列 × 1 行，
画布 2048×512，播放顺序从左到右：

第 1 帧：承接参考图最右帧，盾已压在最前，右脚落地，右手腰刀仍在右后低位。
第 2 帧：盾继续顶住，身体前压，右手腰刀收至腰侧蓄力。
第 3 帧：右手腰刀从盾侧向右前方横斩，刀身完整可见，盾仍护在左臂前方。
第 4 帧：横斩收势，右脚回收半步，回到甲盾戒备，刀仍在右手。

严格照参考图：同一张脸、白布裹头、黑色高发髻、短青黑胡须、棕褐皮札甲、
藏青内袍、红腰带、米白灯笼裤、深棕布靴。像素画风、轮廓粗细、肤色、配色、
人物比例和朝右方向必须完全一致。绝不能掉甲、变藏青袍、换脸、换发型、换身高。

武器：圆木藤牌始终在左臂，木纹、中心金属圆钉、藤编边缘完整；腰刀始终在右手，
刀柄、护手、刀身连续。不得换手、消失、合并、遮挡成断刀或跨格。

每帧一个完整人物，脚底同一基线，人物高度一致；每格四周至少留 48 像素纯
#FF00FF 空白，人物、刀和盾绝不碰格边或跨格。参考图里的细黑分隔线不是角色，
不要照抄。纯 #FF00FF 背景，无网格、边框、文字、阴影、刀光或额外角色。
直接输出图片，不要解释。
```

### 倭寇旗手行走

身份参考：`pixel-art/full_composed_atlas/source/gemini_unit_refs/enemy_scout.png`

```text
使用已上传的倭寇斥候单格参考图作为唯一脸部、体型和不洁像素画风来源，保留同一
张粗粝瘦削的脸、黑色发髻、深色头巾和凶狠表情，不要换成明军或王陆。把衣装
改成破烂的暗紫褐色倭寇长袍与旧皮胸甲，保留赤脚草鞋、污渍、破损边和暗色描边。
只生成 8 个连续行走帧，恰好 4 列 × 2 行，播放顺序为左上、右上、左下、右下。
每格只放 1 个完整人物，左手持一根长枪，枪头下方挂一面撕裂的暗红战旗；同一根
枪和同一面旗全程连接，旗面随风摆动但不得消失、换手、断裂或跨格。脚底同一
基线，统一朝右。人物整体缩小到格高的 70%，四周至少留 48 像素纯 #FF00FF 空白。
纯 #FF00FF 单色背景，无灰块、紫块、渐变、文字、网格、边框、额外角色、地面
阴影或特效。直接输出图片，不要解释。
```

### 倭将行走

身份参考：`pixel-art/full_composed_atlas/source/gemini_unit_refs/enemy_ronin.png`

```text
使用已上传的浪人单格参考图作为唯一脸部、头型、体型和不洁像素画风来源，保留
同一张带疤粗粝脸、黑色发髻、深色胡须和凶狠表情，不要换成其他人物。把衣装
升级为倭将：暗紫黑札甲覆盖破旧深色长袍，黑色铁盔带小型前立，背后披破损暗披风；
右手持一柄长柄大身枪或十字戟。只生成 8 个连续行走帧，恰好 4 列 × 2 行，播放
顺序为左上、右上、左下、右下。每格只放 1 个完整人物，长兵始终与双手连接，
不得消失、换手、断裂或跨格。保持与参考图相同的矮壮英雄比例和复古像素描边，
不要骑马。脚底同一基线，统一朝右。人物整体缩小到格高的 70%，四周至少留 48
像素纯 #FF00FF 空白。纯 #FF00FF 单色背景，无灰块、紫块、渐变、文字、网格、
边框、额外角色、地面阴影或特效。直接输出图片，不要解释。
```

### 汤和独立行走

参考图：`refs/07_tanghe_red_spear.png`

```text
继续使用已上传的汤和红札甲枪兵单格参考图，人物、脸、黑色锥形铁盔、红缨、
朱红与藏青札甲、腰带、长枪和复古像素画风完全不变，禁止重新设计成王陆，
也不添加参考图中没有的红披风。只生成 8 个连续行走帧，恰好 4 列 × 2 行，
播放顺序为左上、右上、左下、右下。每格只放 1 个完整人物，同一根长枪始终由
双手斜持，枪头与枪杆连续，不得跨格。8 帧步态连续，脚底同一基线，朝向与参考图
一致。人物整体缩小到格高的 70%，四周至少留 48 像素纯 #FF00FF 空白。纯
#FF00FF 单色背景，无灰块、紫块、渐变、文字、网格、边框、额外角色、地面阴影
或特效。直接输出图片，不要解释。
```
