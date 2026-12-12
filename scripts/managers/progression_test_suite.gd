extends SceneTree
## Automated test suite verifying all 5 Main Levels, 20 stages, and progression/save-isolation rules.
## Run headless via: godot --headless --script res://scripts/managers/progression_test_suite.gd

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	var test_dir := "user://progression_test_tmp"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_dir))

	var catalog := load("res://resources/levels/level_catalog.tres") as LevelCatalog
	_assert(catalog != null, "LevelCatalog resource failed to load")
	if catalog == null:
		_finish()
		return

	var pm_script := load("res://scripts/managers/progression_manager.gd") as GDScript
	var pm: Node = pm_script.new()
	root.add_child(pm)
	pm.set_save_directory_for_tests(test_dir)
	pm.reset_progression("single_player")
	pm.reset_progression("multiplayer")
	pm.reset_character_progression()

	_assert(pm.get_characters().size() == 2, "Expected 2 playable characters in CharacterCatalog")
	_assert(pm.is_character_unlocked("kaelen"), "Male adventurer (kaelen) must start unlocked")
	_assert(not pm.is_character_unlocked("lyra"), "Female adventurer (lyra) must start locked")
	_assert(not pm.set_selected_character("lyra"), "Locked character must not be selectable")
	_assert(pm.get_selected_character_id() == "kaelen", "Default selected character must be kaelen")

	var expected_names := [
		"The Forgotten Forest",
		"The Lost Kingdom",
		"The Desert of Secrets",
		"The Frozen Empire",
		"The Shadow Realm",
	]
	var levels: Array[LevelData] = pm.get_levels()
	_assert(levels.size() == 5, "Expected 5 main levels, got %d" % levels.size())

	var seen_scenes: Dictionary = {}
	var seen_stage_ids: Dictionary = {}
	for i in mini(levels.size(), 5):
		var lvl := levels[i]
		_assert(lvl.level_number == i + 1, "Level %d has wrong level_number" % (i + 1))
		_assert(lvl.level_name == expected_names[i], "Level %d name mismatch: %s" % [i + 1, lvl.level_name])
		_assert(lvl.stages.size() == 4, "Level %d must contain 4 stages" % (i + 1))
		for st in lvl.stages:
			_assert(not st.stage_id.is_empty() and not seen_stage_ids.has(st.stage_id), "Duplicate or empty stage_id: %s" % st.stage_id)
			seen_stage_ids[st.stage_id] = true
			_assert(st.scene_path != "res://scenes/levels/placeholder_stage.tscn", "Stage %s still uses placeholder_stage.tscn" % st.stage_id)
			_assert(not seen_scenes.has(st.scene_path), "Duplicate scene_path across stages: %s" % st.scene_path)
			seen_scenes[st.scene_path] = true
			_assert(ResourceLoader.exists(st.scene_path), "Stage scene does not exist: %s" % st.scene_path)

	# Verify initial lock state: only Level 1 + Stage 1 unlocked
	_assert(pm.is_level_unlocked("level_1", "single_player"), "Level 1 must start unlocked")
	for locked_idx in range(1, 5):
		var lid := "level_%d" % (locked_idx + 1)
		_assert(not pm.is_level_unlocked(lid, "single_player"), "%s must start locked" % lid)
		_assert(not pm.is_stage_unlocked(lid, "%s_stage_1" % lid, "single_player"), "%s stage 1 must start locked" % lid)
		_assert(not pm.complete_stage(lid, "%s_stage_1" % lid, "single_player"), "Locked level must reject stage completion")

	_assert(pm.is_stage_unlocked("level_1", "level_1_stage_1", "single_player"), "Level 1 Stage 1 must start unlocked")
	_assert(not pm.is_stage_unlocked("level_1", "level_1_stage_2", "single_player"), "Level 1 Stage 2 must start locked")
	_assert(not pm.complete_stage("level_1", "level_1_stage_2", "single_player"), "Locked Stage 2 must reject completion")
	_assert(pm.collect_main_treasure("level_1", "single_player") == "", "Main treasure must reject collection before all 4 stages")

	# Walk through all 5 levels sequentially in Single Player
	pm.set_active_mode("single_player")
	for i in levels.size():
		var lvl := levels[i]
		_assert(pm.is_level_unlocked(lvl.level_id, "single_player"), "%s should be unlocked before playing" % lvl.level_id)

		for s_idx in lvl.stages.size():
			var st := lvl.stages[s_idx]
			_assert(pm.is_stage_unlocked(lvl.level_id, st.stage_id, "single_player"), "%s should be unlocked" % st.stage_id)
			if s_idx + 1 < lvl.stages.size():
				var next_st := lvl.stages[s_idx + 1]
				_assert(not pm.is_stage_unlocked(lvl.level_id, next_st.stage_id, "single_player"), "%s must stay locked before previous completes" % next_st.stage_id)

			_assert(pm.complete_stage(lvl.level_id, st.stage_id, "single_player"), "Completing %s should succeed" % st.stage_id)

			if s_idx + 1 < lvl.stages.size():
				var unlocked_next := lvl.stages[s_idx + 1]
				_assert(pm.is_stage_unlocked(lvl.level_id, unlocked_next.stage_id, "single_player"), "Completing %s must unlock %s" % [st.stage_id, unlocked_next.stage_id])
				_assert(not pm.is_treasure_unlocked(lvl.level_id, "single_player"), "Main treasure must remain locked after stage %d" % (s_idx + 1))

		_assert(pm.are_all_stages_completed(lvl.level_id, "single_player"), "All 4 stages complete for %s" % lvl.level_id)
		_assert(pm.is_treasure_unlocked(lvl.level_id, "single_player"), "Main treasure must unlock after all 4 stages")

		if i + 1 < levels.size():
			_assert(not pm.is_level_unlocked(levels[i + 1].level_id, "single_player"), "Next level must remain locked until treasure is claimed")

		var next_unlocked := String(pm.collect_main_treasure(lvl.level_id, "single_player"))
		_assert(pm.is_level_completed(lvl.level_id, "single_player"), "%s should be marked completed after claiming treasure" % lvl.level_id)
		if lvl.level_id == "level_1":
			_assert(not pm.is_character_unlocked("lyra"), "Female adventurer must stay locked after Level 1")
		elif lvl.level_id == "level_2":
			_assert(pm.is_character_unlocked("lyra"), "Female adventurer must unlock after completing Level 2")
			_assert(pm.newly_unlocked_character_id == "lyra", "newly_unlocked_character_id must highlight lyra")
			_assert(pm.set_selected_character("lyra"), "Unlocked female adventurer must be selectable")
		if i + 1 < levels.size():
			var expected_next := levels[i + 1].level_id
			_assert(next_unlocked == expected_next, "Expected next unlock '%s', got '%s'" % [expected_next, next_unlocked])
			_assert(pm.is_level_unlocked(expected_next, "single_player"), "%s must unlock after treasure claimed" % expected_next)
			_assert(pm.newly_unlocked_level_id == expected_next, "newly_unlocked_level_id should highlight %s" % expected_next)
		else:
			_assert(next_unlocked == "", "Final level has no next level to unlock")

	# Verify Multiplayer save stays isolated from Single Player progress
	_assert(not pm.is_level_unlocked("level_2", "multiplayer"), "Multiplayer must still keep Level 2 locked when Single Player completed all levels")

	# Verify save persistence across reload
	pm.reload_all_modes()
	_assert(pm.is_level_unlocked("level_5", "single_player"), "Reloaded Single Player save must retain Level 5 unlock")
	_assert(pm.is_level_completed("level_5", "single_player"), "Reloaded Single Player save must retain Level 5 completion")
	_assert(pm.is_character_unlocked("lyra"), "Reloaded character save must retain unlocked lyra")
	_assert(pm.get_selected_character_id() == "lyra", "Reloaded character save must retain selected character")
	_assert(not pm.is_level_unlocked("level_2", "multiplayer"), "Reloaded Multiplayer save must remain independent")

	pm.reset_progression("single_player")
	pm.reset_progression("multiplayer")
	pm.reset_character_progression()

	_run_settings_and_input_tests(test_dir)
	_run_ui_scene_smoke_checks()
	_finish()


func _run_settings_and_input_tests(test_dir: String) -> void:
	var audio_script := load("res://scripts/managers/audio_manager.gd") as GDScript
	_assert(audio_script != null, "AudioManager script failed to load")
	if audio_script == null:
		return
	var audio: Node = audio_script.new()
	root.add_child(audio)

	var test_cfg := test_dir.path_join("settings_test.cfg")
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", 65.0)
	cfg.set_value("audio", "music_volume", 55.0)
	cfg.set_value("audio", "sfx_volume", 90.0)
	cfg.set_value("controls", "mouse_sensitivity", 1.45)
	cfg.set_value("controls", "camera_sensitivity", 1.25)
	cfg.set_value("controls", "invert_y", true)
	cfg.set_value("controls", "key_jump", KEY_SPACE)
	cfg.set_value("controls", "key_interact", KEY_G)
	cfg.save(test_cfg)

	audio.apply_saved_settings(test_cfg)
	_assert(is_equal_approx(audio.mouse_sensitivity_mult, 1.45), "Saved mouse sensitivity should load as 1.45")
	_assert(is_equal_approx(audio.camera_sensitivity_mult, 1.25), "Saved camera sensitivity should load as 1.25")
	_assert(audio.invert_camera_y == true, "Saved invert_camera_y should be true")
	_assert(audio.get_action_key_label("interact") == "G", "Remapped interact key should load as G")

	for req_action: String in ["move_forward", "move_backward", "move_left", "move_right", "jump", "sprint", "interact", "attack", "camera_left", "camera_right"]:
		_assert(InputMap.has_action(req_action), "InputMap missing required action: %s" % req_action)
		var events := InputMap.action_get_events(req_action)
		var has_joy := false
		for ev in events:
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				has_joy = true
				break
		_assert(has_joy, "Action %s missing joypad binding for controller accessibility" % req_action)

	audio.reset_default_keybinds()
	_assert(audio.get_action_key_label("interact") == "E", "Reset keybinds must restore interact to E")


func _run_ui_scene_smoke_checks() -> void:
	for scene_path: String in [
		"res://scenes/ui/main_menu.tscn",
		"res://scenes/ui/mode_select_screen.tscn",
		"res://scenes/ui/level_select_screen.tscn",
		"res://scenes/ui/stage_select_screen.tscn",
		"res://scenes/ui/character_select_screen.tscn",
		"res://scenes/ui/multiplayer_lobby_screen.tscn",
		"res://scenes/ui/settings_panel.tscn",
		"res://scenes/ui/gameplay_hud.tscn",
		"res://scenes/ui/scene_transition.tscn",
	]:
		_assert(ResourceLoader.exists(scene_path), "UI scene missing: %s" % scene_path)
		var packed := load(scene_path) as PackedScene
		_assert(packed != null, "UI scene failed to load: %s" % scene_path)


func _assert(cond: bool, message: String) -> void:
	if not cond:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("PROGRESSION TEST SUITE PASSED: All 5 levels and stage-locking assertions succeeded.")
		quit(0)
	else:
		for msg in _failures:
			push_error("ASSERTION FAILED: %s" % msg)
		quit(1)
