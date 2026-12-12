extends Node3D
## Reusable discoverable/collectible ancient symbol, glowing crystal, or realm relic synced in SP and MP.

signal symbol_discovered(symbol_name: String)

@export var symbol_name: String = "Ancient Forest Symbol"
@export var glow_color: Color = Color(0.28, 0.94, 0.84, 1.0)
@export var auto_collect_on_touch: bool = false

@onready var glyph_mesh: MeshInstance3D = $GlyphMesh
@onready var glow_light: OmniLight3D = $GlowLight
@onready var interact_zone: Area3D = $InteractZone

var _discovered: bool = false
var _elapsed: float = 0.0
var _base_y: float = 0.0


func _ready() -> void:
	_base_y = glyph_mesh.position.y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = glow_color
	mat.emission_enabled = true
	mat.emission = glow_color
	mat.emission_energy_multiplier = 2.6
	glyph_mesh.material_override = mat
	glow_light.light_color = glow_color

	interact_zone.body_entered.connect(_on_body_entered)
	interact_zone.body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	if _discovered:
		return
	_elapsed += delta
	glyph_mesh.rotate_y(1.3 * delta)
	glyph_mesh.position.y = _base_y + sin(_elapsed * 2.3) * 0.14
	glow_light.light_energy = 1.6 + sin(_elapsed * 3.0) * 0.35


func can_interact(_player: PlayerController) -> bool:
	return not _discovered and not auto_collect_on_touch


func get_interaction_prompt(_player: PlayerController) -> String:
	return "[E] Inspect %s" % symbol_name


func interact(player: PlayerController) -> void:
	if _discovered or player == null:
		return
	_trigger_discover()


func _on_body_entered(body: Node3D) -> void:
	if _discovered or not (body is PlayerController):
		return
	if auto_collect_on_touch:
		if (body as PlayerController).is_local_player():
			_trigger_discover()
	else:
		body.register_interactable(self)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		body.unregister_interactable(self)


func _trigger_discover() -> void:
	if NetworkManager.is_multiplayer_active():
		_rpc_request_discover.rpc_id(1)
	else:
		_apply_discover()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_discover() -> void:
	if not multiplayer.is_server() or _discovered:
		return
	_rpc_confirm_discover.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_confirm_discover() -> void:
	if _discovered:
		return
	_apply_discover()


func _apply_discover() -> void:
	_discovered = true
	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerController:
			p.unregister_interactable(self)

	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_key"):
		audio.play_key()

	symbol_discovered.emit(symbol_name)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(glyph_mesh, "position:y", _base_y + 0.9, 0.28)
	tw.parallel().tween_property(glyph_mesh, "scale", Vector3.ZERO, 0.28)
	tw.parallel().tween_property(glow_light, "light_energy", 0.0, 0.28)
	tw.tween_callback(queue_free)
