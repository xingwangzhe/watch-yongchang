extends SceneTree

# 挂载导出的 PCK 并列出其中最大的文件，用于定位体积构成。
# 用法：godot --headless --path game -s tools/list_pck_contents.gd -- <pck 路径>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: godot --headless -s list_pck_contents.gd -- <pck>")
		quit(1)
		return
	var pck := args[0]
	if not ProjectSettings.load_resource_pack(pck):
		printerr("load_resource_pack failed: %s" % pck)
		quit(1)
		return
	var entries: Array[Dictionary] = []
	_walk("res://", entries)
	var total := 0
	for entry in entries:
		total += int(entry["size"])
	print("TOTAL_FILES=%d TOTAL_BYTES=%d" % [entries.size(), total])
	entries.sort_custom(func(a, b): return int(a["size"]) > int(b["size"]))
	for entry in entries.slice(0, 45):
		print("%10d  %s" % [int(entry["size"]), entry["path"]])
	# 按顶层目录聚合
	var by_dir: Dictionary = {}
	for entry in entries:
		var path := str(entry["path"])
		var key := path.get_base_dir()
		by_dir[key] = int(by_dir.get(key, 0)) + int(entry["size"])
	var dirs: Array = by_dir.keys()
	dirs.sort_custom(func(a, b): return int(by_dir[a]) > int(by_dir[b]))
	print("--- BY DIR ---")
	for key in dirs.slice(0, 25):
		print("%10d  %s" % [int(by_dir[key]), key])
	quit(0)


func _walk(path: String, out: Array[Dictionary]) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := path.path_join(name) if path != "res://" else "res://" + name
		if dir.current_is_dir():
			_walk(full, out)
		else:
			var bytes := FileAccess.get_file_as_bytes(full)
			out.append({"path": full, "size": bytes.size() if not bytes.is_empty() else 0})
		name = dir.get_next()
	dir.list_dir_end()
