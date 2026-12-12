class_name BaseStageController
extends Node3D
## Shared controller for playable 3D stages handling Single Player & Multiplayer spawning, HUD, and progression.

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

@export var level_id: String = "level_1"
@export var stage_id: String = "level_1_stage_1"
@export var stage_title: String = "STAGE"
@export var objective_text: String = "Reach the exit portal."
@export var next_stage_id: String = ""
@export var music_track: String = "gameplay"

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var player: PlayerController = $Player
@onready var player_spawn: Marker3D = $PlayerSpawn
@onready var hud: CanvasLayer = $GameplayHUD

var _local_player: PlayerController
var _stage_finished: bool = false
var _is_paused: bool = false
var _objectives: Dictionary = {} # id -> {"label": String, "current": int, "target": int}
var _objective_order: Array[String] = []


func _ready() -> void:
	if world_environment != null and world_environment.environment != null:
		world_environment.environment.tonemap_mode = Environment.TONE_MAPPER_ACES

	_on_stage_ready()
	StageAtmosphere.decorate_stage(self, level_id, stage_id, world_environment)
	_setup_players()
	_connect_base_signals()
	_connect_world_objects(self)

	var level_data := ProgressionManager.get_level(level_id)
	var level_sub := level_data.subtitle.to_upper() if level_data != null else "MAIN LEVEL 1"
	var stage_data := ProgressionManager.get_stage(level_id, stage_id)
	var stage_num := stage_data.stage_number if stage_data != null else 1
	hud.bind_player(_local_player)
	hud.set_host_restart_enabled(NetworkManager.is_host_or_offline())
	hud.set_stage_info(
		"%s  •  %s — STAGE %d" % [ProgressionManager.get_mode_display_name(), level_sub, stage_num],
		stage_title,
		objective_text
	)
	_refresh_objective_hud_and_locks()
	AudioManager.play_music(music_track if not music_track.is_empty() else "gameplay")
	_apply_stage_graphics_quality(hud.pause_settings_panel.quality_option.selected)


func _unhandled_input(event: InputEvent) -> void:
	if _stage_finished or (_local_player != null and not _local_player.is_alive()):
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _is_paused and DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	if event.is_action_pressed("ui_cancel"):
		if _is_paused and hud.try_close_pause_settings():
			get_viewport().set_input_as_handled()
			return
		_toggle_pause()
		get_viewport().set_input_as_handled()


## Override in subclasses for stage-specific setup (e.g. procedural props).
func _on_stage_ready() -> void:
	pass


## Override in subclasses for custom completion UI (e.g. Stage 4 Victory screen).
func _show_completion_ui() -> void:
	var next_data := ProgressionManager.get_stage(level_id, next_stage_id) if not next_stage_id.is_empty() else null
	var next_btn_text := ""
	var unlock_line := ""
	if next_data != null:
		if NetworkManager.is_multiplayer_active() and not NetworkManager.is_host_or_offline():
			next_btn_text = ""
			unlock_line = "\nStage %d Unlocked: %s\n(Host advances to next stage, or Leave below)" % [
				next_data.stage_number,
				next_data.stage_name,
			]
		else:
			next_btn_text = "NEXT STAGE: %s →" % next_data.stage_name.to_upper()
			unlock_line = "\nStage %d Unlocked: %s (%s)" % [
				next_data.stage_number,
				next_data.stage_name,
				ProgressionManager.get_mode_display_name(),
			]

	hud.show_stage_complete(
		"%s cleared!%s" % [stage_title.capitalize(), unlock_line],
		next_btn_text
	)


func _setup_players() -> void:
	if not NetworkManager.is_multiplayer_active():
		_local_player = player
		player.set_player_identity(1, NetworkManager.local_player_name, false, ProgressionManager.get_selected_character_id())
		player.reset_for_new_stage_run(player_spawn.global_position, player_spawn.rotation.y)
		return

	var peer_ids := NetworkManager.get_sorted_peer_ids()
	if not peer_ids.has(1):
		peer_ids.insert(0, 1)

	var local_id := NetworkManager.get_local_peer_id()
	# Configure scene's existing Player node as Host (peer 1).
	player.name = "Player_1"
	player.set_player_identity(1, NetworkManager.get_player_name(1), false, NetworkManager.get_player_character_id(1))
	player.reset_for_new_stage_run(
		player_spawn.global_position + Vector3(-1.1, 0.0, 0.0),
		player_spawn.rotation.y
	)
	if local_id == 1:
		_local_player = player

	for pid in peer_ids:
		if pid == 1:
			continue
		var spawned := _spawn_remote_or_client_player(pid, true)
		if pid == local_id:
			_local_player = spawned

	if _local_player == null:
		_local_player = player


func _spawn_remote_or_client_player(peer_id: int, is_second_player: bool) -> PlayerController:
	var existing := get_node_or_null("Player_%d" % peer_id) as PlayerController
	if existing != null:
		return existing

	var inst := PLAYER_SCENE.instantiate() as PlayerController
	inst.name = "Player_%d" % peer_id
	add_child(inst)
	var same_hero := NetworkManager.get_player_character_id(peer_id) == NetworkManager.get_player_character_id(1)
	inst.set_player_identity(peer_id, NetworkManager.get_player_name(peer_id), same_hero, NetworkManager.get_player_character_id(peer_id))
	var offset := Vector3(1.1, 0.0, 0.0) if is_second_player else Vector3(-1.1, 0.0, 0.0)
	inst.reset_for_new_stage_run(player_spawn.global_position + offset, player_spawn.rotation.y)
	return inst


func _connect_base_signals() -> void:
	_local_player.player_died.connect(_on_player_died)
	hud.resume_requested.connect(_toggle_pause)
	hud.checkpoint_restart_requested.connect(_on_checkpoint_restart_requested)
	hud.next_stage_requested.connect(_on_next_stage_requested)
	hud.restart_stage_requested.connect(_on_restart_pressed)
	hud.exit_to_menu_requested.connect(_return_to_level_select)
	hud.graphics_quality_changed.connect(_apply_stage_graphics_quality)

	if NetworkManager.is_multiplayer_active():
		NetworkManager.peer_joined.connect(_on_network_peer_joined)
		NetworkManager.peer_left.connect(_on_network_peer_left)
		NetworkManager.server_disconnected.connect(_on_server_disconnected)

	var exit_portal := get_node_or_null("StageExitPortal")
	if exit_portal != null:
		if exit_portal.has_signal("player_entered_exit"):
			exit_portal.player_entered_exit.connect(complete_current_stage)
		if exit_portal.has_signal("locked_entry_attempted"):
			exit_portal.locked_entry_attempted.connect(hud.show_toast)


## Registers a trackable stage objective; exit/treasure seals automatically open when all reach target.
func register_objective(obj_id: String, label: String, target: int) -> void:
	if target <= 0:
		return
	_objectives[obj_id] = {"label": label, "current": 0, "target": target}
	if not _objective_order.has(obj_id):
		_objective_order.append(obj_id)
	_refresh_objective_hud_and_locks()


## Advances an objective counter by `amount` and checks if all stage objectives are now complete.
func advance_objective(obj_id: String, amount: int = 1) -> void:
	if not _objectives.has(obj_id):
		return
	var entry: Dictionary = _objectives[obj_id]
	var prev_done := int(entry["current"]) >= int(entry["target"])
	entry["current"] = mini(int(entry["current"]) + amount, int(entry["target"]))
	var now_done := int(entry["current"]) >= int(entry["target"])
	var was_all_complete := are_objectives_complete()
	_refresh_objective_hud_and_locks()
	if not prev_done and now_done and not was_all_complete:
		hud.show_toast("Objective Complete: %s ✓" % String(entry["label"]))


## Returns true if all registered objectives have reached their target.
func are_objectives_complete() -> bool:
	for obj_id in _objective_order:
		var entry: Dictionary = _objectives[obj_id]
		if int(entry["current"]) < int(entry["target"]):
			return false
	return true


func _refresh_objective_hud_and_locks() -> void:
	var all_done := are_objectives_complete()
	var parts: Array[String] = []
	for obj_id in _objective_order:
		var entry: Dictionary = _objectives[obj_id]
		var c := int(entry["current"])
		var t := int(entry["target"])
		var mark := " ✓" if c >= t else ""
		parts.append("%s: %d/%d%s" % [String(entry["label"]), c, t, mark])

	if hud != null and not parts.is_empty():
		var suffix := " → Reach Exit!" if all_done else ""
		hud.set_objective_progress("  •  ".join(parts) + suffix)

	var exit_portal := get_node_or_null("StageExitPortal")
	if exit_portal != null and exit_portal.has_method("set_locked"):
		var was_locked := bool(exit_portal.get("is_locked"))
		var reason := "Complete objectives (%s) to unseal Exit!" % ", ".join(parts) if not parts.is_empty() else ""
		exit_portal.set_locked(not all_done, reason)
		if was_locked and all_done and not _stage_finished and hud != null:
			hud.show_toast("All Objectives Complete! Exit Portal Unsealed!")

	var treasure_pedestal := find_child("MainTreasurePedestal", true, false)
	if treasure_pedestal != null and treasure_pedestal.has_method("set_locked"):
		var was_t_locked := bool(treasure_pedestal.get("is_locked"))
		var t_reason := "Complete challenges (%s) to claim Treasure!" % ", ".join(parts) if not parts.is_empty() else ""
		treasure_pedestal.set_locked(not all_done, t_reason)
		if was_t_locked and all_done and not _stage_finished and hud != null:
			hud.show_toast("Vault Seal Broken! Claim the Main Treasure!")


func _connect_world_objects(root_node: Node) -> void:
	for child in root_node.get_children():
		if child.has_signal("discovered"):
			child.discovered.connect(hud.show_toast)
		if child.has_signal("opened"):
			child.opened.connect(hud.show_toast)
		if child.has_signal("key_collected"):
			child.key_collected.connect(func(_id: String, display_name: String) -> void:
				hud.show_toast("Collected Key: %s!" % display_name)
			)
		if child.has_signal("unlocked"):
			child.unlocked.connect(hud.show_toast)
		if child.has_signal("locked_feedback"):
			child.locked_feedback.connect(hud.show_toast)
		if child.has_signal("progress_updated"):
			child.progress_updated.connect(hud.show_toast)
		if child.has_signal("gate_opened"):
			child.gate_opened.connect(hud.show_toast)
		if child.has_signal("puzzle_updated"):
			child.puzzle_updated.connect(hud.show_toast)
		if child.has_signal("puzzle_solved"):
			child.puzzle_solved.connect(hud.show_toast)
		if child.has_signal("sequence_progress"):
			child.sequence_progress.connect(hud.show_toast)
		if child.has_signal("sequence_solved"):
			child.sequence_solved.connect(hud.show_toast)

		if child.get_child_count() > 0:
			_connect_world_objects(child)


func _toggle_pause() -> void:
	_is_paused = not _is_paused
	hud.set_paused(_is_paused)
	_local_player.set_controls_enabled(not _is_paused)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if _is_paused else Input.MOUSE_MODE_CAPTURED)


func _on_player_died() -> void:
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.show_failure_screen()


func _on_checkpoint_restart_requested() -> void:
	_is_paused = false
	hud.hide_all_overlays()
	_local_player.respawn_at_checkpoint()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	hud.show_toast("Respawned at Checkpoint!")


## Marks the current stage complete, saves progression, and opens the completion UI.
func complete_current_stage() -> void:
	if _stage_finished:
		return
	_stage_finished = true
	_is_paused = false
	_local_player.set_controls_enabled(false)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	ProgressionManager.complete_stage(level_id, stage_id)
	ProgressionManager.record_stage_coins(stage_id, _local_player.coins)
	_show_completion_ui()


func _on_next_stage_requested() -> void:
	if next_stage_id.is_empty():
		_return_to_level_select()
		return
	if NetworkManager.is_multiplayer_active() and not NetworkManager.is_host_or_offline():
		return
	var next_data := ProgressionManager.get_stage(level_id, next_stage_id)
	if next_data != null and ResourceLoader.exists(next_data.scene_path):
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if NetworkManager.is_multiplayer_active():
			NetworkManager.start_stage_for_all(next_data.scene_path, level_id, next_stage_id)
		else:
			SceneTransition.transition_to_scene(next_data.scene_path, "Entering %s..." % next_data.stage_name)


func _on_restart_pressed() -> void:
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if NetworkManager.is_multiplayer_active():
		if NetworkManager.is_host_or_offline():
			var curr := ProgressionManager.get_stage(level_id, stage_id)
			if curr != null:
				NetworkManager.start_stage_for_all(curr.scene_path, level_id, stage_id)
		else:
			hud.show_toast("Only the Host can restart the stage in Co-op.")
	else:
		var curr := ProgressionManager.get_stage(level_id, stage_id)
		if curr != null:
			SceneTransition.transition_to_scene(curr.scene_path, "Restarting %s..." % curr.stage_name)
		else:
			get_tree().reload_current_scene()


func _return_to_level_select() -> void:
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if NetworkManager.is_multiplayer_active():
		if NetworkManager.is_host_or_offline():
			NetworkManager.return_all_to_menu(true)
		else:
			NetworkManager.leave_game()
			ProgressionManager.pending_return_to_level_select = false
			ProgressionManager.pending_return_to_lobby = true
			SceneTransition.transition_to_scene(MAIN_MENU_SCENE, "Returning to Lobby...")
	else:
		ProgressionManager.pending_return_to_lobby = false
		ProgressionManager.pending_return_to_level_select = true
		SceneTransition.transition_to_scene(MAIN_MENU_SCENE, "Returning to Level Select...")


func _apply_stage_graphics_quality(quality_index: int) -> void:
	var vp := get_viewport()
	if vp != null:
		match quality_index:
			0:
				vp.msaa_3d = Viewport.MSAA_DISABLED
			1:
				vp.msaa_3d = Viewport.MSAA_2X
			_:
				vp.msaa_3d = Viewport.MSAA_4X
	StageAtmosphere.apply_quality(self, world_environment, quality_index)


func _on_network_peer_joined(peer_id: int, player_name: String) -> void:
	_spawn_remote_or_client_player(peer_id, peer_id != 1)
	hud.show_toast("%s joined the expedition!" % player_name)


func _on_network_peer_left(peer_id: int, player_name: String) -> void:
	var departed := get_node_or_null("Player_%d" % peer_id)
	if departed != null:
		departed.queue_free()
	hud.show_toast("%s disconnected. Continuing solo!" % player_name)


func _on_server_disconnected(_reason: String) -> void:
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	ProgressionManager.pending_return_to_level_select = false
	ProgressionManager.pending_return_to_lobby = true
	SceneTransition.transition_to_scene(MAIN_MENU_SCENE, "Host Disconnected — Returning to Lobby...")
