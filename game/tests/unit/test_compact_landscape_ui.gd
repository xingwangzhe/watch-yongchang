extends GutTest

const MainMenuScene := preload("res://scenes/main_menu.tscn")
const CharacterSelectScene := preload("res://scenes/character_select.tscn")
const CodexScene := preload("res://scenes/codex.tscn")
const CodexScript := preload("res://scripts/ui/codex.gd")
const AboutScene := preload("res://scenes/about.tscn")
const RunGameScript := preload("res://scripts/actors/run_game.gd")
const LevelUpOverlayScript := preload("res://scripts/core/level_up_overlay.gd")
const ShopOverlayScript := preload("res://scripts/core/shop_overlay.gd")
const TutorialOverlayScript := preload("res://scripts/ui/tutorial_overlay.gd")

const EPSILON := 1.5
const PHONE_SAFE := Vector4(6.0, 24.0, 6.0, 20.0)
const COMPACT_CASES := [
	{"screen": Vector2(844.0, 390.0), "safe": PHONE_SAFE},
	{"screen": Vector2(932.0, 430.0), "safe": PHONE_SAFE},
	{"screen": Vector2(960.0, 540.0), "safe": Vector4.ZERO},
	{"screen": Vector2(1280.0, 800.0), "safe": Vector4.ZERO},
]

var _touch_hud_before := false
var _gamepad_override_before := -1
var _gamepad_connected_before := false
var _menu_audio_before := true


func before_each() -> void:
	_touch_hud_before = GameSettings.touch_hud_enabled
	_gamepad_override_before = GameSettings.gamepad_connected_override
	_gamepad_connected_before = GameSettings.gamepad_connected
	_menu_audio_before = AudioBus.menu_enabled
	GameSettings.touch_hud_enabled = true
	GameSettings.gamepad_connected_override = 0
	GameSettings.gamepad_connected = false
	AudioBus.menu_enabled = false
	Locale.set_language("zh", false)
	SaveSystem.data["tutorial_seen"] = true


func after_each() -> void:
	GameSettings.touch_hud_enabled = _touch_hud_before
	GameSettings.gamepad_connected_override = _gamepad_override_before
	GameSettings.gamepad_connected = _gamepad_connected_before
	AudioBus.menu_enabled = _menu_audio_before
	Locale.set_language("zh", false)


func test_compact_landscape_detection_covers_phone_handheld_and_desktop() -> void:
	for screen_size in [
		Vector2(844.0, 390.0),
		Vector2(932.0, 430.0),
		Vector2(960.0, 540.0),
		Vector2(1024.0, 600.0),
		Vector2(1280.0, 800.0),
	]:
		assert_true(
			UILayout.is_compact_landscape(screen_size),
			"%s must use compact landscape UI" % screen_size
		)
	for screen_size in [
		Vector2(1280.0, 720.0),
		Vector2(1600.0, 900.0),
		Vector2(1920.0, 1080.0),
		Vector2(390.0, 844.0),
	]:
		assert_false(
			UILayout.is_compact_landscape(screen_size),
			"%s must keep the existing desktop or portrait UI" % screen_size
		)


func test_compact_main_menu_reflows_to_two_columns_and_keeps_focus_paths() -> void:
	for entry in COMPACT_CASES:
		var screen_size := entry["screen"] as Vector2
		var safe := entry["safe"] as Vector4
		var viewport_size := _logical_viewport(screen_size)
		var scale := screen_size.x / viewport_size.x
		var host := _layout_viewport(viewport_size)
		var menu := MainMenuScene.instantiate()
		host.add_child(menu)
		await wait_process_frames(3)
		menu.call("_apply_responsive_layout", screen_size, viewport_size)
		await wait_process_frames(2)

		var grid := menu.get("_compact_menu_grid") as GridContainer
		var buttons: Array = menu.call("_menu_buttons")
		assert_true(bool(menu.get("_compact_layout")), "menu must enter compact layout at %s" % screen_size)
		assert_true(grid.visible)
		assert_eq(grid.columns, 2)
		assert_true((menu.get("_portrait_menu_scroll") as Control).visible == false)
		_assert_control_inside(menu.find_child("Title", true, false), screen_size, scale, "menu title")
		_assert_control_inside(menu.find_child("Era", true, false), screen_size, scale, "menu era")
		_assert_control_inside(menu.find_child("Tagline", true, false), screen_size, scale, "menu tagline")
		for index in range(buttons.size()):
			var button := buttons[index] as Button
			assert_eq(button.get_parent(), grid, "compact menu buttons must live in the grid")
			_assert_control_inside(button, screen_size, scale, "menu button %s" % button.name)
			assert_gte(button.size.y * scale, 44.0 - EPSILON)
			assert_gte(_font_css(button, scale), 15.0 - EPSILON)
			assert_eq(button.focus_mode, Control.FOCUS_ALL)
			assert_false(str(button.focus_neighbor_left).is_empty() and str(button.focus_neighbor_right).is_empty())
			assert_false(str(button.focus_neighbor_top).is_empty() and str(button.focus_neighbor_bottom).is_empty())
		assert_gte((menu.find_child("Title", true, false) as Control).get_global_rect().end.y, safe.y)
		host.queue_free()
		await wait_process_frames(1)


func test_compact_character_select_keeps_roster_details_and_actions_inside() -> void:
	for entry in COMPACT_CASES:
		var screen_size := entry["screen"] as Vector2
		var safe := entry["safe"] as Vector4
		var viewport_size := _logical_viewport(screen_size)
		var scale := screen_size.x / viewport_size.x
		var host := _layout_viewport(viewport_size)
		var select := CharacterSelectScene.instantiate()
		host.add_child(select)
		await wait_process_frames(3)
		select.call("_apply_responsive_layout_for", viewport_size, screen_size, safe)
		await wait_process_frames(2)

		assert_true(bool(select.get("_compact_layout_active")))
		assert_false((select.get("_mobile_footer") as Control).visible)
		assert_false((select.get("_mobile_scroll") as Control).visible)
		assert_true((select.get("_panels") as Control).visible)
		_assert_control_inside(select.get("_title_label") as Control, screen_size, scale, "select title")
		_assert_control_inside(select.get("_character_panel") as Control, screen_size, scale, "roster panel")
		_assert_control_inside(select.get("_detail_panel") as Control, screen_size, scale, "detail panel")
		_assert_control_inside(select.get("_footer_row") as Control, screen_size, scale, "select footer")
		var roster_grid := select.get("_compact_roster_grid") as GridContainer
		assert_not_null(roster_grid)
		assert_true(roster_grid.visible)
		assert_eq(roster_grid.columns, 2)
		var roster_bottom := (select.get("_character_panel") as Control).get_global_rect().end.y * scale
		assert_lte(roster_bottom, screen_size.y - safe.w + EPSILON, "roster must respect bottom safe area")
		assert_eq((select.get("_back_button") as Button).get_parent(), select.get("_footer_row"))
		assert_eq((select.get("_begin_button") as Button).get_parent(), select.get("_footer_row"))
		for character_id in select.get("_char_buttons"):
			var button := (select.get("_char_buttons") as Dictionary)[character_id] as Button
			_assert_control_inside(button, screen_size, scale, "roster button %s" % character_id)
			assert_gte(button.size.y * scale, 44.0 - EPSILON, "roster target must stay thumb-sized")
			assert_eq(button.focus_mode, Control.FOCUS_ALL)
		for map_id in select.get("_map_buttons"):
			var map_button := (select.get("_map_buttons") as Dictionary)[map_id] as Button
			_assert_control_inside(map_button, screen_size, scale, "map button %s" % map_id)
			assert_gte(map_button.size.y * scale, 40.0 - EPSILON)
			assert_eq(map_button.focus_mode, Control.FOCUS_ALL)
		var begin := select.get("_begin_button") as Button
		begin.grab_focus()
		assert_eq(host.gui_get_focus_owner(), begin)
		host.queue_free()
		await wait_process_frames(1)


func test_compact_hud_resource_rows_fit_and_chips_do_not_overlap() -> void:
	for entry in COMPACT_CASES:
		var screen_size := entry["screen"] as Vector2
		var safe := entry["safe"] as Vector4
		var viewport_size := _logical_viewport(screen_size)
		var scale := screen_size.x / viewport_size.x
		var host := _layout_viewport(viewport_size)
		var hud := RunHUD.new()
		host.add_child(hud)
		await wait_process_frames(2)
		hud.call("_apply_responsive_layout_for", viewport_size, screen_size, safe)
		hud.update_hud(_hud_state())
		hud.show_banner("海雾来袭", "守住灯火，倭寇正在逼近")
		hud.set_boss("倭寇先锋", 720.0, 1000.0)
		await wait_process_frames(3)

		var root := hud.get("_root") as Control
		var health_chip := root.get_node("TopLeftChip") as Control
		var timer_chip := root.get_node("TimerChip") as Control
		var attack_chip := root.get_node("AttackModeChip") as Control
		var score_chip := root.get_node("ScoreChip") as Control
		var minimap := hud.get("_minimap") as Control
		var pause_button := root.get_node("MobilePauseButton") as Button
		for control in [health_chip, timer_chip, attack_chip, score_chip, minimap, pause_button]:
			_assert_control_inside(control, screen_size, scale, "compact HUD %s" % control.name)
		for control in [health_chip, timer_chip, attack_chip, score_chip, minimap]:
			assert_false(
				timer_chip.get_global_rect().intersects(control.get_global_rect()) and control != timer_chip,
				"timer must not overlap %s" % control.name
			)
		assert_false(health_chip.get_global_rect().intersects(timer_chip.get_global_rect()))
		assert_false(attack_chip.get_global_rect().intersects(score_chip.get_global_rect()))
		assert_false(score_chip.get_global_rect().intersects(minimap.get_global_rect()))
		assert_gte(pause_button.size.x * scale, 44.0 - EPSILON)
		assert_gte(pause_button.size.y * scale, 44.0 - EPSILON)
		assert_eq(pause_button.focus_mode, Control.FOCUS_NONE)
		for label in [
			hud.get("_hp_label") as Label,
			hud.get("_level_label") as Label,
			hud.get("_attack_mode_label") as Label,
			hud.get("_timer_label") as Label,
			hud.get("_kill_label") as Label,
			hud.get("_oil_label") as Label,
			hud.get("_scale_label") as Label,
		]:
			assert_gte(_font_css(label, scale), 12.0 - EPSILON, "%s must stay readable" % label.name)
		var score_content := (hud.get("_score_box") as Control).get_global_rect()
		for row in [hud.get("_score_stats_row"), hud.get("_oil_compact_row"), hud.get("_scale_compact_row")]:
			var control := row as Control
			assert_true(score_chip.get_global_rect().encloses(control.get_global_rect()), "%s must fit the score card" % control.name)
			assert_true(score_content.encloses(control.get_global_rect()), "%s must fit score content" % control.name)
		var oil_row := hud.get("_oil_compact_row") as Control
		var scale_row := hud.get("_scale_compact_row") as Control
		assert_false(oil_row.get_global_rect().intersects(scale_row.get_global_rect()))
		var banner := hud.get("_banner_panel") as Control
		var boss := hud.get("_boss_panel") as Control
		_assert_control_inside(banner, screen_size, scale, "compact banner")
		_assert_control_inside(boss, screen_size, scale, "compact boss panel")
		assert_false(banner.get_global_rect().intersects(boss.get_global_rect()))
		host.queue_free()
		await wait_process_frames(1)


func test_battle_layout_keeps_touch_targets_and_information_separate() -> void:
	# Include density-reduced Android sizes, not just physical display pixels.
	for screen_size in [
		Vector2(390, 270), Vector2(480, 320), Vector2(640, 360),
		Vector2(1024, 768), Vector2(1200, 800), Vector2(1280, 800),
		Vector2(320, 568), Vector2(390, 844),
	]:
		var viewport := _logical_viewport(screen_size)
		var scale := UILayout.display_scale(viewport, screen_size)
		var safe := Vector4(6, 12, 4, 10)
		var host := _layout_viewport(viewport)
		var hud := RunHUD.new()
		host.add_child(hud)
		var touch := TouchControls.new()
		hud.add_child(touch)
		touch.set("_safe_left", safe.x / scale)
		touch.set("_safe_top", safe.y / scale)
		touch.set("_safe_right", safe.z / scale)
		touch.set("_safe_bottom", safe.w / scale)
		touch.call("_layout_for", viewport, screen_size)
		Locale.set_language("en", false)
		hud.update_hud(_hud_state())
		hud.call("_apply_responsive_layout_for", viewport, screen_size, safe)
		await wait_process_frames(3)
		var root := hud.get("_root") as Control
		var top_controls: Array[Control] = []
		for name in ["TopLeftChip", "TimerChip", "AttackModeChip", "ScoreChip", "MobilePauseButton", "WeaponRow"]:
			var panel := root.get_node(name) as Control
			if panel.visible:
				top_controls.append(panel)
		var minimap := hud.get("_minimap") as Control
		if minimap.visible:
			top_controls.append(minimap)
		for a in range(top_controls.size()):
			var rect := top_controls[a].get_global_rect()
			_assert_css_rect_inside(rect, screen_size, scale, "%s at %s" % [top_controls[a].name, screen_size])
			for b in range(a + 1, top_controls.size()):
				assert_false(rect.intersects(top_controls[b].get_global_rect()),
					"%s %s and %s %s at %s" % [top_controls[a].name, rect, top_controls[b].name, top_controls[b].get_global_rect(), screen_size])
			for spec in [
				["_joystick_center", touch.joystick_radius], ["_attack_center", touch.attack_radius],
				["_dash_center", touch.dash_radius], ["_auto_center", touch.auto_radius],
			]:
				var center := touch.get(spec[0]) as Vector2
				var nearest := center.clamp(rect.position, rect.end)
				assert_gte(nearest.distance_to(center), float(spec[1]),
					"%s and %s at %s" % [top_controls[a].name, spec[0], screen_size])
		if screen_size.x >= screen_size.y:
			hud.show_banner("滩涂夜", "1559 · 均衡位 · 王陆")
			await wait_process_frames(2)
			var banner := (hud.get("_banner_panel") as Control).get_global_rect()
			var joystick := touch.get("_joystick_center") as Vector2
			var auto_center := touch.get("_auto_center") as Vector2
			assert_gte(joystick.distance_to(joystick.clamp(banner.position, banner.end)), touch.joystick_radius)
			assert_gte(auto_center.distance_to(auto_center.clamp(banner.position, banner.end)), touch.auto_radius)
		GameSettings.gamepad_connected = true
		touch.call("_on_game_settings_changed")
		hud.call("_apply_responsive_layout_for", viewport, screen_size, safe)
		assert_false(touch.visible, "gamepad hides touch inputs at %s" % screen_size)
		assert_false(root.get_node("MobilePauseButton").visible)
		GameSettings.gamepad_connected = false
		host.queue_free()
		await wait_process_frames(1)


func test_active_notices_and_battle_dialogue_leave_center_open() -> void:
	for display in [Vector2(390, 270), Vector2(640, 360), Vector2(1024, 768), Vector2(1280, 800),
			Vector2(1280, 720), Vector2(320, 568), Vector2(390, 844)]:
		var viewport := _logical_viewport(display)
		var host := _layout_viewport(viewport)
		var hud := RunHUD.new()
		host.add_child(hud)
		var narrative := NarrativePlayer.new()
		narrative.battle_edge_mode = true
		host.add_child(narrative)
		await wait_process_frames(2)
		hud.update_hud(_hud_state())
		hud.call("_apply_responsive_layout_for", viewport, display, Vector4(6, 8, 4, 10))
		hud.set_boss("倭寇先锋", 620.0, 1000.0)
		hud.show_banner("潮汐来袭", "注意北侧潮水", 10.0)
		narrative.call("_apply_responsive_layout", viewport, display)
		narrative.show_line({"speaker_zh": "王陆", "zh": "稳住灯火，先守住城门！"})
		await wait_process_frames(4)
		var protected := Rect2(viewport * Vector2(0.30, 0.47), viewport * Vector2(0.40, 0.23))
		var root := hud.get("_root") as Control
		for node in [root.get_node("ScoreChip"), hud.get("_minimap"), hud.get("_boss_panel"),
				hud.get("_banner_panel"), narrative.get("_panel")]:
			var control := node as Control
			assert_true(not control.visible or not control.get_global_rect().intersects(protected),
				"%s at %s must not cover the central playfield: %s" %
					[control.name, display, control.get_global_rect()])
		host.queue_free()
		await wait_process_frames(1)


func test_high_density_landscape_keeps_navigation_and_long_cards_reachable() -> void:
	var screen := Vector2(390, 270)
	var viewport := _logical_viewport(screen)
	var scale := UILayout.display_scale(viewport, screen)
	var host := _layout_viewport(viewport)
	var menu := MainMenuScene.instantiate()
	host.add_child(menu)
	await wait_process_frames(3)
	menu.call("_apply_responsive_layout", screen, viewport)
	await wait_process_frames(3)
	var menu_scroll := menu.get("_compact_menu_scroll") as ScrollContainer
	assert_true(menu_scroll.visible)
	assert_true(menu_scroll.follow_focus)
	_assert_control_inside(menu_scroll, screen, scale, "high-DPI main menu")
	for button in menu.call("_menu_buttons"):
		assert_lte(button.get_global_rect().end.x * scale, screen.x)
	menu.queue_free()
	await wait_process_frames(2)
	var select := CharacterSelectScene.instantiate()
	host.add_child(select)
	await wait_process_frames(3)
	select.call("_apply_responsive_layout_for", viewport, screen, Vector4.ZERO)
	await wait_process_frames(3)
	assert_true((select.get("_mobile_scroll") as ScrollContainer).visible)
	_assert_control_inside(select.get("_begin_button"), screen, scale, "high-DPI Begin")
	_assert_control_inside(select.get("_back_button"), screen, scale, "high-DPI Back")
	select.queue_free()
	await wait_process_frames(2)
	var overlay := LevelUpOverlayScript.new()
	host.add_child(overlay)
	await wait_process_frames(2)
	var choices := _upgrade_options()
	choices[0]["description"] = "一段需要滚动仍应完整保留的说明。".repeat(18)
	overlay.show_options(choices, 12)
	overlay.call("_apply_responsive_layout_for", viewport, screen, Vector4.ZERO)
	await wait_process_frames(5)
	var cards: Array = overlay.get("_cards")
	var card := cards[0] as Button
	var description := card.find_child("CardDescription", true, false) as Label
	var effect := card.find_child("CardEffect", true, false) as Label
	assert_true((overlay.get("_mobile_scroll") as ScrollContainer).visible)
	assert_false(card.focus_neighbor_bottom.is_empty())
	assert_false(description.get_global_rect().intersects(effect.get_global_rect()))
	assert_true(card.get_global_rect().encloses(description.get_global_rect()))
	host.queue_free()
	await wait_process_frames(1)


func test_compact_level_up_cards_keep_footer_labels_separate_and_focus_reachable() -> void:
	var options := _upgrade_options()
	for entry in COMPACT_CASES:
		var screen_size := entry["screen"] as Vector2
		var safe := entry["safe"] as Vector4
		var viewport_size := _logical_viewport(screen_size)
		var scale := screen_size.x / viewport_size.x
		var host := _layout_viewport(viewport_size)
		var overlay := LevelUpOverlayScript.new()
		host.add_child(overlay)
		await wait_process_frames(2)
		overlay.show_options(options, 12, {"pool": 120, "taken": 36})
		overlay.call("_apply_responsive_layout_for", viewport_size, screen_size, safe)
		await wait_process_frames(3)

		assert_true(bool(overlay.get("_compact_landscape_layout")))
		var card_row := overlay.get("_card_row") as HBoxContainer
		assert_true(card_row.visible)
		assert_false((overlay.get("_mobile_scroll") as Control).visible)
		for index in range(3):
			var card := overlay.get("_cards")[index] as Button
			assert_eq(card.get_parent(), card_row)
			_assert_control_inside(card, screen_size, scale, "upgrade card %d" % index)
			assert_eq(card.focus_mode, Control.FOCUS_ALL)
			assert_false(str(card.focus_neighbor_left).is_empty())
			assert_false(str(card.focus_neighbor_right).is_empty())
			var title := card.find_child("CardTitle", true, false) as Label
			var description := card.find_child("CardDescription", true, false) as Label
			var effect := card.find_child("CardEffect", true, false) as Label
			var level := card.find_child("CardLevel", true, false) as Label
			var rarity := card.find_child("CardRarity", true, false) as Label
			var category := card.find_child("CardCategory", true, false) as Label
			_assert_control_inside(card.find_child("CardIconPlate", true, false), screen_size, scale, "upgrade icon")
			for label in [title, description, effect, level, rarity, category]:
				_assert_control_inside(label, screen_size, scale, "upgrade label %s" % label.name)
			assert_gte(_font_css(title, scale), 16.0 - EPSILON)
			assert_gte(_font_css(description, scale), 12.0 - EPSILON)
			assert_gte(_font_css(effect, scale), 11.0 - EPSILON)
			assert_false(level.get_global_rect().intersects(rarity.get_global_rect()), "level and rarity must not overlap")
			assert_false(rarity.get_global_rect().intersects(category.get_global_rect()), "rarity and category must not overlap")
			assert_lte(level.get_global_rect().end.y, card.get_global_rect().end.y + EPSILON)
			assert_lte(category.get_global_rect().end.x, card.get_global_rect().end.x + EPSILON)
		var first_card := overlay.get("_cards")[0] as Button
		first_card.grab_focus()
		assert_eq(host.gui_get_focus_owner(), first_card)
		host.queue_free()
		await wait_process_frames(1)


func test_compact_shop_uses_visible_grid_cards_and_touch_sized_actions() -> void:
	for entry in COMPACT_CASES:
		var screen_size := entry["screen"] as Vector2
		var safe := entry["safe"] as Vector4
		var viewport_size := _logical_viewport(screen_size)
		var scale := screen_size.x / viewport_size.x
		var host := _layout_viewport(viewport_size)
		var shop := ShopOverlayScript.new()
		host.add_child(shop)
		await wait_process_frames(2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 61028
		var hired: Array[String] = []
		var offers := ShopCatalog.build_offers(
			[{"id": "saber", "level": 1}],
			{"gaiters": 1},
			hired,
			rng
		)
		shop.show_shop(offers, 500, 25, {"count": 3, "max": 0, "names": "村勇 · 客兵 · 香兵"})
		shop.call("_apply_responsive_layout_for", viewport_size, screen_size, safe)
		await wait_process_frames(3)

		assert_true(bool(shop.get("_compact_landscape_layout")))
		var grid := shop.get("_grid") as GridContainer
		assert_eq(grid.columns, 4 if screen_size.x >= 900.0 else 3)
		assert_false((shop.get("_page_label") as Control).visible)
		assert_false((shop.get("_previous_page") as Control).visible)
		assert_false((shop.get("_next_page") as Control).visible)
		_assert_control_inside(shop.get("_panel") as Control, screen_size, scale, "shop panel")
		_assert_control_inside(shop.get("_scroll") as Control, screen_size, scale, "shop scroll")
		var visible_columns := grid.columns
		for index in range(mini(offers.size(), visible_columns)):
			var card := shop.get("_cards")[index] as Button
			assert_true(card.visible)
			_assert_control_inside(card, screen_size, scale, "shop card %d" % index)
			assert_almost_eq(card.size.y * scale, 160.0, 2.0)
			assert_eq(card.focus_mode, Control.FOCUS_ALL)
			var title := card.find_child("CardTitle", true, false) as Label
			var description := card.find_child("CardDescription", true, false) as Label
			var effect := card.find_child("CardEffect", true, false) as Label
			for label in [title, description, effect]:
				_assert_control_inside(label, screen_size, scale, "shop label %s" % label.name)
			assert_gte(_font_css(title, scale), 15.0 - EPSILON)
			assert_gte(_font_css(description, scale), 14.0 - EPSILON)
		for button in [shop.get("_reroll_button"), shop.get("_continue_button")]:
			var action := button as Button
			assert_not_null(action)
			assert_gte(action.size.y * scale, 44.0 - EPSILON)
			assert_eq(action.focus_mode, Control.FOCUS_ALL)
		var first_card := shop.get("_cards")[0] as Button
		first_card.grab_focus()
		assert_eq(host.gui_get_focus_owner(), first_card)
		host.queue_free()
		await wait_process_frames(1)


func test_compact_tutorial_keeps_tabs_scroll_and_footer_actions_inside() -> void:
	for entry in COMPACT_CASES:
		var screen_size := entry["screen"] as Vector2
		var safe := entry["safe"] as Vector4
		var viewport_size := _logical_viewport(screen_size)
		var scale := screen_size.x / viewport_size.x
		var host := _layout_viewport(viewport_size)
		var tutorial := TutorialOverlayScript.new()
		host.add_child(tutorial)
		await wait_process_frames(2)
		tutorial.call("_apply_responsive_layout_for", viewport_size, screen_size, safe)
		tutorial.open(false)
		tutorial.call("_apply_responsive_layout_for", viewport_size, screen_size, safe)
		await wait_process_frames(2)

		assert_true(bool(tutorial.get("_compact_landscape")))
		var panel := tutorial.get("_panel") as Control
		var tabs := tutorial.find_child("TutorialTabs", true, false) as GridContainer
		var scroll := tutorial.get("_content_scroll") as ScrollContainer
		_assert_control_inside(panel, screen_size, scale, "tutorial panel")
		assert_eq(tabs.columns, TutorialOverlay.PAGE_COUNT)
		for tab in tabs.get_children():
			var tab_button := tab as Button
			_assert_control_inside(tab_button, screen_size, scale, "tutorial tab %s" % tab_button.name)
			assert_gte(tab_button.size.y * scale, 38.0 - EPSILON)
			assert_eq(tab_button.focus_mode, Control.FOCUS_ALL)
		for button in [tutorial.get("_skip_button"), tutorial.get("_prev_button"), tutorial.get("_next_button")]:
			var action := button as Button
			_assert_control_inside(action, screen_size, scale, "tutorial action %s" % action.name)
			assert_gte(action.size.y * scale, 40.0 - EPSILON)
			assert_eq(action.focus_mode, Control.FOCUS_ALL)
		assert_gte(_font_css(tutorial.get("_body") as Label, scale), 14.0 - EPSILON)
		assert_gte(_font_css(tutorial.get("_note") as Label, scale), 11.0 - EPSILON)
		assert_eq(scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_AUTO)
		tutorial.get("_body").text = "紧凑横屏教程正文需要完整可读，并且可以滚动。".repeat(160)
		await wait_process_frames(3)
		assert_gt(
			scroll.get_v_scroll_bar().max_value,
			scroll.get_v_scroll_bar().page,
			"settings scroll at %s max=%s page=%s" % [
				screen_size,
				scroll.get_v_scroll_bar().max_value,
				scroll.get_v_scroll_bar().page,
			]
		)
		var next_button := tutorial.get("_next_button") as Button
		next_button.grab_focus()
		assert_eq(host.gui_get_focus_owner(), next_button)
		host.queue_free()
		await wait_process_frames(1)


func test_compact_pause_and_result_overlays_fit_with_primary_focus() -> void:
	for entry in COMPACT_CASES:
		var screen_size := entry["screen"] as Vector2
		var safe := entry["safe"] as Vector4
		var viewport_size := _logical_viewport(screen_size)
		var scale := screen_size.x / viewport_size.x
		var host := _layout_viewport(viewport_size)
		var run := RunGameScript.new()
		host.add_child(run)
		await wait_process_frames(4)
		run.call("_layout_pause_overlay_for", viewport_size, screen_size, safe)
		run.call("_layout_result_overlay_for", viewport_size, screen_size, safe)
		await wait_process_frames(2)

		var pause_panel := run.get("_pause_panel") as Control
		_assert_control_inside(pause_panel, screen_size, scale, "pause panel")
		for button_name in ["ResumeButton", "PauseTutorialButton", "RestartButton", "PauseBackButton"]:
			var button := run.find_child(button_name, true, false) as Button
			assert_not_null(button)
			assert_gte(button.size.y * scale, 44.0 - EPSILON)
			assert_eq(button.focus_mode, Control.FOCUS_ALL)
		var resume := run.find_child("ResumeButton", true, false) as Button
		resume.grab_focus()
		assert_eq(host.gui_get_focus_owner(), resume)

		var result_panel := run.get("_result_panel") as Control
		_assert_control_inside(result_panel, screen_size, scale, "result panel")
		var actions := run.find_child("ResultActionRow", true, false) as HBoxContainer
		_assert_control_inside(actions, screen_size, scale, "result actions")
		for child in actions.get_children():
			if child is Button:
				assert_gte((child as Button).size.y * scale, 44.0 - EPSILON)
				assert_eq((child as Button).focus_mode, Control.FOCUS_ALL)
		var retry := run.find_child("ResultRetryButton", true, false) as Button
		assert_not_null(retry)
		retry.grab_focus()
		assert_eq(host.gui_get_focus_owner(), retry)
		host.queue_free()
		await wait_process_frames(2)


func test_compact_settings_overlay_scrolls_to_every_row_and_keeps_footer_actions() -> void:
	for entry in COMPACT_CASES:
		var screen_size := entry["screen"] as Vector2
		var safe := entry["safe"] as Vector4
		var viewport_size := _logical_viewport(screen_size)
		var scale := screen_size.x / viewport_size.x
		var host := _layout_viewport(viewport_size)
		var menu := MainMenuScene.instantiate()
		host.add_child(menu)
		await wait_process_frames(3)
		menu.call("_apply_responsive_layout", screen_size, viewport_size)
		menu.call("open_settings")
		await wait_process_frames(3)

		var panel := menu.get("_settings_panel") as Control
		var scroll := menu.find_child("SettingsScroll", true, false) as ScrollContainer
		_assert_control_inside(panel, screen_size, scale, "settings panel")
		_assert_control_inside(scroll, screen_size, scale, "settings scroll")
		for button in [menu.get("_settings_close_button"), menu.get("_controls_settings_button"), menu.get("_back_button")]:
			var action := button as Button
			_assert_control_inside(action, screen_size, scale, "settings action %s" % action.name)
			assert_gte(action.size.y * scale, 44.0 - EPSILON)
			assert_eq(action.focus_mode, Control.FOCUS_ALL)
		var rows_height := (menu.get("_settings_column") as Control).get_combined_minimum_size().y
		if rows_height > scroll.size.y:
			assert_gt(scroll.get_v_scroll_bar().max_value, scroll.get_v_scroll_bar().page)
		scroll.scroll_vertical = int(ceil(scroll.get_v_scroll_bar().max_value))
		await wait_process_frames(3)
		var language := menu.get("_language_option") as Control
		_assert_control_inside(language, screen_size, scale, "settings language row")
		(menu.get("_touch_hud_toggle") as Control).grab_focus()
		assert_eq(host.gui_get_focus_owner(), menu.get("_touch_hud_toggle"))
		host.queue_free()
		await wait_process_frames(1)


func test_compact_codex_and_about_keep_headers_and_footer_targets_inside() -> void:
	for entry in COMPACT_CASES:
		var screen_size := entry["screen"] as Vector2
		var safe := entry["safe"] as Vector4
		var viewport_size := _logical_viewport(screen_size)
		var scale := screen_size.x / viewport_size.x
		var host := _layout_viewport(viewport_size)
		var codex := CodexScene.instantiate()
		host.add_child(codex)
		await wait_process_frames(4)
		codex.call("_apply_responsive_layout_for", viewport_size, screen_size, safe)
		await wait_process_frames(2)

		assert_true(bool(codex.get("_compact_landscape_layout")))
		var tabs := codex.find_child("CodexTabs", true, false) as GridContainer
		var scroll := codex.find_child("CodexScroll", true, false) as ScrollContainer
		_assert_control_inside(codex.find_child("CodexTitle", true, false), screen_size, scale, "codex title")
		_assert_control_inside(codex.find_child("CodexBack", true, false), screen_size, scale, "codex back")
		_assert_control_inside(tabs, screen_size, scale, "codex tabs")
		_assert_control_inside(scroll, screen_size, scale, "codex scroll")
		assert_eq(tabs.columns, 4)
		for tab in tabs.get_children():
			assert_gte((tab as Button).size.y * scale, 40.0 - EPSILON)
			assert_eq((tab as Button).focus_mode, Control.FOCUS_ALL)
		assert_eq(scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_AUTO)
		var back := codex.find_child("CodexBack", true, false) as Button
		back.grab_focus()
		assert_eq(host.gui_get_focus_owner(), back)
		host.queue_free()
		await wait_process_frames(1)

		var about_host := _layout_viewport(viewport_size)
		var about := AboutScene.instantiate()
		about_host.add_child(about)
		await wait_process_frames(3)
		about.call("_apply_responsive_layout", screen_size, viewport_size)
		await wait_process_frames(2)
		_assert_control_inside(about.find_child("AboutHeader", true, false), screen_size, scale, "about header")
		_assert_control_inside(about.find_child("CreditsScroll", true, false), screen_size, scale, "about scroll")
		var about_back := about.find_child("AboutBackButton", true, false) as Button
		assert_not_null(about_back)
		_assert_control_inside(about_back, screen_size, scale, "about back")
		assert_gte(about_back.size.y * scale, 44.0 - EPSILON)
		assert_eq(about_back.focus_mode, Control.FOCUS_ALL)
		about_back.grab_focus()
		assert_eq(about_host.gui_get_focus_owner(), about_back)
		about_host.queue_free()
		await wait_process_frames(1)


func test_compact_to_desktop_restores_menu_hud_and_codex_metrics() -> void:
	var compact_screen := Vector2(844.0, 390.0)
	var compact_viewport := _logical_viewport(compact_screen)
	var host := _layout_viewport(compact_viewport)
	var menu := MainMenuScene.instantiate()
	host.add_child(menu)
	await wait_process_frames(3)
	menu.call("_apply_responsive_layout", compact_screen, compact_viewport)
	await wait_process_frames(2)
	menu.call("_apply_responsive_layout", Vector2(1280.0, 720.0), Vector2(1280.0, 720.0))
	await wait_process_frames(2)
	assert_false(bool(menu.get("_compact_layout")))
	assert_false((menu.get("_compact_menu_grid") as Control).visible)
	for button in menu.call("_menu_buttons"):
		assert_eq((button as Button).get_parent(), menu)
	assert_eq((menu.find_child("Title", true, false) as Label).get_theme_font_size("font_size"), 94)
	host.queue_free()
	await wait_process_frames(1)

	var hud_host := _layout_viewport(compact_viewport)
	var hud := RunHUD.new()
	hud_host.add_child(hud)
	await wait_process_frames(2)
	hud.call("_apply_responsive_layout_for", compact_viewport, compact_screen, PHONE_SAFE)
	hud.call("_apply_responsive_layout_for", Vector2(1280.0, 720.0), Vector2(1280.0, 720.0), Vector4.ZERO)
	await wait_process_frames(2)
	assert_false(bool(hud.get("_compact_landscape_layout")))
	assert_true((hud.get("_root").get_node("OilChip") as Control).visible)
	assert_true((hud.get("_root").get_node("ScaleChip") as Control).visible)
	assert_false((hud.get("_portrait_resources_row") as Control).visible)
	assert_eq((hud.get("_oil_compact_row") as Control).get_parent(), hud.get("_portrait_resources_row"))
	assert_eq((hud.get("_scale_compact_row") as Control).get_parent(), hud.get("_portrait_resources_row"))
	assert_eq((hud.get("_minimap") as Control).size, Vector2(212.0, 144.0))
	hud_host.queue_free()
	await wait_process_frames(1)

	var codex_host := _layout_viewport(compact_viewport)
	var codex := CodexScene.instantiate()
	codex_host.add_child(codex)
	await wait_process_frames(4)
	codex.call("_apply_responsive_layout_for", compact_viewport, compact_screen, PHONE_SAFE)
	await wait_process_frames(2)
	codex.call("_apply_responsive_layout_for", Vector2(1280.0, 720.0), Vector2(1280.0, 720.0), Vector4.ZERO)
	await wait_process_frames(2)
	assert_false(bool(codex.get("_compact_landscape_layout")))
	assert_eq((codex.find_child("CodexTabs", true, false) as GridContainer).columns, CodexScript.TAB_SPECS.size())
	assert_eq((codex.find_child("CodexTitle", true, false) as Label).get_theme_font_size("font_size"), 38)
	codex_host.queue_free()
	await wait_process_frames(1)


func _hud_state() -> Dictionary:
	return {
		"hp": 9999,
		"max_hp": 9999,
		"shield": 78,
		"xp": 88,
		"xp_need": 99,
		"level": 30,
		"elapsed": 959,
		"duration": 960,
		"kills": 9999,
		"merit": 123456,
		"coin": 654321,
		"oil": 6,
		"oil_max": 6,
		"dark": true,
		"scales": ["red", "yellow", "blue", "green", "black"],
		"weapons": [
			{"name": "龙灯", "icon": "res://assets/icons/game_icons/wpn_lantern.svg", "level": 5},
			{"name": "佛郎机", "icon": "res://assets/icons/game_icons/wpn_cannon.svg", "level": 5},
			{"name": "令旗", "icon": "res://assets/icons/game_icons/card_tower_flag.svg", "level": 5},
			{"name": "长枪", "icon": "res://assets/icons/game_icons/card_spears.svg", "level": 5},
			{"name": "手铳", "icon": "res://assets/icons/game_icons/wpn_musket.svg", "level": 5},
			{"name": "腰刀", "icon": "res://assets/icons/game_icons/wpn_saber.svg", "level": 5},
		],
		"passive_summary": "绑腿 5 · 藤牌 5 · 彩纸 5 · 香灰 5",
		"mercenary_count": 3,
		"mercenary_max": 3,
		"mercenary_summary": "村勇 · 客兵 · 香兵",
		"skills": 8,
		"cards": 12,
		"build_label": Locale.t("hud.build", {"weapons": 6, "passives": 4}),
		"move_hint": Locale.t("hud.move_hint"),
		"auto_attack": true,
		"attack_mode": Locale.t("hud.attack_auto"),
		"attack_toggle": Locale.t("hud.attack_toggle", {"key": "X"}),
	}


func _upgrade_options() -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for option in UpgradeCatalog.build_card_pool({}, {}, 0.0):
		options.append(option)
		if options.size() >= 3:
			break
	while options.size() < 3:
		options.append(options[0].duplicate(true) if not options.is_empty() else {})
	return options


func _layout_viewport(view_size: Vector2) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(roundi(view_size.x), roundi(view_size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(viewport)
	return viewport


func _logical_viewport(screen_size: Vector2) -> Vector2:
	var base_aspect := UILayout.DESIGN_W / UILayout.DESIGN_H
	var aspect := screen_size.x / screen_size.y
	if aspect >= base_aspect:
		return Vector2(UILayout.DESIGN_H * aspect, UILayout.DESIGN_H)
	return Vector2(UILayout.DESIGN_W, UILayout.DESIGN_W / aspect)


func _font_css(control: Control, scale: float) -> float:
	return float(control.get_theme_font_size("font_size")) * scale


func _assert_control_inside(control: Control, screen_size: Vector2, scale: float, label: String) -> void:
	assert_not_null(control, "%s must exist" % label)
	if control == null or not control.is_visible_in_tree():
		return
	_assert_css_rect_inside(control.get_global_rect(), screen_size, scale, label)


func _assert_css_rect_inside(rect: Rect2, screen_size: Vector2, scale: float, label: String) -> void:
	var css_rect := Rect2(rect.position * scale, rect.size * scale)
	assert_gte(css_rect.position.x, -EPSILON, "%s must not clip left" % label)
	assert_gte(css_rect.position.y, -EPSILON, "%s must not clip top" % label)
	assert_lte(css_rect.end.x, screen_size.x + EPSILON, "%s must not clip right" % label)
	assert_lte(css_rect.end.y, screen_size.y + EPSILON, "%s must not clip bottom" % label)
