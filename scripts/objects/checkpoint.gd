extends Node3D
## Ancient brazier checkpoint synchronized across Single Player and Multiplayer.

signal checkpoint_reached(checkpoint_name: String)

@export var checkpoint_name: String = "Forest Checkpoint"

@onready var flame_orb: MeshInstance3D = $FlameOrb
@onready var flame_light: OmniLight3D = $FlameLight
@onready var flame_particles: GPUParticles3D = $FlameParticles
@onready var respawn_marker: Marker3D = $RespawnPoint
@onready var trigger_area: Area3D = $TriggerArea

var _activated: bool = false


func _ready() -> void:
	flame_light.light_energy = 0.0
	flame_particles.emitting = false
	trigger_area.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _activated or not (body is PlayerController):
		return
	if not (body as PlayerController).is_local_player():
		return

	if NetworkManager.is_multiplayer_active():
		_rpc_request_activate.rpc_id(1)
	else:
		_apply_activate()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_activate() -> void:
	if not multiplayer.is_server() or _activated:
		return
	_rpc_confirm_activate.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_confirm_activate() -> void:
	if _activated:
		return
	_apply_activate()


func _apply_activate() -> void:
	_activated = true
	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerController:
			p.set_checkpoint(respawn_marker.global_position, global_rotation.y, checkpoint_name)
	_ignite_visuals()
	checkpoint_reached.emit(checkpoint_name)


func _ignite_visuals() -> void:
	var lit_mat := StandardMaterial3D.new()
	lit_mat.albedo_color = Color(0.42, 0.96, 0.88, 1)
	lit_mat.emission_enabled = true
	lit_mat.emission = Color(0.28, 0.92, 0.84, 1)
	lit_mat.emission_energy_multiplier = 3.2
	flame_orb.material_override = lit_mat
	flame_particles.emitting = true

	var tween := create_tween()
	tween.tween_property(flame_light, "light_energy", 2.2, 0.35)
