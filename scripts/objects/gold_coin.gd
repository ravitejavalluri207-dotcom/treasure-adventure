extends Area3D
## Collectible gold coin synchronized across Single Player and Multiplayer.

signal collected(amount: int)

@export var coin_value: int = 1
@export var spin_speed: float = 2.4
@export var bob_height: float = 0.12

@onready var coin_mesh: MeshInstance3D = $CoinMesh

var _elapsed: float = 0.0
var _base_y: float = 0.0
var _collected: bool = false


func _ready() -> void:
	_base_y = coin_mesh.position.y
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _collected:
		return
	_elapsed += delta
	coin_mesh.rotate_y(spin_speed * delta)
	coin_mesh.position.y = _base_y + sin(_elapsed * 3.0) * bob_height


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
			p.add_coins(coin_value)
	collected.emit(coin_value)

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(coin_mesh, "position:y", _base_y + 0.75, 0.22)
	tween.parallel().tween_property(coin_mesh, "scale", Vector3.ZERO, 0.22)
	tween.tween_callback(queue_free)
