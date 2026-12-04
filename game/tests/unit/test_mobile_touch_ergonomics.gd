extends GutTest

const BAIDU_CONTROLS := preload("res://scenes/components/baidu_run_touch_controls.tscn")


func test_touch_geometry_keeps_controls_large_separate_and_in_thumb_reach() -> void:
	var screens := [
		Vector2(320, 568), Vector2(360, 640), Vector2(390, 844), Vector2(480, 920),
		Vector2(568, 320), Vector2(640, 360), Vector2(866, 363), Vector2(1024, 768),
	]
	for embedded in [false, true]:
		var controls := _controls(embedded)
		for screen: Vector2 in screens:
			var density := 1280.0 / screen.x
			var safe := Vector4(0, 24, 0, 24) if screen.y > screen.x else Vector4(24, 0, 24, 12)
			controls._safe_left = safe.x * density
			controls._safe_top = safe.y * density
			controls._safe_right = safe.z * density
			controls._safe_bottom = safe.w * density
			controls._layout_for(screen * density, screen)
			_assert_touch_geometry(controls, screen, safe, density)


func _assert_touch_geometry(controls: TouchControls, screen: Vector2, safe: Vector4, density: float) -> void:
	var buttons := [
		[controls._joystick_center, controls.joystick_radius], [controls._attack_center, controls.attack_radius],
		[controls._dash_center, controls.dash_radius], [controls._auto_center, controls.auto_radius],
	]
	var context := "%s Baidu=%s" % [screen, controls.embedded_baidu]
	var bottom := screen.y - (maxf(safe.w, 86.0) if controls.embedded_baidu else safe.w)
	for i in buttons.size():
		var center := buttons[i][0] as Vector2 / density
		var radius := float(buttons[i][1]) / density
		assert_gte(radius * 2.0, 44.0, "%s target %d must be at least 44px" % [context, i])
		assert_gte(center.x - radius, safe.x + 8.0, context)
		assert_lte(center.x + radius, screen.x - safe.z - 8.0, context)
		assert_gte(center.y - radius, safe.y + 8.0, context)
		assert_lte(center.y + radius, bottom - 8.0, context)
		if i < 2:
			assert_between(bottom - center.y, 56.0, 102.0, "%s main buttons must sit near the bottom" % context)
		if i == 0 and controls.embedded_baidu:
			assert_gte(center.x - radius, 71.99, "%s joystick must leave the Baidu return zone" % context)
		for j in range(i + 1, buttons.size()):
			var other := buttons[j][0] as Vector2 / density
			var other_radius := float(buttons[j][1]) / density
			var gap := center.distance_to(other) - radius - other_radius
			assert_gte(gap, 8.0, "%s buttons %d and %d need a dead gap" % [context, i, j])
	var attack := controls._attack_center / density
	var dash := controls._dash_center / density
	var auto := controls._auto_center / density
	assert_lte(screen.x - safe.z - attack.x, 73.0, "%s attack sits near the right thumb" % context)
	assert_lte(attack.distance_to(dash), 102.0, "%s dash is reachable from attack" % context)
	assert_lte(attack.distance_to(auto), 150.0, "%s auto is reachable from attack" % context)


func test_gap_passes_through_and_two_fingers_hold_move_and_attack_independently() -> void:
	for embedded in [false, true]:
		var controls := _controls(embedded)
		controls._layout_for(Vector2(390, 844), Vector2(390, 844))
		watch_signals(controls)
		var direction := controls._attack_center.direction_to(controls._dash_center)
		var gap := controls._attack_center + direction * (controls.attack_radius + 4.0)
		controls._input(_touch(0, gap, true))
		assert_eq(get_signal_emit_count(controls, "attack_pressed"), 0)
		assert_eq(get_signal_emit_count(controls, "dash_requested"), 0)
		assert_eq(get_signal_emit_count(controls, "auto_toggle_requested"), 0)
		assert_eq(controls.move_vector, Vector2.ZERO)
		controls._input(_touch(1, controls._joystick_center + Vector2.RIGHT * controls.joystick_radius * 0.7, true))
		controls._input(_touch(2, controls._attack_center, true))
		assert_gt(controls.move_vector.x, 0.0)
		assert_eq(get_signal_emit_count(controls, "attack_pressed"), 1)
		var cancel := _touch(1, controls._joystick_center, false)
		cancel.canceled = true
		controls._input(cancel)
		assert_eq(controls.move_vector, Vector2.ZERO)
		assert_eq(get_signal_emit_count(controls, "attack_released"), 0)
		controls._on_resized()
		assert_eq(get_signal_emit_count(controls, "attack_released"), 1)
		controls._input(_touch(3, controls._dash_center, true))
		controls._input(_touch(4, controls._auto_center, true))
		assert_eq(get_signal_emit_count(controls, "dash_requested"), 1)
		assert_eq(get_signal_emit_count(controls, "auto_toggle_requested"), 1)


func test_prologue_move_and_interact_leave_a_clear_gap_and_home_gesture_area() -> void:
	var controls := PrologueTouchControls.new()
	add_child_autofree(controls)
	for screen in [Vector2(320, 568), Vector2(640, 360)]:
		controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		controls.size = screen
		controls._apply_layout(screen, screen, Vector4(8, 16, 8, 24))
		var interact := controls._interact_rect()
		var stick := controls._joystick_rest_position()
		assert_gte(interact.position.x - stick.x - controls._joystick_radius, 8.0)
		assert_gte(interact.size.y, 44.0)
		assert_gte(controls._joystick_radius * 2.0, 44.0)
		assert_gte(screen.y - interact.end.y, 48.0)
		assert_gte(screen.y - stick.y - controls._joystick_radius, 48.0)


func _controls(embedded: bool) -> TouchControls:
	var controls := (BAIDU_CONTROLS.instantiate() as TouchControls) if embedded else TouchControls.new()
	controls.force_visible = true
	add_child_autofree(controls)
	return controls


func _touch(index: int, point: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	return event
