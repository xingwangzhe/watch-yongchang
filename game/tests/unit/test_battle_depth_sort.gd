extends GutTest

## 战斗深度排序契约：世界实体按脚底 Y 升序绘制，南侧（Y 更大）压住北侧。
## 塔曾经在所有单位之前无条件绘制，玩家又永远最后绘制，导致二者永远没有
## 基于 Y 的遮挡关系；这里同时锁死排序逻辑与绘制流结构。

const BATTLEFIELD_SCRIPT := "res://scripts/actors/battlefield.gd"


func _source() -> String:
	var file := FileAccess.open(BATTLEFIELD_SCRIPT, FileAccess.READ)
	if file == null:
		fail_test("battlefield.gd must be readable")
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _section(text: String, header: String) -> String:
	var start := text.find(header)
	if start < 0:
		return ""
	var next_start := text.find("func ", start + 1)
	if next_start < 0:
		next_start = text.length()
	return text.substr(start, next_start - start)


func test_depth_entries_sort_ascending_by_foot_y() -> void:
	var entries := [
		{"y": 300.0, "seq": 0, "name": "south"},
		{"y": -40.0, "seq": 1, "name": "north"},
		{"y": 120.0, "seq": 2, "name": "middle"},
	]
	var ordered := Battlefield.sort_depth_entries(entries)
	assert_eq(ordered.size(), 3)
	assert_eq(str(ordered[0]["name"]), "north", "smaller foot Y (further north) draws first")
	assert_eq(str(ordered[1]["name"]), "middle")
	assert_eq(str(ordered[2]["name"]), "south", "larger foot Y (further south) draws last, on top")
	assert_eq(str(entries[0]["name"]), "south", "sorting must not mutate the input list")


func test_equal_foot_y_keeps_registration_order() -> void:
	var entries := [
		{"y": 64.0, "seq": 0, "name": "first"},
		{"y": 64.0, "seq": 1, "name": "second"},
		{"y": 64.0, "seq": 2, "name": "third"},
	]
	var ordered := Battlefield.sort_depth_entries(entries)
	assert_eq(str(ordered[0]["name"]), "first")
	assert_eq(str(ordered[1]["name"]), "second")
	assert_eq(str(ordered[2]["name"]), "third")


func test_depth_flush_draws_in_sorted_order() -> void:
	var field := Battlefield.new()
	var order: Array[String] = []
	field._depth_begin()
	field._depth_push(200.0, func() -> void: order.append("south"))
	field._depth_push(-10.0, func() -> void: order.append("north"))
	field._depth_push(90.0, func() -> void: order.append("middle"))
	field._depth_flush()
	field.free()
	assert_eq(order.size(), 3)
	assert_eq(order[0], "north", "north draws first")
	assert_eq(order[1], "middle")
	assert_eq(order[2], "south", "south draws last, on top")


func test_enemy_depth_band_count_stays_small() -> void:
	# 小怪仍用少量 Y band 批渲染；分层数必须是 4–8，避免退化成逐敌 draw call。
	assert_gte(Battlefield.ENEMY_DEPTH_BAND_COUNT, 4)
	assert_lte(Battlefield.ENEMY_DEPTH_BAND_COUNT, 8)
	var origin := 0.0
	assert_eq(Battlefield.depth_band_index(-5000.0, origin), 0, "north of the view clamps to band 0")
	assert_eq(
		Battlefield.depth_band_index(5000.0, origin),
		Battlefield.ENEMY_DEPTH_BAND_COUNT - 1,
		"south of the view clamps to the last band"
	)
	assert_eq(Battlefield.depth_band_index(origin + 5.0, origin), 0)
	assert_gt(Battlefield.depth_band_index(origin + 400.0, origin), 0, "deeper Y moves to a later band")


func test_draw_flow_sorts_world_units_before_health_bars() -> void:
	var text := _source()
	if text.is_empty():
		return
	var draw_body := _section(text, "func _draw()")
	assert_true(draw_body.contains("_draw_world_units_by_depth()"), "_draw() must use the shared depth flow")
	assert_true(
		draw_body.find("_draw_world_units_by_depth()") < draw_body.find("_draw_health_bars()"),
		"health bars stay above every body"
	)
	var flow := _section(text, "func _draw_world_units_by_depth()")
	assert_true(flow.contains("_draw_ground_decals()"), "shadows and ground decals must come first")
	assert_true(flow.contains("_depth_begin()"))
	assert_true(flow.contains("_depth_flush()"))
	assert_true(flow.contains("_draw_towers()"), "towers must join the depth flow")
	assert_true(flow.contains("_draw_enemies()"), "enemies must join the depth flow")
	assert_true(flow.contains("_draw_allies()"), "allies must join the depth flow")
	assert_true(flow.contains("_depth_push(player_pos.y, _draw_player)"), "player must join the depth flow")
	assert_true(
		flow.find("_draw_ground_decals()") < flow.find("_depth_flush()"),
		"ground decals are drawn before any sorted body"
	)


func test_towers_are_collected_for_depth_not_drawn_before_every_unit() -> void:
	var text := _source()
	if text.is_empty():
		return
	var towers := _section(text, "func _draw_towers()")
	assert_true(towers.contains("_depth_push("), "towers register a foot-Y depth key")
	assert_true(towers.contains("_draw_tower.bind(tower)"), "tower body drawing is deferred to the depth pass")
	assert_false(towers.contains("draw_texture_rect("), "tower sprites must not be drawn before units")
	assert_false(towers.contains("draw_circle("), "tower shadow belongs to the ground decal pass")
	assert_true(
		towers.contains("TOWER_FOOT_OFFSET"),
		"tower sort key must use the tower footprint, not the sprite origin"
	)


func test_enemy_batches_stay_multimesh_after_band_split() -> void:
	var text := _source()
	if text.is_empty():
		return
	var enemies := _section(text, "func _draw_enemies()")
	assert_true(enemies.contains("_enemy_depth_band("), "walking enemies are split into Y bands")
	assert_false(
		enemies.contains("draw_texture_rect("),
		"the enemy collection pass must not fall back to per-enemy draw calls"
	)
	var batch_draw := _section(text, "func _draw_enemy_batch(")
	assert_true(batch_draw.contains("draw_multimesh("), "banded batches still render through MultiMesh")
	assert_true(batch_draw.contains("_take_enemy_batch()"), "batches come from the per-frame pool")
	assert_true(
		batch_draw.contains("tex = _enemy_shadow_texture"),
		"enemy shadows use a ground ellipse instead of a black copy of the character frame"
	)
