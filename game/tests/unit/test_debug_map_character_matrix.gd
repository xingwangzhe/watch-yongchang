extends GutTest

## debug 预览矩阵：3 张地图 × 6 个王陆守夜阵位，外加解锁门槛边界。
## 战斗预览走 run.tscn 的 debug_preview_only 路径：仍然完整建图与装载主角，
## 但不写存档、不推进时间，适合逐组合验证地图瓦片/小地图/起点/导航。

const RUN_SCENE := preload("res://scenes/run.tscn")
const MAP_IDS := ["tideland", "watergate", "crossstreet"]
const WATCHPOST_IDS := ["wanglu", "amei", "ashi", "achong", "agong", "aqi"]
const TEST_SAVE := "user://test_debug_map_character_matrix_save.json"


func before_each() -> void:
	SaveSystem.save_path = TEST_SAVE
	SaveSystem.reset_memory()
	Locale.set_language("zh", false)


func after_each() -> void:
	SaveSystem.save_path = SaveSystem.SAVE_PATH
	SaveSystem.reset_memory()
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))


func test_debug_preview_builds_every_map_with_every_watchpost() -> void:
	var maps := GameData.get_maps()
	var characters := GameData.get_characters()
	# 满功勋：6 个阵位与 3 张地图全部解锁。
	SaveSystem.data["total_merit"] = 2000
	for map_id in MAP_IDS:
		for character_id in WATCHPOST_IDS:
			var label := "%s/%s" % [map_id, character_id]
			SaveSystem.data["selected_map"] = map_id
			SaveSystem.data["selected_character"] = character_id
			var run := RUN_SCENE.instantiate()
			run.set("debug_preview_only", true)
			add_child(run)
			_assert_debug_world(label, map_id, character_id, run, maps, characters)
			run.queue_free()
			await wait_process_frames(1)


func test_debug_preview_unlock_boundary_falls_back_to_defaults() -> void:
	# 每个门槛的左侧与右侧各取一个采样点：刚好不足时选择页与 run 都必须回退，
	# 刚好达标时才允许进入对应阵位/地图。
	var cases := [
		{"merit": 0, "character": "wanglu", "map": "tideland"},
		{"merit": 349, "character": "amei", "map": "tideland"},
		{"merit": 350, "character": "amei", "map": "tideland"},
		{"merit": 700, "character": "ashi", "map": "tideland"},
		{"merit": 899, "character": "ashi", "map": "watergate"},
		{"merit": 900, "character": "ashi", "map": "watergate"},
		{"merit": 1099, "character": "achong", "map": "watergate"},
		{"merit": 1100, "character": "achong", "map": "watergate"},
		{"merit": 1499, "character": "agong", "map": "watergate"},
		{"merit": 1500, "character": "agong", "map": "watergate"},
		{"merit": 1799, "character": "agong", "map": "crossstreet"},
		{"merit": 1800, "character": "agong", "map": "crossstreet"},
		{"merit": 1999, "character": "aqi", "map": "crossstreet"},
		{"merit": 2000, "character": "aqi", "map": "crossstreet"},
	]
	var characters := GameData.get_characters()
	var maps := GameData.get_maps()
	for case in cases:
		var merit := int(case["merit"])
		var wanted_character := str(case["character"])
		var wanted_map := str(case["map"])
		SaveSystem.data["total_merit"] = merit
		SaveSystem.data["selected_character"] = wanted_character
		SaveSystem.data["selected_map"] = wanted_map
		var label := "merit=%d/%s/%s" % [merit, wanted_character, wanted_map]
		var character_unlocked := merit >= int((characters[wanted_character] as Dictionary).get("unlock_merit", 0))
		var map_unlocked := merit >= int((maps[wanted_map] as Dictionary).get("unlock_merit", 0))

		# 选择页：未达门槛时按钮禁用且选中项回退到默认阵位/地图。
		var select := (load("res://scenes/character_select.tscn") as PackedScene).instantiate()
		add_child(select)
		assert_eq(
			select.selected_character(),
			wanted_character if character_unlocked else "wanglu",
			"%s select character unlock boundary" % label
		)
		assert_eq(
			select.selected_map(),
			wanted_map if map_unlocked else "tideland",
			"%s select map unlock boundary" % label
		)
		assert_eq(
			(select.find_child("Character_%s" % wanted_character, true, false) as Button).disabled,
			not character_unlocked,
			"%s character button disabled state" % label
		)
		assert_eq(
			(select.find_child("Map_%s" % wanted_map, true, false) as Button).disabled,
			not map_unlocked,
			"%s map button disabled state" % label
		)
		var effective_character: String = select.selected_character()
		var effective_map: String = select.selected_map()
		select.free()

		# 用选择页真正给出的组合进战斗预览，确认边界两侧地图都能完整 setup。
		SaveSystem.data["selected_character"] = effective_character
		SaveSystem.data["selected_map"] = effective_map
		var run := RUN_SCENE.instantiate()
		run.set("debug_preview_only", true)
		add_child(run)
		assert_eq(run.map_id, effective_map, "%s run map id follows selection" % label)
		assert_eq(
			str(run.character_def.get("preset_name_zh", "")),
			str((characters[effective_character] as Dictionary).get("preset_name_zh", "")),
			"%s run watchpost follows selection" % label
		)
		_assert_debug_world(label, effective_map, effective_character, run, maps, characters)
		var save_after := SaveSystem.data.duplicate(true)
		run.queue_free()
		await wait_process_frames(1)
		assert_eq(SaveSystem.data, save_after, "%s debug preview must not mutate save data" % label)


func _assert_debug_world(
	label: String,
	map_id: String,
	character_id: String,
	run: Node,
	maps: Dictionary,
	characters: Dictionary
) -> void:
	assert_eq(run.map_id, map_id, "%s debug run map id" % label)
	assert_eq(str(run.map_def.get("id", "")), map_id, "%s run map definition id" % label)
	assert_eq(
		str(run.character_def.get("preset_name_zh", "")),
		str((characters[character_id] as Dictionary).get("preset_name_zh", "")),
		"%s run watchpost preset" % label
	)
	var battlefield := run.battlefield as Battlefield
	assert_not_null(battlefield, "%s run must own a battlefield" % label)
	if battlefield == null:
		return
	var layout := battlefield.map_layout as MapLayout
	var renderer := battlefield.map_renderer as MapRenderer
	assert_not_null(layout, "%s battlefield must own a map layout" % label)
	assert_not_null(renderer, "%s battlefield must own a map renderer" % label)
	if layout == null or renderer == null:
		return

	# 地图瓦片：尺寸、渲染层与小地图必须与数据声明一致。
	var layout_data: Dictionary = (maps[map_id] as Dictionary).get("layout", {}) as Dictionary
	var tiles: Array = layout_data.get("world_tiles", [0, 0]) as Array
	var expected_tiles := Vector2i(int(tiles[0]), int(tiles[1]))
	assert_eq(layout.map_id, map_id, "%s layout map id" % label)
	assert_eq(layout.world_tiles, expected_tiles, "%s world tile count" % label)
	assert_eq(layout.world_size, Vector2(expected_tiles) * MapLayout.TILE_SIZE, "%s world size" % label)
	assert_gt(renderer.terrain_layer.get_used_cells().size(), 0, "%s terrain atlas cells" % label)
	assert_gt(renderer.architecture_layer.get_used_cells().size(), 0, "%s architecture atlas cells" % label)
	assert_eq(layout.minimap_texture.get_width(), expected_tiles.x, "%s minimap width" % label)
	assert_eq(layout.minimap_texture.get_height(), expected_tiles.y, "%s minimap height" % label)

	# 起点与导航：可站立、连通、有刷怪候选点、流场能指路。
	assert_true(layout.is_point_walkable(layout.start_pos), "%s start must be walkable" % label)
	var report := layout.connectivity_report()
	assert_true(bool(report["ok"]), "%s connectivity report must pass" % label)
	assert_eq(int(report["blocked"]), 0, "%s no blocked spawn lanes" % label)
	var candidates := layout.spawn_candidates(layout.start_pos, 300.0, 1400.0)
	assert_gt(candidates.size(), 0, "%s spawn candidates" % label)
	layout.ensure_flow_field(layout.start_pos)
	var waypoint := candidates[0]
	var direction := layout.navigation_direction(waypoint, layout.start_pos)
	assert_ne(direction, Vector2.ZERO, "%s navigation must route spawns toward the player" % label)

	# 主角阵位：完整人物图集行必须装载，不回退旧静态图。
	assert_gte(battlefield.player_idle_frames.size(), 1, "%s idle frames" % label)
	assert_eq(battlefield.player_walk_frames.size(), 8, "%s walk frames" % label)
