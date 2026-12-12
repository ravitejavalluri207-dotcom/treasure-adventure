extends Node
## Manages level/stage unlock progression separately for Single Player and Multiplayer.

signal progression_updated(mode: String)
signal character_unlocked(character_id: String)
signal character_selected(character_id: String)

const MODE_SINGLE_PLAYER := "single_player"
const MODE_MULTIPLAYER := "multiplayer"
const CATALOG_PATH := "res://resources/levels/level_catalog.tres"
const CHARACTER_CATALOG_PATH := "res://resources/characters/character_catalog.tres"

var active_mode: String = MODE_SINGLE_PLAYER
var pending_return_to_level_select: bool = false
var pending_return_to_lobby: bool = false
var newly_unlocked_level_id: String = ""
var newly_unlocked_stage_id: String = ""
var newly_unlocked_character_id: String = ""
var last_viewed_level_id: String = "level_1"
var catalog: LevelCatalog
var character_catalog: CharacterCatalog

var _save_dir: String = "user://"
var _state_by_mode: Dictionary = {}
var _character_state: Dictionary = {}


func _ready() -> void:
	_load_catalog()
	_load_character_catalog()
	reload_all_modes()


## Switches the active game mode ("single_player" or "multiplayer").
func set_active_mode(mode: String) -> void:
	active_mode = _normalize_mode(mode)


## Returns the currently active game mode identifier.
func get_active_mode() -> String:
	return active_mode


## Returns a human-readable label for the given or active mode.
func get_mode_display_name(mode: String = "") -> String:
	var m := _resolve_mode(mode)
	return "MULTIPLAYER" if m == MODE_MULTIPLAYER else "SINGLE PLAYER"


## Overrides save directory (used by automated tests) and reloads mode files.
func set_save_directory_for_tests(dir_path: String) -> void:
	_save_dir = dir_path if dir_path.ends_with("/") else dir_path + "/"
	reload_all_modes()


## Reloads progression state for both modes and characters from disk.
func reload_all_modes() -> void:
	_state_by_mode.clear()
	_state_by_mode[MODE_SINGLE_PLAYER] = _load_mode_state(MODE_SINGLE_PLAYER)
	_state_by_mode[MODE_MULTIPLAYER] = _load_mode_state(MODE_MULTIPLAYER)
	_load_character_state()


## Returns all configured main levels from the reusable LevelCatalog resource.
func get_levels() -> Array[LevelData]:
	if catalog == null:
		return []
	return catalog.levels


## Returns the LevelData matching `level_id`, or null.
func get_level(level_id: String) -> LevelData:
	if catalog == null:
		return null
	return catalog.get_level(level_id)


## Returns the StageData matching `stage_id` inside `level_id`, or null.
func get_stage(level_id: String, stage_id: String) -> StageData:
	var level := get_level(level_id)
	if level == null:
		return null
	for stage in level.stages:
		if stage != null and stage.stage_id == stage_id:
			return stage
	return null


## Returns true if the given main level is unlocked in `mode`.
func is_level_unlocked(level_id: String, mode: String = "") -> bool:
	var state := _get_mode_state(mode)
	var unlocked: Array = state["unlocked_levels"]
	return unlocked.has(level_id)


## Returns true if `stage_id` inside `level_id` is unlocked in `mode`.
func is_stage_unlocked(level_id: String, stage_id: String, mode: String = "") -> bool:
	if not is_level_unlocked(level_id, mode):
		return false
	var level := get_level(level_id)
	if level == null:
		return false
	if is_stage_completed(level_id, stage_id, mode):
		return true

	for i in level.stages.size():
		var stage := level.stages[i]
		if stage != null and stage.stage_id == stage_id:
			if i == 0:
				return true
			var prev_stage := level.stages[i - 1]
			return prev_stage != null and is_stage_completed(level_id, prev_stage.stage_id, mode)
	return false


## Returns true if `stage_id` inside `level_id` has been completed in `mode`.
func is_stage_completed(level_id: String, stage_id: String, mode: String = "") -> bool:
	var state := _get_mode_state(mode)
	var completed_map: Dictionary = state["completed_stages"]
	if not completed_map.has(level_id):
		return false
	var list: Array = completed_map[level_id]
	return list.has(stage_id)


## Returns the number of completed stages for `level_id` in `mode`.
func get_completed_stage_count(level_id: String, mode: String = "") -> int:
	var level := get_level(level_id)
	if level == null:
		return 0
	var count := 0
	for stage in level.stages:
		if stage != null and is_stage_completed(level_id, stage.stage_id, mode):
			count += 1
	return count


## Returns true when all stages of `level_id` have been completed in `mode`.
func are_all_stages_completed(level_id: String, mode: String = "") -> bool:
	var level := get_level(level_id)
	if level == null or level.stages.is_empty():
		return false
	return get_completed_stage_count(level_id, mode) >= level.stages.size()


## Returns true when all 4 stages are complete and the level's main treasure is unlocked.
func is_treasure_unlocked(level_id: String, mode: String = "") -> bool:
	return is_level_unlocked(level_id, mode) and are_all_stages_completed(level_id, mode)


## Returns true when the main treasure of `level_id` has been collected in `mode`.
func is_treasure_collected(level_id: String, mode: String = "") -> bool:
	var state := _get_mode_state(mode)
	var collected: Array = state["collected_treasures"]
	return collected.has(level_id)


## Marks `stage_id` as completed in `mode` and saves progress.
func complete_stage(level_id: String, stage_id: String, mode: String = "") -> bool:
	var m := _resolve_mode(mode)
	var net := get_node_or_null("/root/NetworkManager")
	var is_coop_session: bool = m == MODE_MULTIPLAYER and net != null and bool(net.is_multiplayer_active())
	if not is_coop_session and not is_stage_unlocked(level_id, stage_id, m):
		return false

	var state := _get_mode_state(m)
	if is_coop_session:
		var unlocked: Array = state["unlocked_levels"]
		if not unlocked.has(level_id) and get_level(level_id) != null:
			unlocked.append(level_id)

	var completed_map: Dictionary = state["completed_stages"]
	var list: Array = completed_map.get(level_id, [])
	if not list.has(stage_id):
		list.append(stage_id)
		completed_map[level_id] = list
		var next_stage := _get_next_stage_in_level(level_id, stage_id)
		if next_stage != null:
			newly_unlocked_stage_id = next_stage.stage_id
		_save_mode_state(m)
		progression_updated.emit(m)
	return true


## Returns true when `level_id` has had its Main Treasure claimed (completed).
func is_level_completed(level_id: String, mode: String = "") -> bool:
	return is_treasure_collected(level_id, mode)


## Collects the main treasure of `level_id` (if unlocked) and unlocks the next main level.
## Returns the newly unlocked next `level_id`, or "" if none / already collected.
func collect_main_treasure(level_id: String, mode: String = "") -> String:
	var m := _resolve_mode(mode)
	if not is_treasure_unlocked(level_id, m):
		return ""

	var state := _get_mode_state(m)
	var collected: Array = state["collected_treasures"]
	if collected.has(level_id):
		return ""

	collected.append(level_id)
	var unlocked_next_id := ""
	if catalog != null:
		var next_level := catalog.get_next_level(level_id)
		if next_level != null:
			var unlocked: Array = state["unlocked_levels"]
			if not unlocked.has(next_level.level_id):
				unlocked.append(next_level.level_id)
			unlocked_next_id = next_level.level_id
			newly_unlocked_level_id = unlocked_next_id

	_save_mode_state(m)
	_check_character_unlock_for_level(level_id)
	progression_updated.emit(m)
	return unlocked_next_id


## Returns all configured playable characters from CharacterCatalog.
func get_characters() -> Array[CharacterData]:
	if character_catalog == null:
		return []
	return character_catalog.characters


## Returns CharacterData for `character_id`, falling back to default character if requested.
func get_character(character_id: String, fallback_default: bool = false) -> CharacterData:
	if character_catalog == null:
		return null
	var found := character_catalog.get_character(character_id)
	if found != null:
		return found
	return character_catalog.get_default_character() if fallback_default else null


## Returns true if `character_id` is unlocked.
func is_character_unlocked(character_id: String) -> bool:
	if _character_state.is_empty():
		_load_character_state()
	var unlocked: Array = _character_state.get("unlocked_characters", [])
	return unlocked.has(character_id)


## Returns the currently selected playable character ID.
func get_selected_character_id() -> String:
	if _character_state.is_empty():
		_load_character_state()
	var cid := str(_character_state.get("selected_character", "kaelen"))
	if not is_character_unlocked(cid):
		var def := character_catalog.get_default_character() if character_catalog != null else null
		return def.character_id if def != null else "kaelen"
	return cid


## Returns the CharacterData for the currently selected playable character.
func get_selected_character() -> CharacterData:
	return get_character(get_selected_character_id(), true)


## Selects `character_id` if unlocked and persists selection.
func set_selected_character(character_id: String) -> bool:
	if not is_character_unlocked(character_id):
		return false
	_character_state["selected_character"] = character_id
	_save_character_state()
	character_selected.emit(character_id)
	return true


## Unlocks `character_id` and persists character progress; returns true if newly unlocked.
func unlock_character(character_id: String, mark_newly_unlocked: bool = true) -> bool:
	if get_character(character_id) == null:
		return false
	if _character_state.is_empty():
		_load_character_state()
	var unlocked: Array = _character_state.get("unlocked_characters", [])
	if unlocked.has(character_id):
		return false
	unlocked.append(character_id)
	_character_state["unlocked_characters"] = unlocked
	if mark_newly_unlocked:
		newly_unlocked_character_id = character_id
	_save_character_state()
	character_unlocked.emit(character_id)
	return true


## Resets character unlocks and selection back to the initial unlocked character.
func reset_character_progression() -> void:
	_character_state = _create_default_character_state()
	newly_unlocked_character_id = ""
	_save_character_state()
	character_selected.emit(get_selected_character_id())


## Returns how many main levels are currently unlocked in `mode`.
func get_unlocked_level_count(mode: String = "") -> int:
	var count := 0
	for level in get_levels():
		if level != null and is_level_unlocked(level.level_id, mode):
			count += 1
	return count


## Records the highest coins collected in a completed stage run and saves.
func record_stage_coins(stage_id: String, coins_collected: int, mode: String = "") -> void:
	var m := _resolve_mode(mode)
	var state := _get_mode_state(m)
	var best_map: Dictionary = state.get("best_coins", {})
	var prev_best := int(best_map.get(stage_id, 0))
	if coins_collected > prev_best:
		best_map[stage_id] = coins_collected
		state["best_coins"] = best_map
		_save_mode_state(m)
		progression_updated.emit(m)


## Returns total saved best coins across all stages for `mode`.
func get_total_saved_coins(mode: String = "") -> int:
	var state := _get_mode_state(mode)
	var best_map: Dictionary = state.get("best_coins", {})
	var total := 0
	for val in best_map.values():
		total += int(val)
	return total


## Resets all progression for `mode` back to Main Level 1 unlocked only.
func reset_progression(mode: String = "") -> void:
	var m := _resolve_mode(mode)
	_state_by_mode[m] = _create_default_state()
	newly_unlocked_level_id = ""
	newly_unlocked_stage_id = ""
	last_viewed_level_id = "level_1"
	_save_mode_state(m)
	if not is_treasure_collected("level_2", MODE_SINGLE_PLAYER) and not is_treasure_collected("level_2", MODE_MULTIPLAYER):
		reset_character_progression()
	progression_updated.emit(m)


func _get_next_stage_in_level(level_id: String, stage_id: String) -> StageData:
	var level := get_level(level_id)
	if level == null:
		return null
	for i in level.stages.size():
		var st := level.stages[i]
		if st != null and st.stage_id == stage_id and i + 1 < level.stages.size():
			return level.stages[i + 1]
	return null


func _load_catalog() -> void:
	catalog = load(CATALOG_PATH) as LevelCatalog


func _load_character_catalog() -> void:
	if ResourceLoader.exists(CHARACTER_CATALOG_PATH):
		character_catalog = load(CHARACTER_CATALOG_PATH) as CharacterCatalog


func _check_character_unlock_for_level(level_id: String) -> void:
	for c in get_characters():
		if c != null and not c.unlock_level_id.is_empty() and c.unlock_level_id == level_id:
			unlock_character(c.character_id, true)


func _create_default_character_state() -> Dictionary:
	var unlocked: Array = []
	var default_id := "kaelen"
	if character_catalog != null:
		for c in character_catalog.characters:
			if c != null and c.unlocked_by_default:
				unlocked.append(c.character_id)
		var def := character_catalog.get_default_character()
		if def != null:
			default_id = def.character_id
	if unlocked.is_empty():
		unlocked.append(default_id)
	return {
		"unlocked_characters": unlocked,
		"selected_character": default_id,
	}


func _get_character_save_path() -> String:
	return "%scharacters.cfg" % _save_dir


func _load_character_state() -> void:
	var state := _create_default_character_state()
	var config := ConfigFile.new()
	if config.load(_get_character_save_path()) == OK:
		var saved_unlocked: Variant = config.get_value("characters", "unlocked_characters", state["unlocked_characters"])
		if saved_unlocked is Array and not saved_unlocked.is_empty():
			for cid in saved_unlocked:
				if not state["unlocked_characters"].has(cid):
					state["unlocked_characters"].append(cid)
		var saved_selected := str(config.get_value("characters", "selected_character", state["selected_character"]))
		if state["unlocked_characters"].has(saved_selected):
			state["selected_character"] = saved_selected
	_character_state = state

	# Reconcile existing level saves so completing Level 2 unlocks Level 2's reward character cleanly.
	for c in get_characters():
		if c != null and not c.unlock_level_id.is_empty():
			if is_treasure_collected(c.unlock_level_id, MODE_SINGLE_PLAYER) or is_treasure_collected(c.unlock_level_id, MODE_MULTIPLAYER):
				if not _character_state["unlocked_characters"].has(c.character_id):
					_character_state["unlocked_characters"].append(c.character_id)
					_save_character_state()


func _save_character_state() -> void:
	var config := ConfigFile.new()
	config.set_value("characters", "unlocked_characters", _character_state.get("unlocked_characters", ["kaelen"]))
	config.set_value("characters", "selected_character", _character_state.get("selected_character", "kaelen"))
	config.save(_get_character_save_path())


func _normalize_mode(mode: String) -> String:
	return MODE_MULTIPLAYER if mode == MODE_MULTIPLAYER else MODE_SINGLE_PLAYER


func _resolve_mode(mode: String) -> String:
	return _normalize_mode(active_mode if mode.is_empty() else mode)


func _get_mode_state(mode: String) -> Dictionary:
	var m := _resolve_mode(mode)
	if not _state_by_mode.has(m):
		_state_by_mode[m] = _load_mode_state(m)
	return _state_by_mode[m]


func _create_default_state() -> Dictionary:
	var first_level_id := "level_1"
	if catalog != null and not catalog.levels.is_empty() and catalog.levels[0] != null:
		first_level_id = catalog.levels[0].level_id
	return {
		"unlocked_levels": [first_level_id],
		"completed_stages": {},
		"collected_treasures": [],
		"best_coins": {},
	}


func _get_save_path(mode: String) -> String:
	return "%sprogression_%s.cfg" % [_save_dir, _normalize_mode(mode)]


func _load_mode_state(mode: String) -> Dictionary:
	var state := _create_default_state()
	var config := ConfigFile.new()
	var err := config.load(_get_save_path(mode))
	if err != OK:
		return state

	var saved_unlocked: Variant = config.get_value("progression", "unlocked_levels", state["unlocked_levels"])
	if saved_unlocked is Array and not saved_unlocked.is_empty():
		state["unlocked_levels"] = saved_unlocked.duplicate()

	var saved_stages: Variant = config.get_value("progression", "completed_stages", {})
	if saved_stages is Dictionary:
		state["completed_stages"] = saved_stages.duplicate(true)

	var saved_treasures: Variant = config.get_value("progression", "collected_treasures", [])
	if saved_treasures is Array:
		state["collected_treasures"] = saved_treasures.duplicate()

	var saved_coins: Variant = config.get_value("progression", "best_coins", {})
	if saved_coins is Dictionary:
		state["best_coins"] = saved_coins.duplicate(true)

	return state


func _save_mode_state(mode: String) -> void:
	var state := _get_mode_state(mode)
	var config := ConfigFile.new()
	config.set_value("progression", "unlocked_levels", state["unlocked_levels"])
	config.set_value("progression", "completed_stages", state["completed_stages"])
	config.set_value("progression", "collected_treasures", state["collected_treasures"])
	config.set_value("progression", "best_coins", state.get("best_coins", {}))
	config.save(_get_save_path(mode))
