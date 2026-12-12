extends Node3D
## Grand altar & royal treasure coffer holding a Main Level's final treasure relic, synced in multiplayer.

signal treasure_claimed

@export var treasure_name: String = "Emerald Compass"

@onready var lid_pivot: Node3D = $LidPivot
@onready var chest_base: MeshInstance3D = $ChestBase
@onready var relic_visual: Node3D = $RelicVisual
@onready var relic_light: OmniLight3D = $RelicLight
@onready var particles: GPUParticles3D = $SparkleParticles
@onready var interact_zone: Area3D = $InteractZone

var _elapsed: float = 0.0
var _base_y: float = 0.0
var _claimed: bool = false
var is_locked: bool = false
var lock_reason: String = "Defeat the Guardian and complete all challenges first!"


func _ready() -> void:
	_base_y = relic_visual.position.y
	interact_zone.body_entered.connect(_on_body_entered)
	interact_zone.body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	if _claimed:
		return
	_elapsed += delta
	relic_visual.rotate_y(1.0 * delta)
	relic_visual.position.y = _base_y + sin(_elapsed * 2.0) * 0.14
	relic_light.light_energy = (1.1 if is_locked else 2.6) + sin(_elapsed * 2.6) * 0.45
	relic_light.light_color = Color(0.95, 0.38, 0.25, 1) if is_locked else Color(0.98, 0.82, 0.34, 1)


## Locks or unseals the Main Treasure pedestal until vault challenges/guardian are cleared.
func set_locked(locked: bool, reason: String = "") -> void:
	is_locked = locked
	if not reason.is_empty():
		lock_reason = reason


## Returns true if the main treasure has not yet been claimed.
func can_interact(_player: PlayerController) -> bool:
	return not _claimed


## Returns the prompt string for claiming the main treasure.
func get_interaction_prompt(_player: PlayerController) -> String:
	if is_locked:
		return "[Sealed] %s" % lock_reason
	return "[E] Open & Claim Main Treasure: %s" % treasure_name


## Requests claiming the main treasure (Host-authoritative in multiplayer).
func interact(player: PlayerController) -> void:
	if _claimed or player == null:
		return
	if is_locked:
		var hud := get_tree().root.find_child("GameplayHUD", true, false)
		if hud != null and hud.has_method("show_toast"):
			hud.show_toast(lock_reason)
		return
	if NetworkManager.is_multiplayer_active():
		_rpc_request_claim.rpc_id(1)
	else:
		_apply_claim()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_claim() -> void:
	if not multiplayer.is_server() or _claimed:
		return
	_rpc_confirm_claim.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_confirm_claim() -> void:
	if _claimed:
		return
	_apply_claim()


func _apply_claim() -> void:
	_claimed = true
	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerController:
			p.unregister_interactable(self)

	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_chest_open"):
		audio.play_chest_open()

	particles.restart()
	particles.emitting = true
	relic_light.light_color = Color(1.0, 0.88, 0.42, 1.0)

	# Stage 1: Cinematic coffer lid swing + radiant relic ascent
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(chest_base, "scale", Vector3(1.08, 0.90, 1.08), 0.10)
	tween.tween_property(chest_base, "scale", Vector3.ONE, 0.18)
	tween.parallel().tween_property(lid_pivot, "rotation_degrees:x", -115.0, 0.55)
	tween.parallel().tween_property(relic_light, "light_energy", 6.2, 0.55)
	tween.parallel().tween_property(relic_visual, "position:y", _base_y + 1.25, 0.65)
	tween.parallel().tween_property(relic_visual, "scale", Vector3(1.18, 1.18, 1.18), 0.65)
	tween.parallel().tween_property(relic_visual, "rotation:y", relic_visual.rotation.y + TAU * 1.2, 0.75)

	# Stage 2: Climax flare + vanish into hero's inventory, then show Level Completed
	tween.tween_interval(0.28)
	tween.tween_callback(func() -> void:
		if audio != null and audio.has_method("play_victory"):
			audio.play_victory()
	)
	tween.tween_property(relic_visual, "rotation:y", relic_visual.rotation.y + TAU * 2.5, 0.45)
	tween.parallel().tween_property(relic_visual, "position:y", _base_y + 2.0, 0.45)
	tween.parallel().tween_property(relic_visual, "scale", Vector3.ZERO, 0.45)
	tween.parallel().tween_property(relic_light, "light_energy", 0.0, 0.45)
	tween.tween_callback(func() -> void:
		particles.emitting = false
		treasure_claimed.emit()
	)


func _on_body_entered(body: Node3D) -> void:
	if not _claimed and body is PlayerController:
		body.register_interactable(self)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		body.unregister_interactable(self)
