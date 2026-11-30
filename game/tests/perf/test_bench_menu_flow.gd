extends GutTest

# Developer benchmark, not part of the release suite.
# Run: godot --headless --path game -s addons/gut/gut_cmdln.gd -gdir=res://tests/perf -gexit

const MENU := preload("res://scenes/main_menu.tscn")
const CODEX := preload("res://scenes/codex.tscn")
const ABOUT := preload("res://scenes/about.tscn")


func _ms(start_usec: int) -> float:
	return float(Time.get_ticks_usec() - start_usec) / 1000.0


func test_bench_menu_flow() -> void:
	Locale.set_language("zh", false)

	var t := Time.get_ticks_usec()
	var menu := MENU.instantiate()
	var instantiate_ms := _ms(t)
	t = Time.get_ticks_usec()
	add_child_autofree(menu)
	await wait_process_frames(1)
	var ready_ms := _ms(t)
	t = Time.get_ticks_usec()
	await wait_process_frames(1)
	var second_frame_ms := _ms(t)
	print("BENCH menu instantiate=%.2fms ready=%.2fms frame2=%.2fms" % [instantiate_ms, ready_ms, second_frame_ms])
	menu.queue_free()
	await wait_process_frames(1)

	t = Time.get_ticks_usec()
	var codex := CODEX.instantiate()
	var codex_instantiate := _ms(t)
	t = Time.get_ticks_usec()
	add_child_autofree(codex)
	await wait_process_frames(1)
	var codex_ready := _ms(t)
	print("BENCH codex instantiate=%.2fms ready_cards=%.2fms" % [codex_instantiate, codex_ready])

	for tab_id in ["upgrades", "equipment", "weapons", "enemies", "maps", "history"]:
		t = Time.get_ticks_usec()
		codex.select_tab(tab_id)
		var switch_ms := _ms(t)
		t = Time.get_ticks_usec()
		await wait_process_frames(1)
		var frame_ms := _ms(t)
		t = Time.get_ticks_usec()
		codex.select_tab("cards")
		await wait_process_frames(1)
		var back_ms := _ms(t)
		print("BENCH codex tab=%s build=%.2fms frame=%.2fms back_cached=%.2fms" % [tab_id, switch_ms, frame_ms, back_ms])

	t = Time.get_ticks_usec()
	var about := ABOUT.instantiate()
	var about_instantiate := _ms(t)
	t = Time.get_ticks_usec()
	add_child_autofree(about)
	await wait_process_frames(1)
	var about_ready := _ms(t)
	print("BENCH about instantiate=%.2fms ready=%.2fms" % [about_instantiate, about_ready])
	assert_true(true)


func test_bench_deferred_menu_flow() -> void:
	Locale.set_language("zh", false)

	var t := Time.get_ticks_usec()
	var codex := CODEX.instantiate()
	codex.defer_page_build = true
	var codex_instantiate := _ms(t)
	t = Time.get_ticks_usec()
	add_child_autofree(codex)
	await wait_process_frames(1)
	var codex_shell := _ms(t)
	print(
		"BENCH deferred codex instantiate=%.2fms shell=%.2fms pending=%d"
		% [codex_instantiate, codex_shell, codex.pending_card_count()]
	)
	for tab_id in ["upgrades", "equipment", "maps", "history"]:
		t = Time.get_ticks_usec()
		codex.select_tab(tab_id)
		var switch_ms := _ms(t)
		t = Time.get_ticks_usec()
		await wait_process_frames(1)
		var frame_ms := _ms(t)
		print(
			"BENCH deferred tab=%s shell=%.2fms frame=%.2fms pending=%d"
			% [tab_id, switch_ms, frame_ms, codex.pending_card_count()]
		)

	var menu := MENU.instantiate()
	add_child_autofree(menu)
	await wait_process_frames(1)
	menu._prewarm_about_overlay()
	menu._prewarm_codex_overlay()
	await wait_process_frames(1)
	t = Time.get_ticks_usec()
	menu._open_about_overlay()
	var open_about := _ms(t)
	await wait_process_frames(1)
	var about_frame := _ms(t) - open_about
	menu._about_cache._return_to_menu()
	await wait_process_frames(1)
	t = Time.get_ticks_usec()
	menu._open_codex_overlay()
	var open_codex := _ms(t)
	await wait_process_frames(1)
	var codex_frame := _ms(t) - open_codex
	print(
		"BENCH overlay warm about=%.2fms frame=%.2fms codex=%.2fms frame=%.2fms"
		% [open_about, about_frame, open_codex, codex_frame]
	)
	assert_true(true)
