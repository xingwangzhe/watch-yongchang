extends "res://scripts/dev/debug_room.gd"

## 灯火圆盘光照实验房：把光源放到地图中心、四边、四角与边界外，
## 目视检查渐变圆盘是否始终以光源为圆心、是否在边界处出现矩形硬边或漂移。

const MAP_IDS := ["tideland", "crossstreet", "watergate"]
const DEBUG_SEED := 20261201
const RADII := [96.0, 232.0, 420.0]
const LIGHT_COLOR := Color(1.0, 0.86, 0.55, 0.95)

var _map_index := 0
var _case_index := 0
var _radius_index := 1
var _renderer: MapRenderer
var _layout: MapLayout
var _camera: Camera2D
var _light_center := Vector2.ZERO


func _ready() -> void:
	room_title = "灯火圆盘 · 地图边界"
	super._ready()
	_camera = Camera2D.new()
	_camera.name = "DebugCamera"
	add_child(_camera)
	_camera.make_current()
	_show_map(0)


func _draw() -> void:
	if not is_instance_valid(_camera):
		return
	var half := 7.0
	draw_line(_light_center + Vector2(-half, 0.0), _light_center + Vector2(half, 0.0), LIGHT_COLOR, 1.5)
	draw_line(_light_center + Vector2(0.0, -half), _light_center + Vector2(0.0, half), LIGHT_COLOR, 1.5)
	draw_arc(_light_center, 9.0, 0.0, TAU, 20, Color(LIGHT_COLOR.r, LIGHT_COLOR.g, LIGHT_COLOR.b, 0.5), 1.0)


func _unhandled_key_input(event: InputEvent) -> void:
	super._unhandled_key_input(event)
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_1:
		_show_map(0)
	elif key == KEY_2:
		_show_map(1)
	elif key == KEY_3:
		_show_map(2)
	elif key == KEY_LEFT:
		_move_case(-1)
	elif key == KEY_RIGHT:
		_move_case(1)
	elif key == KEY_UP:
		_change_radius(1)
	elif key == KEY_DOWN:
		_change_radius(-1)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_place_light(get_global_mouse_position())
		get_viewport().set_input_as_handled()


func _show_map(index: int) -> void:
	_map_index = posmod(index, MAP_IDS.size())
	var map_id: String = MAP_IDS[_map_index]
	var definition: Dictionary = GameData.get_maps().get(map_id, {}) as Dictionary
	if definition.is_empty():
		push_error("Debug light lab missing map %s" % map_id)
		return
	if is_instance_valid(_renderer):
		_renderer.queue_free()
	_layout = MapLayout.new()
	_layout.setup(map_id, definition)
	_renderer = MapRenderer.new()
	_renderer.name = "MapRenderer_%s" % map_id
	add_child(_renderer)
	_renderer.build(_layout, definition, DEBUG_SEED)
	_camera.zoom = Vector2(0.7, 0.7)
	_place_case(_case_index)
	queue_redraw()


func _move_case(direction: int) -> void:
	_place_case(posmod(_case_index + direction, 8))


func _change_radius(direction: int) -> void:
	_radius_index = posmod(_radius_index + direction, RADII.size())
	_place_case(_case_index)


func _place_case(index: int) -> void:
	_case_index = index
	if _layout == null:
		return
	var size: Vector2 = _layout.world_size
	var center := size * 0.5
	var edge := 36.0
	var cases := [
		center,
		Vector2(edge, center.y),
		Vector2(size.x - edge, center.y),
		Vector2(center.x, edge),
		Vector2(center.x, size.y - edge),
		Vector2(edge, edge),
		Vector2(size.x - edge, size.y - edge),
		Vector2(-edge * 3.0, -edge * 3.0),
	]
	_place_light(cases[index])


func _place_light(center: Vector2) -> void:
	_light_center = center
	var radius := float(RADII[_radius_index])
	if is_instance_valid(_renderer):
		_renderer.set_night_light(center, radius)
		_camera.position = center.clamp(Vector2.ZERO, _layout.world_size)
	var glow := MapRenderer.NightLayer.glow_rect(_light_center, radius)
	var fills := MapRenderer.NightLayer.dark_fill_rects(
		Rect2(Vector2.ZERO, _layout.world_size), glow
	)
	set_debug_text(
		"map=%s  case=%d/8  radius=%.0f  1/2/3 切地图 · ←/→ 位置 · ↑/↓ 半径 · 左键点选\n"
		% [MAP_IDS[_map_index], _case_index, radius]
		+ "圆心=(%.1f, %.1f) 光盘中心=(%.1f, %.1f) 暗块=%d"
		% [_light_center.x, _light_center.y, glow.get_center().x, glow.get_center().y, fills.size()]
	)
	queue_redraw()
