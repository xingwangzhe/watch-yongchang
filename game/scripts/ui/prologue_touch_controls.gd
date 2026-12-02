class_name PrologueTouchControls
extends Control
## 序章专用轻量触控：移动摇杆与交互键，不显示正篇攻击按钮。

signal interact_pressed
signal reveal_requested

const UI_FONT := preload("res://assets/fonts/LXGWWenKai-Regular.tres")
const GOLD := Color("#e1b35a")
const PAPER := Color("#efe1c2")
const JOYSTICK_RADIUS := 68.0
const JOYSTICK_DEADZONE := 0.16
const JOYSTICK_ICON := preload("res://assets/icons/game_icons/card_compass.svg")
const INTERACT_SIZE := Vector2(156.0, 82.0)

var enabled := false:
	set(value):
		enabled = value
		if not enabled:
			release_all()
		else:
			queue_redraw()
var move_vector := Vector2.ZERO
var _move_touch := -1
var _move_center := Vector2.ZERO
var _move_point := Vector2.ZERO
var _scale_x := 1.0
var _scale_y := 1.0
var _joystick_radius := JOYSTICK_RADIUS
var _safe_bottom := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process_input(true)
	resized.connect(_refresh_layout)
	get_viewport().size_changed.connect(_refresh_layout)
	_refresh_layout()


func _refresh_layout() -> void:
	var css_size := _css_view_size()
	_apply_layout(size, css_size)


func _apply_layout(view_size: Vector2, css_size: Vector2) -> void:
	if css_size.x <= 0.0 or css_size.y <= 0.0:
		return
	_scale_x = view_size.x / css_size.x
	_scale_y = view_size.y / css_size.y
	_safe_bottom = _read_safe_bottom_inset() * _scale_y
	_joystick_radius = JOYSTICK_RADIUS * minf(_scale_x, _scale_y)
	release_all()


func _css_view_size() -> Vector2:
	if OS.has_feature("web"):
		var parsed: Variant = GameSettings.parse_web_json(str(JavaScriptBridge.eval("JSON.stringify([window.innerWidth, window.innerHeight])", true)))
		if parsed is Array and (parsed as Array).size() >= 2:
			return Vector2(float(parsed[0]), float(parsed[1]))
	return Vector2(get_window().size)


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if not visible:
		if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
			reveal_requested.emit()
		if not visible:
			return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.canceled or not touch.pressed:
			if touch.index == _move_touch:
				release_all()
				get_viewport().set_input_as_handled()
			return
		if _interact_rect().has_point(touch.position):
			interact_pressed.emit()
			get_viewport().set_input_as_handled()
			return
		var rest := _joystick_rest_position()
		var hit_radius := _joystick_radius + 12.0 * minf(_scale_x, _scale_y)
		if _move_touch < 0 and touch.position.distance_squared_to(rest) <= hit_radius * hit_radius:
			_move_touch = touch.index
			_move_center = rest
			_update_move(touch.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _move_touch:
			_update_move(drag.position)
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()


func release_all() -> void:
	_move_touch = -1
	move_vector = Vector2.ZERO
	_move_center = _joystick_rest_position()
	_move_point = _move_center
	queue_redraw()


func _update_move(position: Vector2) -> void:
	_move_point = _move_center + (position - _move_center).limit_length(_joystick_radius)
	var vector := (_move_point - _move_center) / maxf(_joystick_radius, 1.0)
	var strength := clampf(inverse_lerp(JOYSTICK_DEADZONE, 1.0, vector.length()), 0.0, 1.0)
	move_vector = vector.normalized() * strength
	queue_redraw()


func _interact_rect() -> Rect2:
	var size_value := _interact_size()
	return Rect2(
		Vector2(size.x - size_value.x - 18.0 * _scale_x, size.y - size_value.y - _bottom_inset() * _scale_y - _safe_bottom),
		size_value
	)


func _interact_size() -> Vector2:
	return INTERACT_SIZE * Vector2(_scale_x, _scale_y)


func _joystick_rest_position() -> Vector2:
	return Vector2(18.0 * _scale_x + _joystick_radius, size.y - _bottom_inset() * _scale_y - _safe_bottom - _joystick_radius)


func _read_safe_bottom_inset() -> float:
	if not OS.has_feature("web"):
		return 0.0
	var raw: Variant = JavaScriptBridge.eval(
		"""(() => { const e=document.createElement('div'); e.style.cssText='position:fixed;inset:0;visibility:hidden;padding-bottom:env(safe-area-inset-bottom)'; document.body.appendChild(e); const n=parseFloat(getComputedStyle(e).paddingBottom)||0; e.remove(); return n; })()""",
		true
	)
	return float(raw)


func _bottom_inset() -> float:
	# Baidu's embedded WebView reserves a fixed 86 px strip for its own controls.
	return 86.0 if OS.has_feature("baidu_h5") else 34.0


func _draw() -> void:
	if not enabled:
		return
	var rest := _joystick_rest_position()
	var stick := _move_point if _move_touch >= 0 else rest
	draw_circle(rest, _joystick_radius, Color(0.02, 0.03, 0.03, 0.34))
	draw_arc(rest, _joystick_radius, 0.0, TAU, 40, Color(GOLD, 0.72), 2.0, true)
	var icon_scale := minf(_scale_x, _scale_y)
	var base_size := Vector2.ONE * 48.0 * icon_scale
	draw_texture_rect(JOYSTICK_ICON, Rect2(rest - base_size * 0.5, base_size), false, Color(GOLD, 0.60))
	var knob_radius := 30.0 * icon_scale
	draw_circle(stick, knob_radius, Color(0.02, 0.03, 0.03, 0.96))
	draw_arc(stick, knob_radius, 0.0, TAU, 24, Color(PAPER, 0.96), 2.0 * icon_scale, true)
	var thumb_size := Vector2.ONE * 40.0 * icon_scale
	draw_texture_rect(JOYSTICK_ICON, Rect2(stick - thumb_size * 0.5, thumb_size), false, Color(PAPER))
	var button := _interact_rect()
	draw_rect(button, Color(0.04, 0.05, 0.05, 0.76), true)
	draw_rect(button, Color(GOLD, 0.9), false, 2.0)
	var text_scale := minf(_scale_x, _scale_y)
	draw_string(UI_FONT, button.position + Vector2(0.0, button.size.y * 0.60), Locale.t("prologue.touch_interact"), HORIZONTAL_ALIGNMENT_CENTER, button.size.x, maxi(20, roundi(26.0 * text_scale)), PAPER)
	draw_string(UI_FONT, rest + Vector2(-_joystick_radius, _joystick_radius + 25.0 * text_scale), Locale.t("prologue.touch_move"), HORIZONTAL_ALIGNMENT_CENTER, _joystick_radius * 2.0, maxi(18, roundi(20.0 * text_scale)), PAPER)
