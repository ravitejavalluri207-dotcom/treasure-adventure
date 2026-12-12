extends Node3D
## Stage completion archway portal synchronized across Single Player and Multiplayer.

signal player_entered_exit
signal locked_entry_attempted(reason: String)

@onready var portal_crystal: Node3D = $PortalCrystal
@onready var portal_light: OmniLight3D = $PortalLight
@onready var trigger_area: Area3D = $TriggerArea

var _elapsed: float = 0.0
var _base_crystal_y: float = 0.0
var _triggered: bool = false
var is_locked: bool = false
var lock_reason: String = "Complete the stage objectives to unseal the exit!"


func _ready() -> void:
	_base_crystal_y = portal_crystal.position.y
	trigger_area.body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_elapsed += delta
	portal_crystal.rotate_y(1.1 * delta)
	portal_crystal.position.y = _base_crystal_y + sin(_elapsed * 2.1) * 0.16
	portal_light.light_energy = (1.1 if is_locked else 2.5) + sin(_elapsed * 2.8) * 0.45
	portal_light.light_color = Color(0.95, 0.34, 0.24, 1) if is_locked else Color(0.32, 0.96, 0.86, 1)


## Locks or unseals the exit portal based on actual stage objectives.
func set_locked(locked: bool, reason: String = "") -> void:
	is_locked = locked
	if not reason.is_empty():
		lock_reason = reason


## Resets trigger state (e.g., when replaying the stage).
func reset_portal() -> void:
	_triggered = false


func _on_body_entered(body: Node3D) -> void:
	if _triggered or not (body is PlayerController):
		return
	if not (body as PlayerController).is_local_player():
		return
	if is_locked:
		locked_entry_attempted.emit(lock_reason)
		return

	if NetworkManager.is_multiplayer_active():
		_rpc_request_exit.rpc_id(1)
	else:
		_apply_exit()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_exit() -> void:
	if not multiplayer.is_server() or _triggered:
		return
	_rpc_confirm_exit.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_confirm_exit() -> void:
	if _triggered:
		return
	_apply_exit()


func _apply_exit() -> void:
	_triggered = true
	player_entered_exit.emit()
