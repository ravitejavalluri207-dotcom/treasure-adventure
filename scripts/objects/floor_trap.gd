extends Node3D
## Timed floor spike trap with amber warning telegraph before erupting.

@export var trap_damage: int = 20
@export var cycle_interval: float = 2.6
@export var phase_offset: float = 0.0

@onready var spikes_root: Node3D = $SpikesRoot
@onready var plate_mesh: MeshInstance3D = $PlateMesh
@onready var damage_area: Area3D = $DamageArea

var _timer: float = 0.0
var _is_active: bool = false
var _bodies_inside: Array[PlayerController] = []
var _idle_mat: StandardMaterial3D
var _warn_mat: StandardMaterial3D
var _active_mat: StandardMaterial3D


func _ready() -> void:
	_timer = phase_offset
	_idle_mat = StandardMaterial3D.new()
	_idle_mat.albedo_color = Color(0.22, 0.22, 0.26, 1)
	_warn_mat = StandardMaterial3D.new()
	_warn_mat.albedo_color = Color(0.95, 0.62, 0.16, 1)
	_warn_mat.emission_enabled = true
	_warn_mat.emission = Color(0.95, 0.52, 0.1, 1)
	_warn_mat.emission_energy_multiplier = 2.0
	_active_mat = StandardMaterial3D.new()
	_active_mat.albedo_color = Color(0.92, 0.22, 0.2, 1)
	_active_mat.emission_enabled = true
	_active_mat.emission = Color(0.95, 0.18, 0.15, 1)
	_active_mat.emission_energy_multiplier = 2.5

	plate_mesh.material_override = _idle_mat
	spikes_root.position.y = -0.55
	damage_area.body_entered.connect(_on_body_entered)
	damage_area.body_exited.connect(_on_body_exited)


func _physics_process(delta: float) -> void:
	_timer = fmod(_timer + delta, maxf(cycle_interval, 1.2))
	var warn_start := cycle_interval * 0.45
	var active_start := cycle_interval * 0.68

	var next_active := _timer >= active_start
	if next_active != _is_active:
		_is_active = next_active
		if _is_active:
			_erupt_spikes()
		else:
			_retract_spikes()
	elif not _is_active:
		plate_mesh.material_override = _warn_mat if _timer >= warn_start else _idle_mat

	if _is_active:
		for p in _bodies_inside:
			if is_instance_valid(p) and p.is_alive() and p.is_local_player():
				p.request_damage(trap_damage, global_position)


func _erupt_spikes() -> void:
	plate_mesh.material_override = _active_mat
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_trap"):
		audio.play_trap()
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(spikes_root, "position:y", 0.0, 0.1)


func _retract_spikes() -> void:
	plate_mesh.material_override = _idle_mat
	var tw := create_tween()
	tw.tween_property(spikes_root, "position:y", -0.55, 0.22)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController and not _bodies_inside.has(body):
		_bodies_inside.append(body)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		_bodies_inside.erase(body)
