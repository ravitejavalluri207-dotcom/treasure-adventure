extends PanelContainer
## Real ENet multiplayer lobby supporting Host, Join, connection status, and player roster.

signal select_levels_requested
signal change_character_requested
signal back_requested

@onready var name_input: LineEdit = %NameInput
@onready var ip_input: LineEdit = %IpInput
@onready var port_input: SpinBox = %PortInput
@onready var host_button: Button = %HostButton
@onready var join_button: Button = %JoinButton
@onready var leave_button: Button = %LeaveButton
@onready var heroes_button: Button = %HeroesButton
@onready var select_levels_button: Button = %SelectLevelsButton
@onready var back_button: Button = %BackButton
@onready var lobby_status_label: Label = %LobbyStatusLabel
@onready var roster_label: Label = %RosterLabel


func _ready() -> void:
	UIEffects.setup_buttons_in_tree(self)

	host_button.pressed.connect(_on_host_pressed)
	join_button.pressed.connect(_on_join_pressed)
	leave_button.pressed.connect(_on_leave_pressed)
	heroes_button.pressed.connect(func() -> void: change_character_requested.emit())
	select_levels_button.pressed.connect(func() -> void: select_levels_requested.emit())
	back_button.pressed.connect(_on_back_pressed)

	NetworkManager.connection_status_changed.connect(_on_status_changed)
	NetworkManager.players_updated.connect(_on_players_updated)
	NetworkManager.connection_failed.connect(_on_error_message)
	NetworkManager.server_disconnected.connect(_on_error_message)

	_refresh_ui()


## Focuses the primary control and refreshes connection/roster UI when shown.
func focus_default() -> void:
	_refresh_ui()
	if NetworkManager.is_multiplayer_active():
		if select_levels_button.visible and not select_levels_button.disabled:
			select_levels_button.grab_focus()
		else:
			leave_button.grab_focus()
	else:
		host_button.grab_focus()


func _on_host_pressed() -> void:
	var player_name := name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = "Host"
	NetworkManager.host_game(player_name, int(port_input.value))
	_refresh_ui()


func _on_join_pressed() -> void:
	var player_name := name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = "Explorer"
	NetworkManager.join_game(ip_input.text, player_name, int(port_input.value))
	_refresh_ui()


func _on_leave_pressed() -> void:
	NetworkManager.leave_game()
	_refresh_ui()


func _on_back_pressed() -> void:
	if NetworkManager.is_multiplayer_active():
		NetworkManager.leave_game()
	back_requested.emit()


func _on_status_changed(status_text: String) -> void:
	lobby_status_label.text = "Status: %s" % status_text
	_refresh_ui()


func _on_error_message(reason: String) -> void:
	lobby_status_label.text = "Status: %s" % reason
	_refresh_ui()


func _on_players_updated(players: Dictionary) -> void:
	if players.is_empty():
		roster_label.text = "Explorers (0/2): Host or Join to form a party."
	else:
		var lines: Array[String] = []
		var ids := NetworkManager.get_sorted_peer_ids()
		for i in ids.size():
			var pid := ids[i]
			var info: Dictionary = players[pid]
			var role := "Host" if bool(info.get("is_host", false)) else "Client"
			var cid := String(info.get("character_id", "kaelen"))
			var cdata := ProgressionManager.get_character(cid, true)
			var hero_name := cdata.display_name if cdata != null else "Adventurer"
			lines.append("%d. %s (%s • %s)" % [i + 1, String(info.get("name", "Explorer")), role, hero_name])
		if ids.size() < 2:
			lines.append("2. Waiting for Player 2...")
		roster_label.text = "\n".join(lines)
	_refresh_ui()


func _refresh_ui() -> void:
	var active := NetworkManager.is_multiplayer_active()
	var is_host := active and NetworkManager.is_host_or_offline()
	var active_hero := ProgressionManager.get_selected_character()
	if heroes_button != null and active_hero != null:
		heroes_button.text = "HERO: %s" % active_hero.display_name.get_slice(" ", 0).to_upper()

	name_input.editable = not active
	ip_input.editable = not active
	port_input.editable = not active
	host_button.disabled = active
	join_button.disabled = active
	leave_button.visible = active

	if is_host:
		select_levels_button.disabled = false
		select_levels_button.text = "SELECT LEVEL / STAGES"
	elif active:
		select_levels_button.disabled = true
		select_levels_button.text = "WAITING FOR HOST..."
	else:
		select_levels_button.disabled = true
		select_levels_button.text = "HOST TO SELECT LEVEL"
