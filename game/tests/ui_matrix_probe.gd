extends SceneTree

const CASES := [
	"main_menu", "menu_settings", "menu_controls", "character_select", "codex", "about",
	"prologue", "shop", "pause", "result_victory", "result_defeat", "hud_standard",
	"hud_critical", "hud_dark", "hud_boss", "banner_upgrade", "banner_long",
	"upgrade_choices", "upgrade_long", "tutorial_page_1", "tutorial_page_4",
	"story_subtitle", "typography", "sprite_atlases",
	"battlefield_touch", "battlefield_gamepad", "battlefield_edge_hud",
]
const SIZES := [
	Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(1280, 800),
	Vector2i(1200, 800), Vector2i(1024, 768), Vector2i(844, 390),
	Vector2i(640, 360), Vector2i(480, 320), Vector2i(390, 270), Vector2i(390, 844),
	Vector2i(320, 568), Vector2i(768, 1024),
]
const LAB_SCENE := "res://scenes/debug/component_state_lab.tscn"

var _out_dir := "/tmp/ui_matrix"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var env_out := OS.get_environment("UI_MATRIX_OUT")
	if not env_out.is_empty():
		_out_dir = env_out
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var size_arg := OS.get_environment("UI_MATRIX_SIZES")
	var sizes := SIZES
	if not size_arg.is_empty():
		sizes = []
		for item in size_arg.split(","):
			var parts := item.strip_edges().split("x")
			if parts.size() == 2:
				sizes.append(Vector2i(int(parts[0]), int(parts[1])))
	var case_arg := OS.get_environment("UI_MATRIX_CASES")
	var cases := CASES
	if not case_arg.is_empty():
		cases = case_arg.split(",")

	var packed := load(LAB_SCENE) as PackedScene
	for size in sizes:
		root.size = size
		await process_frame
		await create_timer(0.25).timeout
		print(
			"UI_MATRIX_SIZE want=%dx%d root=%dx%d display=%dx%d" % [
				size.x, size.y,
				int(root.size.x), int(root.size.y),
				DisplayServer.window_get_size().x, DisplayServer.window_get_size().y
			]
		)
		if DisplayServer.window_get_size() != size:
			push_error("UI matrix window did not reach the requested size: %s" % size)
			quit(1)
			return
		var lab := packed.instantiate() as Control
		lab.set("initial_case", "")
		root.add_child(lab)
		await process_frame
		for case in cases:
			var settings := root.get_node("GameSettings")
			var is_gamepad: bool = case == "battlefield_gamepad"
			var is_live: bool = is_gamepad or case == "battlefield_touch"
			settings.set("touch_hud_enabled", is_live or case == "battlefield_edge_hud" or size.x < size.y or size.y <= 600)
			settings.set("touch_hud_auto_hide_with_gamepad", true)
			settings.set("gamepad_connected_override", 1 if is_gamepad else 0)
			settings.set("gamepad_connected", is_gamepad)
			await lab.call("_load_case", "battlefield_live" if is_live else case)
			for _frame in range(10):
				await process_frame
			await create_timer(0.25).timeout
			await RenderingServer.frame_post_draw
			var image := get_root().get_texture().get_image()
			var path := "%s/%dx%d-%s.png" % [_out_dir, size.x, size.y, case]
			if image == null:
				print("UI_MATRIX_SHOT_FAIL ", path)
				continue
			if image.save_png(path) != OK:
				push_error("Could not write UI matrix screenshot: " + path)
				quit(1)
				return
			print("UI_MATRIX_SHOT ", path)
		lab.queue_free()
		await process_frame
	quit(0)
