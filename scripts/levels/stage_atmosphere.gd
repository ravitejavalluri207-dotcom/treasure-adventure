class_name StageAtmosphere
extends RefCounted
## Runtime semi-realistic atmosphere, SSAO/volumetric fog, PBR surface enrichment, animated flora, water, and biome particles.

const FOLIAGE_SHADER := preload("res://resources/shaders/foliage_sway.gdshader")
const WATER_SHADER := preload("res://resources/shaders/water_surface.gdshader")
const _Materials := preload("res://scripts/visuals/realistic_materials.gd")
const _MeshFactory := preload("res://scripts/visuals/realistic_mesh_factory.gd")


## Enhances lighting, fog, PBR stone/ground textures, ambient biome particles, animated water basins, and perimeter scenery on any stage.
static func decorate_stage(stage_root: Node3D, level_id: String, stage_id: String, world_env: WorldEnvironment) -> void:
	if stage_root == null:
		return

	_refine_environment_and_lights(stage_root, level_id, stage_id, world_env)
	_enrich_scene_materials(stage_root, level_id)

	if stage_root.get_node_or_null("PolishAtmosphere") != null:
		return

	var container := Node3D.new()
	container.name = "PolishAtmosphere"
	stage_root.add_child(container)

	if not _has_existing_particles(stage_root):
		_spawn_biome_particles(container, level_id, stage_id)

	var is_treasure_vault := stage_id.ends_with("_stage_4")
	var is_indoor_cave := stage_id.ends_with("_stage_2") and level_id != "level_1"
	if not is_treasure_vault:
		_spawn_scenic_water_basins(container, level_id, is_indoor_cave)
		_spawn_perimeter_sway_flora(container, level_id, is_indoor_cave)
		_spawn_horizon_silhouettes(container, level_id, is_indoor_cave)


## Updates shadow blur, SSAO, volumetric fog, glow, and ambient particle density to match Graphics Quality (0=Low, 1=Medium, 2=High).
static func apply_quality(stage_root: Node3D, world_env: WorldEnvironment, quality_index: int) -> void:
	if stage_root == null:
		return

	var shadow_blur := 0.6 if quality_index == 0 else (1.3 if quality_index == 1 else 2.0)
	var lights: Array[Node] = []
	_collect_by_type(stage_root, "DirectionalLight3D", lights)
	for node in lights:
		var dl := node as DirectionalLight3D
		if dl != null:
			dl.shadow_blur = shadow_blur
			dl.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if quality_index == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS

	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.glow_enabled = quality_index >= 1
		env.fog_enabled = quality_index >= 1 or env.fog_density > 0.02
		env.ssao_enabled = quality_index >= 1
		env.volumetric_fog_enabled = quality_index >= 2

	var particle_nodes: Array[Node] = []
	_collect_by_type(stage_root, "GPUParticles3D", particle_nodes)
	for node in particle_nodes:
		var gpu := node as GPUParticles3D
		if gpu != null and gpu.is_inside_tree():
			if quality_index <= 0:
				gpu.amount_ratio = 0.25
			elif quality_index == 1:
				gpu.amount_ratio = 0.65
			else:
				gpu.amount_ratio = 1.0


static func _refine_environment_and_lights(stage_root: Node3D, level_id: String, stage_id: String, world_env: WorldEnvironment) -> void:
	var lights: Array[Node] = []
	_collect_by_type(stage_root, "DirectionalLight3D", lights)
	for node in lights:
		var dl := node as DirectionalLight3D
		if dl != null:
			dl.shadow_bias = 0.025
			dl.shadow_normal_bias = 1.1
			dl.directional_shadow_blend_splits = true
			dl.directional_shadow_max_distance = 68.0

	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.06
		env.ssao_enabled = true
		env.ssao_radius = 1.2
		env.ssao_intensity = 1.45
		env.ssao_detail = 0.65
		env.glow_intensity = minf(env.glow_intensity, 0.52)
		env.glow_bloom = minf(env.glow_bloom, 0.14)
		env.fog_enabled = true
		if env.fog_density < 0.008:
			env.fog_density = 0.015 if not stage_id.ends_with("_stage_2") else 0.024
		env.fog_sky_affect = 0.55 if not stage_id.ends_with("_stage_2") else 0.72
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.016 if not stage_id.ends_with("_stage_2") else 0.024
		env.volumetric_fog_anisotropy = 0.55
		match level_id:
			"level_1":
				env.fog_light_color = Color(0.24, 0.39, 0.42, 1.0)
				env.volumetric_fog_albedo = Color(0.36, 0.54, 0.56, 1.0)
			"level_2":
				env.volumetric_fog_albedo = Color(0.34, 0.44, 0.52, 1.0)
			"level_3":
				env.volumetric_fog_albedo = Color(0.64, 0.52, 0.36, 1.0)
			"level_4":
				env.volumetric_fog_albedo = Color(0.56, 0.72, 0.84, 1.0)
			"level_5":
				env.fog_light_color = env.fog_light_color.lerp(Color(0.22, 0.14, 0.34, 1.0), 0.35)
				env.volumetric_fog_albedo = Color(0.28, 0.22, 0.38, 1.0)


## Upgrades flat untextured stone/ground materials on terrain & architecture with procedural PBR normal & noise maps.
static func _enrich_scene_materials(stage_root: Node3D, level_id: String) -> void:
	var stone_nrm := _Materials.get_noise_texture("world_stone_nrm", 0.07, 4, true, 4.8, 256, FastNoiseLite.TYPE_CELLULAR)
	var earth_nrm := _Materials.get_noise_texture("world_earth_nrm", 0.09, 4, true, 3.8, 256, FastNoiseLite.TYPE_SIMPLEX_SMOOTH)
	var moss_tint := Color(0.16, 0.26, 0.19, 1.0)
	if level_id == "level_3":
		moss_tint = Color(0.45, 0.36, 0.22, 1.0)
	elif level_id == "level_4":
		moss_tint = Color(0.42, 0.54, 0.62, 1.0)
	elif level_id == "level_5":
		moss_tint = Color(0.20, 0.16, 0.28, 1.0)

	var env_folders := ["Terrain", "Landmarks", "AncientPathway", "Architecture", "Ruins", "Environment"]
	for folder_name in env_folders:
		var folder := stage_root.get_node_or_null(folder_name)
		if folder == null:
			continue
		_enrich_node_materials_recursive(folder, stone_nrm, earth_nrm, moss_tint)


static func _enrich_node_materials_recursive(node: Node, stone_nrm: Texture2D, earth_nrm: Texture2D, moss_tint: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override is StandardMaterial3D:
			_apply_pbr_detail_to_mat(mi.material_override as StandardMaterial3D, mi.name, stone_nrm, earth_nrm, moss_tint)
		elif mi.mesh != null:
			for s_idx in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(s_idx) as StandardMaterial3D
				if sm != null:
					_apply_pbr_detail_to_mat(sm, mi.name, stone_nrm, earth_nrm, moss_tint)
	elif node is CSGPrimitive3D:
		var csg := node as CSGPrimitive3D
		var mat_prop: Variant = csg.get("material")
		if mat_prop is StandardMaterial3D:
			_apply_pbr_detail_to_mat(mat_prop as StandardMaterial3D, csg.name, stone_nrm, earth_nrm, moss_tint)

	for child in node.get_children():
		_enrich_node_materials_recursive(child, stone_nrm, earth_nrm, moss_tint)


static func _apply_pbr_detail_to_mat(mat: StandardMaterial3D, node_name: String, stone_nrm: Texture2D, earth_nrm: Texture2D, moss_tint: Color) -> void:
	if mat == null or mat.emission_enabled or mat.normal_enabled or mat.albedo_texture != null:
		return
	var lower := node_name.to_lower()
	var is_floor := lower.contains("floor") or lower.contains("ground") or lower.contains("terrain")
	mat.normal_enabled = true
	mat.normal_texture = earth_nrm if is_floor else stone_nrm
	mat.normal_scale = 0.72 if is_floor else 0.85
	mat.roughness = maxf(mat.roughness, 0.86)
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * (0.28 if is_floor else 0.36)
	if not is_floor:
		mat.albedo_color = mat.albedo_color.lerp(moss_tint, 0.14)


static func _has_existing_particles(stage_root: Node3D) -> bool:
	for child in stage_root.get_children():
		if child is GPUParticles3D:
			return true
	return false


static func _spawn_biome_particles(parent: Node3D, level_id: String, stage_id: String) -> void:
	var color := Color(0.84, 0.92, 0.72, 0.55)
	var gravity := Vector3(0.02, 0.08, 0.0)
	var particle_scale := 0.075
	var amount := 48

	match level_id:
		"level_2":
			color = Color(0.95, 0.84, 0.52, 0.62)
			gravity = Vector3(0.06, 0.12, 0.0)
		"level_3":
			color = Color(0.96, 0.78, 0.44, 0.58)
			gravity = Vector3(0.28, 0.05, 0.08)
		"level_4":
			color = Color(0.84, 0.96, 1.0, 0.75)
			gravity = Vector3(0.08, -0.45, 0.05)
			particle_scale = 0.10
			amount = 72
		"level_5":
			color = Color(0.76, 0.46, 0.94, 0.65)
			gravity = Vector3(0.0, 0.16, 0.0)

	if stage_id.ends_with("_stage_2"):
		gravity = Vector3(0.0, 0.14, 0.0)

	var p := GPUParticles3D.new()
	p.name = "BiomeAmbientParticles"
	p.amount = amount
	p.lifetime = 4.6
	p.preprocess = 1.8
	p.visibility_aabb = AABB(Vector3(-24, -2, -32), Vector3(48, 14, 64))

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(18.0, 3.8, 25.0)
	proc.gravity = gravity
	proc.initial_velocity_min = 0.10
	proc.initial_velocity_max = 0.42
	proc.scale_min = 0.65
	proc.scale_max = 1.25
	p.process_material = proc

	var quad := QuadMesh.new()
	quad.size = Vector2(particle_scale, particle_scale)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.35
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = mat
	p.draw_pass_1 = quad

	p.position = Vector3(0.0, 3.2, -2.0)
	parent.add_child(p)


static func _spawn_scenic_water_basins(parent: Node3D, level_id: String, is_cave: bool) -> void:
	if is_cave:
		return

	var water_mat := ShaderMaterial.new()
	water_mat.shader = WATER_SHADER
	match level_id:
		"level_1":
			water_mat.set_shader_parameter("shallow_color", Color(0.11, 0.34, 0.36, 0.88))
			water_mat.set_shader_parameter("deep_color", Color(0.04, 0.14, 0.20, 0.95))
		"level_2":
			water_mat.set_shader_parameter("shallow_color", Color(0.16, 0.42, 0.54, 0.88))
			water_mat.set_shader_parameter("deep_color", Color(0.05, 0.15, 0.28, 0.94))
		"level_3":
			water_mat.set_shader_parameter("shallow_color", Color(0.20, 0.58, 0.52, 0.88))
			water_mat.set_shader_parameter("deep_color", Color(0.07, 0.26, 0.28, 0.94))
		"level_4":
			water_mat.set_shader_parameter("shallow_color", Color(0.42, 0.78, 0.90, 0.84))
			water_mat.set_shader_parameter("deep_color", Color(0.12, 0.32, 0.50, 0.92))
			water_mat.set_shader_parameter("wave_speed", 0.55)
		"level_5":
			water_mat.set_shader_parameter("shallow_color", Color(0.36, 0.18, 0.56, 0.88))
			water_mat.set_shader_parameter("deep_color", Color(0.10, 0.05, 0.20, 0.95))
			water_mat.set_shader_parameter("foam_color", Color(0.76, 0.48, 0.92, 1.0))

	var plane := PlaneMesh.new()
	plane.size = Vector2(9.5, 22.0)
	plane.subdivide_width = 10
	plane.subdivide_depth = 18
	plane.material = water_mat

	var rim_mat := _Materials.get_stone_material("water_rim_slate", Color(0.22, 0.26, 0.28, 1.0))

	for x_side: float in [-21.5, 21.5]:
		var basin := Node3D.new()
		basin.position = Vector3(x_side, 0.08, -4.0)

		var water_mesh := MeshInstance3D.new()
		water_mesh.mesh = plane
		basin.add_child(water_mesh)

		var rim := MeshInstance3D.new()
		var rim_box := BoxMesh.new()
		rim_box.size = Vector3(10.3, 0.14, 22.8)
		rim_box.material = rim_mat
		rim.mesh = rim_box
		rim.position = Vector3(0.0, -0.06, 0.0)
		basin.add_child(rim)
		parent.add_child(basin)


static func _spawn_perimeter_sway_flora(parent: Node3D, level_id: String, is_cave: bool) -> void:
	if level_id == "level_1" and parent.get_parent().name == "ForestEntrance":
		return

	var flora_color := Color(0.14, 0.34, 0.18, 1.0)
	var tip_color := Color(0.24, 0.48, 0.22, 1.0)
	match level_id:
		"level_2":
			flora_color = Color(0.15, 0.34, 0.22, 1.0)
			tip_color = Color(0.26, 0.48, 0.28, 1.0)
		"level_3":
			flora_color = Color(0.44, 0.42, 0.20, 1.0)
			tip_color = Color(0.62, 0.56, 0.26, 1.0)
		"level_4":
			flora_color = Color(0.28, 0.50, 0.54, 1.0)
			tip_color = Color(0.44, 0.70, 0.76, 1.0)
		"level_5":
			flora_color = Color(0.24, 0.15, 0.34, 1.0)
			tip_color = Color(0.40, 0.24, 0.54, 1.0)
	if is_cave:
		flora_color = flora_color.lightened(0.12)

	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter("albedo_color", flora_color)
	mat.set_shader_parameter("tip_color", tip_color)
	mat.set_shader_parameter("sway_strength", 0.085)
	mat.set_shader_parameter("sway_speed", 1.8)

	var tuft_mesh := _MeshFactory.get_grass_tuft_mesh("perim_tuft_" + level_id, 0.82, 0.36, mat)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 140
	mm.mesh = tuft_mesh

	var rng := RandomNumberGenerator.new()
	rng.seed = level_id.hash() ^ 9173
	for i in mm.instance_count:
		var side := -1.0 if (i % 2 == 0) else 1.0
		var x := side * rng.randf_range(16.2, 24.5)
		var z := rng.randf_range(-26.0, 22.0)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(
			rng.randf_range(0.85, 1.45),
			rng.randf_range(0.75, 1.45),
			rng.randf_range(0.85, 1.45)
		))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(x, 0.0, z)))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "PerimeterSwayFlora"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


static func _spawn_horizon_silhouettes(parent: Node3D, level_id: String, is_cave: bool) -> void:
	if is_cave:
		return

	var spire_color := Color(0.13, 0.21, 0.24, 1.0)
	match level_id:
		"level_2":
			spire_color = Color(0.14, 0.18, 0.24, 1.0)
		"level_3":
			spire_color = Color(0.36, 0.25, 0.16, 1.0)
		"level_4":
			spire_color = Color(0.24, 0.36, 0.46, 1.0)
		"level_5":
			spire_color = Color(0.14, 0.09, 0.22, 1.0)

	var mat := _Materials.get_stone_material("horizon_cliff_" + level_id, spire_color, Color(0.14, 0.24, 0.18, 1.0), 0.94, 0.18)
	var cliff_mesh := _MeshFactory.get_craggy_boulder_mesh("horizon_cliff_mesh_" + level_id, 6.2, mat, level_id.hash() & 0x7FFF, 1.65)
	var arch_mesh := _MeshFactory.get_curved_monolith_mesh("horizon_arch_" + level_id, 20.0, 5.5, 4.2, 3.2, mat)

	var spots := [
		Vector3(-34.0, 4.0, -44.0), Vector3(-16.0, 0.0, -52.0), Vector3(0.0, 5.5, -58.0),
		Vector3(18.0, 0.0, -50.0), Vector3(36.0, 4.5, -42.0), Vector3(-38.0, 3.5, -14.0),
		Vector3(38.0, 3.5, -12.0),
	]
	for idx in spots.size():
		var mi := MeshInstance3D.new()
		mi.mesh = arch_mesh if (idx == 1 or idx == 3) else cliff_mesh
		mi.position = spots[idx]
		mi.scale = Vector3(1.0 + fmod(float(idx) * 0.23, 0.5), 0.85 + fmod(float(idx) * 0.27, 0.45), 1.0)
		mi.rotation.y = (0.35 if idx == 1 else (-0.35 + PI if idx == 3 else float(idx) * 0.7))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


static func _collect_by_type(node: Node, type_name: String, out_list: Array[Node]) -> void:
	if node.is_class(type_name):
		out_list.append(node)
	for child in node.get_children():
		_collect_by_type(child, type_name, out_list)
