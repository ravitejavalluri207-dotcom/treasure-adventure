extends BaseStageController
## Main Level 1, Stage 3: Ancient Temple mechanisms, sequence puzzle, moving traps, and Ancient Guardian mini-boss.

@onready var temple_columns: Node3D = $TempleColumns
@onready var sequence_puzzle: Node3D = get_node_or_null("GameplayObjects/SequencePuzzleController") as Node3D
@onready var guardian: Node3D = get_node_or_null("GameplayObjects/AncientGuardian") as Node3D


func _on_stage_ready() -> void:
	level_id = "level_1"
	stage_id = "level_1_stage_3"
	stage_title = "ANCIENT TEMPLE"
	objective_text = "Activate both switches, solve Sun→Moon→Star sequence, avoid moving blades, and defeat the Ancient Guardian!"
	next_stage_id = "level_1_stage_4"
	music_track = "temple"
	_spawn_temple_colonnade()

	var switches: Array[Node] = []
	for sw_path: String in ["GameplayObjects/SunSwitch", "GameplayObjects/MoonSwitch"]:
		var sw := get_node_or_null(sw_path)
		if sw != null:
			switches.append(sw)
	if not switches.is_empty():
		register_objective("mechanisms", "Mechanisms", switches.size())
		for sw in switches:
			sw.activated.connect(func(_n: Node) -> void: advance_objective("mechanisms", 1))

	if sequence_puzzle != null and sequence_puzzle.has_signal("sequence_solved"):
		register_objective("sequence", "Rune Sequence", 1)
		sequence_puzzle.sequence_solved.connect(func(_m: String) -> void: advance_objective("sequence", 1))

	if guardian != null and guardian.has_signal("defeated"):
		register_objective("guardian", "Defeat Guardian", 1)
		guardian.defeated.connect(func(_nm: String) -> void: advance_objective("guardian", 1))


func _spawn_temple_colonnade() -> void:
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.38, 0.34, 0.28, 1)
	stone_mat.roughness = 0.88

	var pillar_mesh := CylinderMesh.new()
	pillar_mesh.top_radius = 0.45
	pillar_mesh.bottom_radius = 0.58
	pillar_mesh.height = 5.0
	pillar_mesh.radial_segments = 10
	pillar_mesh.material = stone_mat

	var pillar_shape := CylinderShape3D.new()
	pillar_shape.radius = 0.58
	pillar_shape.height = 5.0

	for z_pos: float in [16.0, 9.0, 1.0, -7.0, -15.0]:
		for x_pos: float in [-10.0, 10.0]:
			var body := StaticBody3D.new()
			body.position = Vector3(x_pos, 2.5, z_pos)

			var col := CollisionShape3D.new()
			col.shape = pillar_shape
			body.add_child(col)

			var mesh_inst := MeshInstance3D.new()
			mesh_inst.mesh = pillar_mesh
			body.add_child(mesh_inst)
			temple_columns.add_child(body)
