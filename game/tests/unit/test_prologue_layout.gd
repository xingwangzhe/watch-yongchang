extends GutTest

const PrologueScript := preload("res://scripts/actors/prologue.gd")

var _prologue: Object


func before_each() -> void:
	_prologue = PrologueScript.new()


func after_each() -> void:
	_prologue.free()


func test_wide_viewport_ground_and_water_fill_the_whole_width() -> void:
	var view_size := Vector2(1920.0, 962.0)
	var ground: Rect2 = _prologue.ground_rect(view_size)
	var water: Rect2 = _prologue.water_rect(view_size)
	assert_eq(ground.position.x, 0.0)
	assert_eq(ground.size.x, view_size.x)
	assert_eq(ground.end.y, view_size.y)
	assert_eq(water.position.x, 0.0)
	assert_eq(water.size.x, view_size.x)


func test_wide_viewport_centers_the_1280_stage_and_its_markers() -> void:
	assert_eq(_prologue.stage_offset_for_width(1280.0), 0.0)
	assert_eq(_prologue.stage_offset_for_width(1920.0), 320.0)
	assert_eq(_prologue.stage_offset_for_width(2560.0), 640.0)
	var lamp: Vector2 = _prologue.marker_position("lamp", 1920.0)
	var stake: Vector2 = _prologue.marker_position("stake", 1920.0)
	var banner: Vector2 = _prologue.marker_position("banner", 1920.0)
	assert_eq(lamp, Vector2(1206.0, 218.0))
	assert_eq(stake, Vector2(1378.0, 410.0))
	assert_eq(banner, Vector2(824.0, 486.0))
	for point in [lamp, stake, banner]:
		assert_true(point.x > 0.0 and point.x < 1920.0)


func test_stage_does_not_shift_left_on_narrow_viewports() -> void:
	assert_eq(_prologue.stage_offset_for_width(960.0), 0.0)
	assert_eq(_prologue.marker_position("banner", 960.0), Vector2(504.0, 486.0))


func test_player_follows_stage_when_viewport_becomes_wider() -> void:
	assert_eq(
		_prologue.shift_player_x_for_view_change(640.0, 1280.0, 1920.0),
		960.0
	)
	assert_eq(
		_prologue.shift_player_x_for_view_change(960.0, 1920.0, 1280.0),
		640.0
	)


func test_portrait_stage_moves_below_header_and_subtitles() -> void:
	var view := Vector2(1280.0, 2328.0)
	var offset: float = _prologue.stage_draw_offset_y(view)
	assert_eq(_prologue.stage_draw_offset_y(Vector2(1280.0, 720.0)), 0.0)
	assert_gt(offset + 218.0, view.y * 0.48)
	assert_lt(offset + 630.0, view.y * 0.75)


func test_patrol_checks_lights_in_order_before_allowing_boundary_work() -> void:
	var scene := load("res://scenes/prologue.tscn") as PackedScene
	var prologue := scene.instantiate()
	add_child_autofree(prologue)
	await wait_process_frames(2)
	prologue.story._skip_all()
	var done: Dictionary = prologue.get("_done")
	var objective := prologue.get("_objective") as Label
	var progress := prologue.get("_progress") as Label
	var lamp: Vector2 = prologue.call("_marker_position", "lamp")
	var stake: Vector2 = prologue.call("_marker_position", "stake")
	var banner: Vector2 = prologue.call("_marker_position", "banner")
	var first: Vector2 = prologue.call("_patrol_point", 0)
	var second: Vector2 = prologue.call("_patrol_point", 1)

	prologue.set("_player_pos", lamp)
	prologue.call("_update_tutorial")
	assert_true(objective.text.contains(Locale.t("prologue.lamp")))
	prologue.call("_try_interact")
	assert_true(bool(done["lamp"]))
	assert_eq(progress.text, Locale.t("prologue.progress", {"done": 1}))

	prologue.set("_player_pos", stake)
	prologue.call("_try_interact")
	assert_false(bool(done["stake"]))
	assert_eq(objective.text, Locale.t("prologue.patrol_walk"))

	prologue.set("_player_pos", second)
	prologue.call("_update_tutorial")
	assert_eq(prologue.get("_patrol_steps"), 0)
	prologue.set("_player_pos", first)
	prologue.call("_update_tutorial")
	assert_eq(prologue.get("_patrol_steps"), 1)
	assert_eq(objective.text, Locale.t("prologue.goal_patrol", {"done": 1}))
	prologue.set("_player_pos", second)
	prologue.call("_update_tutorial")
	assert_eq(prologue.get("_patrol_steps"), 2)
	assert_eq(progress.text, Locale.t("prologue.progress", {"done": 2}))

	prologue.set("_player_pos", stake)
	prologue.call("_try_interact")
	assert_true(bool(done["stake"]))
	assert_eq(progress.text, Locale.t("prologue.progress", {"done": 3}))
	prologue.set("_player_pos", banner)
	prologue.call("_try_interact")
	assert_true(bool(done["banner"]))
	assert_true(bool(prologue.get("_complete")))
	assert_true((prologue.get("_continue") as Button).visible)
	assert_false((prologue.get("_touch_controls") as PrologueTouchControls).enabled)
	assert_eq(progress.text, Locale.t("prologue.progress", {"done": 4}))


func test_interacting_outside_marker_range_gives_recoverable_bilingual_feedback() -> void:
	var scene := load("res://scenes/prologue.tscn") as PackedScene
	var prologue := scene.instantiate()
	add_child_autofree(prologue)
	await wait_process_frames(2)
	prologue.story._skip_all()
	await wait_process_frames(1)

	var objective := prologue.get("_objective") as Label
	var player_pos: Vector2 = prologue.get("_player_pos")
	var marker_pos: Vector2 = prologue.call("_marker_position", "lamp")
	var done: Dictionary = prologue.get("_done")
	assert_gt(player_pos.distance_to(marker_pos), 70.0)
	prologue.call("_try_interact")
	assert_eq(objective.text, Locale.t("prologue.too_far"))
	assert_false(bool(done["lamp"]), "a rejected interaction must keep the objective pending")
	prologue.get("_interaction_hint_timer").stop()
	prologue.call("_restore_objective_after_interaction_hint")
	assert_eq(objective.text, Locale.t("prologue.goal_lamp"))

	var original_language := Locale.current
	Locale.set_language("en", false)
	assert_false(Locale.t("prologue.too_far").is_empty())
	Locale.set_language(original_language, false)


func test_compact_prologue_skip_stays_at_right_and_is_tappable() -> void:
	var viewport := get_viewport()
	var original: Vector2i = viewport.size
	viewport.size = Vector2i(1600, 720)
	var scene := load("res://scenes/prologue.tscn") as PackedScene
	var prologue := scene.instantiate()
	add_child_autofree(prologue)
	await wait_process_frames(2)
	var logical := Vector2(1600, 720)
	var display := Vector2(844, 390)
	prologue.call("_apply_ui_layout", logical, display)
	await wait_process_frames(2)
	var skip := prologue.get("_skip") as Button
	var title := prologue.get("_title_label") as Label
	assert_gt(skip.get_global_rect().position.x, logical.x * 0.7)
	assert_gte(skip.size.y * display.y / logical.y, 43.0)
	assert_false(skip.get_global_rect().intersects(title.get_global_rect()))
	viewport.size = original
