extends GutTest

var _tutorial_seen_before := false
var _touch_hud_before := false
var _auto_hide_before := true
var _gamepad_override_before := -1
var _gamepad_connected_before := false


func before_each() -> void:
	_tutorial_seen_before = bool(SaveSystem.data.get("tutorial_seen", false))
	_touch_hud_before = GameSettings.touch_hud_enabled
	_auto_hide_before = GameSettings.touch_hud_auto_hide_with_gamepad
	_gamepad_override_before = GameSettings.gamepad_connected_override
	_gamepad_connected_before = GameSettings.gamepad_connected
	SaveSystem.data["tutorial_seen"] = true
	InputSetup.ensure_defaults()


func after_each() -> void:
	SaveSystem.data["tutorial_seen"] = _tutorial_seen_before
	GameSettings.touch_hud_enabled = _touch_hud_before
	GameSettings.touch_hud_auto_hide_with_gamepad = _auto_hide_before
	GameSettings.gamepad_connected_override = _gamepad_override_before
	GameSettings.gamepad_connected = _gamepad_connected_before
	for action in InputSetup.ORDER:
		if Input.is_action_pressed(action):
			Input.action_release(action)
	Input.flush_buffered_events()


func test_android_gamepad_defaults_cover_movement_combat_and_actions() -> void:
	InputSetup.reset_to_defaults()
	assert_true(_has_axis("move_left", JOY_AXIS_LEFT_X, -1.0))
	assert_true(_has_axis("move_right", JOY_AXIS_LEFT_X, 1.0))
	assert_true(_has_axis("move_up", JOY_AXIS_LEFT_Y, -1.0))
	assert_true(_has_axis("move_down", JOY_AXIS_LEFT_Y, 1.0))
	assert_true(_has_button("move_left", JOY_BUTTON_DPAD_LEFT))
	assert_true(_has_button("move_right", JOY_BUTTON_DPAD_RIGHT))
	assert_true(_has_button("move_up", JOY_BUTTON_DPAD_UP))
	assert_true(_has_button("move_down", JOY_BUTTON_DPAD_DOWN))
	assert_true(_has_button("attack", JOY_BUTTON_A))
	assert_true(_has_button("dash", JOY_BUTTON_B))
	assert_true(_has_button("interact", JOY_BUTTON_X))
	assert_true(_has_button("toggle_codex", JOY_BUTTON_Y))
	assert_true(_has_button("toggle_auto_attack", JOY_BUTTON_BACK))
	assert_true(_has_button("ui_accept", JOY_BUTTON_A))
	assert_true(_has_button("ui_cancel", JOY_BUTTON_B))
	assert_true(_has_button("ui_up", JOY_BUTTON_DPAD_UP))
	assert_true(_has_button("ui_down", JOY_BUTTON_DPAD_DOWN))
	assert_true(_has_button("ui_left", JOY_BUTTON_DPAD_LEFT))
	assert_true(_has_button("ui_right", JOY_BUTTON_DPAD_RIGHT))
	assert_true(_has_button("ui_focus_next", JOY_BUTTON_RIGHT_SHOULDER))
	assert_true(_has_button("ui_focus_prev", JOY_BUTTON_LEFT_SHOULDER))
	assert_true(_has_key("pause", KEY_ESCAPE))
	assert_true(_has_button("pause", JOY_BUTTON_START))


func test_start_pauses_battle_while_b_dashes_and_closes_the_pause_panel() -> void:
	var run := (load("res://scenes/run.tscn") as PackedScene).instantiate()
	add_child_autofree(run)
	await wait_process_frames(3)
	run.story._skip_all()
	await wait_process_frames(2)
	run._set_pause(false)
	var dash_cd_before := float(run.get("_dash_cd"))
	run._unhandled_input(_joypad_event(JOY_BUTTON_B))
	assert_false(bool(run.get("_paused")), "B must not open pause during live combat")
	assert_gt(float(run.get("_dash_cd")), dash_cd_before, "B must remain mapped to dash")
	run._unhandled_input(_joypad_event(JOY_BUTTON_START))
	assert_true(bool(run.get("_paused")), "Start must open the pause panel")
	run._unhandled_input(_joypad_event(JOY_BUTTON_B))
	assert_false(bool(run.get("_paused")), "B must close the pause panel")


func test_connected_gamepad_hides_touch_hud_until_touch_reveals_it() -> void:
	GameSettings.touch_hud_enabled = true
	GameSettings.touch_hud_auto_hide_with_gamepad = true
	GameSettings.gamepad_connected = true
	var controls := TouchControls.new()
	add_child_autofree(controls)
	await wait_process_frames(1)
	controls.call("_layout_for", Vector2(1280.0, 960.0), Vector2(1024.0, 768.0))
	assert_false(controls.visible, "a connected gamepad must hide the touch HUD by default")
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = (
		controls.get("_joystick_center") as Vector2
		+ Vector2(controls.joystick_radius * 0.8, 0.0)
	)
	controls._input(press)
	assert_true(controls.visible, "the first touch must temporarily restore the touch HUD")
	assert_gt(controls.move_vector.x, 0.0, "the restoring touch must also control movement")
	controls._input(_joypad_event(JOY_BUTTON_A))
	assert_false(controls.visible, "gamepad input must hide the touch HUD again")
	assert_eq(controls.move_vector, Vector2.ZERO, "hiding touch controls must release movement")


func test_modal_blocks_touch_without_forgetting_controller_preference() -> void:
	GameSettings.touch_hud_enabled = true
	GameSettings.touch_hud_auto_hide_with_gamepad = true
	GameSettings.gamepad_connected = false
	var controls := TouchControls.new()
	add_child_autofree(controls)
	await wait_process_frames(1)
	assert_true(controls.visible)
	controls.move_vector = Vector2.RIGHT
	controls.set_modal_blocked(true)
	assert_false(controls.visible)
	assert_false(controls.is_processing_input())
	assert_eq(controls.move_vector, Vector2.ZERO)
	GameSettings.gamepad_connected = true
	controls.set_modal_blocked(false)
	assert_false(controls.visible)
	GameSettings.gamepad_connected = false
	controls.call("_on_game_settings_changed")
	assert_true(controls.visible)


func test_touch_hud_gamepad_auto_hide_can_be_disabled() -> void:
	assert_false(
		TouchControls.should_show_by_default(
			Vector2(1280.0, 960.0),
			true,
			false,
			false,
			true,
			true,
			true
		),
		"connected gamepad must hide touch controls when auto-hide is enabled"
	)
	assert_true(
		TouchControls.should_show_by_default(
			Vector2(1280.0, 960.0),
			true,
			false,
			false,
			true,
			true,
			false
		),
		"auto-hide off must keep touch controls visible with a gamepad connected"
	)


func test_joypad_axis_event_moves_the_live_player() -> void:
	InputSetup.reset_to_defaults()
	var run := (load("res://scenes/run.tscn") as PackedScene).instantiate()
	add_child_autofree(run)
	await wait_process_frames(3)
	run.story._skip_all()
	await wait_process_frames(2)
	var start := run.player["pos"] as Vector2
	var stick := InputEventJoypadMotion.new()
	stick.device = 0
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 0.85
	Input.parse_input_event(stick)
	Input.flush_buffered_events()
	assert_true(Input.is_action_pressed("move_right"), "physical left-stick motion must reach move_right")
	run._update_player(0.25)
	assert_gt(
		(run.player["pos"] as Vector2).x,
		start.x,
		"the same mapped controller input must move the live player"
	)
	var release_stick := InputEventJoypadMotion.new()
	release_stick.device = 0
	release_stick.axis = JOY_AXIS_LEFT_X
	release_stick.axis_value = 0.0
	Input.parse_input_event(release_stick)
	Input.flush_buffered_events()
	assert_false(Input.is_action_pressed("move_right"), "neutral stick must stop movement")


func test_android_touch_swipe_moves_the_live_player_and_attack_button_reaches_run() -> void:
	var run := (load("res://scenes/run.tscn") as PackedScene).instantiate()
	add_child_autofree(run)
	await wait_process_frames(3)
	run.story._skip_all()
	await wait_process_frames(2)
	var controls := run.touch_controls as TouchControls
	controls.force_visible = true
	controls._apply_visibility()
	controls._layout_for(Vector2(1280.0, 720.0), Vector2(1920.0, 1280.0))
	var start := run.player["pos"] as Vector2
	var center := controls._joystick_center
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = center
	controls._input(press)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = center + Vector2(controls.joystick_radius * 0.8, 0.0)
	drag.relative = drag.position - center
	controls._input(drag)
	assert_gt(controls.move_vector.x, 0.0, "swipe from the virtual stick must create rightward input")
	run._update_player(0.25)
	assert_gt((run.player["pos"] as Vector2).x, start.x, "virtual stick input must move the live player")
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = drag.position
	controls._input(release)
	var attack := InputEventScreenTouch.new()
	attack.index = 1
	attack.pressed = true
	attack.position = controls._attack_center
	controls._input(attack)
	assert_true(run._touch_attack_held, "touch attack control must reach the live run scene")


func _has_axis(action: String, axis: int, value: float) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion:
			var motion := event as InputEventJoypadMotion
			if motion.axis == axis and is_equal_approx(motion.axis_value, value):
				return true
	return false


func _has_button(action: String, button: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return true
	return false


func _has_key(action: String, key: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			var code := int(key_event.physical_keycode)
			if code <= 0:
				code = int(key_event.keycode)
			if code == key:
				return true
	return false


func _joypad_event(button: int) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = true
	return event
