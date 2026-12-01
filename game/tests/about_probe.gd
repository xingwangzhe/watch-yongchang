extends SceneTree

const PHASES := ["after_prewarm_open", "after_2s", "reopen"]

var _game_settings: Node
var _audio_bus: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_game_settings = root.get_node("GameSettings")
	_audio_bus = root.get_node("AudioBus")
	var simulate_web := OS.get_environment("ABOUT_PROBE_WEB") == "1"
	if simulate_web:
		_game_settings.set("web_platform_override", 1)
	var packed := load("res://scenes/main_menu.tscn") as PackedScene
	var menu := packed.instantiate()
	root.add_child(menu)
	await process_frame
	if simulate_web:
		_audio_bus.call("_prepare_about_player")
	await create_timer(1.0).timeout
	menu.call("_open_about_overlay")
	await process_frame
	var about := _find_about()
	_dump(PHASES[0], about, menu)
	await create_timer(2.0).timeout
	_dump(PHASES[1], about, menu)
	_capture("/tmp/about_overlay_probe%s.png" % ("_web" if simulate_web else ""))
	about.call("_return_to_menu")
	await process_frame
	await create_timer(0.3).timeout
	menu.call("_open_about_overlay")
	about = _find_about()
	await create_timer(1.0).timeout
	_dump(PHASES[2], about, menu)
	_capture("/tmp/about_overlay_reopen%s.png" % ("_web" if simulate_web else ""))
	quit(0)


func _find_about() -> Node:
	for child in root.get_children():
		if child.has_method("is_auto_scrolling") and child.has_method("about_player"):
			return child
	return null


func _dump(stage: String, about: Node, menu: Node) -> void:
	if about == null:
		print("OVERLAY_PROBE ", stage, " about=<missing>")
		return
	var player := about.call("about_player") as AudioStreamPlayer
	var content := about.find_child("CreditsContent", true, false) as Node
	var scroll := about.find_child("CreditsScroll", true, false) as ScrollContainer
	var bus_player := _audio_bus.get("about_player") as AudioStreamPlayer
	print(
		"OVERLAY_PROBE ", stage,
		" web=", _game_settings.call("is_web_platform"),
		" visible=", about.visible,
		" process=", about.process_mode,
		" enabled=", about.is_processing(),
		" ready=", about.call("is_content_ready"),
		" auto=", about.call("is_auto_scrolling"),
		" nodes=", content.get_child_count() if is_instance_valid(content) else -1,
		" scroll=", scroll.scroll_vertical if is_instance_valid(scroll) else -1,
		" player=", player.name if is_instance_valid(player) else "<none>",
		" audio=", player.playing if is_instance_valid(player) else false,
		" volume=", player.volume_db if is_instance_valid(player) else -999.0,
		" bus_player=", bus_player.name if is_instance_valid(bus_player) else "<none>",
		" bus_paused=", bus_player.stream_paused if is_instance_valid(bus_player) else false,
		" menu_visible=", menu.visible,
		" menu_process=", menu.process_mode,
		" display=", DisplayServer.get_name()
	)


func _capture(path: String) -> void:
	var image := get_root().get_texture().get_image()
	image.save_png(path)
	print("OVERLAY_CAPTURE ", path, " ", image.get_width(), "x", image.get_height())
