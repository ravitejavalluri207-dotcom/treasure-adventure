extends Node3D
## Sweeping razor-blade / pendulum trap moving smoothly back and forth across a corridor or bridge.

@export var move_offset := Vector3(5.0, 0.0, 0.0)
@export var cycle_speed: float = 1.6
@export var phase_offset: float = 0.0
@export var trap_damage: int = 25

@onready var hazard_body: Node3D = $HazardBody
@onready var blade_mesh: Node3D = $HazardBody/BladeVisual
@onready var damage_area: Area3D = $HazardBody/DamageArea

var _elapsed: float = 0.0
var _start_pos := Vector3.ZERO


func _ready() -> void:
	_elapsed = phase_offset
	_start_pos = hazard_body.position
	damage_area.body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_elapsed += delta * cycle_speed
	var t := (sin(_elapsed) + 1.0) * 0.5
	hazard_body.position = _start_pos.lerp(_start_pos + move_offset, t)
	if blade_mesh != null:
		blade_mesh.rotate_y(4.5 * delta)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		var p := body as PlayerController
		if p.is_local_player() and p.is_alive():
			p.request_damage(trap_damage, hazard_body.global_position)
