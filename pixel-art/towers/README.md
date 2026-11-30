# 箭塔图像接入

`game/data/towers.json` 为三种正式箭塔记录 `art_source` 与 `art_cell`。
`build.py` 从 `pixel-art/overhead_buildings/source/towers_atlas.png`（3×1 图集，2172×724）
读取正式塔身（望楼第 0 格、箭楼第 1 格、龙首箭楼第 2 格），去除连通浅色底，
按主体边界裁切，用最近邻缩放到 168×168，输出 PNG 源图、无损 WebP 运行图及联系表。

塔顶的旋转连弩不再从 `weapon_props.png` 裁切，而是由 `build_crossbow()` **在 56×56
像素网格上直接绘制**（俯视弩臂、弓弦、上弦弩矢、弩机、木托与铜箍）：

- **视角必须与塔身一致。** 塔身是俯视的灰瓦屋顶，把一张 3/4 视角的物件图标叠上去再
  旋转瞄向，几何上就是错的——看起来像一块歪着放的木板。
- **尺寸必须等于运行尺寸。** 战斗里这张贴图只画到 `size * 0.36 ≈ 60px`，且项目全局用
  最近邻过滤（`default_texture_filter=0`，无 mipmap）。168px 的细密图案点采样到 38px
  只会剩下一团斑块；因此素材直接按运行尺寸绘制，细节只保留在 60px 能读出轮廓的层级。
- **原生朝向正上方。** 运行时只需补四分之一圈（`aim_angle + PI * 0.5`）就能把弩口对齐
  到 `aim_dir`；改画朝向后必须同步改 `battlefield.gd::_draw_tower_weapon()`。

运行以下命令重建并强制核对 Source → PNG/WebP → JSON 的映射：

```bash
python3 pixel-art/towers/build.py
python3 pixel-art/towers/test_build.py
```

`test_build.py` 会比对重新生成的结果与仓库内 PNG/WebP 的逐个像素、检查 `towers.json`
的 `weapon_art` 元数据（`generator` / `design` / `aim_native` / `anchor`），并断言弩图
朝上、居中、贴边，防止有人再塞回一张横向或斜向的物件图标。

正式战斗直接绘制完整生成箭塔图与独立生成弩贴图。发射方向、后坐与枪口闪光仍由
运行时反馈驱动；弩身不再使用程序化线条拼画。

## 曾被评估但未采用的素材

- **Wuxia Weapon Icons（ORHstudio，itch.io，CC0）**：128×128 武器图标，含 Bow / Crossbow。
  未采用原因：整包 PNG 的 alpha 通道恒为 255（纯黑底而非透明），且弩格的内侧区域被弓臂与
  弦围成封闭块，边界泛洪抠黑会留下整片黑块；同时是侧视手弩，旋转瞄向与俯视塔身冲突。
- **donnie9171 像素武器素材包（OpenGameArt，CC-BY-SA 3.0）**：480×480 画布上约 32px 的
  粗像素，颗粒度与本项目 128px 级像素风不匹配，且 SA 属传染性条款。
