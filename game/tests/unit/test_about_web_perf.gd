extends GutTest

const ABOUT_SCENE := preload("res://scenes/about.tscn")
const MENU_SCENE := preload("res://scenes/main_menu.tscn")


func before_each() -> void:
	GameSettings.web_platform_override = 1


func after_each() -> void:
	GameSettings.web_platform_override = -1


func test_web_menu_prewarm_keeps_only_a_stopped_shell() -> void:
	var menu := MENU_SCENE.instantiate()
	menu.web_platform_override = 1
	add_child_autofree(menu)
	await wait_process_frames(2)

	assert_not_null(menu._about_prewarm_timer, "menu must schedule a lightweight About shell prewarm")
	menu._prewarm_about_overlay()
	await wait_process_frames(1)

	var about: Control = menu._about_overlay
	assert_not_null(about, "the menu may cache the lightweight overlay shell")
	assert_false(about.visible, "the cached shell must stay hidden")
	assert_false(about.is_processing(), "the cached shell must stop processing")
	assert_eq(about.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_null(about.about_player(), "warming the shell must not start About audio")
	assert_true(AudioBus.menu_enabled, "warming the shell must not interrupt menu music")

	var content := about.find_child("CreditsContent", true, false) as VBoxContainer
	assert_not_null(content)
	assert_eq(content.get_child_count(), 0, "the menu must not prebuild the hidden credits roll")


func test_web_about_uses_bounded_materialization() -> void:
	var about := ABOUT_SCENE.instantiate()
	add_child_autofree(about)
	await wait_process_frames(1)
	assert_false(about.is_content_ready(), "web About must yield its first frame")

	for _frame in range(240):
		if about.is_content_ready():
			break
		await wait_process_frames(1)
	assert_true(about.is_content_ready(), "web About must finish its lightweight skeleton")

	var content := about.find_child("CreditsContent", true, false) as VBoxContainer
	assert_not_null(content)
	assert_gt(content.get_child_count(), 100, "the full roll keeps its slots and ordering")

	var materialized := 0
	for slot in content.get_children():
		if slot.get_child_count() > 0:
			materialized += 1
	assert_gt(materialized, 0, "the first viewport must be readable immediately")
	assert_lt(materialized, 40, "web About must not instantiate every text node up front")
	assert_true(
		materialized < content.get_child_count() / 2,
		"unmaterialized credit slots must stay lightweight"
	)
	var original_viewport_size: Vector2i = get_viewport().size
	get_viewport().size = Vector2i(362, 658)
	await wait_process_frames(2)
	var scale := 1.0
	var status := about.find_child("ScrollStatus", true, false) as Label
	assert_gte(status.get_theme_font_size("font_size") / scale, 12.0)
	var mobile_link := about.call("_create_spec_node", {"type": "link", "text": "来源 / Source", "url": "https://example.com", "font_size": 12}) as RichTextLabel
	add_child_autofree(mobile_link)
	assert_gte(mobile_link.get_theme_font_size("normal_font_size") * scale, 12.0)
	get_viewport().size = original_viewport_size


func test_activating_web_shell_starts_content_on_demand() -> void:
	var about := ABOUT_SCENE.instantiate()
	about.prewarm_mode = true
	about.defer_content = true
	add_child_autofree(about)
	await wait_process_frames(1)

	assert_false(about.is_processing(), "the shell must stay parked before activation")
	assert_false(about.is_content_ready())
	about.activate()
	await wait_process_frames(2)
	assert_true(about.visible)
	assert_true(about.is_processing(), "activation must resume work")

	for _frame in range(240):
		if about.is_content_ready():
			break
		await wait_process_frames(1)
	assert_true(about.is_content_ready(), "activation must build the roll on demand")
	var content := about.find_child("CreditsContent", true, false) as VBoxContainer
	assert_not_null(content)
	assert_gt(content.get_child_count(), 0)
	AudioBus.resume_bgm()


func test_web_about_materializes_the_tail_when_scrolled() -> void:
	var about := ABOUT_SCENE.instantiate()
	add_child_autofree(about)
	for _frame in range(240):
		if about.is_content_ready():
			break
		await wait_process_frames(1)
	assert_true(about.is_content_ready())
	about._take_over_scroll()

	var scroll := about.find_child("CreditsScroll", true, false) as ScrollContainer
	var content := about.find_child("CreditsContent", true, false) as VBoxContainer
	assert_not_null(scroll)
	assert_not_null(content)
	assert_eq(scroll.scroll_deadzone, 8, "credits roll must accept touch drags")
	for _frame in range(240):
		var bar := scroll.get_v_scroll_bar()
		scroll.scroll_vertical = int(maxf(0.0, bar.max_value - bar.page))
		var last_slot := content.get_child(content.get_child_count() - 1) as Control
		if last_slot.get_child_count() > 0:
			break
		await wait_process_frames(1)

	var last_slot := content.get_child(content.get_child_count() - 1) as Control
	assert_gt(last_slot.get_child_count(), 0, "the final credit block must materialize")
	assert_not_null(
		about.find_child("AboutAuthor", true, false),
		"deep links and author credits must survive virtualization"
	)


func test_web_about_touch_drag_takes_over_from_automatic_roll() -> void:
	var about := ABOUT_SCENE.instantiate()
	add_child_autofree(about)
	for _frame in range(240):
		if about.is_content_ready():
			break
		await wait_process_frames(1)
	assert_true(about.is_content_ready())
	assert_true(about.is_auto_scrolling())
	var scroll := about.find_child("CreditsScroll", true, false) as ScrollContainer
	var bridge := scroll.find_child("TouchDragBridge", false, false) as Node
	var point := scroll.get_global_rect().get_center()
	var down := InputEventScreenTouch.new()
	down.index = 4
	down.pressed = true
	down.position = point
	bridge.call("_input", down)
	var drag := InputEventScreenDrag.new()
	drag.index = 4
	drag.position = point + Vector2(0.0, -18.0)
	drag.relative = Vector2(0.0, -18.0)
	bridge.call("_input", drag)
	assert_false(about.is_auto_scrolling(), "touch scrolling must immediately hand control to the player")


func test_web_menu_backdrop_is_animated_but_throttled() -> void:
	var menu := MENU_SCENE.instantiate()
	menu.web_platform_override = 1
	add_child_autofree(menu)
	await wait_process_frames(2)

	var backdrop: Control = menu.find_child("Backdrop", true, false)
	assert_not_null(backdrop)
	assert_false(backdrop.reduced_motion, "web backdrop must stay animated")
	assert_true(backdrop.web_mode, "web backdrop must use throttled redraw mode")
	assert_true(backdrop.is_processing(), "web backdrop must keep advancing its clock")
	assert_gt(backdrop.WEB_REDRAW_INTERVAL, 0.0, "web redraw interval must throttle repaints")


func test_web_menu_backdrop_reduced_motion_can_still_be_static() -> void:
	var menu := MENU_SCENE.instantiate()
	menu.web_platform_override = 1
	add_child_autofree(menu)
	await wait_process_frames(2)

	var backdrop: Control = menu.find_child("Backdrop", true, false)
	assert_not_null(backdrop)
	backdrop.configure_reduced_motion(true)
	assert_false(backdrop.is_processing(), "explicit reduced motion must stop repaints")


func test_activation_recovers_from_stale_web_build_flag() -> void:
	var about := ABOUT_SCENE.instantiate()
	about.prewarm_mode = true
	about.defer_content = true
	add_child_autofree(about)
	await wait_process_frames(1)
	# Simulate a cached shell whose prewarm was interrupted after it claimed the
	# build flag. Activation must still finish the roll instead of showing the
	# loading skeleton forever.
	about.set("_web_content_started", true)
	about.activate()
	await wait_process_frames(2)
	assert_true(about.visible)
	assert_true(about.is_processing())

	for _frame in range(240):
		if about.is_content_ready():
			break
		await wait_process_frames(1)
	assert_true(about.is_content_ready(), "activation must recover a stalled About roll")
	var content := about.find_child("CreditsContent", true, false) as VBoxContainer
	assert_not_null(content)
	assert_gt(content.get_child_count(), 100)
	AudioBus.resume_bgm()


func test_touch_scrollbars_stay_visible_for_settings_and_controls() -> void:
	var menu := MENU_SCENE.instantiate()
	menu.web_platform_override = 1
	add_child_autofree(menu)
	await wait_process_frames(2)
	menu.call("open_settings")
	var settings_scroll := menu.find_child("SettingsScroll", true, false) as ScrollContainer
	assert_not_null(settings_scroll)
	assert_eq(
		settings_scroll.vertical_scroll_mode,
		ScrollContainer.SCROLL_MODE_SHOW_ALWAYS,
		"touch users must see that settings continue below the fold"
	)
	menu.call("open_controls")
	var controls_scroll := menu.find_child("ControlsScroll", true, false) as ScrollContainer
	assert_not_null(controls_scroll)
	assert_eq(
		controls_scroll.vertical_scroll_mode,
		ScrollContainer.SCROLL_MODE_SHOW_ALWAYS,
		"touch users must see that key bindings continue below the fold"
	)
	AudioBus.resume_bgm()


func test_cached_about_reuses_audio_player_after_reopen() -> void:
	var about := ABOUT_SCENE.instantiate()
	about.prewarm_mode = true
	about.defer_content = true
	about.cache_on_close = true
	add_child_autofree(about)
	await wait_process_frames(1)
	about.activate()
	for _frame in range(240):
		if about.is_content_ready():
			break
		await wait_process_frames(1)
	assert_true(about.is_content_ready())

	var player := about.about_player() as AudioStreamPlayer
	assert_not_null(player)
	assert_eq(player.name, "AboutBgmPlayer")
	assert_same(player.stream, about.about_stream())
	about.call("park_overlay")
	assert_false(about.visible)
	about.activate()
	await wait_process_frames(2)
	assert_same(player, about.about_player(), "reopening must reuse the same About player")
	assert_true(about.visible)
	assert_true(about.is_processing())
	assert_true(about.is_auto_scrolling())
	AudioBus.resume_bgm()
