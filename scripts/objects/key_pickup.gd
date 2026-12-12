extends Area3D
## Collectible named key synchronized across Single Player and Multiplayer.

signal key_collected(key_id: String, display_name: String)

@export var key_id: String = "forest_gate_key"
@export var key_display_name: String = "Forest Gate Key"
@export var spin_speed: float = 1.6

@onready var key_visual: Node3D = $KeyVisual

var _elapsed: float = 0.0
var _base_y: float = 0.0
var _collected: bool = false


func _ready() -> void:
	_base_y = key_visual.position.y
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta
	key_visual.rotate_y(spin_speed * delta)
	key_visual.position.y = _base_y + sin(_elapsed * 2.4) * 0.12


func _on_body_entered(body: Node3D) -> void:
	if _collected or not (body is PlayerController):
		return
	if not (body as PlayerController).is_local_player():
		return

	if NetworkManager.is_multiplayer_active():
		_rpc_request_collect.rpc_id(1)
	else:
		_apply_collect()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_collect() -> void:
	if not multiplayer.is_server() or _collected:
		return
	_rpc_confirm_collect.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_confirm_collect() -> void:
	if _collected:
		return
	_apply_collect()


func _apply_collect() -> void:
	_collected = true
	set_deferred("monitoring", false)
	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerController:
			p.add_key(key_id, key_display_name)
	key_collected.emit(key_id, key_display_name)

	var tween := create_tween()
	tween.tween_property(key_visual, "position:y", _base_y + 0.8, 0.25)
	tween.parallel().tween_property(key_visual, "scale", Vector3.ZERO, 0.25)
	tween.tween_callback(queue_free)
