extends GutTest

const PrologueScript := preload("res://scripts/actors/prologue.gd")
const MainMenuScene := preload("res://scenes/main_menu.tscn")
const CharacterSelectScene := preload("res://scenes/character_select.tscn")
const RunGameScript := preload("res://scripts/actors/run_game.gd")
const TouchControlsScript := preload("res://scripts/ui/touch_controls.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const StoryScript := preload("res://scripts/core/story_overlay.gd")
const TutorialScript := preload("res://scripts/ui/tutorial_overlay.gd")
const CodexScene := preload("res://scenes/codex.tscn")
const AboutScene := preload("res://scenes/about.tscn")
const PrologueTouchControlsScript := preload("res://scripts/ui/prologue_touch_controls.gd")
const SETTINGS_PATH := "user://test_mobile_portrait_settings.cfg"
const RENDERER_PATH := "user://test_mobile_portrait_renderer.cfg"

var _prologue: Node
var _touch_hud_before := false
var _auto_hide_before := true
var _gamepad_override_before := -1
var _gamepad_connected_before := false


func before_each() -> void:
	_touch_hud_before = GameSettings.touch_hud_enabled
	_auto_hide_before = GameSettings.touch_hud_auto_hide_with_gamepad
	_gamepad_override_before = GameSettings.gamepad_connected_override
	_gamepad_connected_before = GameSettings.gamepad_connected
	_prologue = PrologueScript.new()
	add_child(_prologue)
	await get_tree().process_frame


func after_each() -> void:
	if is_instance_valid(_prologue):
		_prologue.queue_free()
		await get_tree().process_frame
	GameSettings.config_path = GameSettings.CONFIG_PATH
	GameSettings.renderer_mirror_override = ""
	GameSettings.web_platform_override = -1
	GameSettings.web_capabilities = {
		"webgl2": true,
		"renderer": "",
		"webgpu_api": false,
		"touch": false,
		"orientation": "unknown",
		"viewport_width": 0,
		"viewport_height": 0,
	}
	GameSettings.web_orientation = "portrait"
	GameSettings.touch_hud_enabled = _touch_hud_before
	GameSettings.touch_hud_auto_hide_with_gamepad = _auto_hide_before
	GameSettings.gamepad_connected_override = _gamepad_override_before
	GameSettings.gamepad_connected = _gamepad_connected_before
	Locale.set_language("zh", false)
	_remove_file(SETTINGS_PATH)
	_remove_file(RENDERER_PATH)


func test_portrait_prologue_text_and_controls_keep_css_pixel_readability() -> void:
	var view_size := Vector2(1280.0, 2768.0)
	var css_size := Vector2(390.0, 844.0)
	_prologue.call("_apply_ui_layout", view_size, css_size)
	var title := _prologue.get("_title_label") as Label
	var subtitle := _prologue.get("_subtitle_label") as Label
	var source := _prologue.get("_source_label") as Label
	var objective := _prologue.get("_objective") as Label
	var continue_button := _prologue.get("_continue") as Button
	var scale := view_size.x / css_size.x
	assert_gte(title.get_theme_font_size("font_size") / scale, 25.0)
	assert_gte(subtitle.get_theme_font_size("font_size") / scale, 15.0)
	assert_gte(source.get_theme_font_size("font_size") / scale, 14.0)
	assert_gte(objective.get_theme_font_size("font_size") / scale, 15.0)
	assert_gte(continue_button.get_theme_font_size("font_size") / scale, 15.0)
	assert_false((_prologue.get("_hint_label") as Label).visible)
	var story := _prologue.get("story") as StoryOverlay
	story.call("_apply_responsive_layout", view_size, css_size)
	var story_body := story.get("_body") as Label
	var story_next := story.get("_next") as Button
	assert_gte(story_body.get_theme_font_size("font_size") / scale, 17.9)
	assert_gte((story.get("_category") as Label).get_theme_font_size("font_size") * scale, 12.0)
	assert_gte((story.get("_source") as Label).get_theme_font_size("font_size") * scale, 12.0)
	assert_gte((story.get("_progress") as Label).get_theme_font_size("font_size") * scale, 12.0)
	assert_gte(story_next.custom_minimum_size.y / (view_size.y / css_size.y), 34.0)
	var narrative := _prologue.get("narrative") as NarrativePlayer
	narrative.call("_apply_responsive_layout", view_size, css_size)
	var narrative_body := narrative.get("_body") as Label
	var narrative_panel := narrative.get("_panel") as PanelContainer
	assert_gte(narrative_body.get_theme_font_size("font_size") / scale, 17.9)
	assert_gte((narrative.get("_category") as Label).get_theme_font_size("font_size") * scale, 12.0)
	assert_gte((narrative.get("_source") as Label).get_theme_font_size("font_size") * scale, 12.0)
	var narrative_rect := narrative_panel.get_global_rect()
	assert_gte(narrative_rect.position.y / scale, 12.0)
	assert_lte(narrative_rect.end.y / scale, css_size.y * 0.60)
	var tutorial := TutorialScript.new()
	add_child_autofree(tutorial)
	await wait_process_frames(2)
	var tutorial_view_size := Vector2(1280.0, 2328.2)
	var tutorial_css_size := Vector2(362.0, 658.0)
	var tutorial_safe := Vector4(6.0, 28.0, 6.0, 18.0)
	tutorial.call("_apply_responsive_layout_for", tutorial_view_size, tutorial_css_size, tutorial_safe)
	var tutorial_scale := tutorial_view_size.x / tutorial_css_size.x
	assert_gte((tutorial.get("_body") as Label).get_theme_font_size("font_size") / tutorial_scale, 18.0)
	assert_gte((tutorial.get("_note") as Label).get_theme_font_size("font_size") / tutorial_scale, 14.0)
	assert_gte((tutorial.get("_page_label") as Label).get_theme_font_size("font_size") / tutorial_scale, 12.0)
	assert_gte((tutorial.get("_hint") as Label).get_theme_font_size("font_size") / tutorial_scale, 12.0)
	assert_eq((tutorial.find_child("TutorialTabs", true, false) as GridContainer).columns, 2)
	var tutorial_panel := tutorial.get("_panel") as Control
	assert_gte(tutorial_panel.offset_top / tutorial_scale, tutorial_safe.y + 8.0)
	assert_gte((tutorial_view_size.y - tutorial_panel.offset_bottom) / tutorial_scale, tutorial_safe.w + 8.0)
	assert_eq((tutorial.get("_content_scroll") as ScrollContainer).scroll_deadzone, 8)
	assert_eq((tutorial.get("_content_scroll") as ScrollContainer).vertical_scroll_mode, ScrollContainer.SCROLL_MODE_AUTO)
	tutorial.open()
	(tutorial.get("_body") as Label).text = "教程正文需要在矮屏手机上完整可读。".repeat(48)
	await wait_process_frames(3)
	assert_gt(
		(tutorial.get("_content_scroll") as ScrollContainer).get_v_scroll_bar().max_value,
		(tutorial.get("_content_scroll") as ScrollContainer).get_v_scroll_bar().page,
		"long tutorial copy must overflow into the touch-scroll region while actions stay fixed"
	)
	var touch := _prologue.get("_touch_controls") as PrologueTouchControls
	touch.size = view_size
	touch.call("_apply_layout", view_size, css_size)
	assert_almost_eq(touch.get("_joystick_radius") / (view_size.x / css_size.x), 68.0, 0.1)
	var interact: Rect2 = touch.call("_interact_rect")
	assert_almost_eq(interact.size.x / (view_size.x / css_size.x), 156.0, 0.1)
	assert_almost_eq((view_size.y - interact.end.y) / (view_size.y / css_size.y), 34.0, 0.1)


func test_480x854_portrait_objective_and_bottom_controls_do_not_overlap() -> void:
	var css_size := Vector2(480.0, 854.0)
	var view_size := Vector2(1280.0, 854.0 * 1280.0 / 480.0)
	_prologue.call("_apply_ui_layout", view_size, css_size)
	var objective := _prologue.get("_objective") as Label
	var continue_button := _prologue.get("_continue") as Button
	var progress := _prologue.get("_progress") as Label
	var scale := view_size.y / css_size.y
	assert_eq(objective.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_gte((continue_button.offset_top - objective.offset_bottom) / scale, 30.0)
	var progress_top := progress.offset_top / scale
	var continue_top := continue_button.offset_top / scale
	assert_gte(continue_top - progress_top, 56.0)
	assert_gte(css_size.y - continue_button.offset_bottom / scale, 108.0)


func test_main_menu_tutorial_can_replay_prologue_without_exposing_action_in_run() -> void:
	var tutorial := TutorialScript.new()
	add_child_autofree(tutorial)
	var replay := tutorial.find_child("TutorialReplayPrologue", true, false) as Button
	tutorial.open(true)
	assert_false(replay.visible)
	tutorial.open(false, true)
	assert_true(replay.visible)
	watch_signals(tutorial)
	replay.pressed.emit()
	assert_signal_emitted(tutorial, "replay_prologue_requested")
	tutorial.open()
	assert_false(replay.visible)


func test_landscape_prologue_keeps_desktop_composition_and_scale() -> void:
	var view_size := Vector2(1280.0, 720.0)
	_prologue.call("_apply_ui_layout", view_size, view_size)
	var title := _prologue.get("_title_label") as Label
	var story := _prologue.get("story") as StoryOverlay
	var narrative := _prologue.get("narrative") as NarrativePlayer
	var touch := _prologue.get("_touch_controls") as PrologueTouchControls
	touch.size = view_size
	story.call("_apply_responsive_layout", view_size, view_size)
	narrative.call("_apply_responsive_layout", view_size, view_size)
	touch.call("_apply_layout", view_size, view_size)
	assert_eq(title.get_theme_font_size("font_size"), 36)
	assert_eq((story.get("_body") as Label).get_theme_font_size("font_size"), 18)
	assert_eq((narrative.get("_body") as Label).get_theme_font_size("font_size"), 18)
	assert_eq(touch.get("_joystick_radius"), 68.0)
	assert_eq(touch.call("_interact_rect").size, Vector2(156.0, 82.0))
	assert_true((_prologue.get("_hint_label") as Label).visible)


func test_result_overlay_uses_css_relative_portrait_sizing_and_safe_area() -> void:
	var run := RunGameScript.new()
	add_child_autofree(run)
	await wait_process_frames(2)
	var viewport_size := Vector2(1280.0, 2329.0)
	var css_size := Vector2(362.0, 658.0)
	var safe := Vector4(0.0, 28.0, 0.0, 18.0)
	run.call("_layout_result_overlay_for", viewport_size, css_size, safe)
	var panel := run.get("_result_panel") as PanelContainer
	var scale := viewport_size.x / css_size.x
	assert_almost_eq(panel.size.x / scale, css_size.x - 24.0, 1.0)
	assert_gte(panel.position.y / scale, 28.0)
	assert_lte(panel.position.y / scale + panel.size.y / scale, css_size.y - 18.0)
	assert_gte((run.get("result_title") as Label).get_theme_font_size("font_size") / scale, 30.0)
	var actions := run.find_child("ResultActionRow", true, false) as HBoxContainer
	var first_button := actions.get_child(0) as Button
	assert_gte(first_button.get_theme_font_size("font_size") / scale, 14.0)
	assert_almost_eq(first_button.custom_minimum_size.y / scale, 46.0, 1.0)


func test_result_overlay_keeps_desktop_design_dimensions_in_landscape() -> void:
	var run := RunGameScript.new()
	add_child_autofree(run)
	await wait_process_frames(2)
	run.call("_layout_result_overlay_for", Vector2(1280.0, 720.0), Vector2(1280.0, 720.0), Vector4.ZERO)
	var panel := run.get("_result_panel") as PanelContainer
	assert_eq(panel.size, Vector2(592.0, 520.0))


func test_web_orientation_preference_defaults_and_roundtrips() -> void:
	GameSettings.config_path = SETTINGS_PATH
	GameSettings.renderer_mirror_override = RENDERER_PATH
	GameSettings.web_platform_override = 0
	GameSettings.web_orientation = "portrait"
	assert_eq(GameSettings.to_dict().get("web_orientation"), "portrait")
	GameSettings.set_web_orientation("landscape")
	assert_eq(GameSettings.web_orientation, "landscape")
	GameSettings.web_orientation = "portrait"
	GameSettings.load_settings()
	assert_eq(GameSettings.web_orientation, "landscape")
	GameSettings.web_platform_override = 1
	GameSettings.web_capabilities["touch"] = false
	GameSettings.web_capabilities["viewport_width"] = 390
	GameSettings.web_capabilities["viewport_height"] = 844
	GameSettings.web_orientation = "portrait"
	var menu := MainMenuScene.instantiate()
	add_child_autofree(menu)
	await wait_process_frames(2)
	var orientation := menu.find_child("WebOrientationOption", true, false) as OptionButton
	var close := menu.find_child("CloseButton", true, false) as Button
	assert_true(orientation.visible, "Web settings must expose an orientation selector even when embedded touch detection is late")
	assert_eq(orientation.get_item_text(0), "竖屏")
	assert_eq(orientation.get_item_text(1), "横屏")
	Locale.set_language("en", false)
	menu.call("_refresh_texts")
	assert_eq(orientation.get_item_text(0), "Portrait")
	assert_eq(orientation.get_item_text(1), "Landscape")
	assert_gte(close.custom_minimum_size.x, 42.0)
	orientation.select(1)
	orientation.item_selected.emit(1)
	assert_eq(GameSettings.web_orientation, "landscape")


func test_portrait_main_menu_title_and_era_do_not_overlap() -> void:
	GameSettings.web_platform_override = 1
	var menu := MainMenuScene.instantiate()
	add_child_autofree(menu)
	await wait_process_frames(2)
	menu.call("_apply_responsive_layout", Vector2(1280.0, 2768.0), Vector2(390.0, 844.0))
	var title := menu.find_child("Title", true, false) as Control
	var era := menu.find_child("Era", true, false) as Control
	var tagline := menu.find_child("Tagline", true, false) as Control
	assert_not_null(title)
	assert_not_null(era)
	assert_not_null(tagline)
	assert_gte(era.offset_top, title.offset_bottom, "portrait title must leave clear space before the era caption")
	assert_eq(era.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_eq(tagline.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_gte(tagline.offset_top, era.offset_bottom)
	menu.queue_free()
	await wait_process_frames(2)


func test_portrait_selection_uses_readable_css_sized_panels_and_targets() -> void:
	var select := CharacterSelectScene.instantiate()
	add_child_autofree(select)
	await wait_process_frames(2)
	select.call(
		"_apply_responsive_layout_for",
		Vector2(1280.0, 2768.0),
		Vector2(390.0, 844.0),
		Vector4(6.0, 24.0, 6.0, 20.0)
	)
	var scale := 1280.0 / 390.0
	var title := select.get("_title_label") as Label
	var roster := select.get("_character_panel") as PanelContainer
	var portrait := select.get("_portrait_frame") as PanelContainer
	var start := select.get("_begin_button") as Button
	var scroll := select.get("_mobile_scroll") as ScrollContainer
	assert_eq(scroll.scroll_deadzone, 8, "portrait character selector must enable native touch dragging")
	var stack := select.get("_mobile_stack") as VBoxContainer
	assert_gte(title.get_theme_font_size("font_size") / scale, 25.0)
	assert_gte(title.offset_top / scale, 31.9, "selection title must clear the top safe area")
	assert_true(scroll.visible, "portrait selection must use a scrollable layout")
	assert_gte(-scroll.offset_bottom / scale, 76.0 + 20.0 + 12.0, "selection scroll area must leave room for the safe footer")
	assert_true(roster.get_parent() == stack, "portrait roster must be stacked above details")
	assert_true(select.get("_detail_panel").get_parent() == stack, "portrait details must remain reachable below roster")
	assert_gte((select.get("_char_buttons").values()[0] as Button).custom_minimum_size.y / scale, 52.0)
	var first_character_id: String = select.get("_char_buttons").keys()[0]
	var first_meta: Label = (select.get("_char_labels").get(first_character_id) as Dictionary)["meta"] as Label
	assert_gte(first_meta.get_theme_font_size("font_size") / scale, 14.0)
	assert_lte((select.get("_char_buttons").values()[0] as Button).custom_minimum_size.y / scale, 60.0)
	assert_gte(portrait.custom_minimum_size.x / scale, 44.0)
	assert_gte(start.custom_minimum_size.y / scale, 34.0)
	assert_false((select.get("_footer_hint") as Label).visible)
	var selector_button: Button = select.get("_char_buttons").get("wanglu")
	assert_false(selector_button.disabled, "an unlocked character remains tappable inside the scroll region")
	selector_button.pressed.emit()
	assert_eq(select.selected_character(), "wanglu", "touch-sized selectors must retain tap-to-select")
	select.queue_free()
	await wait_process_frames(2)


func test_portrait_battle_camera_and_web_touch_targets_scale_to_mobile_view() -> void:
	var reference_viewport := Vector2(1280.0, 2768.0)
	var reference_screen := Vector2(390.0, 844.0)
	var reference_zoom := RunGameScript.portrait_camera_zoom(reference_viewport, reference_screen)
	assert_gte(reference_viewport.x / reference_zoom, 480.0, "portrait needs room to see enemies approach from either side")
	var tall_viewport := Vector2(1280.0, 3840.0)
	var tall_zoom := RunGameScript.portrait_camera_zoom(tall_viewport, Vector2(390.0, 1170.0))
	assert_almost_eq(tall_viewport.x / tall_zoom, 480.0, 0.02, "extra height must not crop the horizontal battlefield")
	var shorter_viewport := Vector2(1280.0, 2320.0)
	var shorter_screen := Vector2(390.0, 707.0)
	var shorter_zoom := RunGameScript.portrait_camera_zoom(shorter_viewport, shorter_screen)
	assert_lt(shorter_zoom, reference_zoom, "shorter phones need a wider vertical world view")
	var reference_usable_css_height := reference_screen.y - (HudScript.PORTRAIT_HUD_HEIGHT_CSS + 156.0)
	var shorter_usable_css_height := shorter_screen.y - (HudScript.PORTRAIT_HUD_HEIGHT_CSS + 156.0)
	var reference_usable_viewport_height := reference_usable_css_height * reference_viewport.y / reference_screen.y
	var shorter_usable_viewport_height := shorter_usable_css_height * shorter_viewport.y / shorter_screen.y
	assert_almost_eq(
		shorter_usable_viewport_height / shorter_zoom,
		reference_usable_viewport_height / reference_zoom,
		0.02,
		"CSS-based zoom must preserve the unobstructed world height across portrait sizes"
	)
	assert_almost_eq(
		reference_usable_viewport_height / reference_zoom,
		760.0,
		0.02,
		"the battlefield between HUD and controls must show 760 world units vertically"
	)
	assert_eq(RunGameScript.portrait_camera_zoom(Vector2(1280.0, 720.0), Vector2(1280.0, 720.0)), 1.0)
	assert_eq(
		RunGameScript.portrait_camera_zoom(Vector2(2768.0, 1280.0), Vector2(844.0, 390.0)),
		1.0,
		"landscape framing must use the horizontal camera zoom"
	)
	var split_scale_zoom := RunGameScript.portrait_camera_zoom(Vector2(1280.0, 2768.0), Vector2(390.0, 900.0))
	assert_gt(split_scale_zoom, 1.0, "zoom must use the actual CSS-to-viewport Y ratio")
	assert_false(
		is_equal_approx(split_scale_zoom, reference_zoom),
		"different CSS and viewport aspect ratios must change camera framing"
	)
	var css_resized_zoom := RunGameScript.portrait_camera_zoom(Vector2(1411.282, 3051.938), Vector2(430.0, 932.0))
	assert_almost_eq(
		((932.0 - (HudScript.PORTRAIT_HUD_HEIGHT_CSS + 172.0)) * 3051.938 / 932.0) / css_resized_zoom,
		reference_usable_viewport_height / reference_zoom,
		0.5,
		"resizing CSS dimensions at the same aspect ratio must preserve usable world height"
	)
	var edge_clamped := RunGameScript._clamp_camera_center(
		Vector2.ZERO,
		Vector2(1280.0, 2768.0),
		Vector2.ONE * reference_zoom,
		Vector2(2200.0, 4000.0)
	)
	assert_almost_eq(edge_clamped.x, 1280.0 / reference_zoom * 0.5, 0.001)
	assert_almost_eq(edge_clamped.y, 2768.0 / reference_zoom * 0.5, 0.001)
	assert_eq(
		RunGameScript._clamp_camera_center(Vector2(100.0, 100.0), Vector2(400.0, 600.0), Vector2.ONE, Vector2(300.0, 500.0)),
		Vector2(150.0, 250.0),
		"maps smaller than the camera view must remain centered"
	)
	var controls := TouchControlsScript.new()
	add_child_autofree(controls)
	controls.force_visible = true
	controls.call("_layout_for", Vector2(1280.0, 2768.0), Vector2(390.0, 844.0))
	assert_gte(controls.joystick_radius / (1280.0 / 390.0), 48.0)
	assert_gte(controls.attack_radius / (1280.0 / 390.0), 45.0)


func test_portrait_story_card_stays_above_touch_controls() -> void:
	var story := StoryScript.new()
	add_child_autofree(story)
	await wait_process_frames(2)
	var view_size := Vector2(1280.0, 2768.0)
	var css_size := Vector2(390.0, 844.0)
	story.call("_apply_responsive_layout", view_size, css_size)
	var panel := story.get("_panel") as Control
	var scale_y := view_size.y / css_size.y
	await wait_process_frames(2)
	var panel_bottom_css := panel.offset_bottom / scale_y
	assert_gte(panel.offset_top / scale_y, 158.0)
	assert_lte(panel_bottom_css, 158.0 + 156.0 + 2.0)
	assert_lt(panel_bottom_css, css_size.y * 0.60, "story panel must leave the joystick and attack deck unobstructed")
	var hint := story.get("_hint") as Label
	var skip := story.get("_skip") as Button
	var next := story.get("_next") as Button
	assert_false(hint.visible, "portrait instructions must not crowd the story actions")
	assert_lte(skip.get_global_rect().end.x, panel.get_global_rect().end.x + 1.0)
	assert_lte(next.get_global_rect().end.x, panel.get_global_rect().end.x + 1.0)


func test_portrait_hud_stacks_readable_status_and_exposes_pause_button() -> void:
	GameSettings.touch_hud_enabled = true
	GameSettings.touch_hud_auto_hide_with_gamepad = true
	GameSettings.gamepad_connected = false
	var hud := HudScript.new()
	add_child(hud)
	await wait_process_frames(2)
	var view_size := Vector2(1280.0, 2768.0)
	var css_size := Vector2(390.0, 844.0)
	hud.call("_apply_responsive_layout_for", view_size, css_size, Vector4(6.0, 24.0, 6.0, 20.0))
	var root := hud.get("_root") as Control
	var scale := view_size.x / css_size.x
	var health_chip := root.get_node("TopLeftChip") as Control
	var timer_chip := root.get_node("TimerChip") as Control
	var attack_chip := root.get_node("AttackModeChip") as Control
	var score_chip := root.get_node("ScoreChip") as Control
	var minimap := hud.get("_minimap") as RunMinimap
	for control in [health_chip, timer_chip, attack_chip, score_chip, minimap]:
		var rect: Rect2 = control.get_global_rect()
		assert_gte(rect.position.x, 0.0, "%s must stay inside the portrait viewport" % control.name)
		assert_gte(rect.position.y, 0.0, "%s must stay inside the portrait viewport" % control.name)
		assert_lte(rect.end.x, view_size.x, "%s must stay inside the portrait viewport" % control.name)
		assert_lte(rect.end.y, view_size.y, "%s must stay inside the portrait viewport" % control.name)
		assert_gte(rect.position.x / scale, 6.0, "%s must clear the left safe area" % control.name)
		assert_gte(rect.position.y / scale, 24.0, "%s must clear the top safe area" % control.name)
		assert_lte(rect.end.x / scale, css_size.x - 6.0, "%s must clear the right safe area" % control.name)
	assert_gte(timer_chip.get_global_rect().position.y, health_chip.get_global_rect().end.y)
	assert_false(
		timer_chip.get_global_rect().intersects(attack_chip.get_global_rect()),
		"timer and attack mode share a row without overlapping"
	)
	assert_gte(
		score_chip.get_global_rect().position.y,
		maxf(timer_chip.get_global_rect().end.y, attack_chip.get_global_rect().end.y)
	)
	assert_false((root.get_node("OilChip") as Control).visible)
	assert_false((root.get_node("ScaleChip") as Control).visible)
	assert_true(score_chip.find_child("OilMeter", true, false) != null)
	assert_true(score_chip.find_child("ScaleMeter", true, false) != null)
	assert_true(minimap.visible)
	assert_true(minimap.compact_panel)
	assert_gte(minimap.size.x / scale, 68.0)
	for control in [health_chip, timer_chip, attack_chip, score_chip]:
		assert_false(minimap.get_global_rect().intersects(control.get_global_rect()), "minimap has its own lane")
	var pause_button := root.get_node("MobilePauseButton") as Button
	assert_true(pause_button.visible, "portrait battle must expose a touch pause entry")
	assert_gte(pause_button.size.y / scale, 44.0)
	assert_false(pause_button.get_global_rect().intersects(score_chip.get_global_rect()))
	assert_lte(pause_button.get_global_rect().end.x / scale, css_size.x - 6.0)
	var pause_events: Array[bool] = []
	hud.pause_requested.connect(func() -> void: pause_events.append(true))
	pause_button.pressed.emit()
	assert_eq(pause_events.size(), 1, "pause button must emit pause_requested")
	GameSettings.gamepad_connected = true
	hud.call("_apply_responsive_layout_for", view_size, css_size, Vector4(6.0, 24.0, 6.0, 20.0))
	assert_false(pause_button.visible, "portrait touch pause must hide when a gamepad is connected")
	GameSettings.gamepad_connected = false
	Locale.set_language("en", false)
	hud.update_hud({"hp": 140, "max_hp": 140, "shield": 250, "level": 30, "kills": 1200, "merit": 386, "coin": 999, "oil": 6})
	for width: float in [320.0, 480.0]:
		var display := Vector2(width, width * 2.0)
		var viewport := display * (1280.0 / width)
		hud.call("_apply_responsive_layout_for", viewport, display, Vector4(6, 24, 6, 20))
		await wait_process_frames(2)
		var hud_pieces := [health_chip, timer_chip, attack_chip, score_chip, minimap, pause_button]
		for first_index in hud_pieces.size():
			var piece := hud_pieces[first_index] as Control
			assert_lte(piece.get_rect().end.x, viewport.x - 6.0 * 1280.0 / width)
			for second_index in range(first_index + 1, hud_pieces.size()):
				var other := hud_pieces[second_index] as Control
				assert_false(piece.get_rect().intersects(other.get_rect()), "%s and %s overlap at %d CSS px" % [piece.name, other.name, width])
	hud.free()


func test_desktop_landscape_hides_touch_controls() -> void:
	# 桌面横屏（含触屏笔记本：native_mobile=false, web_mobile_touch=false）
	assert_false(
		TouchControlsScript.should_show_by_default(Vector2(1920.0, 1080.0), false, false, false, false),
		"desktop landscape must hide touch controls even on touchscreen laptops"
	)
	# 桌面窄横窗口同样隐藏
	assert_false(
		TouchControlsScript.should_show_by_default(Vector2(860.0, 500.0), false, false, false, false),
		"narrow desktop landscape must not show touch controls"
	)
	# Web 桌面横屏（触屏笔记本浏览器也上报 touch 能力）
	assert_false(
		TouchControlsScript.should_show_by_default(Vector2(1920.0, 1080.0), false, true, false, false),
		"web desktop landscape must hide touch controls even when touch is reported"
	)
	assert_false(
		TouchControlsScript.should_show_by_default(Vector2(720.0, 1280.0), false, false, true, false),
		"desktop portrait must hide touch controls on non-touch devices"
	)


func test_mobile_and_portrait_keep_touch_controls() -> void:
	# Android 横屏
	assert_true(
		TouchControlsScript.should_show_by_default(Vector2(932.0, 430.0), true, false, false, true),
		"native Android landscape must keep touch controls"
	)
	# Android 竖屏
	assert_true(
		TouchControlsScript.should_show_by_default(Vector2(390.0, 844.0), true, false, true, true),
		"native Android portrait must keep touch controls"
	)
	# Web 移动触屏横屏（CSS 宽度在阈值内）
	assert_true(
		TouchControlsScript.should_show_by_default(Vector2(844.0, 390.0), false, true, false, true),
		"web mobile landscape must keep touch controls"
	)
	# 桌面竖屏仍不显示触屏 HUD
	assert_false(
		TouchControlsScript.should_show_by_default(Vector2(720.0, 1280.0), false, false, true, false),
		"narrow desktop portrait must hide touch controls"
	)
	assert_false(
		TouchControlsScript.should_show_by_default(Vector2(932.0, 430.0), true, false, false, false),
		"the touch HUD setting must be able to hide controls on native mobile"
	)
	assert_true(
		TouchControlsScript.should_show_by_default(Vector2(1280.0, 720.0), false, false, false, true),
		"the touch HUD setting must be able to show controls on desktop"
	)


func test_ktr_landscape_aspects_keep_touch_controls_and_hud_inside_viewport() -> void:
	var cases := [
		{"view": Vector2(1280.0, 960.0), "display": Vector2(1024.0, 768.0)},
		{"view": Vector2(1280.0, 853.333), "display": Vector2(1280.0, 853.333)},
	]
	GameSettings.touch_hud_enabled = true
	GameSettings.touch_hud_auto_hide_with_gamepad = true
	GameSettings.gamepad_connected = false
	for entry in cases:
		var view_size := entry["view"] as Vector2
		var display_size := entry["display"] as Vector2
		var controls := TouchControlsScript.new()
		add_child(controls)
		controls.force_visible = true
		controls.call("_layout_for", view_size, display_size)
		for center_name in ["_joystick_center", "_attack_center", "_dash_center", "_auto_center"]:
			var center := controls.get(center_name) as Vector2
			var radius := controls.joystick_radius
			if center_name == "_attack_center":
				radius = controls.attack_radius
			elif center_name == "_dash_center":
				radius = controls.dash_radius
			elif center_name == "_auto_center":
				radius = controls.auto_radius
			_assert_rect_inside(
				Rect2(center - Vector2.ONE * (radius + 8.0 * controls.ui_scale), Vector2.ONE * (radius + 8.0 * controls.ui_scale) * 2.0),
				view_size,
				"%s touch target" % center_name
			)
		controls.free()

		var hud := HudScript.new()
		var hud_viewport := _layout_viewport(view_size)
		hud_viewport.add_child(hud)
		await wait_process_frames(1)
		hud.call("_apply_responsive_layout_for", view_size, display_size)
		var root := hud.get("_root") as Control
		for node_name in ["TopLeftChip", "AttackModeChip", "TimerChip", "ScoreChip", "BuildChip"]:
			_assert_rect_inside(
				(root.get_node(node_name) as Control).get_global_rect(),
				view_size,
				node_name
			)
		var pause_button := root.get_node("MobilePauseButton") as Button
		assert_true(pause_button.visible, "landscape touch mode must expose pause")
		_assert_rect_inside(pause_button.get_global_rect(), view_size, "landscape pause button")
		GameSettings.gamepad_connected = true
		hud.call("_apply_responsive_layout_for", view_size, display_size)
		assert_false(pause_button.visible, "connected gamepad must hide the landscape pause button")
		GameSettings.gamepad_connected = false


func test_ktr_landscape_main_menu_buttons_stay_inside_viewport() -> void:
	for view_size in [Vector2(1280.0, 960.0), Vector2(1280.0, 853.333)]:
		var viewport := _layout_viewport(view_size)
		var menu := MainMenuScene.instantiate()
		viewport.add_child(menu)
		await wait_process_frames(2)
		menu.call("_apply_responsive_layout", view_size, view_size)
		for button in menu.call("_menu_buttons") as Array:
			_assert_rect_inside((button as Button).get_global_rect(), view_size, (button as Button).name)
		_assert_rect_inside(
			(menu.find_child("Hint", true, false) as Control).get_global_rect(),
			view_size,
			"main menu hint"
		)


func _layout_viewport(view_size: Vector2) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(roundi(view_size.x), roundi(view_size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(viewport)
	return viewport


func test_hidden_prologue_touch_controls_request_reveal_without_consuming_touch() -> void:
	var controls := PrologueTouchControlsScript.new()
	controls.enabled = true
	controls.visible = false
	add_child_autofree(controls)
	await wait_process_frames(1)
	var reveal_count := {"value": 0}
	controls.reveal_requested.connect(func() -> void: reveal_count.value += 1)
	var press := InputEventScreenTouch.new()
	press.index = 2
	press.pressed = true
	press.position = Vector2(120.0, 600.0)
	controls._input(press)
	assert_eq(reveal_count.value, 1, "hidden prologue controls must request reveal on first touch")
	assert_eq(controls.get("_move_touch"), -1, "hidden controls must not capture movement touch")
	assert_eq(controls.move_vector, Vector2.ZERO)
	controls.reveal_requested.connect(func() -> void: controls.visible = true)
	controls.size = Vector2(1280.0, 960.0)
	controls.call("_apply_layout", controls.size, Vector2(1024.0, 768.0))
	var restored_press := InputEventScreenTouch.new()
	restored_press.index = 3
	restored_press.pressed = true
	restored_press.position = controls.call("_joystick_rest_position") as Vector2
	controls._input(restored_press)
	assert_true(controls.visible)
	assert_eq(controls.get("_move_touch"), 3, "the restoring touch must begin joystick control")
	controls.call("release_all")


func _assert_rect_inside(rect: Rect2, view_size: Vector2, label: String) -> void:
	assert_gte(rect.position.x, 0.0, "%s must stay inside the viewport" % label)
	assert_gte(rect.position.y, 0.0, "%s must stay inside the viewport" % label)
	assert_lte(rect.end.x, view_size.x, "%s must stay inside the viewport" % label)
	assert_lte(rect.end.y, view_size.y, "%s must stay inside the viewport" % label)


func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
