extends GutTest

const TouchScrollScript := preload("res://scripts/ui/touch_scroll.gd")


func test_touch_drag_scrolls_before_child_controls_while_tap_remains_unhandled() -> void:
	assert_true(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false))
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child_autofree(host)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(20.0, 20.0)
	scroll.size = Vector2(280.0, 300.0)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	TouchScrollScript.enable(scroll, 8)
	host.add_child(scroll)
	var content := Control.new()
	content.custom_minimum_size = Vector2(260.0, 1000.0)
	scroll.add_child(content)
	await wait_process_frames(3)
	assert_gt(scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page, 0.0)

	var bridge := scroll.find_child("TouchDragBridge", true, false) as Node
	var drag_starts: Array[bool] = []
	bridge.connect("user_dragged", func() -> void: drag_starts.append(true))
	var down := InputEventScreenTouch.new()
	down.index = 2
	down.pressed = true
	down.position = Vector2(100.0, 200.0)
	bridge.call("_input", down)
	var second_down := InputEventScreenTouch.new()
	second_down.index = 3
	second_down.pressed = true
	second_down.position = Vector2(100.0, 200.0)
	bridge.call("_input", second_down)
	var second_drag := InputEventScreenDrag.new()
	second_drag.index = 3
	second_drag.position = Vector2(100.0, 80.0)
	second_drag.relative = Vector2(0.0, -120.0)
	bridge.call("_input", second_drag)
	assert_eq(scroll.scroll_vertical, 0, "a second finger must not steal the captured scroll gesture")
	var drag := InputEventScreenDrag.new()
	drag.index = 2
	drag.position = Vector2(100.0, 120.0)
	drag.relative = Vector2(0.0, -80.0)
	bridge.call("_input", drag)
	assert_gt(scroll.scroll_vertical, 0, "a touch drag must move the native scroll offset")
	assert_eq(drag_starts.size(), 1, "the bridge must emit once when a drag passes the deadzone")

	var before_tap := scroll.scroll_vertical
	var tap_down := InputEventScreenTouch.new()
	tap_down.index = 3
	tap_down.pressed = true
	tap_down.position = Vector2(100.0, 200.0)
	bridge.call("_input", tap_down)
	var tap_up := InputEventScreenTouch.new()
	tap_up.index = 3
	tap_up.pressed = false
	tap_up.position = tap_down.position
	bridge.call("_input", tap_up)
	assert_eq(scroll.scroll_vertical, before_tap, "a tap must not turn into scrolling")
	assert_eq(scroll.scroll_deadzone, 8)
	TouchScrollScript.enable(scroll, 12)
	assert_eq(scroll.find_children("TouchDragBridge", "Node", false, false).size(), 1, "enabling twice must not install duplicate gesture handlers")
