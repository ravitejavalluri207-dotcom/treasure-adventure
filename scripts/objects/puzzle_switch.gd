extends Node3D
## Reusable interactive rune switch synchronized across Single Player and Multiplayer.

signal activated(switch_node: Node)

@export var switch_name: String = "Rune Switch"

@onready var lever_pivot: Node3D = $LeverPivot
@onready var switch_orb: MeshInstance3D = $LeverPivot/SwitchOrb
@onready var status_light: OmniLight3D = $StatusLight
@onready var interact_zone: Area3D = $InteractZone

var is_activated: bool = false


func _ready() -> void:
	interact_zone.body_entered.connect(_on_body_entered)
	interact_zone.body_exited.connect(_on_body_exited)


## Returns true if the switch can still be activated.
func can_interact(_player: PlayerController) -> bool:
	return not is_activated


## Returns the interaction prompt shown when near the switch.
func get_interaction_prompt(_player: PlayerController) -> String:
	return "[E] Activate %s" % switch_name


## Activates the switch (via Host authority in multiplayer) so players can co-op solve puzzles.
func interact(_player: PlayerController) -> void:
	if is_activated:
		return
	if NetworkManager.is_multiplayer_active():
		_rpc_request_activate.rpc_id(1)
	else:
		_apply_activate()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_activate() -> void:
	if not multiplayer.is_server() or is_activated:
		return
	_rpc_confirm_activate.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_confirm_activate() -> void:
	if is_activated:
		return
	_apply_activate()


func _apply_activate() -> void:
	is_activated = true
	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerController:
			p.unregister_interactable(self)

	var active_mat := StandardMaterial3D.new()
	active_mat.albedo_color = Color(0.35, 0.96, 0.86, 1)
	active_mat.emission_enabled = true
	active_mat.emission = Color(0.2, 0.92, 0.82, 1)
	active_mat.emission_energy_multiplier = 3.0
	switch_orb.material_override = active_mat
	status_light.light_color = Color(0.28, 0.94, 0.84, 1)
	status_light.light_energy = 2.0

	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_switch"):
		audio.play_switch()

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(lever_pivot, "rotation_degrees:x", 35.0, 0.35)

	activated.emit(self)


func _on_body_entered(body: Node3D) -> void:
	if not is_activated and body is PlayerController:
		body.register_interactable(self)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		body.unregister_interactable(self)
