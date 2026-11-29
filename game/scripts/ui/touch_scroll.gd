extends Node

signal user_dragged

var _scroll: ScrollContainer
var _deadzone := 8.0
var _touch_index := -1
var _start_position := Vector2.ZERO
var _last_position := Vector2.ZERO
var _dragging := false


static func enable(scroll: ScrollContainer, deadzone: int = 8) -> void:
	if not is_instance_valid(scroll):
		return
	if scroll.find_child("TouchDragBridge", false, false) != null:
		return
	scroll.scroll_deadzone = maxi(1, deadzone)
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	var bridge := load("res://scripts/ui/touch_scroll.gd").new() as Node
	bridge.name = "TouchDragBridge"
	bridge.set("_scroll", scroll)
	bridge.set("_deadzone", float(maxi(1, deadzone)))
	scroll.add_child(bridge)


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_scroll) or not _scroll.is_visible_in_tree():
		_reset()
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _touch_index < 0 and _scroll.get_global_rect().has_point(touch.position):
				_touch_index = touch.index
				_start_position = touch.position
				_last_position = touch.position
				_dragging = false
		elif touch.index == _touch_index:
			if _dragging:
				get_viewport().set_input_as_handled()
			_reset()
		return
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index != _touch_index:
			return
		if not _dragging and drag.position.distance_to(_start_position) < _deadzone:
			return
		if not _dragging:
			_dragging = true
			user_dragged.emit()
		var bar := _scroll.get_v_scroll_bar()
		var maximum := maxi(0, roundi(bar.max_value - bar.page))
		_scroll.scroll_vertical = clampi(
			_scroll.scroll_vertical - roundi(drag.position.y - _last_position.y),
			0,
			maximum
		)
		_last_position = drag.position
		get_viewport().set_input_as_handled()


func _reset() -> void:
	_touch_index = -1
	_start_position = Vector2.ZERO
	_last_position = Vector2.ZERO
	_dragging = false
