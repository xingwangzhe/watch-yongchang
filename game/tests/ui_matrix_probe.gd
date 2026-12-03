extends SceneTree

const CASES := [
	"main_menu", "menu_settings", "menu_controls", "character_select", "codex", "about",
	"prologue", "shop", "pause", "result_victory", "result_defeat", "hud_standard",
	"hud_critical", "hud_dark", "hud_boss", "banner_upgrade", "banner_long",
	"upgrade_choices", "upgrade_long", "tutorial_page_1", "tutorial_page_4",
	"story_subtitle", "typography", "sprite_atlases",
]
const SIZES := [
	Vector2i(1920, 1080),
	Vector2i(844, 390),
	Vector2i(390, 844),
	Vector2i(768, 1024),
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
		root.add_child(lab)
		await process_frame
		for case in cases:
			lab.call("_load_case", case)
			for _frame in range(10):
				await process_frame
			await create_timer(0.25).timeout
			var image := get_root().get_texture().get_image()
			var path := "%s/%dx%d-%s.png" % [_out_dir, size.x, size.y, case]
			if image == null:
				print("UI_MATRIX_SHOT_FAIL ", path)
				continue
			image.save_png(path)
			print("UI_MATRIX_SHOT ", path)
		lab.queue_free()
		await process_frame
	quit(0)
