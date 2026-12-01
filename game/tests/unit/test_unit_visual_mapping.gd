extends GutTest

const CATALOGS := [
	{
		"name": "character",
		"path": "res://data/characters.json",
		"root": "characters",
		"order": "card_order",
	},
	{
		"name": "mercenary",
		"path": "res://data/mercenaries.json",
		"root": "mercenaries",
		"order": "mercenary_order",
	},
	{
		"name": "enemy",
		"path": "res://data/enemies.json",
		"root": "enemies",
		"order": "enemy_order",
	},
]


func test_all_26_actor_visual_rows_and_codex_cards_are_mapped() -> void:
	var codex: Dictionary = GameData.load_json("res://data/codex.json")
	var total := 0
	for catalog in CATALOGS:
		var data: Dictionary = GameData.load_json(str(catalog["path"]))
		var actors: Dictionary = data.get(str(catalog["root"]), {}) as Dictionary
		var order: Array = codex.get(str(catalog["order"]), []) as Array
		for actor_id in actors:
			var actor: Dictionary = actors[actor_id] as Dictionary
			var sprite_sheet := str(actor.get("sprite_sheet", ""))
			var attack_sheet := str(actor.get("attack_sheet", ""))
			var sprite_rows := int(actor.get("sprite_rows", 0))
			var sprite_row := int(actor.get("sprite_row", -1))
			var attack_rows := int(actor.get("attack_rows", 0))
			var attack_row := int(actor.get("attack_row", -1))
			assert_eq(str(actor.get("battle_idle", "")), sprite_sheet, "%s battle idle uses the identified walk atlas" % actor_id)
			assert_eq(str(actor.get("battle_walk", "")), sprite_sheet, "%s battle walk uses the identified walk atlas" % actor_id)
			_assert_sheet_row(actor_id, "walk", sprite_sheet, 8, sprite_rows, sprite_row)
			_assert_sheet_row(actor_id, "attack", attack_sheet, int(actor.get("attack_columns", 8)), attack_rows, attack_row)

			var requires_codex := str(catalog["name"]) != "character" or bool(actor.get("selectable", false))
			if requires_codex:
				assert_true(order.has(actor_id), "%s is missing from %s" % [actor_id, catalog["order"]])

			if actor.has("codex_portrait_sheet"):
				var portrait_sheet := str(actor["codex_portrait_sheet"])
				var portrait_rows := int(actor.get("codex_portrait_rows", 1))
				var portrait_row := int(actor.get("codex_portrait_row", 0))
				var portrait_columns := int(actor.get("codex_portrait_columns", 8))
				var portrait_frame := int(actor.get("codex_portrait_frame", 0))
				_assert_sheet_row(actor_id, "codex portrait", portrait_sheet, portrait_columns, portrait_rows, portrait_row, 0)
				assert_gte(portrait_frame, 0, "%s codex portrait frame must be non-negative" % actor_id)
				assert_lt(portrait_frame, portrait_columns, "%s codex portrait frame must fit its row" % actor_id)
			total += 1
	assert_eq(total, 26, "all playable, ally and enemy actors must be covered")
	for catalog in CATALOGS:
		var catalog_data: Dictionary = GameData.load_json(str(catalog["path"]))
		var known_actors: Dictionary = catalog_data.get(str(catalog["root"]), {}) as Dictionary
		var catalog_order: Array = codex.get(str(catalog["order"]), []) as Array
		for actor_id in catalog_order:
			assert_true(known_actors.has(actor_id), "%s lists unknown actor %s" % [catalog["order"], actor_id])


func _assert_sheet_row(
	actor_id: String,
	label: String,
	sheet_path: String,
	columns: int,
	rows: int,
	row: int,
	expected_columns: int = 8,
) -> void:
	assert_true(sheet_path.begins_with("res://assets/units/full_sheets/"), "%s %s must use a full character sheet" % [actor_id, label])
	assert_true(ResourceLoader.exists(sheet_path), "%s %s sheet must exist" % [actor_id, label])
	if not ResourceLoader.exists(sheet_path):
		return
	if expected_columns > 0:
		assert_eq(columns, expected_columns, "%s %s uses %d columns" % [actor_id, label, expected_columns])
	assert_gte(rows, 1, "%s %s declares at least one row" % [actor_id, label])
	assert_gte(row, 0, "%s %s row must be non-negative" % [actor_id, label])
	assert_lt(row, rows, "%s %s row must fit its atlas" % [actor_id, label])
	var texture := ResourceLoader.load(sheet_path) as Texture2D
	assert_not_null(texture, "%s %s sheet must load" % [actor_id, label])
	if texture == null:
		return
	assert_eq(texture.get_size(), Vector2(columns * 128, rows * 128), "%s %s must use complete 128px cells" % [actor_id, label])
