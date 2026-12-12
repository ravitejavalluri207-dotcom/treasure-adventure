extends Node
## Manages Godot 4 ENet multiplayer hosting, joining, peer roster, and stage sync.

signal connection_status_changed(status_text: String)
signal players_updated(players: Dictionary)
signal connection_failed(reason: String)
signal server_disconnected(reason: String)
signal peer_joined(peer_id: int, player_name: String)
signal peer_left(peer_id: int, player_name: String)

const DEFAULT_PORT: int = 7777
const MAX_CLIENTS: int = 1 # Host + 1 Client = 2 players initially.

var local_player_name: String = "Explorer"
var connected_players: Dictionary = {} # peer_id (int) -> {"name": String, "is_host": bool}
var current_stage_path: String = ""
var current_level_id: String = ""
var current_stage_id: String = ""

var _status_text: String = "Offline"


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


## Starts an ENet server as Host (peer ID 1) allowing up to 2 total players.
func host_game(player_name: String, port: int = DEFAULT_PORT) -> Error:
	leave_game()
	local_player_name = _sanitize_name(player_name, "Host")

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		_set_status("Failed to start server on port %d (error %d)" % [port, err])
		connection_failed.emit(_status_text)
		return err

	multiplayer.multiplayer_peer = peer
	ProgressionManager.set_active_mode(ProgressionManager.MODE_MULTIPLAYER)
	connected_players[1] = {
		"name": local_player_name,
		"is_host": true,
		"character_id": ProgressionManager.get_selected_character_id(),
	}
	_set_status("Hosting on port %d — Waiting for Player 2 (1/2)" % port)
	players_updated.emit(connected_players.duplicate(true))
	return OK


## Connects to an ENet server at `address:port` as a Client.
func join_game(address: String, player_name: String, port: int = DEFAULT_PORT) -> Error:
	leave_game()
	local_player_name = _sanitize_name(player_name, "Explorer")
	var target_ip := address.strip_edges()
	if target_ip.is_empty():
		target_ip = "127.0.0.1"

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(target_ip, port)
	if err != OK:
		_set_status("Failed to connect to %s:%d (error %d)" % [target_ip, port, err])
		connection_failed.emit(_status_text)
		return err

	multiplayer.multiplayer_peer = peer
	ProgressionManager.set_active_mode(ProgressionManager.MODE_MULTIPLAYER)
	_set_status("Connecting to %s:%d..." % [target_ip, port])
	return OK


## Cleanly closes any active ENet connection and clears the roster.
func leave_game() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	connected_players.clear()
	current_stage_path = ""
	current_level_id = ""
	current_stage_id = ""
	_set_status("Offline")
	players_updated.emit({})


## Returns true when an active ENet multiplayer peer is connected or hosting.
func is_multiplayer_active() -> bool:
	if multiplayer.multiplayer_peer == null:
		return false
	return multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED


## Returns true in Single Player or on the Host (peer ID 1).
func is_host_or_offline() -> bool:
	return not is_multiplayer_active() or multiplayer.is_server()


## Returns the local peer's ID (1 in offline/host, assigned ID on client).
func get_local_peer_id() -> int:
	return multiplayer.get_unique_id() if is_multiplayer_active() else 1


## Returns the display name for `peer_id`.
func get_player_name(peer_id: int) -> String:
	if connected_players.has(peer_id):
		return String(connected_players[peer_id].get("name", "Explorer"))
	return local_player_name if peer_id == get_local_peer_id() else "Explorer %d" % peer_id


## Returns the chosen playable character ID for `peer_id`.
func get_player_character_id(peer_id: int) -> String:
	if connected_players.has(peer_id):
		return String(connected_players[peer_id].get("character_id", ProgressionManager.get_selected_character_id()))
	return ProgressionManager.get_selected_character_id()


## Broadcasts a newly selected character ID across the active multiplayer lobby.
func notify_character_changed(character_id: String) -> void:
	if not is_multiplayer_active():
		return
	if multiplayer.is_server():
		if connected_players.has(1):
			connected_players[1]["character_id"] = character_id
			_rpc_sync_roster.rpc(connected_players)
	else:
		_rpc_update_character.rpc_id(1, character_id)


## Returns sorted peer IDs for deterministic spawning.
func get_sorted_peer_ids() -> Array[int]:
	var ids: Array[int] = []
	for key in connected_players.keys():
		ids.append(int(key))
	ids.sort()
	return ids


## Host-only: Loads a stage scene across all connected peers.
func start_stage_for_all(scene_path: String, level_id: String, stage_id: String) -> void:
	if not is_host_or_offline():
		return
	if is_multiplayer_active():
		_rpc_load_stage.rpc(scene_path, level_id, stage_id)
	else:
		get_tree().change_scene_to_file(scene_path)


## Host-only: Returns all connected peers to the Main Menu / Level Select.
func return_all_to_menu(to_level_select: bool = true) -> void:
	if not is_host_or_offline():
		return
	if is_multiplayer_active():
		_rpc_return_to_menu.rpc(to_level_select)
	else:
		ProgressionManager.pending_return_to_level_select = to_level_select
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


@rpc("any_peer", "reliable")
func _rpc_register_player(player_name: String, character_id: String = "") -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var clean_name := _sanitize_name(player_name, "Player %d" % sender_id)
	var clean_char := ProgressionManager.get_selected_character_id() if character_id.is_empty() else character_id
	connected_players[sender_id] = {"name": clean_name, "is_host": false, "character_id": clean_char}

	_rpc_sync_roster.rpc(connected_players)
	peer_joined.emit(sender_id, clean_name)

	if not current_stage_path.is_empty():
		_rpc_load_stage.rpc_id(sender_id, current_stage_path, current_level_id, current_stage_id)


@rpc("any_peer", "reliable")
func _rpc_update_character(character_id: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if connected_players.has(sender_id):
		connected_players[sender_id]["character_id"] = character_id
		_rpc_sync_roster.rpc(connected_players)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_roster(roster: Dictionary) -> void:
	connected_players = roster.duplicate(true)
	var count := connected_players.size()
	if multiplayer.is_server():
		_set_status("Hosting (%d/2 players connected)" % count)
	else:
		_set_status("Connected to Host (%d/2 players)" % count)
	players_updated.emit(connected_players.duplicate(true))


@rpc("authority", "call_local", "reliable")
func _rpc_load_stage(scene_path: String, level_id: String, stage_id: String) -> void:
	current_stage_path = scene_path
	current_level_id = level_id
	current_stage_id = stage_id
	ProgressionManager.set_active_mode(ProgressionManager.MODE_MULTIPLAYER)
	var stage_data := ProgressionManager.get_stage(level_id, stage_id)
	var msg := "Entering %s (Co-op)..." % (stage_data.stage_name if stage_data != null else "Expedition")
	SceneTransition.transition_to_scene(scene_path, msg)


@rpc("authority", "call_local", "reliable")
func _rpc_return_to_menu(to_level_select: bool) -> void:
	current_stage_path = ""
	current_level_id = ""
	current_stage_id = ""
	if multiplayer.is_server():
		ProgressionManager.pending_return_to_level_select = to_level_select
		ProgressionManager.pending_return_to_lobby = true
	else:
		ProgressionManager.pending_return_to_level_select = false
		ProgressionManager.pending_return_to_lobby = true
	SceneTransition.transition_to_scene("res://scenes/ui/main_menu.tscn", "Returning to Sanctuary...")


func _on_peer_connected(_id: int) -> void:
	if multiplayer.is_server():
		_set_status("Player connecting...")


func _on_peer_disconnected(id: int) -> void:
	var departed_name := get_player_name(id)
	if connected_players.has(id):
		connected_players.erase(id)
	if multiplayer.is_server():
		_rpc_sync_roster.rpc(connected_players)
	peer_left.emit(id, departed_name)


func _on_connected_to_server() -> void:
	_set_status("Connected! Registering explorer...")
	_rpc_register_player.rpc_id(1, local_player_name, ProgressionManager.get_selected_character_id())


func _on_connection_failed() -> void:
	leave_game()
	var msg := "Could not connect to Host. Check IP/Port and ensure Host is running."
	_set_status(msg)
	connection_failed.emit(msg)


func _on_server_disconnected() -> void:
	leave_game()
	var msg := "Host disconnected from the session."
	_set_status(msg)
	server_disconnected.emit(msg)


func _set_status(text: String) -> void:
	_status_text = text
	connection_status_changed.emit(text)


func _sanitize_name(raw: String, fallback: String) -> String:
	var trimmed := raw.strip_edges()
	return fallback if trimmed.is_empty() else trimmed.substr(0, 18)
