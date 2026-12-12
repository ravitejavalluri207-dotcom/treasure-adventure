extends Node3D
## Solid locked archway door synchronized across Single Player and Multiplayer.

signal unlocked(door_name: String)
signal locked_feedback(message: String)

@export var door_name: String = "Forest Sanctuary Door"
@export var required_key_id: String = "forest_gate_key"
@export var required_key_name: String = "Forest Gate Key"
@export var consume_key: bool = true

@onready var door_leaf: StaticBody3D = $DoorLeaf
@onready var door_collision: CollisionShape3D = $DoorLeaf/CollisionShape3D
@onready var lock_emblem: MeshInstance3D = $DoorLeaf/LockEmblem
@onready var interact_zone: Area3D = $InteractZone

var _is_open: bool = false


func _ready() -> void:
	interact_zone.body_entered.connect(_on_body_entered)
	interact_zone.body_exited.connect(_on_body_exited)


## Returns true while the door remains locked.
func can_interact(_player: PlayerController) -> bool:
	return not _is_open


## Returns a clear prompt indicating whether the player holds the required key.
func get_interaction_prompt(player: PlayerController) -> String:
	if player != null and player.has_key(required_key_id):
		return "[E] Unlock %s (%s)" % [door_name, required_key_name]
	return "[E] %s Locked — Requires %s" % [door_name, required_key_name]


## Attempts to unlock and open the door using the required key.
func interact(player: PlayerController) -> void:
	if _is_open or player == null:
		return

	if not player.has_key(required_key_id):
		locked_feedback.emit("Locked! You need the %s to open %s." % [required_key_name, door_name])
		return

	if NetworkManager.is_multiplayer_active():
		_rpc_request_unlock.rpc_id(1)
	else:
		_apply_unlock()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_unlock() -> void:
	if not multiplayer.is_server() or _is_open:
		return
	var host_has_key := false
	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerController and p.has_key(required_key_id):
			host_has_key = true
			break
	if host_has_key:
		_rpc_confirm_unlock.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_confirm_unlock() -> void:
	if _is_open:
		return
	_apply_unlock()


func _apply_unlock() -> void:
	_is_open = true
	door_collision.set_deferred("disabled", true)

	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerController:
			p.unregister_interactable(self)
			if consume_key:
				p.consume_key(required_key_id)

	var mat := lock_emblem.get_active_material(0) as StandardMaterial3D
	if mat != null:
		var unlocked_mat := mat.duplicate() as StandardMaterial3D
		unlocked_mat.albedo_color = Color(0.35, 0.96, 0.86, 1)
		unlocked_mat.emission = Color(0.22, 0.9, 0.8, 1)
		lock_emblem.material_override = unlocked_mat

	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_door_unlock"):
		audio.play_door_unlock()

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(door_leaf, "position:y", -3.4, 0.65)
	unlocked.emit("Unlocked %s!" % door_name)


func _on_body_entered(body: Node3D) -> void:
	if not _is_open and body is PlayerController:
		body.register_interactable(self)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		body.unregister_interactable(self)
