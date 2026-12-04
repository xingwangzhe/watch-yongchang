## UI 相对定位工具
##
## 以 1280×720 设计基准，把「设计坐标 + 锚点比例」转换为 Godot Control 的
## anchor + offset。这样组件随视口边缘自适应，而不是钉死在左上角绝对像素上。
##
## 用法：
##   UILayout.place(node, x, y, w, h, ax, ay)
## 其中 ax/ay 取值 0（左/上）、0.5（中）、1（右/下）：
##   - 左上元素  ax=0,   ay=0
##   - 顶部居中  ax=0.5, ay=0
##   - 右上元素  ax=1,   ay=0
##   - 左下元素  ax=0,   ay=1
##   - 底部居中  ax=0.5, ay=1
##   - 右下元素  ax=1,   ay=1
##   - 正中弹窗  ax=0.5, ay=0.5
##
## 注意：只用于 UI（Control）节点定位。世界坐标（Node2D / _draw）保持原样。
class_name UILayout
extends RefCounted

const DESIGN_W := 1280.0
const DESIGN_H := 720.0
const COMPACT_LANDSCAPE_MAX_HEIGHT := 600.0
const COMPACT_HANDHELD_MAX_WIDTH := 1100.0
const COMPACT_HANDHELD_MAX_HEIGHT := 800.0


## 按设计坐标与锚点放置控件，并显式设置尺寸。
static func place(
	node: Control,
	x: float, y: float,
	w: float, h: float,
	ax: float = 0.0, ay: float = 0.0
) -> void:
	place_in(node, x, y, w, h, DESIGN_W, DESIGN_H, ax, ay)


## 在固定尺寸的父容器内按设计坐标放置（base_w/base_h 为父容器设计尺寸）。
## 用于升级卡、商店卡等内部固定画布：坐标仍按设计稿书写，但落点是 anchor + offset，
## 卡片尺寸变化时内部元素会按比例跟随，而不是钉死在左上角像素上。
static func place_in(
	node: Control,
	x: float, y: float,
	w: float, h: float,
	base_w: float, base_h: float,
	ax: float = 0.0, ay: float = 0.0
) -> void:
	node.anchor_left = ax
	node.anchor_top = ay
	node.anchor_right = ax
	node.anchor_bottom = ay
	node.offset_left = x - base_w * ax
	node.offset_top = y - base_h * ay
	node.offset_right = node.offset_left + w
	node.offset_bottom = node.offset_top + h


## 仅重设尺寸（保持已有锚点/左上偏移）。
static func set_size(node: Control, w: float, h: float) -> void:
	node.offset_right = node.offset_left + w
	node.offset_bottom = node.offset_top + h


## 设置相对锚点但保留当前左上角位置对应的设计坐标。
static func anchor(node: Control, ax: float, ay: float) -> void:
	var design_x := node.offset_left + DESIGN_W * node.anchor_left
	var design_y := node.offset_top + DESIGN_H * node.anchor_top
	place(
		node,
		design_x, design_y,
		node.offset_right - node.offset_left,
		node.offset_bottom - node.offset_top,
		ax, ay
	)


## CSS pixels on Web, density-independent units on phones, window units on desktop.
static func screen_size(fallback: Vector2) -> Vector2:
	if OS.has_feature("web"):
		var raw := str(JavaScriptBridge.eval("JSON.stringify([window.innerWidth || 0, window.innerHeight || 0])", true))
		var parsed: Variant = GameSettings.parse_web_json(raw)
		if parsed is Array and parsed.size() >= 2:
			var size := Vector2(float(parsed[0]), float(parsed[1]))
			if size.x > 0.0 and size.y > 0.0:
				return size
	if DisplayServer.get_name() == "headless":
		return fallback
	return logical_window_size(Vector2(DisplayServer.window_get_size()), _native_density(), fallback)


static func logical_window_size(window_size: Vector2, density: float, fallback: Vector2) -> Vector2:
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return fallback
	return window_size / maxf(1.0, density)


static func _native_density() -> float:
	if OS.has_feature("android"):
		# Android's screen_get_scale() is capped for the editor viewport; densityDpi is not.
		return maxf(1.0, DisplayServer.screen_get_dpi(DisplayServer.SCREEN_OF_MAIN_WINDOW) / 160.0)
	if OS.has_feature("ios"):
		return maxf(1.0, DisplayServer.screen_get_scale(DisplayServer.SCREEN_OF_MAIN_WINDOW))
	return 1.0


## Position relative to the parent instead of a fixed design canvas.
static func place_anchored(node: Control, point: Vector2, alignment: Vector2, size: Vector2, inset: Vector2) -> void:
	node.anchor_left = point.x
	node.anchor_right = point.x
	node.anchor_top = point.y
	node.anchor_bottom = point.y
	node.grow_horizontal = _grow_direction(alignment.x)
	node.grow_vertical = _grow_direction(alignment.y)
	var origin := inset - size * alignment
	node.offset_left = origin.x
	node.offset_top = origin.y
	node.offset_right = origin.x + size.x
	node.offset_bottom = origin.y + size.y


static func _grow_direction(alignment: float) -> Control.GrowDirection:
	if alignment >= 1.0:
		return Control.GROW_DIRECTION_BEGIN
	if alignment <= 0.0:
		return Control.GROW_DIRECTION_END
	return Control.GROW_DIRECTION_BOTH


## Convert CSS/display pixel measurements to the project's logical 1280x720 design units.
## Godot canvas stretch scales the logical viewport down on narrow portrait screens.
static func display_scale(viewport_size: Vector2, screen_size: Vector2) -> float:
	return maxf(0.05, screen_size.x / maxf(1.0, viewport_size.x))


static func display_units(value: float, scale: float) -> float:
	return value / maxf(0.05, scale)


## Phones in landscape and low-resolution handheld consoles keep a 16:9 logical
## canvas but scale it down until small labels and touch targets become unreadable.
## Use CSS-pixel layout for those screens instead of the 1280x720 desktop offsets.
static func is_compact_landscape(screen_size: Vector2) -> bool:
	return (
		screen_size.x >= screen_size.y
		and (
			screen_size.y <= COMPACT_LANDSCAPE_MAX_HEIGHT
			or screen_size.x <= COMPACT_HANDHELD_MAX_WIDTH
			or (
				screen_size.x <= DESIGN_W + 0.5
				and screen_size.y > DESIGN_H + 0.5
				and screen_size.y <= COMPACT_HANDHELD_MAX_HEIGHT
			)
		)
	)


## Insets in the same logical units as screen_size().
static func safe_area_insets() -> Vector4:
	if OS.has_feature("web"):
		var raw := str(JavaScriptBridge.eval(
			"""(() => {
				const e = document.createElement('div');
				e.style.cssText = 'position:fixed;inset:0;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left);visibility:hidden;pointer-events:none';
				document.body.appendChild(e);
				const s = getComputedStyle(e);
				const v = [s.paddingLeft, s.paddingTop, s.paddingRight, s.paddingBottom].map(x => parseFloat(x) || 0);
				e.remove();
				return JSON.stringify(v);
			})()""",
			true
		))
		var parsed: Variant = GameSettings.parse_web_json(raw)
		if parsed is Array and (parsed as Array).size() >= 4:
			var insets := Vector4(float(parsed[0]), float(parsed[1]), float(parsed[2]), float(parsed[3]))
			if OS.has_feature("baidu_h5"):
				# Baidu's WebView overlays its status bar and return button even when CSS reports zero.
				insets.y = maxf(insets.y, 44.0)
				insets.w = maxf(insets.w, 86.0)
			return insets
	var window_size := DisplayServer.window_get_size()
	if window_size.x <= 0 or window_size.y <= 0:
		return Vector4.ZERO
	var window_rect := Rect2i(DisplayServer.window_get_position(), window_size)
	var safe_rect := DisplayServer.get_display_safe_area()
	var inner := Rect2(safe_rect).intersection(Rect2(window_rect))
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return Vector4.ZERO
	return Vector4(
		maxf(0.0, inner.position.x - window_rect.position.x),
		maxf(0.0, inner.position.y - window_rect.position.y),
		maxf(0.0, window_rect.end.x - inner.end.x),
		maxf(0.0, window_rect.end.y - inner.end.y)
	) / _native_density()


## Apply a device-pixel font scale while retaining the unscaled theme values.
static func scale_theme_fonts(root: Control, factor: float) -> void:
	for node in root.find_children("*", "Control", true, false):
		var control := node as Control
		var base_sizes: Dictionary = control.get_meta("layout_base_font_sizes", {}) as Dictionary
		for theme_key in ["font_size", "font_size_hbox"]:
			if not base_sizes.has(theme_key):
				var original := control.get_theme_font_size(theme_key)
				if original > 0:
					base_sizes[theme_key] = original
		control.set_meta("layout_base_font_sizes", base_sizes)
		for theme_key in base_sizes.keys():
			control.add_theme_font_size_override(str(theme_key), maxi(8, int(round(float(base_sizes[theme_key]) * factor))))
