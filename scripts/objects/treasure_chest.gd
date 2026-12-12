extends Node3D
## Interactive treasure chest synchronized across Single Player and Multiplayer.

signal opened(summary_text: String)

@export var chest_name: String = "Treasure Chest"
@export var coin_reward: int = 5
@export var key_reward_id: String = ""
@export var key_reward_name: String = ""
@export var heal_amount: int = 0

@onready var lid_pivot: Node3D = $LidPivot
@onready var glow_light: OmniLight3D = $GlowLight
@onready var burst_particles: GPUParticles3D = $BurstParticles
@onready var interact_zone: Area3D = $InteractZone

var _is_open: bool = false


func _ready() -> void:
	glow_light.light_energy = 0.0
	interact_zone.body_entered.connect(_on_body_entered)
	interact_zone.body_exited.connect(_on_body_exited)


## Returns true if the chest has not yet been opened.
func can_interact(_player: PlayerController) -> bool:
	return not _is_open


## Returns the HUD prompt string shown when the player is near this chest.
func get_interaction_prompt(_player: PlayerController) -> String:
	return "[E] Open %s" % chest_name


## Requests opening the chest (via Host authority in multiplayer).
func interact(player: PlayerController) -> void:
	if _is_open or player == null:
		return
	if NetworkManager.is_multiplayer_active():
		_rpc_request_open.rpc_id(1)
	else:
		_apply_open()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_open() -> void:
	if not multiplayer.is_server() or _is_open:
		return
	_rpc_confirm_open.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_confirm_open() -> void:
	if _is_open:
		return
	_apply_open()


func _apply_open() -> void:
	_is_open = true
	var rewards: Array[String] = []
	if coin_reward > 0:
		rewards.append("%d Gold Coins" % coin_reward)
	if not key_reward_id.is_empty():
		rewards.append(key_reward_id if key_reward_name.is_empty() else key_reward_name)
	if heal_amount > 0:
		rewards.append("+%d HP" % heal_amount)

	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerController:
			p.unregister_interactable(self)
			if coin_reward > 0:
				p.add_coins(coin_reward)
			if not key_reward_id.is_empty():
				p.add_key(key_reward_id, key_reward_id if key_reward_name.is_empty() else key_reward_name)
			if heal_amount > 0:
				p.heal(heal_amount)

	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_chest_open"):
		audio.play_chest_open()

	burst_particles.restart()
	burst_particles.emitting = true

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(lid_pivot, "rotation_degrees:x", -108.0, 0.44)
	tween.parallel().tween_property(glow_light, "light_energy", 2.6, 0.35)

	var summary := "Opened %s: Found %s!" % [chest_name, ", ".join(rewards) if not rewards.is_empty() else "Ancient Dust"]
	opened.emit(summary)


func _on_body_entered(body: Node3D) -> void:
	if not _is_open and body is PlayerController:
		body.register_interactable(self)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		body.unregister_interactable(self)
