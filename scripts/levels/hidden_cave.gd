extends BaseStageController
## Main Level 1, Stage 2: Hidden Cave subterranean crystal tunnels and light-reflection puzzle.

@onready var cave_props: Node3D = $CaveProps
@onready var light_puzzle: Node3D = get_node_or_null("GameplayObjects/LightPuzzleController") as Node3D


func _on_stage_ready() -> void:
	level_id = "level_1"
	stage_id = "level_1_stage_2"
	stage_title = "HIDDEN CAVE"
	objective_text = "Explore dark tunnels, collect 5 Glowing Crystals, and align the Light Reflection Puzzle."
	next_stage_id = "level_1_stage_3"
	music_track = "cavern"
	_spawn_cave_crystals_and_rocks()

	var crystals: Array[Node] = []
	_find_symbols(self, crystals)
	if not crystals.is_empty():
		register_objective("crystals", "Glowing Crystals", crystals.size())
		for c in crystals:
			c.symbol_discovered.connect(func(cname: String) -> void:
				hud.show_toast("Collected %s!" % cname)
				advance_objective("crystals", 1)
			)

	if light_puzzle != null and light_puzzle.has_signal("puzzle_solved"):
		register_objective("light_puzzle", "Light Reflection", 1)
		light_puzzle.puzzle_solved.connect(func(_msg: String) -> void:
			advance_objective("light_puzzle", 1)
		)


func _find_symbols(root_node: Node, out_list: Array[Node]) -> void:
	for child in root_node.get_children():
		if child.has_signal("symbol_discovered"):
			out_list.append(child)
		if child.get_child_count() > 0:
			_find_symbols(child, out_list)


func _spawn_cave_crystals_and_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260202

	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = Color(0.32, 0.88, 0.96, 1)
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.22, 0.78, 0.94, 1)
	crystal_mat.emission_energy_multiplier = 2.2

	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.14, 0.16, 0.22, 1)
	rock_mat.roughness = 0.95

	var crystal_mesh := CylinderMesh.new()
	crystal_mesh.top_radius = 0.0
	crystal_mesh.bottom_radius = 0.42
	crystal_mesh.height = 2.4
	crystal_mesh.radial_segments = 5
	crystal_mesh.material = crystal_mat

	var rock_mesh := CylinderMesh.new()
	rock_mesh.top_radius = 0.45
	rock_mesh.bottom_radius = 1.05
	rock_mesh.height = 2.8
	rock_mesh.radial_segments = 6
	rock_mesh.material = rock_mat

	var spots := [
		Vector2(-11.5, 16.0), Vector2(11.0, 15.0), Vector2(-12.5, 6.0), Vector2(12.0, 4.5),
		Vector2(-11.5, -6.5), Vector2(12.0, -7.5), Vector2(-10.5, -16.5), Vector2(10.5, -16.5),
	]
	for i in spots.size():
		var p: Vector2 = spots[i]
		var body := StaticBody3D.new()
		body.position = Vector3(p.x, 1.2, p.y)
		body.rotation.y = rng.randf_range(0.0, TAU)

		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.9
		cyl.height = 2.6
		col.shape = cyl
		body.add_child(col)

		var mesh_inst := MeshInstance3D.new()
		mesh_inst.mesh = crystal_mesh if (i % 2 == 0) else rock_mesh
		body.add_child(mesh_inst)
		cave_props.add_child(body)
