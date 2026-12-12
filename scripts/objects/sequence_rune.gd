extends Node3D
## Interactive rune pillar participating in an ordered Sequence Puzzle.

signal rune_pressed(rune_node: Node)

@export var rune_name: String = "Sun Rune"
@export var order_index: int = 0
@export var idle_color: Color = Color(0.95, 0.72, 0.25, 1.0)

@onready var orb_mesh: MeshInstance3D = $OrbMesh
@onready var rune_light: OmniLight3D = $RuneLight
@onready var interact_zone: Area3D = $InteractZone

var is_lit: bool = false


func _ready() -> void:
	set_lit(false)
	interact_zone.body_entered.connect(_on_body_entered)
	interact_zone.body_exited.connect(_on_body_exited)


func can_interact(_player: PlayerController) -> bool:
	return not is_lit


func get_interaction_prompt(_player: PlayerController) -> String:
	return "[E] Channel %s" % rune_name


func interact(player: PlayerController) -> void:
	if is_lit or player == null:
		return
	rune_pressed.emit(self)


func set_lit(lit: bool) -> void:
	is_lit = lit
	var mat := StandardMaterial3D.new()
	if lit:
		mat.albedo_color = Color(0.32, 0.96, 0.86, 1)
		mat.emission_enabled = true
		mat.emission = Color(0.24, 0.94, 0.84, 1)
		mat.emission_energy_multiplier = 3.2
		rune_light.light_color = Color(0.32, 0.96, 0.86, 1)
		rune_light.light_energy = 2.4
	else:
		mat.albedo_color = idle_color
		mat.emission_enabled = true
		mat.emission = idle_color
		mat.emission_energy_multiplier = 1.1
		rune_light.light_color = idle_color
		rune_light.light_energy = 0.8
	orb_mesh.material_override = mat


func flash_error() -> void:
	var err_mat := StandardMaterial3D.new()
	err_mat.albedo_color = Color(0.96, 0.24, 0.22, 1)
	err_mat.emission_enabled = true
	err_mat.emission = Color(0.95, 0.2, 0.18, 1)
	err_mat.emission_energy_multiplier = 3.0
	orb_mesh.material_override = err_mat
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(func() -> void: set_lit(false))


func _on_body_entered(body: Node3D) -> void:
	if not is_lit and body is PlayerController:
		body.register_interactable(self)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		body.unregister_interactable(self)
