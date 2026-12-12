extends Node3D
## Interactive rotatable mirror pedestal for 3D light-reflection puzzles, synced in SP and MP.

signal rotated(pedestal: Node)

@export var pedestal_name: String = "Crystal Mirror"
@export var initial_step: int = 0
@export var total_steps: int = 4 # 4 crisp compass angles (0, 90, 180, 270 deg)
@export var expected_step: int = 1

@onready var mirror_head: Node3D = $MirrorHead
@onready var crystal_plate: MeshInstance3D = $MirrorHead/CrystalPlate
@onready var guide_beam: MeshInstance3D = $MirrorHead/AimIndicator
@onready var status_light: OmniLight3D = $StatusLight
@onready var interact_zone: Area3D = $InteractZone

var current_step: int = 0
var is_aligned: bool = false


func _ready() -> void:
	current_step = posmod(initial_step, maxi(total_steps, 2))
	_apply_step_visuals(false)
	interact_zone.body_entered.connect(_on_body_entered)
	interact_zone.body_exited.connect(_on_body_exited)


func can_interact(_player: PlayerController) -> bool:
	return true


func get_interaction_prompt(_player: PlayerController) -> String:
	var state_tag := " (Aligned ✓)" if is_aligned else ""
	return "[E] Rotate %s%s" % [pedestal_name, state_tag]


func interact(player: PlayerController) -> void:
	if player == null:
		return
	var next_step := posmod(current_step + 1, maxi(total_steps, 2))
	if NetworkManager.is_multiplayer_active():
		_rpc_request_rotate.rpc_id(1, next_step)
	else:
		_apply_step(next_step)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_rotate(step_idx: int) -> void:
	if not multiplayer.is_server():
		return
	_rpc_confirm_rotate.rpc(step_idx)


@rpc("authority", "call_local", "reliable")
func _rpc_confirm_rotate(step_idx: int) -> void:
	_apply_step(step_idx)


func _apply_step(step_idx: int) -> void:
	current_step = posmod(step_idx, maxi(total_steps, 2))
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_switch"):
		audio.play_switch()
	_apply_step_visuals(true)
	rotated.emit(self)


func is_correctly_aimed() -> bool:
	return current_step == posmod(expected_step, maxi(total_steps, 2))


func set_beam_lit(lit: bool) -> void:
	is_aligned = lit and is_correctly_aimed()
	status_light.light_energy = 2.4 if lit else 0.7
	status_light.light_color = Color(0.32, 0.96, 0.88, 1) if is_aligned else Color(0.45, 0.72, 0.95, 1)
	guide_beam.visible = lit


func _apply_step_visuals(animated: bool) -> void:
	var target_yaw := float(current_step) * (TAU / float(maxi(total_steps, 2)))
	if animated:
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_BACK)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(mirror_head, "rotation:y", target_yaw, 0.24)
	else:
		mirror_head.rotation.y = target_yaw


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		body.register_interactable(self)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		body.unregister_interactable(self)
