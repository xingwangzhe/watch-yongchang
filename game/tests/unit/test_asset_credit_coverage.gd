extends GutTest

## 素材署名覆盖率契约：关于页（credits.json）必须覆盖每一个随包分发的图像素材。
## 这条用例把「新增美术忘记写署名」变成红灯，避免发版后才发现漏登记。

const CREDITS_PATH := "res://data/credits.json"
const ASSETS_DIR := "res://assets"
const IMAGE_EXTENSIONS := [".png", ".webp", ".svg"]


func _credited_paths() -> Dictionary:
	var credits := _load_credits()
	var paths := {}
	_collect_credit_paths(credits, paths)
	return paths


func _load_credits() -> Dictionary:
	var file := FileAccess.open(CREDITS_PATH, FileAccess.READ)
	assert_not_null(file, "credits.json must be readable")
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	assert_true(parsed is Dictionary, "credits.json must be a JSON object")
	return parsed as Dictionary


func _collect_credit_paths(node: Variant, paths: Dictionary) -> void:
	if node is Dictionary:
		for key in ["file", "files"]:
			var value: Variant = (node as Dictionary).get(key)
			if value is String:
				paths[value] = true
			elif value is Array:
				for item in value:
					if item is String:
						paths[item] = true
		for value in (node as Dictionary).values():
			_collect_credit_paths(value, paths)
	elif node is Array:
		for value in node:
			_collect_credit_paths(value, paths)


func _collect_images(root: String, out: Array[String]) -> void:
	var dir := DirAccess.open(root)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var path := root.path_join(name)
		if dir.current_is_dir():
			_collect_images(path, out)
		else:
			var lowered := name.to_lower()
			for extension in IMAGE_EXTENSIONS:
				if lowered.ends_with(extension):
					out.append(path)
					break
		name = dir.get_next()
	dir.list_dir_end()


func test_every_shipped_image_has_a_credit() -> void:
	var credited := _credited_paths()
	assert_gt(credited.size(), 150, "credits.json must carry a broad per-file map")
	var images: Array[String] = []
	_collect_images(ASSETS_DIR, images)
	assert_gt(images.size(), 150, "asset tree must still hold the shipped art")
	var missing: Array[String] = []
	for path in images:
		if credited.has(path):
			continue
		# 源 PNG 由同目录的无损 WebP 代表；WebP 才是随包分发的运行图。
		if path.get_extension().to_lower() == "png":
			var webp_path := path.get_basename() + ".webp"
			if FileAccess.file_exists(webp_path):
				continue
		if path.get_extension().to_lower() == "webp":
			var png_path := path.get_basename() + ".png"
			if credited.has(png_path):
				continue
		missing.append(path)
	assert_eq(missing.size(), 0, "uncredited runtime images: %s" % str(missing))


func test_art_section_covers_every_image_family() -> void:
	var credits := _load_credits()
	var art: Array = credits.get("art", []) as Array
	assert_gte(art.size(), 8, "art section must list every visual family")
	var seen := {}
	for entry in art:
		assert_true(entry is Dictionary, "art entries must be objects")
		var files: Array = (entry as Dictionary).get("files", []) as Array
		assert_gt(files.size(), 0, "%s must list its files" % str(entry.get("asset_id", "?")))
		for raw in files:
			var path := str(raw)
			assert_true(path.begins_with("res://assets/"), "%s must point into the asset tree" % path)
			assert_true(ResourceLoader.exists(path), "missing credited art: %s" % path)
			assert_false(seen.has(path), "art credits must not duplicate %s" % path)
			seen[path] = true
	assert_true(seen.has("res://assets/units/towers/tower_crossbow.webp"), "the roof crossbow needs its own credit")


func test_removed_prop_icon_crop_is_not_credited() -> void:
	var credits := _load_credits()
	var text := JSON.stringify(credits)
	assert_false(text.contains("weapon_props.png"), "the retired oblique prop-icon crop must not be credited")
	assert_false(text.contains("tower_crossbow_imagegen"), "the retired ImageGen crossbow id must not come back")
