extends SceneTree

func _initialize() -> void:
	for path in [
		"res://scripts/ui/main_menu.gd",
		"res://scripts/ui/battle_debug_panel.gd",
		"res://scripts/dev/debug_hub.gd",
	]:
		print("=== %s ===" % path)
		for dep in ResourceLoader.get_dependencies(path):
			print("  dep: %s" % dep)
	quit(0)
