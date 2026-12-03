extends GutTest

const MENU_SCENE := preload("res://scenes/main_menu.tscn")
const CODEX_SCENE := preload("res://scenes/codex.tscn")


func _stop_prewarm_timer(menu: Control) -> void:
	var timer: Timer = menu.get("_about_prewarm_timer") as Timer
	if is_instance_valid(timer):
		timer.stop()
		timer.queue_free()
		menu.set("_about_prewarm_timer", null)
	var codex_timer: Timer = menu.get("_codex_prewarm_timer") as Timer
	if is_instance_valid(codex_timer):
		codex_timer.stop()
		codex_timer.queue_free()
		menu.set("_codex_prewarm_timer", null)


func test_menu_reuses_about_and_codex_overlays() -> void:
	var menu := MENU_SCENE.instantiate()
	add_child_autofree(menu)
	await wait_process_frames(2)
	_stop_prewarm_timer(menu)
	menu._prewarm_about_overlay()
	menu._prewarm_codex_overlay()
	menu._cancel_codex_visual_warm()
	await wait_process_frames(1)

	var about := menu._about_cache as Control
	var codex := menu._codex_cache as Control
	assert_not_null(about)
	assert_not_null(codex)
	assert_false(about.visible)
	assert_false(codex.visible)

	menu._open_about_overlay()
	assert_true(about.visible, "About must reveal from the cached shell")
	assert_false(menu.visible, "the menu must yield immediately")
	assert_eq(menu.process_mode, Node.PROCESS_MODE_DISABLED)
	about._return_to_menu()
	await wait_process_frames(1)
	assert_true(menu.visible)
	assert_same(about, menu._about_cache, "About must stay cached after closing")

	menu._open_codex_overlay()
	assert_true(codex.visible, "Codex must reveal from the cached shell")
	assert_false(menu.visible)
	assert_gt(codex.pending_card_count(), 0, "Codex must defer card construction")
	codex._return_to_menu()
	await wait_process_frames(1)
	assert_true(menu.visible)
	assert_same(codex, menu._codex_cache, "Codex must stay cached after closing")

	menu._open_codex_overlay()
	assert_same(codex, menu._codex_cache, "reopening Codex must not instantiate another scene")
	codex._return_to_menu()
	await wait_process_frames(1)


func test_deferred_codex_materializes_visible_cards_only() -> void:
	var codex := CODEX_SCENE.instantiate()
	codex.defer_page_build = true
	add_child_autofree(codex)
	await wait_process_frames(2)
	var initial_pending: int = codex.pending_card_count()
	assert_gt(initial_pending, 0, "the cards page must start as lightweight slots")

	codex.select_tab("upgrades")
	await wait_process_frames(1)
	var pending_after_tab: int = codex.pending_card_count()
	assert_gt(pending_after_tab, 100, "the full upgrade catalog must remain addressable")
	var virtual_grids := codex.find_children("CodexVirtualGrid", "Control", true, false)
	assert_gt(virtual_grids.size(), 0, "deferred pages must keep lightweight virtual slots")
	assert_lt(
		codex.find_children("Upgrade_*", "PanelContainer", true, false).size(),
		10,
		"tab switches must not eagerly build the whole catalog"
	)

	for _frame in range(30):
		await wait_process_frames(1)
	assert_lt(codex.pending_card_count(), pending_after_tab, "visible upgrades must materialize over frames")
	assert_gt(
		codex.find_children("Upgrade_*", "PanelContainer", true, false).size(),
		0,
		"at least the visible upgrade cards must be real panels"
	)


func test_deferred_codex_sleeps_until_another_window_is_visible() -> void:
	var codex := CODEX_SCENE.instantiate()
	codex.defer_page_build = true
	add_child_autofree(codex)
	codex.select_tab("upgrades")
	await wait_process_frames(3)

	for _pass in 64:
		if codex._materialize_visible_cards() == 0:
			break
	codex._process(1.0)
	assert_false(codex.is_processing(), "the settled scroll window needs no idle polling")
	var pending: int = codex.pending_card_count()
	assert_gt(pending, 0, "offscreen cards must remain deferred")

	var scroll: ScrollContainer = codex.get("_scroll")
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	assert_true(codex.is_processing(), "scrolling must wake materialization")
	await wait_process_frames(3)
	assert_lt(codex.pending_card_count(), pending, "the newly visible cards must build")


func test_deferred_about_keeps_content_lazy_until_activation() -> void:
	var about := (load("res://scenes/about.tscn") as PackedScene).instantiate()
	about.prewarm_mode = true
	about.defer_content = true
	about.cache_on_close = true
	add_child_autofree(about)
	await wait_process_frames(2)

	var content := about.find_child("CreditsContent", true, false) as VBoxContainer
	assert_not_null(content)
	assert_eq(content.get_child_count(), 0, "the prewarmed shell must not build the credits roll")
	assert_false(about.is_content_ready())

	about.activate()
	for _frame in range(240):
		if about.is_content_ready():
			break
		await wait_process_frames(1)
	assert_true(about.is_content_ready())
	assert_gt(content.get_child_count(), 100)
