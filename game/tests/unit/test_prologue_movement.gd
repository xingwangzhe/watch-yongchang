extends GutTest

const PrologueScript := preload("res://scripts/actors/prologue.gd")
const STEP := 1.0 / 60.0


func test_movement_accelerates_and_brakes_without_drifting() -> void:
	var prologue := PrologueScript.new()
	var start: Vector2 = prologue._player_pos
	prologue._move_player(Vector2.RIGHT, STEP)
	assert_gt(prologue._player_pos.x, start.x)
	assert_lt(prologue._player_velocity.length(), PrologueScript.PLAYER_SPEED)
	for tick in range(8):
		prologue._move_player(Vector2.RIGHT, STEP)
	assert_almost_eq(prologue._player_velocity.length(), PrologueScript.PLAYER_SPEED, 0.001)
	var release: Vector2 = prologue._player_pos
	for tick in range(4):
		prologue._move_player(Vector2.ZERO, STEP)
	assert_eq(prologue._player_velocity, Vector2.ZERO)
	assert_lt(prologue._player_pos.distance_to(release), 10.0)
	assert_false(prologue._player_moving)
	prologue.free()


func test_diagonal_speed_and_stage_boundary() -> void:
	var prologue := PrologueScript.new()
	prologue._stage_offset_cache = 320.0
	prologue._player_pos = Vector2(1529.0, 480.0)
	for tick in range(8):
		prologue._move_player(Vector2(1.0, -1.0), STEP)
	assert_almost_eq(prologue._player_pos.x, 1530.0, 0.001)
	assert_lt(prologue._player_pos.y, 480.0, "tangential motion remains available against the boundary")
	assert_eq(prologue._player_velocity.x, 0.0)
	prologue._player_pos = Vector2(900.0, 480.0)
	for tick in range(8):
		prologue._move_player(Vector2(-1.0, -1.0), STEP)
	assert_almost_eq(prologue._player_velocity.length(), PrologueScript.PLAYER_SPEED, 0.001)
	assert_true(prologue._player_facing_left)
	prologue.free()


func test_touch_joystick_captures_only_its_zone_and_releases_on_cancel_or_resize() -> void:
	var controls := PrologueTouchControls.new()
	add_child_autofree(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	controls.size = Vector2(1280.0, 720.0)
	controls._apply_layout(controls.size, controls.size)
	controls.enabled = true
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.index = 2
	touch.position = Vector2(280.0, 420.0)
	controls._input(touch)
	assert_eq(controls._move_touch, -1)
	touch.position = controls._joystick_rest_position() + Vector2(12.0, 0.0)
	controls._input(touch)
	assert_gt(controls.move_vector.x, 0.0)
	assert_lt(controls.move_vector.x, 0.03, "first motion past the deadzone must start near zero")
	var drag := InputEventScreenDrag.new()
	drag.index = touch.index
	drag.position = touch.position + Vector2(150.0, -150.0)
	controls._input(drag)
	assert_almost_eq(controls.move_vector.length(), 1.0, 0.001)
	touch.canceled = true
	controls._input(touch)
	assert_eq(controls.move_vector, Vector2.ZERO)
	assert_eq(controls._move_touch, -1)
	touch.canceled = false
	controls._input(touch)
	controls._apply_layout(Vector2(1280.0, 2329.0), Vector2(362.0, 658.0))
	assert_eq(controls.move_vector, Vector2.ZERO)
	assert_eq(controls._move_touch, -1)


func test_scene_reads_movement_action_only_after_story_and_stops_on_focus_loss() -> void:
	var prologue := PrologueScript.new()
	add_child_autofree(prologue)
	var start: Vector2 = prologue._player_pos
	Input.action_press("move_right")
	prologue._physics_process(STEP)
	assert_eq(prologue._player_pos, start)
	prologue.story._skip_all()
	prologue._physics_process(STEP)
	assert_gt(prologue._player_pos.x, start.x)
	prologue.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_eq(prologue._player_velocity, Vector2.ZERO)
	var paused: Vector2 = prologue._player_pos
	prologue._physics_process(STEP)
	assert_eq(prologue._player_pos, paused)
	Input.action_release("move_right")
