extends Node

const MENU_SCENE := preload("res://scenes/main_menu.tscn")
const RUN_SCENE := preload("res://scenes/run.tscn")

var _frames_ms: Array[float] = []
var _max_ms := 0.0
var _over_50 := 0
var _over_100 := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _process(delta: float) -> void:
	var millis := delta * 1000.0
	_frames_ms.append(millis)
	_max_ms = maxf(_max_ms, millis)
	if millis > 50.0:
		_over_50 += 1
	if millis > 100.0:
		_over_100 += 1


func _reset_stats() -> void:
	_frames_ms.clear()
	_max_ms = 0.0
	_over_50 = 0
	_over_100 = 0


func _stats() -> String:
	var sorted := _frames_ms.duplicate()
	sorted.sort()
	var p50: float = sorted[int(sorted.size() * 0.5)] if not sorted.is_empty() else 0.0
	var p95: float = sorted[int(sorted.size() * 0.95)] if not sorted.is_empty() else 0.0
	return "frames=%d p50=%.2fms p95=%.2fms max=%.2fms over50=%d over100=%d" % [
		_frames_ms.size(), p50, p95, _max_ms, _over_50, _over_100
	]


func _wait_frames(count: int) -> void:
	for _index in count:
		await get_tree().process_frame


func _measure_call(callable: Callable) -> float:
	var start := Time.get_ticks_usec()
	callable.call()
	return float(Time.get_ticks_usec() - start) / 1000.0


func _report_segment(label: String) -> void:
	print("RUNTIME segment %s %s" % [label, _stats()])
	_reset_stats()


func _run() -> void:
	Locale.set_language("zh", false)
	var menu := MENU_SCENE.instantiate()
	add_child(menu)
	await _wait_frames(90)
	_reset_stats()

	var menu_about_ms := _measure_call(menu._open_about_overlay)
	await _wait_frames(24)
	var about_content_ready: bool = menu._about_cache.is_content_ready()
	_report_segment("about_open")
	var about_close_ms := _measure_call(menu._about_cache._return_to_menu)
	await _wait_frames(6)
	_report_segment("about_close")

	var menu_codex_ms := _measure_call(menu._open_codex_overlay)
	await _wait_frames(12)
	_report_segment("codex_open")
	var upgrades_ms := _measure_call(menu._codex_cache.select_tab.bind("upgrades"))
	await _wait_frames(18)
	_report_segment("upgrades")
	var maps_ms := _measure_call(menu._codex_cache.select_tab.bind("maps"))
	await _wait_frames(18)
	_report_segment("maps")
	var codex_close_ms := _measure_call(menu._codex_cache._return_to_menu)
	await _wait_frames(6)
	_report_segment("codex_close")

	var warm_about_ms := _measure_call(menu._open_about_overlay)
	await _wait_frames(3)
	var warm_about_close_ms := _measure_call(menu._about_cache._return_to_menu)
	await _wait_frames(3)
	var warm_codex_ms := _measure_call(menu._open_codex_overlay)
	await _wait_frames(3)
	var warm_codex_close_ms := _measure_call(menu._codex_cache._return_to_menu)
	await _wait_frames(3)
	_report_segment("warm_overlays")
	print(
		"RUNTIME menu about=%.2fms close=%.2fms content_ready=%s codex=%.2fms "
		% [menu_about_ms, about_close_ms, about_content_ready, menu_codex_ms]
		+ "upgrades=%.2fms maps=%.2fms close=%.2fms warm_about=%.2fms warm_codex=%.2fms"
		% [upgrades_ms, maps_ms, codex_close_ms, warm_about_ms, warm_codex_ms]
	)
	print(
		"RUNTIME menu warm_close about=%.2fms codex=%.2fms %s"
		% [warm_about_close_ms, warm_codex_close_ms, _stats()]
	)
	menu.queue_free()
	await _wait_frames(2)

	var run := RUN_SCENE.instantiate()
	add_child(run)
	await _wait_frames(90)
	run.story._skip_all()
	await _wait_frames(10)
	_reset_stats()
	var run_open_ms := _measure_call(run._open_codex)
	await _wait_frames(12)
	_report_segment("run_codex_open")
	var run_close_ms := _measure_call(run._close_codex)
	await _wait_frames(6)
	_report_segment("run_codex_close")
	var run_warm_open_ms := _measure_call(run._open_codex)
	await _wait_frames(6)
	var run_warm_close_ms := _measure_call(run._close_codex)
	await _wait_frames(6)
	print(
		"RUNTIME run codex open=%.2fms close=%.2fms warm_open=%.2fms warm_close=%.2fms %s"
		% [run_open_ms, run_close_ms, run_warm_open_ms, run_warm_close_ms, _stats()]
	)
	get_tree().quit()
