extends BaseStageController
## Main Level 1, Stage 1: Forest Entrance procedural semi-realistic ruins, broadleaf trees, boulders, and undergrowth.

const _Materials := preload("res://scripts/visuals/realistic_materials.gd")
const _MeshFactory := preload("res://scripts/visuals/realistic_mesh_factory.gd")

@onready var generated_props: Node3D = $GeneratedForestProps
@onready var grass_multimesh: MultiMeshInstance3D = $FoliageMultiMeshes/GrassMultiMesh
@onready var fern_multimesh: MultiMeshInstance3D = $FoliageMultiMeshes/FernMultiMesh
@onready var flower_multimesh: MultiMeshInstance3D = $FoliageMultiMeshes/FlowerMultiMesh

var _path_points: Array[Vector2] = [
	Vector2(0.0, 23.0),
	Vector2(-0.6, 17.0),
	Vector2(-2.2, 10.5),
	Vector2(-1.4, 3.5),
	Vector2(1.4, -3.5),
	Vector2(2.0, -10.5),
	Vector2(0.6, -17.5),
	Vector2(0.0, -25.0),
]


func _on_stage_ready() -> void:
	level_id = "level_1"
	stage_id = "level_1_stage_1"
	stage_title = "FOREST ENTRANCE"
	objective_text = "Explore the ruins, discover 3 Hidden Ancient Symbols, avoid traps, and open the Forest Gate."
	next_stage_id = "level_1_stage_2"
	music_track = "gameplay"
	_populate_forest_and_foliage()

	var symbols: Array[Node] = []
	_collect_hidden_symbols(self, symbols)
	if not symbols.is_empty():
		register_objective("symbols", "Ancient Symbols", symbols.size())
		for sym in symbols:
			sym.symbol_discovered.connect(func(sym_name: String) -> void:
				hud.show_toast("Discovered %s!" % sym_name)
				advance_objective("symbols", 1)
			)


func _collect_hidden_symbols(root_node: Node, out_list: Array[Node]) -> void:
	for child in root_node.get_children():
		if child.has_signal("symbol_discovered"):
			out_list.append(child)
		if child.get_child_count() > 0:
			_collect_hidden_symbols(child, out_list)


func _populate_forest_and_foliage() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261211

	var trunk_mat := _Materials.get_bark_material("forest_bark", Color(0.20, 0.145, 0.105, 1.0))
	var canopy_deep := _Materials.get_foliage_material("forest_canopy_deep", Color(0.10, 0.25, 0.16, 1.0))
	var canopy_mid := _Materials.get_foliage_material("forest_canopy_mid", Color(0.15, 0.34, 0.20, 1.0))
	var canopy_sun := _Materials.get_foliage_material("forest_canopy_sun", Color(0.21, 0.42, 0.22, 1.0))
	var slate_stone := _Materials.get_stone_material("forest_slate_stone", Color(0.27, 0.34, 0.36, 1.0), Color(0.15, 0.26, 0.19, 1.0), 0.88, 0.35, 5.5)
	var cliff_stone := _Materials.get_stone_material("forest_cliff_stone", Color(0.20, 0.26, 0.28, 1.0), Color(0.13, 0.24, 0.18, 1.0), 0.92, 0.24, 6.2)
	var vine_mat := _Materials.get_foliage_material("forest_vines", Color(0.12, 0.28, 0.16, 1.0))

	var trunk_mesh := _MeshFactory.get_gnarled_trunk_mesh("forest_trunk_a", 4.4, 0.44, 0.19, trunk_mat, 0.22)
	var trunk_mesh_b := _MeshFactory.get_gnarled_trunk_mesh("forest_trunk_b", 5.1, 0.48, 0.21, trunk_mat, -0.26)
	var canopy_a := _MeshFactory.get_canopy_cluster_mesh("forest_canopy_a", 2.35, canopy_deep, 11)
	var canopy_b := _MeshFactory.get_canopy_cluster_mesh("forest_canopy_b", 1.95, canopy_mid, 29)
	var canopy_c := _MeshFactory.get_canopy_cluster_mesh("forest_canopy_c", 1.60, canopy_sun, 47)

	var boulder_a := _MeshFactory.get_craggy_boulder_mesh("forest_boulder_a", 1.15, cliff_stone, 71, 0.78)
	var boulder_b := _MeshFactory.get_craggy_boulder_mesh("forest_boulder_b", 1.35, slate_stone, 113, 0.84)

	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.44
	trunk_shape.height = 3.2

	# Curved ancient stone monolith wing-walls & cliff boulders framing the ruin vista (Image 1 aesthetic)
	_spawn_curved_ruin_monoliths(slate_stone, cliff_stone, vine_mat)
	_spawn_path_curb_stones(slate_stone, rng)

	var tree_count := 0
	var attempts := 0
	while tree_count < 42 and attempts < 260:
		attempts += 1
		var x := rng.randf_range(-22.0, 22.0)
		var z := rng.randf_range(-31.0, 27.5)
		if _is_near_pathway_or_landmark(x, z, 3.8):
			continue
		var scale_factor := rng.randf_range(0.90, 1.48)
		_spawn_broadleaf_tree(
			Vector3(x, 0.0, z),
			scale_factor,
			rng.randf_range(0.0, TAU),
			trunk_mesh if (tree_count % 2 == 0) else trunk_mesh_b,
			canopy_a,
			canopy_b,
			canopy_c,
			vine_mat,
			trunk_shape,
			rng
		)
		tree_count += 1

	var backdrop_spots: Array[Vector2] = [
		Vector2(-12.0, -37.0), Vector2(-6.5, -39.0), Vector2(0.0, -41.0),
		Vector2(6.5, -39.0), Vector2(12.5, -37.0), Vector2(-18.0, -35.0),
		Vector2(18.0, -35.0), Vector2(-9.5, -45.0), Vector2(9.5, -45.0),
		Vector2(-3.0, -47.0), Vector2(3.5, -46.0),
		Vector2(-10.0, 31.5), Vector2(10.0, 31.5), Vector2(-4.5, 34.0), Vector2(4.5, 34.0),
	]
	for idx in backdrop_spots.size():
		var spot: Vector2 = backdrop_spots[idx]
		_spawn_broadleaf_tree(
			Vector3(spot.x, 0.0, spot.y),
			rng.randf_range(1.25, 1.75),
			rng.randf_range(0.0, TAU),
			trunk_mesh if (idx % 2 == 0) else trunk_mesh_b,
			canopy_a,
			canopy_b,
			canopy_c,
			vine_mat,
			trunk_shape,
			rng
		)

	var rock_count := 0
	attempts = 0
	while rock_count < 28 and attempts < 200:
		attempts += 1
		var x := rng.randf_range(-20.5, 20.5)
		var z := rng.randf_range(-29.0, 26.0)
		if _is_near_pathway_or_landmark(x, z, 2.8):
			continue
		var s := Vector3(rng.randf_range(0.75, 1.65), rng.randf_range(0.60, 1.25), rng.randf_range(0.75, 1.55))
		_spawn_rock(Vector3(x, s.y * 0.25, z), s, rng.randf_range(0.0, TAU), boulder_a if (rock_count % 2 == 0) else boulder_b)
		rock_count += 1

	_populate_multimesh_foliage(rng, slate_stone)


func _spawn_curved_ruin_monoliths(slate_mat: Material, cliff_mat: Material, vine_mat: Material) -> void:
	var wing_mesh := _MeshFactory.get_curved_monolith_mesh("forest_ruin_wing", 6.2, 2.35, 1.55, 2.35, slate_mat)
	var arch_tall := _MeshFactory.get_curved_monolith_mesh("forest_ruin_arch_tall", 8.2, 2.8, 1.85, 2.6, cliff_mat)
	var cliff_big := _MeshFactory.get_craggy_boulder_mesh("forest_cliff_big", 3.2, cliff_mat, 211, 0.92)

	# Sweeping stone monolith wings framing the entry vista & sanctuary approach (like Image 1)
	var wing_pairs := [
		{"pos": Vector3(-5.2, 0.0, 15.5), "rot": 0.12, "mesh": wing_mesh, "scale": Vector3(1.0, 0.95, 1.0)},
		{"pos": Vector3(3.6, 0.0, 15.5), "rot": PI - 0.12, "mesh": wing_mesh, "scale": Vector3(1.0, 0.95, 1.0)},
		{"pos": Vector3(-6.0, 0.0, -14.2), "rot": 0.08, "mesh": arch_tall, "scale": Vector3(0.95, 0.92, 0.95)},
		{"pos": Vector3(8.5, 0.0, -14.2), "rot": PI - 0.08, "mesh": arch_tall, "scale": Vector3(0.95, 0.92, 0.95)},
	]
	for entry in wing_pairs:
		var m := MeshInstance3D.new()
		m.mesh = entry["mesh"]
		m.position = entry["pos"]
		m.rotation.y = entry["rot"]
		m.scale = entry["scale"]
		generated_props.add_child(m)

		# Hanging jungle vines draped over monolith edge
		var vine_cyl := CylinderMesh.new()
		vine_cyl.top_radius = 0.05
		vine_cyl.bottom_radius = 0.025
		vine_cyl.height = 3.4
		vine_cyl.radial_segments = 6
		vine_cyl.material = vine_mat
		var vine := MeshInstance3D.new()
		vine.mesh = vine_cyl
		vine.position = entry["pos"] + Vector3(0.4 if entry["pos"].x < 0.0 else -0.4, 3.1, 0.6)
		vine.rotation = Vector3(0.08, 0.0, 0.06)
		generated_props.add_child(vine)

	# Massive mossy cliffside stone formations along perimeter flanks
	var cliff_spots := [
		{"pos": Vector3(-13.5, 1.2, 18.0), "scale": Vector3(1.3, 1.25, 1.4), "rot": 0.4},
		{"pos": Vector3(13.2, 1.3, 17.5), "scale": Vector3(1.4, 1.3, 1.2), "rot": -0.6},
		{"pos": Vector3(-15.5, 1.4, -10.5), "scale": Vector3(1.5, 1.4, 1.5), "rot": 1.2},
		{"pos": Vector3(16.0, 1.4, -11.5), "scale": Vector3(1.45, 1.35, 1.5), "rot": -1.1},
	]
	for cs in cliff_spots:
		var cm := MeshInstance3D.new()
		cm.mesh = cliff_big
		cm.position = cs["pos"]
		cm.scale = cs["scale"]
		cm.rotation.y = cs["rot"]
		generated_props.add_child(cm)


func _spawn_path_curb_stones(slate_mat: Material, rng: RandomNumberGenerator) -> void:
	var curb_mesh := BoxMesh.new()
	curb_mesh.size = Vector3(0.42, 0.16, 1.65)
	curb_mesh.material = slate_mat

	for i in range(_path_points.size() - 1):
		var a := _path_points[i]
		var b := _path_points[i + 1]
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var yaw := atan2(-dir.x, -dir.y)
		for step in 2:
			var t := 0.25 + 0.5 * float(step)
			var mid := a.lerp(b, t)
			for side_sign: float in [-1.0, 1.0]:
				var c_pos := mid + perp * (side_sign * 1.68)
				var curb := MeshInstance3D.new()
				curb.mesh = curb_mesh
				curb.position = Vector3(c_pos.x, 0.06, c_pos.y)
				curb.rotation.y = yaw + rng.randf_range(-0.06, 0.06)
				curb.scale = Vector3(rng.randf_range(0.9, 1.15), rng.randf_range(0.8, 1.25), rng.randf_range(0.85, 1.15))
				generated_props.add_child(curb)


func _spawn_broadleaf_tree(
	pos: Vector3,
	scale_factor: float,
	rot_y: float,
	trunk_mesh: Mesh,
	canopy_a: Mesh,
	canopy_b: Mesh,
	canopy_c: Mesh,
	vine_mat: Material,
	trunk_shape: Shape3D,
	rng: RandomNumberGenerator
) -> void:
	var tree_body := StaticBody3D.new()
	tree_body.position = pos
	tree_body.rotation.y = rot_y
	tree_body.scale = Vector3.ONE * scale_factor

	var col := CollisionShape3D.new()
	col.shape = trunk_shape
	col.position = Vector3(0.0, 1.6, 0.0)
	tree_body.add_child(col)

	var trunk := MeshInstance3D.new()
	trunk.mesh = trunk_mesh
	trunk.position = Vector3(0.0, 0.0, 0.0)
	tree_body.add_child(trunk)

	# Multi-cluster broadleaf canopy crown (organic asymmetric tree silhouette)
	var cluster_offsets := [
		{"pos": Vector3(0.0, 4.9, 0.0), "mesh": canopy_a, "scl": Vector3(1.15, 0.88, 1.15)},
		{"pos": Vector3(-1.35, 4.2, 0.65), "mesh": canopy_b, "scl": Vector3(1.05, 0.85, 1.0)},
		{"pos": Vector3(1.30, 4.35, -0.55), "mesh": canopy_b, "scl": Vector3(1.0, 0.90, 1.05)},
		{"pos": Vector3(0.35, 5.65, 0.55), "mesh": canopy_c, "scl": Vector3(1.1, 0.85, 1.0)},
		{"pos": Vector3(-0.65, 5.25, -1.05), "mesh": canopy_c, "scl": Vector3(0.95, 0.82, 0.95)},
	]
	for cl in cluster_offsets:
		var cm := MeshInstance3D.new()
		cm.mesh = cl["mesh"]
		cm.position = cl["pos"]
		cm.scale = cl["scl"]
		cm.rotation.y = rng.randf_range(0.0, TAU)
		tree_body.add_child(cm)

	# Occasional hanging vine from canopy
	if rng.randf() < 0.45:
		var vmesh := CylinderMesh.new()
		vmesh.top_radius = 0.035
		vmesh.bottom_radius = 0.015
		vmesh.height = 2.6
		vmesh.radial_segments = 5
		vmesh.material = vine_mat
		var vine := MeshInstance3D.new()
		vine.mesh = vmesh
		vine.position = Vector3(rng.randf_range(-1.1, 1.1), 2.8, rng.randf_range(-1.1, 1.1))
		tree_body.add_child(vine)

	generated_props.add_child(tree_body)


func _spawn_rock(pos: Vector3, rock_scale: Vector3, rot_y: float, rock_mesh: Mesh) -> void:
	var rock_body := StaticBody3D.new()
	rock_body.position = pos
	rock_body.rotation.y = rot_y

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.45 * rock_scale.x, 1.15 * rock_scale.y, 1.45 * rock_scale.z)
	col.shape = box
	rock_body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = rock_mesh
	mesh_inst.scale = rock_scale
	rock_body.add_child(mesh_inst)

	generated_props.add_child(rock_body)


func _populate_multimesh_foliage(rng: RandomNumberGenerator, slate_mat: Material) -> void:
	# Lush 5-blade arched grass tufts along stone borders & undergrowth (matching Image 1)
	var grass_mm := MultiMesh.new()
	grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	grass_mm.instance_count = 720

	var grass_mat := ShaderMaterial.new()
	grass_mat.shader = StageAtmosphere.FOLIAGE_SHADER
	grass_mat.set_shader_parameter("albedo_color", Color(0.11, 0.28, 0.14, 1))
	grass_mat.set_shader_parameter("tip_color", Color(0.22, 0.46, 0.21, 1))
	grass_mat.set_shader_parameter("roughness", 0.78)
	grass_mat.set_shader_parameter("sway_strength", 0.08)
	grass_mat.set_shader_parameter("sway_speed", 1.7)

	var tuft_mesh := _MeshFactory.get_grass_tuft_mesh("forest_grass_tuft", 0.52, 0.28, grass_mat)
	grass_mm.mesh = tuft_mesh

	var placed := 0
	var attempts := 0
	while placed < grass_mm.instance_count and attempts < 2200:
		attempts += 1
		var x := rng.randf_range(-21.0, 21.0)
		var z := rng.randf_range(-31.0, 27.0)
		if _is_near_pathway_or_landmark(x, z, 1.55):
			continue
		var t := Transform3D(
			Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(
				rng.randf_range(0.85, 1.45),
				rng.randf_range(0.75, 1.40),
				rng.randf_range(0.85, 1.45)
			)),
			Vector3(x, 0.0, z)
		)
		grass_mm.set_instance_transform(placed, t)
		placed += 1
	grass_mm.visible_instance_count = placed
	grass_multimesh.multimesh = grass_mm

	# Tall fern / bush tufts
	var fern_mm := MultiMesh.new()
	fern_mm.transform_format = MultiMesh.TRANSFORM_3D
	fern_mm.instance_count = 160

	var fern_mat := ShaderMaterial.new()
	fern_mat.shader = StageAtmosphere.FOLIAGE_SHADER
	fern_mat.set_shader_parameter("albedo_color", Color(0.09, 0.24, 0.14, 1))
	fern_mat.set_shader_parameter("tip_color", Color(0.18, 0.39, 0.22, 1))
	fern_mat.set_shader_parameter("roughness", 0.82)
	fern_mat.set_shader_parameter("sway_strength", 0.06)
	fern_mat.set_shader_parameter("sway_speed", 1.35)

	var fern_mesh := _MeshFactory.get_grass_tuft_mesh("forest_fern_tuft", 0.82, 0.55, fern_mat)
	fern_mm.mesh = fern_mesh

	placed = 0
	attempts = 0
	while placed < fern_mm.instance_count and attempts < 700:
		attempts += 1
		var x := rng.randf_range(-21.0, 21.0)
		var z := rng.randf_range(-30.0, 26.5)
		if _is_near_pathway_or_landmark(x, z, 2.2):
			continue
		var s := rng.randf_range(0.85, 1.55)
		var t := Transform3D(
			Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * 0.9, s)),
			Vector3(x, 0.0, z)
		)
		fern_mm.set_instance_transform(placed, t)
		placed += 1
	fern_mm.visible_instance_count = placed
	fern_multimesh.multimesh = fern_mm

	# Scattered broken stone shards along path borders (matching Image 1's broken flagstones)
	var shard_mm := MultiMesh.new()
	shard_mm.transform_format = MultiMesh.TRANSFORM_3D
	shard_mm.instance_count = 110
	var shard_mesh := _MeshFactory.get_craggy_boulder_mesh("forest_path_shard", 0.24, slate_mat, 307, 0.38)
	shard_mm.mesh = shard_mesh

	placed = 0
	attempts = 0
	while placed < shard_mm.instance_count and attempts < 600:
		attempts += 1
		var x := rng.randf_range(-16.0, 16.0)
		var z := rng.randf_range(-27.0, 25.0)
		if _is_near_pathway_or_landmark(x, z, 1.35):
			continue
		var s := rng.randf_range(0.75, 1.6)
		var t := Transform3D(
			Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * 0.55, s * 0.85)),
			Vector3(x, 0.04, z)
		)
		shard_mm.set_instance_transform(placed, t)
		placed += 1
	shard_mm.visible_instance_count = placed
	flower_multimesh.multimesh = shard_mm


func _is_near_pathway_or_landmark(x: float, z: float, clearance: float) -> bool:
	var p := Vector2(x, z)
	if p.distance_to(Vector2(0.0, 24.5)) < 6.2:
		return true
	if p.distance_to(Vector2(0.0, -27.5)) < 6.5:
		return true
	if p.distance_to(Vector2(-6.2, 4.5)) < 5.2:
		return true
	if p.distance_to(Vector2(-3.8, -0.5)) < 3.0 or p.distance_to(Vector2(4.8, -0.5)) < 3.0:
		return true
	if absf(z - (-4.5)) < 3.2 or absf(z - (-21.5)) < 3.2:
		return true
	if p.distance_to(Vector2(2.0, -13.0)) < 7.0:
		return true

	for i in range(_path_points.size() - 1):
		var a := _path_points[i]
		var b := _path_points[i + 1]
		var closest := Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.distance_to(closest) < clearance:
			return true
	return false
