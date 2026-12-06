extends GutTest

const TEST_SAVE := "user://test_game_core_save.json"


func before_each() -> void:
	SaveSystem.save_path = TEST_SAVE
	SaveSystem.reset_memory()
	Locale.set_language("zh", false)


func after_each() -> void:
	SaveSystem.save_path = SaveSystem.SAVE_PATH
	_remove_user_file(TEST_SAVE)


func test_gameplay_data_is_complete_and_bilingual() -> void:
	var weapons := GameData.get_weapons()
	var passives := GameData.get_passives()
	var enemies := GameData.get_enemies()
	assert_eq(weapons.size(), 7)
	assert_false(weapons.has("shield"), "shields must be defensive equipment, never a player weapon")
	assert_gte(passives.size(), 8)
	assert_gte(enemies.size(), 6)
	for weapon_id in weapons.keys():
		var definition: Dictionary = weapons[weapon_id]
		assert_true(definition.has("name_zh"))
		assert_true(definition.has("name_en"))
		assert_true(definition.has("type"))
		assert_true(float(definition.get("damage", 0.0)) > 0.0)
	for enemy_id in enemies.keys():
		var definition: Dictionary = enemies[enemy_id]
		assert_true(ResourceLoader.exists(str(definition.get("sprite_sheet", ""))), "missing enemy sheet: %s" % enemy_id)
		assert_true(int(definition.get("sprite_columns", 0)) == 8)
		assert_true(int(definition.get("sprite_rows", 0)) > 0)
		assert_true(float(definition.get("hp", 0.0)) > 0.0)


func test_roster_and_maps_are_complete_and_historically_bounded() -> void:
	var characters := GameData.get_characters()
	var maps := GameData.get_maps()
	var weapons := GameData.get_weapons()
	var passives := GameData.get_passives()
	assert_eq(characters.size(), 7)
	assert_eq(maps.size(), 3)
	var selectable := 0
	for character_id in characters.keys():
		var character: Dictionary = characters[character_id]
		assert_true(character.has("name_zh"))
		assert_true(character.has("name_en"))
		assert_true(weapons.has(str(character.get("starting_weapon", ""))))
		assert_true(passives.has(str(character.get("starting_passive", ""))))
		assert_false(character.has("texture"), "%s must not keep a retired portrait path" % character_id)
		if bool(character.get("selectable", false)):
			selectable += 1
			assert_string_contains(str(character.get("note_zh", "")), "王陆")
	assert_eq(selectable, 6, "the 1559 screen must expose six Wang Lu watch posts")
	assert_false(bool((characters["tanghe"] as Dictionary).get("selectable", true)))
	var expected_sheets := {
		"wanglu": "player_actions.webp",
		"amei": "amei_dragon.webp",
		"ashi": "ashi_watchpost.webp",
		"achong": "achong_hand_cannon.webp",
		"agong": "agong_ranged.webp",
		"aqi": "aqi_banner.webp",
	}
	for character_id in expected_sheets:
		var character: Dictionary = characters[character_id]
		assert_eq(str(character.get("name_zh", "")), "王陆")
		assert_gt(str(character.get("preset_name_zh", "")).length(), 0)
		var expected_sheet := "/units/full_sheets/%s" % expected_sheets[character_id]
		assert_string_contains(str(character.get("sprite_sheet", "")), expected_sheet)
		assert_string_contains(str(character.get("attack_sheet", "")), expected_sheet)
	assert_false(characters.has("wangpei"))
	assert_false(characters.has("wangde"))
	for map_id in maps.keys():
		var map: Dictionary = maps[map_id]
		assert_true(map.has("name_zh"))
		assert_true(map.has("name_en"))
		assert_true(float(map.get("enemy_speed_mult", 0.0)) > 0.0)
		assert_true(float(map.get("spawn_rate_mult", 0.0)) > 0.0)
		assert_true(float(map.get("oil_interval", 0.0)) > 0.0)


func test_character_data_has_no_retired_static_sheets() -> void:
	var raw := FileAccess.get_file_as_string("res://data/characters.json")
	assert_false(raw.contains("assets/units/xiangyong/static.png"))
	assert_false(raw.contains("assets/units/jinshi/static.png"))


func test_waves_reach_boss_and_dawn() -> void:
	var waves := GameData.load_json("res://data/waves.json")
	assert_eq(float(waves.get("duration_seconds", 0.0)), 960.0)
	assert_eq(float(waves.get("boss_second", 0.0)), 930.0)
	var phases: Array = waves.get("phases", [])
	assert_gte(phases.size(), 8)
	assert_eq((waves.get("scale_events", []) as Array).size(), 5)


func test_battlefield_spatial_hash_damage_and_pickups() -> void:
	var field := Battlefield.new()
	add_child_autofree(field)
	field.setup(42)
	assert_eq((field.enemy_sprite_frames["scout"] as Array).size(), 8)
	field.set_player_sprites(GameData.get_characters()["wanglu"] as Dictionary)
	assert_eq(field.player_idle_frames.size(), 1)
	assert_eq(field.player_walk_frames.size(), 8)
	var index := field.spawn_enemy_at("scout", Vector2(40, 0))
	assert_eq(index, 0)
	assert_eq(field.alive_count(), 1)
	var xp_received: Array[float] = []
	field.xp_awarded.connect(func(amount: float) -> void: xp_received.append(amount))
	var hits := field.damage_circle(Vector2.ZERO, 80.0, 100.0, 10.0)
	assert_eq(hits, 1)
	assert_eq(xp_received.size(), 1, "kills must award experience immediately")
	assert_gt(xp_received[0], 0.0)
	field.update_world(1.0 / 60.0, {
		"pos": Vector2(500, 0),
		"radius": 18.0,
		"pickup_radius": 0.0,
	})
	assert_eq(field.alive_count(), 0, "lethal damage must clear the enemy")
	assert_eq(xp_received.size(), 1, "walking must not be required to receive kill XP")


func test_difficulty_curve_eases_in_and_clamps_at_dawn() -> void:
	var field := Battlefield.new()
	add_child_autofree(field)
	var curve := (GameData.load_json("res://data/waves.json").get("difficulty", {}) as Dictionary)
	assert_false(curve.is_empty())
	field.set_difficulty(0.5, curve)
	assert_almost_eq(field.difficulty_hp_mult, 1.5125, 0.0001)
	assert_almost_eq(field.difficulty_damage_mult, 1.40, 0.0001)
	assert_almost_eq(field.difficulty_speed_mult, 1.0975, 0.0001)
	assert_almost_eq(field.difficulty_spawn_mult, 1.095, 0.0001)
	field.set_difficulty(2.0, curve)
	assert_almost_eq(field.difficulty_hp_mult, 2.00, 0.0001)
	assert_almost_eq(field.difficulty_damage_mult, 1.70, 0.0001)
	assert_almost_eq(field.difficulty_speed_mult, 1.18, 0.0001)
	assert_almost_eq(field.difficulty_spawn_mult, 1.14, 0.0001)
	field.set_difficulty(-1.0, curve)
	assert_almost_eq(field.difficulty_hp_mult, 1.35, 0.0001)
	assert_almost_eq(field.difficulty_damage_mult, 1.30, 0.0001)
	assert_almost_eq(field.difficulty_speed_mult, 1.07, 0.0001)
	assert_almost_eq(field.difficulty_spawn_mult, 1.08, 0.0001)


func test_default_difficulty_is_easy_and_matches_wave_fallback() -> void:
	var definition := GameData.load_json("res://data/difficulty.json")
	assert_eq(str(definition.get("default", "")), "easy")
	assert_eq(GameSettings.DEFAULT_DIFFICULTY, "easy")
	var tiers := definition.get("tiers", {}) as Dictionary
	assert_eq(tiers.get("easy", {}) as Dictionary, GameData.load_json("res://data/waves.json").get("difficulty", {}) as Dictionary)
	var order: Array = definition.get("order", []) as Array
	assert_eq(order, GameSettings.DIFFICULTY_CODES)
	for index in range(1, order.size()):
		var previous := tiers[order[index - 1]] as Dictionary
		var next := tiers[order[index]] as Dictionary
		for key in previous:
			assert_gte(float(next[key]), float(previous[key]), "%s: %s" % [order[index], key])


func test_new_or_missing_settings_default_to_easy_but_explicit_choice_survives() -> void:
	var settings := preload("res://scripts/autoload/game_settings.gd").new()
	autofree(settings)
	settings.config_path = "user://test_difficulty_settings.cfg"
	_remove_user_file(settings.config_path)
	settings.difficulty = "normal"
	settings.load_settings()
	assert_eq(settings.difficulty, "easy")
	var config := ConfigFile.new()
	config.set_value("general", "language", "en")
	assert_eq(config.save(settings.config_path), OK)
	settings.load_settings()
	assert_eq(settings.difficulty, "easy")
	config.set_value("general", "difficulty", "very_easy")
	assert_eq(config.save(settings.config_path), OK)
	settings.load_settings()
	assert_eq(settings.difficulty, "very_easy")
	_remove_user_file(settings.config_path)


func test_very_easy_preserves_the_previous_hard_curve() -> void:
	var tiers := GameData.load_json("res://data/difficulty.json")["tiers"] as Dictionary
	assert_eq(tiers["very_easy"], {
		"hp_start": 1.15, "hp_end": 1.75,
		"damage_start": 1.15, "damage_end": 1.45,
		"speed_start": 1.04, "speed_end": 1.14,
		"spawn_start": 1.0, "spawn_end": 1.0,
	}, "old Hard must have unchanged stats and unmodified spawn cadence on new Very Easy")


func test_high_frequency_battle_objects_reuse_pooled_dictionaries() -> void:
	var field := Battlefield.new()
	add_child_autofree(field)
	field.setup(77)
	field.set_player_sprites(GameData.get_characters()["wanglu"] as Dictionary)

	var first_shots: Array[Dictionary] = []
	for index in range(96):
		field.fire_player_projectile(Vector2(100 + index, 100), Vector2.RIGHT, 400.0, 1.0, 1)
	for shot in field.player_shots:
		shot["ttl"] = 0.0
		first_shots.append(shot)
	field._update_effects(0.02)
	assert_eq(field.player_shots.size(), 0)
	for index in range(96):
		field.fire_player_projectile(Vector2(100 + index, 100), Vector2.RIGHT, 400.0, 1.0, 1)
	var reused_shots := 0
	for shot in field.player_shots:
		for previous in first_shots:
			if is_same(shot, previous):
				reused_shots += 1
				break
	assert_gte(reused_shots, 90, "projectiles must be recycled instead of reallocated every shot")

	for index in range(6):
		var enemy_index := field.spawn_enemy_at("scout", Vector2(600 + index * 8, 600))
		field.damage_enemy(enemy_index, 99999.0, Vector2.ZERO, Color.WHITE, false, false)
	assert_false(FileAccess.get_file_as_string("res://scripts/actors/battlefield.gd").contains("orbs"), "experience orb drop logic must be removed")


func test_enemy_rendering_is_multimesh_batched() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/actors/battlefield.gd")
	assert_true(source.contains("MultiMesh.new()"), "enemy rendering must use MultiMesh batching")
	assert_true(source.contains("ENEMY_BATCH_CAPACITY"), "enemy batches need a fixed capacity")
	assert_true(
		source.contains("multimesh.visible_instance_count = draw_count"),
		"enemy batches must skip unused instances"
	)
	# 批对象改为每帧池化 + 按 Y band 拆分后，draw_count 是「批量」与「实例容量」的较小值；
	# 语义仍是只提交活着的实例，不再把 visible_instance_count 留在容量上限。
	assert_true(
		source.contains("var draw_count := mini(batch.size(), multimesh.instance_count)"),
		"enemy batches must clamp the submitted instance count to both the batch and the capacity"
	)
	assert_false(source.contains("PackedScene.instantiate"), "enemies must not be node instances")


func test_health_bars_keep_all_layers_in_one_multimesh_batch() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/actors/battlefield.gd")
	var unit_bar := source.get_slice("func _draw_unit_bar", 1).get_slice("func _append_health_bar_rect", 0)
	assert_true(source.contains("draw_multimesh(_health_bar_batch, _health_bar_texture)"))
	assert_true(source.contains("_health_bar_batch.visible_instance_count = _health_bar_count"))
	assert_false(unit_bar.contains("draw_rect"), "unit bars must not issue per-unit canvas draw calls")
	assert_eq(unit_bar.count("_append_health_bar_rect("), 6, "background, fill and four borders must all stay")


func test_pickups_and_projectiles_use_multimesh_batches() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/actors/battlefield.gd")
	assert_true(source.contains("draw_multimesh(_player_shot_batch, _player_shot_texture)"))
	assert_true(source.contains("draw_multimesh(_enemy_shot_glow_batch, _orb_circle_texture)"))
	assert_true(source.contains("draw_multimesh(_enemy_shot_core_batch, _orb_circle_texture)"))
	assert_false(source.contains("orbs"), "experience orb rendering and collection must be removed")
	var projectile_body := source.get_slice("func _draw_projectiles", 1).get_slice("func _draw_jeff_fx", 0)
	assert_false(projectile_body.contains("draw_circle(position"), "projectiles must not issue per-shot draw calls")


func test_narrative_lines_have_categories_and_sources() -> void:
	var narrative := GameData.load_json("res://data/narrative.json")
	var count := 0
	for section in ["prologue", "main_intro", "field_notes", "epilogue"]:
		for line in narrative.get(section, []) as Array:
			count += 1
			assert_true(line is Dictionary)
			assert_true(["史实", "制度", "民俗", "演绎"].has(str(line.get("category", ""))))
			assert_gt(str(line.get("source_ref", "")).length(), 0)
			assert_gt(str(line.get("zh", "")).length(), 0)
			assert_gt(str(line.get("en", "")).length(), 0)
	assert_gte(count, 12)
	var voice := GameData.load_json("res://data/voice_lines.json")
	assert_eq(str(voice.get("engine", "")), "MOSS-TTS-Nano")
	assert_false(bool(voice.get("audio_enabled", true)), "unverified generated voice must stay disabled")
	assert_eq(str(voice.get("distribution", "")), "subtitles_only")
	assert_eq(str((voice.get("rights", {}) as Dictionary).get("generated_audio_status", "")), "unverified")
	var voice_lines: Dictionary = voice.get("lines", {}) as Dictionary
	assert_eq(voice_lines.size(), 9, "subtitle metadata must retain all nine narrative lines")
	for line_id in voice_lines.keys():
		var entry: Dictionary = voice_lines[line_id]
		assert_true(["Xiaoyu", "Lingyu", "Junhao"].has(str(entry.get("voice", ""))))
		assert_eq(str(entry.get("audio", "")), "", "%s must not ship voice audio" % line_id)
		assert_eq(str(entry.get("audio_en", "")), "", "%s must not ship English voice audio" % line_id)
		assert_true(["史实", "制度", "民俗", "演绎"].has(str(entry.get("category", ""))))
		assert_gt(str(entry.get("source_ref", "")).length(), 0)
	var voice_dir := DirAccess.open("res://assets/audio/voice")
	if voice_dir != null:
		for file_name in voice_dir.get_files():
			assert_false(file_name.get_extension().to_lower() == "ogg", "removed voice asset remains: %s" % file_name)


func test_voice_player_falls_back_to_bilingual_subtitle_timing() -> void:
	var line := {"id": "narr_1559_01", "zh": "灯火不灭，永昌不夜。", "en": "Keep the watchfires burning."}
	var player := VoiceLinePlayer.new()
	add_child_autofree(player)
	Locale.set_language("zh", false)
	var zh_duration := player.play_line(line)
	assert_almost_eq(zh_duration, maxf(2.2, float(str(line["zh"]).length()) / 4.35), 0.001)
	assert_null(player._audio.stream, "disabled voice must not load or play an audio stream")
	assert_gt(player._timer.time_left, 0.0)
	Locale.set_language("en", false)
	var en_duration := player.play_line(line)
	assert_almost_eq(en_duration, maxf(2.2, float(str(line["en"]).length()) / 4.35), 0.001)
	assert_null(player._audio.stream)
	player.stop_line()
	Locale.set_language("zh", false)
	var source := FileAccess.get_file_as_string("res://scripts/core/voice_line_player.gd")
	assert_true(source.contains('bool(_voice_data.get("audio_enabled", false))'), "voice playback must be manifest-gated")


func test_codex_separates_tanghe_from_yongchang_claims() -> void:
	var codex := GameData.load_json("res://data/codex.json")
	assert_string_contains(str(codex.get("bridge", {}).get("body_zh", "")), "王德")
	assert_string_contains(str(codex.get("bridge", {}).get("body_zh", "")), "宁村")
	assert_string_contains(str(codex.get("do_not_claim_zh", "")), "东瓯王庙")
	assert_string_contains(str(codex.get("do_not_claim_zh", "")), "1559")
	var timeline: Array = codex.get("timeline", [])
	assert_eq(timeline.size(), 6)
	assert_eq(str((timeline[0] as Dictionary).get("year", "")), "1386")
	assert_eq(str((timeline[1] as Dictionary).get("year", "")), "1387")


func _remove_user_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
