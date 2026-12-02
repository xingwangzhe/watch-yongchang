extends Node2D

const UI_FONT := preload("res://assets/fonts/LXGWWenKai-Regular.tres")
const GROUND_TEXTURE := preload("res://scripts/core/ground_texture.gd")
const PAPER := Color("#efe1c2")
const MUTED := Color("#baa98a")
const GOLD := Color("#e1b35a")
const VERMILION := Color("#c05a41")
const STAGE_WIDTH := 1280.0
const PLAYER_WALK_AREA := Rect2(70.0, 150.0, 1140.0, 480.0)
const PLAYER_SPEED := 218.0
const PLAYER_ACCELERATION := 3000.0
const PLAYER_BRAKING := 4300.0
const PLAYER_STRIDE_LENGTH := 30.0
const OBJECTIVE_ORDER := ["lamp", "stake", "banner"]
const PATROL_POINTS := [Vector2(926.0, 278.0), Vector2(988.0, 335.0)]
const INTERACTION_RADIUS := 70.0
const PATROL_RADIUS := 34.0
const TOUCH_CONTROLS_SCENE := preload("res://scenes/components/prologue_touch_controls.tscn")

var story: StoryOverlay
var narrative: NarrativePlayer
var _overlay_layer: CanvasLayer
var _narrative_data: Dictionary = {}
var _lines_by_id: Dictionary = {}
var _player_pos := Vector2(640.0, 480.0)
var _stage_offset_cache := 0.0
var _player_velocity := Vector2.ZERO
var _previous_player_pos := Vector2(640.0, 480.0)
var _player_facing_left := false
var _walk_distance := 0.0
var _player_moving := false
var _movement_focused := true
var _active := false
var _complete := false
var _done := {"lamp": false, "stake": false, "banner": false}
var _patrol_steps := 0
var _target_in_range := false
var _gamepad_hint := false
var _time := 0.0
var _ground: Texture2D
var _tanghe_idle: Texture2D
var _militia_walk: Texture2D
var _tanghe_frames := 1
var _militia_frames := 1
var _tanghe_rows := 3
var _militia_rows := 3
var _objective: Label
var _progress: Label
var _continue: Button
var _skip: Button
var _narrative_timer: Timer
var _interaction_hint_timer: Timer
var _touch_controls: PrologueTouchControls
var _ui_root: Control
var _title_label: Label
var _subtitle_label: Label
var _source_label: Label
var _rule_line: ColorRect
var _hint_label: Label
var _touch_revealed_by_user := false
var _last_gamepad_connected := false


func _ready() -> void:
	_stage_offset_cache = stage_offset_for_width(get_viewport().get_visible_rect().size.x)
	_player_pos = Vector2(_stage_offset_cache + STAGE_WIDTH * 0.5, 480.0)
	_previous_player_pos = _player_pos
	_ground = GROUND_TEXTURE.make(1386)
	_load_forge_actors()
	InputSetup.ensure_defaults()
	_narrative_data = GameData.load_json("res://data/narrative.json")
	for section in ["prologue", "main_intro"]:
		for line in _narrative_data.get(section, []) as Array:
			if line is Dictionary:
				_lines_by_id[str(line.get("id", ""))] = line
	_build_ui()
	var intro: Array = []
	var prologue_lines := _narrative_data.get("prologue", []) as Array
	for i in range(mini(2, prologue_lines.size())):
		intro.append(prologue_lines[i])
	story.finished.connect(_on_intro_finished)
	story.start(intro, Locale.t("prologue.title"))
	if intro.is_empty():
		_on_intro_finished()
	_play_sfx("res://assets/audio/sfx_wave.ogg")


func _load_forge_actors() -> void:
	var characters := GameData.get_characters()
	var tanghe := characters.get("tanghe", {}) as Dictionary
	_tanghe_idle = GameData.texture(str(tanghe.get("sprite_sheet", "")))
	_tanghe_frames = int(tanghe.get("sprite_columns", 8))
	_tanghe_rows = int(tanghe.get("sprite_rows", 3))
	var militia := characters.get("wanglu", {}) as Dictionary
	_militia_walk = GameData.texture(str(militia.get("sprite_sheet", "")))
	_militia_frames = int(militia.get("sprite_columns", 8))
	_militia_rows = int(militia.get("sprite_rows", 3))


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _physics_process(delta: float) -> void:
	var stage_offset := _stage_offset_x()
	if not is_equal_approx(stage_offset, _stage_offset_cache):
		_player_pos.x += stage_offset - _stage_offset_cache
		_stage_offset_cache = stage_offset
	_previous_player_pos = _player_pos
	if not _active or story.visible or _complete or not _movement_focused:
		_player_velocity = Vector2.ZERO
		_player_moving = false
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if (
		is_instance_valid(_touch_controls)
		and _touch_controls.move_vector.length_squared() > direction.length_squared()
	):
		direction = _touch_controls.move_vector
	_move_player(direction, delta)
	_update_tutorial()


func _move_player(direction: Vector2, delta: float) -> void:
	if absf(direction.x) > 0.1:
		_player_facing_left = direction.x < 0.0
	var target := direction.limit_length() * PLAYER_SPEED
	var turning := _player_velocity.dot(target) < 0.0
	var acceleration := PLAYER_BRAKING if target.is_zero_approx() or turning else PLAYER_ACCELERATION
	_player_velocity = _player_velocity.move_toward(target, acceleration * delta)
	var requested := _player_pos + _player_velocity * delta
	var stage_shift := Vector2(_stage_offset_cache, 0.0)
	var resolved := requested.clamp(
		PLAYER_WALK_AREA.position + stage_shift,
		PLAYER_WALK_AREA.end + stage_shift
	)
	if not is_equal_approx(requested.x, resolved.x):
		_player_velocity.x = 0.0
	if not is_equal_approx(requested.y, resolved.y):
		_player_velocity.y = 0.0
	var distance := resolved.distance_to(_player_pos)
	_player_moving = distance > 0.01
	_walk_distance = fmod(_walk_distance + distance, PLAYER_STRIDE_LENGTH)
	_player_pos = resolved


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_movement_focused = false
		_player_velocity = Vector2.ZERO
		_player_moving = false
		_previous_player_pos = _player_pos
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_movement_focused = true


func _unhandled_input(event: InputEvent) -> void:
	if _is_gamepad_activity(event):
		var changed_device := not _gamepad_hint or _touch_revealed_by_user
		_gamepad_hint = true
		GameSettings.note_gamepad_input()
		_touch_revealed_by_user = false
		_refresh_touch_controls_visibility()
		if changed_device:
			_refresh_objective_if_idle()
	elif event is InputEventKey and event.is_pressed() and _gamepad_hint:
		_gamepad_hint = false
		_refresh_objective_if_idle()
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		if GameSettings.touch_hud_hidden_by_gamepad() and not _touch_revealed_by_user:
			_touch_revealed_by_user = true
			_refresh_touch_controls_visibility()
	if story.visible or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish_prologue()
		return
	if _complete and (event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		_finish_prologue()
		return
	if not _active:
		return
	if event.is_action_pressed("interact"):
		_try_interact()
		get_viewport().set_input_as_handled()


func _on_intro_finished() -> void:
	_active = true
	_apply_ui_layout(get_viewport().get_visible_rect().size, _css_view_size())
	_refresh_objective()
	if is_instance_valid(_touch_controls):
		_touch_controls.enabled = true
		_touch_controls.queue_redraw()
	_show_tutorial_line("narr_1386_03", 5.0)


func _try_interact() -> void:
	if not _active or story.visible or _complete:
		return
	if _patrol_active():
		_show_interaction_hint("prologue.patrol_walk")
		return
	var marker_id := _next_objective_marker()
	if marker_id.is_empty():
		return
	if not _within_interaction_range(marker_id):
		_show_interaction_hint("prologue.too_far")
		return
	_interaction_hint_timer.stop()
	_done[marker_id] = true
	_target_in_range = false
	match marker_id:
		"lamp":
			narrative.clear_line()
			_narrative_timer.stop()
		"stake":
			_show_tutorial_line("narr_1386_05")
		"banner":
			_finish_training()
	if not _complete:
		_play_sfx("res://assets/audio/sfx_build.ogg")
	_refresh_progress()
	_refresh_objective()


func _show_tutorial_line(line_id: String, seconds: float = 5.5) -> void:
	var line := _lines_by_id.get(line_id, {}) as Dictionary
	if not line.is_empty():
		narrative.show_line(line)
		_narrative_timer.start(seconds)


func _finish_training() -> void:
	_complete = true
	_continue.visible = true
	_continue.grab_focus()
	if is_instance_valid(_touch_controls):
		_touch_controls.enabled = false
		_touch_controls.release_all()
		_touch_controls.queue_redraw()
	_show_tutorial_line("narr_1386_06", 7.5)
	_play_sfx("res://assets/audio/sfx_win.ogg")


func _patrol_active() -> bool:
	return bool(_done["lamp"]) and _patrol_steps < PATROL_POINTS.size()


func _patrol_point(index: int) -> Vector2:
	return PATROL_POINTS[index] + Vector2(_stage_offset_x(), 0.0)


func _within_interaction_range(marker_id: String) -> bool:
	var radius := INTERACTION_RADIUS * (2.0 if _is_portrait_view() else 1.0)
	return _player_pos.distance_squared_to(_marker_position(marker_id)) <= radius * radius


func _update_tutorial() -> void:
	if not _active or story.visible or _complete:
		return
	if _patrol_active():
		if _player_pos.distance_squared_to(_patrol_point(_patrol_steps)) <= PATROL_RADIUS * PATROL_RADIUS:
			_patrol_steps += 1
			_interaction_hint_timer.stop()
			_play_sfx("res://assets/audio/sfx_pickup.ogg")
			if not _patrol_active():
				_show_tutorial_line("narr_1386_04")
				_refresh_progress()
			_refresh_objective()
		return
	var in_range := _within_interaction_range(_next_objective_marker())
	if in_range != _target_in_range:
		_target_in_range = in_range
		_interaction_hint_timer.stop()
		_refresh_objective()


func _next_objective_marker() -> String:
	for marker_id in OBJECTIVE_ORDER:
		if not bool(_done[marker_id]):
			return marker_id
	return ""


func _refresh_objective() -> void:
	if _complete:
		_objective.text = Locale.t("prologue.done")
		return
	if _patrol_active():
		_objective.text = Locale.t("prologue.goal_patrol", {"done": _patrol_steps})
		return
	var marker_id := _next_objective_marker()
	if _target_in_range:
		var action := Locale.t("prologue." + marker_id)
		if not _gamepad_hint and is_instance_valid(_touch_controls) and _touch_controls.visible:
			_objective.text = Locale.t("prologue.ready_touch", {"action": action})
		else:
			var binding := "X" if _gamepad_hint else InputSetup.describe("interact")
			_objective.text = Locale.t("prologue.ready_key", {"key": binding, "action": action})
	else:
		_objective.text = Locale.t("prologue.goal_" + marker_id)


func _show_interaction_hint(key: String) -> void:
	_objective.text = Locale.t(key)
	_interaction_hint_timer.start()


func _refresh_objective_if_idle() -> void:
	if _active and _interaction_hint_timer.is_stopped():
		_refresh_objective()


func _restore_objective_after_interaction_hint() -> void:
	if not _complete:
		_refresh_objective()


func _refresh_progress() -> void:
	var done := 0
	for value in _done.values():
		if bool(value):
			done += 1
	if _patrol_steps == PATROL_POINTS.size():
		done += 1
	_progress.text = Locale.t("prologue.progress", {"done": done})


func _finish_prologue() -> void:
	SaveSystem.data["prologue_seen"] = true
	SaveSystem.autosave({"last_mode": "select", "prologue_seen": true})
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


func _build_ui() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 7
	_overlay_layer.name = "PrologueUI"
	add_child(_overlay_layer)
	var root := Control.new()
	root.name = "PrologueUIRoot"
	_ui_root = root
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(root)

	var title := _label(Locale.t("prologue.title"), 36, GOLD)
	_title_label = title
	UILayout.place(title, 54, 32, 600, 44)
	root.add_child(title)
	var subtitle := _label(Locale.t("prologue.subtitle"), 18, Color(PAPER, 0.90))
	_subtitle_label = subtitle
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UILayout.place(subtitle, 56, 76, 700, 26)
	root.add_child(subtitle)
	var rule := ColorRect.new()
	_rule_line = rule
	rule.color = Color(GOLD, 0.34)
	UILayout.place(rule, 54, 110, 430, 1)
	root.add_child(rule)
	var source := _label(Locale.t("prologue.source"), 11, Color(MUTED, 0.68))
	_source_label = source
	source.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UILayout.place(source, 56, 120, 640, 26)
	root.add_child(source)

	# 目标行置于字幕条上方，避免与底部字幕重叠。
	_objective = _label("", 16, Color(PAPER, 0.94))
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UILayout.place(_objective, 306, 500, 640, 28, 0.5, 0.0)
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_objective)
	_progress = _label("", 14, GOLD)
	UILayout.place(_progress, 54, 670, 300, 22, 0.0, 1.0)
	root.add_child(_progress)
	_refresh_progress()

	var hint := _label(Locale.t("prologue.hint"), 12, Color(MUTED, 0.66))
	_hint_label = hint
	UILayout.place(hint, 54, 704, 900, 20, 0.0, 1.0)
	root.add_child(hint)
	_skip = _button(Locale.t("prologue.skip"), false)
	UILayout.place(_skip, 1090, 34, 136, 40, 1.0, 0.0)
	_skip.pressed.connect(_finish_prologue)
	root.add_child(_skip)

	_continue = _button(Locale.t("prologue.enter"), true)
	UILayout.place(_continue, 990, 486, 224, 44, 1.0, 0.0)
	_continue.visible = false
	_continue.pressed.connect(_finish_prologue)
	root.add_child(_continue)
	_touch_controls = TOUCH_CONTROLS_SCENE.instantiate() as PrologueTouchControls
	_touch_controls.enabled = false
	_refresh_touch_controls_visibility()
	_touch_controls.interact_pressed.connect(_try_interact)
	_touch_controls.reveal_requested.connect(_on_touch_controls_reveal_requested)
	_overlay_layer.add_child(_touch_controls)
	_last_gamepad_connected = GameSettings.gamepad_connected
	if not GameSettings.changed.is_connected(_on_game_settings_changed):
		GameSettings.changed.connect(_on_game_settings_changed)

	story = StoryOverlay.new()
	_overlay_layer.add_child(story)
	narrative = NarrativePlayer.new()
	add_child(narrative)
	_narrative_timer = Timer.new()
	_narrative_timer.one_shot = true
	_narrative_timer.timeout.connect(narrative.clear_line)
	add_child(_narrative_timer)
	_interaction_hint_timer = Timer.new()
	_interaction_hint_timer.one_shot = true
	_interaction_hint_timer.wait_time = 1.4
	_interaction_hint_timer.timeout.connect(_restore_objective_after_interaction_hint)
	add_child(_interaction_hint_timer)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_ui_layout(get_viewport().get_visible_rect().size, _css_view_size())


func _on_viewport_resized() -> void:
	_apply_ui_layout(get_viewport().get_visible_rect().size, _css_view_size())


func _css_view_size() -> Vector2:
	if OS.has_feature("web"):
		var raw: Variant = JavaScriptBridge.eval("JSON.stringify([window.innerWidth, window.innerHeight])", true)
		var parsed: Variant = GameSettings.parse_web_json(str(raw))
		if parsed is Array and (parsed as Array).size() >= 2:
			return Vector2(float(parsed[0]), float(parsed[1]))
	if DisplayServer.get_name() == "headless":
		return get_viewport().get_visible_rect().size
	return Vector2(get_window().size)


func _apply_ui_layout(view_size: Vector2, css_size: Vector2) -> void:
	if not is_instance_valid(_ui_root):
		return
	if css_size.x <= 0.0 or css_size.y <= 0.0:
		return
	var scale_x := view_size.x / css_size.x
	var scale_y := view_size.y / css_size.y
	var text_scale := minf(scale_x, scale_y)
	var insets := UILayout.safe_area_insets()
	_source_label.visible = css_size.x >= css_size.y or not _active
	if UILayout.is_compact_landscape(css_size):
		var left_css := 12.0 + insets.x
		var right_css := 12.0 + insets.z
		var top_css := 8.0 + insets.y
		var bottom_css := 8.0 + insets.w
		_skip.add_theme_font_size_override("font_size", maxi(12, roundi(14.0 / scale_x)))
		var skip_w := maxf(86.0, _skip.get_minimum_size().x / scale_x + 12.0)
		var content_w := css_size.x - left_css - right_css - skip_w - 8.0
		_title_label.add_theme_font_size_override("font_size", maxi(18, roundi(22.0 / scale_x)))
		UILayout.place(
			_title_label,
			UILayout.display_units(left_css, scale_x),
			UILayout.display_units(top_css, scale_x),
			UILayout.display_units(content_w, scale_x),
			UILayout.display_units(30.0, scale_y)
		)
		_subtitle_label.add_theme_font_size_override("font_size", maxi(12, roundi(14.0 / scale_x)))
		_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UILayout.place(
			_subtitle_label,
			UILayout.display_units(left_css, scale_x),
			UILayout.display_units(top_css + 30.0, scale_x),
			UILayout.display_units(content_w, scale_x),
			UILayout.display_units(20.0, scale_y)
		)
		UILayout.place(
			_rule_line,
			UILayout.display_units(left_css, scale_x),
			UILayout.display_units(top_css + 52.0, scale_x),
			UILayout.display_units(content_w, scale_x),
			UILayout.display_units(1.0, scale_y)
		)
		_source_label.add_theme_font_size_override("font_size", maxi(10, roundi(11.0 / scale_x)))
		_source_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UILayout.place(
			_source_label,
			UILayout.display_units(left_css, scale_x),
			UILayout.display_units(top_css + 56.0, scale_x),
			UILayout.display_units(content_w, scale_x),
			UILayout.display_units(30.0, scale_y)
		)
		UILayout.place(
			_skip,
			UILayout.display_units(css_size.x - right_css - skip_w, scale_x),
			UILayout.display_units(top_css, scale_x),
			UILayout.display_units(skip_w, scale_x),
			UILayout.display_units(40.0, scale_y)
		)
		var objective_w := minf(520.0, css_size.x - left_css - right_css)
		_objective.add_theme_font_size_override("font_size", maxi(13, roundi(15.0 / scale_x)))
		_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UILayout.place(
			_objective,
			UILayout.display_units((css_size.x - objective_w) * 0.5, scale_x),
			UILayout.display_units(top_css + 92.0, scale_x),
			UILayout.display_units(objective_w, scale_x),
			UILayout.display_units(38.0, scale_y)
		)
		_hint_label.visible = false
		_progress.add_theme_font_size_override("font_size", maxi(11, roundi(12.0 / scale_x)))
		UILayout.place(
			_progress,
			UILayout.display_units(left_css, scale_x),
			view_size.y - UILayout.display_units(bottom_css + 18.0, scale_y),
			UILayout.display_units(300.0, scale_x),
			UILayout.display_units(18.0, scale_y)
		)
		var continue_w := 184.0
		_continue.add_theme_font_size_override("font_size", maxi(14, roundi(15.0 / scale_x)))
		UILayout.place(
			_continue,
			UILayout.display_units((css_size.x - continue_w) * 0.5, scale_x),
			view_size.y - UILayout.display_units(bottom_css + 108.0, scale_y),
			UILayout.display_units(continue_w, scale_x),
			UILayout.display_units(44.0, scale_y)
		)
		return
	if css_size.x >= css_size.y:
		_title_label.add_theme_font_size_override("font_size", 36)
		UILayout.place(_title_label, 54, 32, 600, 44)
		_subtitle_label.add_theme_font_size_override("font_size", 18)
		UILayout.place(_subtitle_label, 56, 76, 700, 26)
		UILayout.place(_rule_line, 54, 110, 430, 1)
		_source_label.add_theme_font_size_override("font_size", 11)
		UILayout.place(_source_label, 56, 120, 640, 26)
		_objective.add_theme_font_size_override("font_size", 16)
		UILayout.place(_objective, 666, 94, 560, 34, 1.0, 0.0)
		_progress.add_theme_font_size_override("font_size", 14)
		UILayout.place(_progress, 54, 670, 300, 22, 0.0, 1.0)
		_hint_label.visible = true
		_hint_label.add_theme_font_size_override("font_size", 12)
		UILayout.place(_hint_label, 54, 704, 900, 20, 0.0, 1.0)
		_skip.add_theme_font_size_override("font_size", 16)
		UILayout.place(_skip, 1090, 34, 136, 40, 1.0, 0.0)
		_continue.add_theme_font_size_override("font_size", 16)
		UILayout.place(_continue, 990, 486, 224, 44, 1.0, 0.0)
		return
	# Layout values are CSS pixels converted into logical viewport units.
	var margin_x := (12.0 + insets.x) * scale_x
	var margin_right := (12.0 + insets.z) * scale_x
	var safe_top := insets.y * scale_y
	var safe_bottom := insets.w * scale_y
	var title_y := safe_top + 8.0 * scale_y
	_title_label.add_theme_font_size_override("font_size", maxi(30, roundi(28.0 * text_scale)))
	var content_w := maxf(1.0, view_size.x - margin_x - margin_right)
	_skip.add_theme_font_size_override("font_size", maxi(16, roundi(16.0 * text_scale)))
	var button_w := maxf(92.0 * scale_x, _skip.get_minimum_size().x + 12.0 * scale_x)
	UILayout.place(_title_label, margin_x, title_y, maxf(1.0, content_w - button_w - 8.0 * scale_x), 42.0 * scale_y)
	_subtitle_label.add_theme_font_size_override("font_size", maxi(20, roundi(18.0 * text_scale)))
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UILayout.place(_subtitle_label, margin_x, title_y + 44.0 * scale_y, content_w, 48.0 * scale_y)
	UILayout.place(_rule_line, margin_x, title_y + 94.0 * scale_y, content_w * 0.42, 2.0 * scale_y)
	_source_label.add_theme_font_size_override("font_size", maxi(16, roundi(14.0 * text_scale)))
	_source_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UILayout.place(_source_label, margin_x, title_y + 100.0 * scale_y, content_w, 48.0 * scale_y)
	_objective.add_theme_font_size_override("font_size", maxi(20, roundi(18.0 * text_scale)))
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Keep the objective above narration and the continue action above touch controls.
	var progress_top := view_size.y - safe_bottom - 242.0 * scale_y
	var continue_top := view_size.y - safe_bottom - 160.0 * scale_y
	var objective_top := title_y + 101.0 * scale_y
	UILayout.place(_objective, margin_x, objective_top, content_w, 44.0 * scale_y)
	_progress.add_theme_font_size_override("font_size", maxi(16, roundi(14.0 * text_scale)))
	_progress.add_theme_color_override("font_color", Color("#f2d889"))
	_progress.add_theme_color_override("font_shadow_color", Color("#10191c"))
	_progress.add_theme_constant_override("shadow_offset_x", 1)
	_progress.add_theme_constant_override("shadow_offset_y", 1)
	UILayout.place(_progress, margin_x, progress_top, content_w, 28.0 * scale_y)
	_hint_label.visible = false
	var button_h := 48.0 * scale_y
	UILayout.place(_skip, view_size.x - margin_right - button_w, title_y, button_w, button_h)
	_continue.add_theme_font_size_override("font_size", maxi(18, roundi(18.0 * text_scale)))
	var continue_w := minf(156.0 * scale_x, content_w)
	UILayout.place(_continue, (view_size.x - continue_w) * 0.5, continue_top, continue_w, button_h)


func _draw() -> void:
	var view_size := get_viewport().get_visible_rect().size
	draw_rect(Rect2(Vector2.ZERO, view_size), Color("#0b1517"))
	_draw_ground()
	_draw_water()
	draw_set_transform(Vector2(0.0, stage_draw_offset_y(view_size)))
	_draw_fort_outline()
	_draw_patrol()
	_draw_marker("lamp", _marker_position("lamp"), Color("#e2b85c"))
	_draw_marker("stake", _marker_position("stake"), Color("#b99660"))
	_draw_marker("banner", _marker_position("banner"), Color("#b54f3d"))
	_draw_militia()
	_draw_tanghe()
	_draw_target_direction()
	draw_set_transform(Vector2.ZERO)
	_draw_vignette()


func stage_draw_offset_y(view_size: Vector2) -> float:
	if view_size.y <= view_size.x:
		return 0.0
	return maxf(0.0, view_size.y * 0.60 - 390.0)


func _draw_patrol() -> void:
	if not bool(_done["lamp"]):
		return
	var previous := _marker_position("lamp")
	for index in range(PATROL_POINTS.size()):
		var point := _patrol_point(index)
		var reached := index < _patrol_steps
		var active := index == _patrol_steps
		draw_dashed_line(previous, point, Color(GOLD, 0.44 if reached or active else 0.16), 2.0, 6.0)
		draw_circle(point, 8.0 if reached else 6.0, Color(GOLD, 0.80 if reached or active else 0.20))
		if active:
			var pulse := 0.5 + 0.5 * sin(_time * 4.0)
			draw_arc(point, PATROL_RADIUS + pulse * 5.0, 0.0, TAU, 24, Color(GOLD, 0.85), 2.0, true)
		previous = point
	draw_dashed_line(previous, _marker_position("stake"), Color(GOLD, 0.44 if not _patrol_active() else 0.16), 2.0, 6.0)


func _draw_target_direction() -> void:
	if not _active or _complete or _target_in_range:
		return
	var target := _patrol_point(_patrol_steps) if _patrol_active() else _marker_position(_next_objective_marker())
	var toward := target - _player_pos
	if toward.length_squared() < 96.0 * 96.0:
		return
	var direction := toward.normalized()
	var tip := _player_pos + direction * (104.0 if _is_portrait_view() else 64.0)
	var tail := tip - direction * 14.0
	var wing := direction.orthogonal() * 7.0
	draw_polyline(PackedVector2Array([tail + wing, tip, tail - wing]), GOLD, 3.0, true)


func _draw_ground() -> void:
	if _ground == null:
		return
	draw_texture_rect(
		_ground,
		ground_rect(get_viewport().get_visible_rect().size),
		true,
		Color(0.82, 0.86, 0.72, 1.0)
	)


func ground_rect(view_size: Vector2) -> Rect2:
	return Rect2(
		Vector2(0, 128),
		Vector2(view_size.x, maxf(592.0, view_size.y - 128.0))
	)


func _draw_water() -> void:
	var view_size := get_viewport().get_visible_rect().size
	draw_rect(water_rect(view_size), Color("#15313a"))
	for i in range(16):
		var y := float(i) * 9.0 + sin(_time * 1.2 + i) * 2.5
		draw_line(Vector2(0, y + 10), Vector2(view_size.x, y + 4), Color(0.30, 0.50, 0.50, 0.11), 1.0)
	draw_line(Vector2(0, 133), Vector2(view_size.x, 128), Color("#7e8068"), 5.0)
	for i in range(24):
		var x := float(i) * 56.0 + fmod(_time * 9.0 + i * 13.0, view_size.x)
		draw_line(Vector2(x, 31), Vector2(view_size.x - 100.0, 31), Color(0.72, 0.65, 0.45, 0.16), 1.0)


func water_rect(view_size: Vector2) -> Rect2:
	return Rect2(0, 0, view_size.x, 136)


func _draw_fort_outline() -> void:
	if not bool(_done["stake"]):
		return
	var color := Color(0.90, 0.74, 0.42, 0.48)
	var offset := _stage_offset_x()
	var points := [
		Vector2(748 + offset, 310), Vector2(1148 + offset, 310),
		Vector2(1148 + offset, 590), Vector2(748 + offset, 590),
		Vector2(748 + offset, 310),
	]
	for i in range(points.size() - 1):
		draw_dashed_line(points[i], points[i + 1], color, 2.0, 8.0)
	for i in range(8):
		var x := 748.0 + offset + float(i) * 50.0
		draw_line(Vector2(x, 310), Vector2(x, 298), color, 2.0)


func _draw_marker(marker_id: String, position: Vector2, color: Color) -> void:
	var done := bool(_done[marker_id])
	var active := _active and not _patrol_active() and marker_id == _next_objective_marker()
	var pulse := 0.5 + 0.5 * sin(_time * 3.0 + position.x)
	if not done and not active:
		color = Color(color, 0.38)
	if done:
		draw_circle(position, 34.0, Color(color, 0.12))
		draw_arc(position, 37.0, 0.0, TAU, 30, Color(color, 0.88), 2.0, true)
	elif active:
		draw_circle(position, 42.0 + pulse * 9.0, Color(color, 0.13))
		draw_arc(position, 43.0 + pulse * 6.0, 0.0, TAU, 30, Color(color, 0.9), 3.0, true)
	else:
		draw_circle(position, 34.0, Color(color, 0.035))
		draw_arc(position, 37.0, 0.0, TAU, 30, Color(color, 0.15), 1.0, true)
	match marker_id:
		"lamp":
			draw_rect(Rect2(position + Vector2(-12, 5), Vector2(24, 31)), Color("#776b50"))
			draw_rect(Rect2(position + Vector2(-16, 33), Vector2(32, 5)), Color("#5f5845"))
			draw_circle(position + Vector2(0, -4), 13.0 if done else 9.0, color)
			draw_circle(position + Vector2(0, -4), 21.0 if done else 13.0, Color(color, 0.16))
		"stake":
			draw_rect(Rect2(position - Vector2(3, 31), Vector2(6, 58)), Color("#806344"))
			draw_line(position - Vector2(20, 22), position + Vector2(20, 22), color, 4.0)
			draw_line(position - Vector2(18, 22), position + Vector2(18, 31), Color(color, 0.55), 2.0)
		"banner":
			draw_line(position - Vector2(5, 46), position + Vector2(5, 46), Color("#7d6044"), 5.0)
			var wave := sin(_time * 3.7) * 5.0
			var flag := PackedVector2Array([
				position + Vector2(5, -42),
				position + Vector2(72, -30 + wave),
				position + Vector2(58, 4 + wave),
				position + Vector2(5, -2),
			])
			draw_colored_polygon(flag, Color(color, 0.82 if done else 0.44))


func _draw_militia() -> void:
	if not bool(_done["banner"]):
		return
	var offset := _stage_offset_x()
	var positions: Array[Vector2] = [
		Vector2(420 + offset, 548),
		Vector2(474 + offset, 574),
		Vector2(540 + offset, 552),
		Vector2(602 + offset, 584),
	]
	for i in range(positions.size()):
		var pos: Vector2 = positions[i] + Vector2(0, sin(_time * 2.0 + i) * 2.0)
		draw_circle(pos + Vector2(0, 18), 15.0, Color(0, 0, 0, 0.20))
		_draw_sprite_sheet_frame(
			_militia_walk,
			int(_time * 10.0) + i * 2,
			_militia_frames,
			Rect2(pos - Vector2(24, 30), Vector2(48, 48)),
			Color.WHITE,
			_militia_rows, 0
		)


func _draw_tanghe() -> void:
	var pos := _previous_player_pos.lerp(_player_pos, Engine.get_physics_interpolation_fraction())
	var bob := -absf(sin(_walk_distance * TAU / PLAYER_STRIDE_LENGTH)) * 2.5 if _player_moving else 0.0
	var portrait := _is_portrait_view()
	var character_scale := 2.0 if portrait else 1.0
	var character_size := 80.0 * character_scale
	var sprite_offset := Vector2(character_size * 0.5, character_size * 0.575 - bob * character_scale)
	draw_circle(pos + Vector2(0, 20) * character_scale, 24.0 * character_scale, Color(0, 0, 0, 0.26))
	draw_circle(pos, 48.0 * character_scale, Color(0.94, 0.70, 0.30, 0.055))
	# The registered Tang He strip is a spear attack. Use its ready pose for locomotion.
	_draw_sprite_sheet_frame(
		_tanghe_idle,
		0,
		_tanghe_frames,
		Rect2(pos - sprite_offset, Vector2.ONE * character_size),
		Color(1.05, 0.98, 0.82, 1.0),
		_tanghe_rows, 0, _player_facing_left
	)
	draw_circle(pos + Vector2(0, -45 * character_scale), 5.0 * character_scale, Color(1.0, 0.81, 0.42, 0.55))
	var label_size := 20 if portrait else 14
	draw_string(UI_FONT, pos + Vector2(-character_size * 0.5, character_size * 0.75), Locale.t("prologue.character_tanghe"), HORIZONTAL_ALIGNMENT_CENTER, character_size, label_size, Color(GOLD, 0.95))


func _is_portrait_view() -> bool:
	var view_size := get_viewport().get_visible_rect().size
	return view_size.y > view_size.x


func _draw_sprite_sheet_frame(
	texture: Texture2D,
	frame: int,
	frames: int,
	destination: Rect2,
	modulate: Color,
	rows: int = 1,
	row: int = 0,
	flip_horizontal: bool = false
) -> void:
	if texture == null:
		return
	var frame_width := float(texture.get_width()) / float(maxi(1, frames))
	var cell_height := float(texture.get_height()) / float(maxi(1, rows))
	var frame_index := posmod(frame, maxi(1, frames))
	var source_width := -frame_width if flip_horizontal else frame_width
	draw_texture_rect_region(
		texture,
		destination,
		Rect2(float(frame_index) * frame_width, float(row) * cell_height, source_width, cell_height),
		modulate
	)


func _draw_vignette() -> void:
	var view_size := get_viewport().get_visible_rect().size
	draw_rect(Rect2(0, 0, view_size.x, 22), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(0, view_size.y - 22.0, view_size.x, 22), Color(0, 0, 0, 0.62))


func _marker_position(marker_id: String) -> Vector2:
	return marker_position(marker_id, get_viewport().get_visible_rect().size.x)


func _is_touch_platform() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or (OS.has_feature("web") and bool(GameSettings.web_capabilities.get("touch", false)))


func _refresh_touch_controls_visibility() -> void:
	if not is_instance_valid(_touch_controls):
		return
	var hidden_by_gamepad := (
		GameSettings.touch_hud_hidden_by_gamepad()
		and not _touch_revealed_by_user
	)
	var should_show := _is_touch_platform() and GameSettings.touch_hud_enabled and not hidden_by_gamepad
	if _touch_controls.visible and not should_show:
		_touch_controls.release_all()
	_touch_controls.visible = should_show


func _on_game_settings_changed() -> void:
	if GameSettings.gamepad_connected and not _last_gamepad_connected:
		_touch_revealed_by_user = false
	_last_gamepad_connected = GameSettings.gamepad_connected
	_refresh_touch_controls_visibility()


func _on_touch_controls_reveal_requested() -> void:
	_gamepad_hint = false
	_touch_revealed_by_user = true
	_refresh_touch_controls_visibility()
	_refresh_objective_if_idle()


func _is_gamepad_activity(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) >= 0.45
	return false


func marker_position(marker_id: String, view_width: float) -> Vector2:
	var offset := stage_offset_for_width(view_width)
	match marker_id:
		"lamp":
			return Vector2(886.0 + offset, 218)
		"stake":
			return Vector2(1058.0 + offset, 410)
		"banner":
			return Vector2(504.0 + offset, 486)
	return Vector2.ZERO


func _stage_offset_x() -> float:
	return stage_offset_for_width(get_viewport().get_visible_rect().size.x)


func stage_offset_for_width(view_width: float) -> float:
	return maxf(0.0, (view_width - STAGE_WIDTH) * 0.5)


func shift_player_x_for_view_change(player_x: float, previous_width: float, current_width: float) -> float:
	return player_x + stage_offset_for_width(current_width) - stage_offset_for_width(previous_width)


func _play_sfx(path: String) -> void:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	var player := AudioStreamPlayer.new()
	player.stream = load(path) as AudioStream
	player.volume_db = -80.0 if GameSettings.sfx_volume <= 0.001 else linear_to_db(GameSettings.sfx_volume)
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UI_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_override("font", UI_FONT)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", PAPER)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(GOLD, 0.15 if primary else 0.06)
	box.border_color = Color(GOLD, 0.70 if primary else 0.30)
	box.border_width_left = 1
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 1
	box.corner_radius_top_left = 2
	box.corner_radius_top_right = 2
	box.corner_radius_bottom_left = 2
	box.corner_radius_bottom_right = 2
	button.add_theme_stylebox_override("normal", box)
	return button
