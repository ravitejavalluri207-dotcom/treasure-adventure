extends Node3D
## Animates the 3D fantasy background with cinematic parallax camera drift, wind sway, relic motion, and semi-realistic forest ruins.

const _Materials := preload("res://scripts/visuals/realistic_materials.gd")
const _MeshFactory := preload("res://scripts/visuals/realistic_mesh_factory.gd")
const _Atmosphere := preload("res://scripts/levels/stage_atmosphere.gd")

@export var sway_speed: float = 0.18
@export var sway_position_amount := Vector3(0.42, 0.14, 0.24)
@export var mouse_parallax_strength := Vector2(1.65, 0.9)
@export var relic_bob_height: float = 0.20
@export var relic_spin_speed: float = 0.65

@onready var camera_rig: Node3D = $CameraRig
@onready var menu_camera: Camera3D = $CameraRig/MenuCamera
@onready var floating_relic: Node3D = $AncientRuins/RelicPedestal/FloatingRelic
@onready var relic_light: OmniLight3D = $AncientRuins/RelicPedestal/FloatingRelic/RelicLight
@onready var left_brazier_light: OmniLight3D = $AncientRuins/LeftBrazier/LeftBrazierLight
@onready var right_brazier_light: OmniLight3D = $AncientRuins/RightBrazier/RightBrazierLight
@onready var arcane_light: OmniLight3D = $AncientRuins/ArcaneLight
@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var trees_root: Node3D = $Trees

var _elapsed: float = 0.0
var _base_camera_pos := Vector3.ZERO
var _base_rig_pos := Vector3.ZERO
var _base_rig_rot := Vector3.ZERO
var _base_relic_y: float = 0.0
var _mouse_offset := Vector2.ZERO
var _camera_offset_target := Vector3.ZERO
var _camera_offset_current := Vector3.ZERO
var _tree_nodes: Array[Node3D] = []
var _tree_base_rot: Array[Vector3] = []


func _ready() -> void:
	_base_camera_pos = menu_camera.position
	_base_rig_pos = camera_rig.position
	_base_rig_rot = camera_rig.rotation
	_base_relic_y = floating_relic.position.y

	if world_environment.environment != null:
		var env := world_environment.environment
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.06
		env.ssao_enabled = true
		env.ssao_radius = 1.2
		env.ssao_intensity = 1.4
		env.glow_intensity = 0.45
		env.glow_bloom = 0.12

	_upgrade_backdrop_realism()

	if trees_root != null:
		for child in trees_root.get_children():
			if child is Node3D:
				_tree_nodes.append(child)
				_tree_base_rot.append(child.rotation)


func _upgrade_backdrop_realism() -> void:
	var stone_nrm := _Materials.get_noise_texture("world_stone_nrm", 0.07, 4, true, 4.8, 256, FastNoiseLite.TYPE_CELLULAR)
	var earth_nrm := _Materials.get_noise_texture("world_earth_nrm", 0.09, 4, true, 3.8, 256, FastNoiseLite.TYPE_SIMPLEX_SMOOTH)
	var moss_tint := Color(0.16, 0.26, 0.19, 1.0)
	for folder_name in ["Terrain", "AncientRuins"]:
		var folder := get_node_or_null(folder_name)
		if folder != null:
			_Atmosphere._enrich_node_materials_recursive(folder, stone_nrm, earth_nrm, moss_tint)

	var trunk_mat := _Materials.get_bark_material("menu_bark", Color(0.19, 0.14, 0.10, 1.0))
	var canopy_deep := _Materials.get_foliage_material("menu_canopy_deep", Color(0.09, 0.23, 0.16, 1.0))
	var canopy_mid := _Materials.get_foliage_material("menu_canopy_mid", Color(0.14, 0.31, 0.19, 1.0))
	var slate_stone := _Materials.get_stone_material("menu_slate_stone", Color(0.24, 0.30, 0.33, 1.0), Color(0.14, 0.24, 0.18, 1.0), 0.90, 0.32, 5.5)

	var trunk_mesh := _MeshFactory.get_gnarled_trunk_mesh("menu_trunk", 3.6, 0.38, 0.17, trunk_mat, 0.18)
	var c1_mesh := _MeshFactory.get_canopy_cluster_mesh("menu_canopy_1", 2.0, canopy_deep, 31)
	var c2_mesh := _MeshFactory.get_canopy_cluster_mesh("menu_canopy_2", 1.65, canopy_mid, 53)

	if trees_root != null:
		for tnode in trees_root.get_children():
			if not (tnode is Node3D):
				continue
			for c in tnode.get_children():
				c.queue_free()
			var tr := MeshInstance3D.new()
			tr.mesh = trunk_mesh
			tnode.add_child(tr)
			for off in [
				{"p": Vector3(0.0, 4.1, 0.0), "m": c1_mesh, "s": Vector3(1.1, 0.85, 1.1)},
				{"p": Vector3(-1.1, 3.5, 0.45), "m": c2_mesh, "s": Vector3(0.95, 0.85, 0.95)},
				{"p": Vector3(1.05, 3.6, -0.4), "m": c2_mesh, "s": Vector3(0.95, 0.85, 0.95)},
			]:
				var cm := MeshInstance3D.new()
				cm.mesh = off["m"]
				cm.position = off["p"]
				cm.scale = off["s"]
				tnode.add_child(cm)

	var ruins := get_node_or_null("AncientRuins")
	if ruins != null:
		var wing_mesh := _MeshFactory.get_curved_monolith_mesh("menu_monolith_wing", 5.8, 2.2, 1.35, 2.0, slate_stone)
		for wing_def in [
			{"p": Vector3(-5.2, 0.0, 0.2), "r": 0.18},
			{"p": Vector3(5.2, 0.0, 0.2), "r": PI - 0.18},
		]:
			var w := MeshInstance3D.new()
			w.mesh = wing_mesh
			w.position = wing_def["p"]
			w.rotation.y = wing_def["r"]
			ruins.add_child(w)

	var mtns := get_node_or_null("Mountains")
	if mtns != null:
		var crag_mat := _Materials.get_stone_material("menu_crag", Color(0.14, 0.19, 0.24, 1.0), Color(0.12, 0.20, 0.20, 1.0), 0.96, 0.12, 4.5)
		var crag_mesh := _MeshFactory.get_craggy_boulder_mesh("menu_mtn_crag", 11.0, crag_mat, 191, 1.45)
		for child in mtns.get_children():
			if child is MeshInstance3D and child.name.begins_with("Peak"):
				(child as MeshInstance3D).mesh = crag_mesh
				child.position.y -= 5.5


## Gently nudges the background camera framing when switching between Main Menu and sub-screens.
func set_camera_focus_offset(offset: Vector3) -> void:
	_camera_offset_target = offset


func _process(delta: float) -> void:
	_elapsed += delta
	_update_camera(delta)
	_update_relic(delta)
	_update_lights()
	_update_trees()


func _update_camera(delta: float) -> void:
	var sway_x := sin(_elapsed * sway_speed) * sway_position_amount.x
	var sway_y := sin(_elapsed * sway_speed * 1.32 + 0.8) * sway_position_amount.y
	var sway_z := cos(_elapsed * sway_speed * 0.72) * sway_position_amount.z
	_camera_offset_current = _camera_offset_current.lerp(_camera_offset_target, clampf(delta * 2.6, 0.0, 1.0))

	camera_rig.position = _base_rig_pos + _camera_offset_current
	menu_camera.position = _base_camera_pos + Vector3(sway_x, sway_y, sway_z)

	var viewport := get_viewport()
	if viewport != null:
		var view_size := viewport.get_visible_rect().size
		if view_size.x > 0.0 and view_size.y > 0.0:
			var mouse_pos := viewport.get_mouse_position()
			var normalized := (mouse_pos / view_size) * 2.0 - Vector2.ONE
			normalized = normalized.clamp(-Vector2.ONE, Vector2.ONE)
			_mouse_offset = _mouse_offset.lerp(normalized, clampf(delta * 2.8, 0.0, 1.0))

	var subtle_bank := sin(_elapsed * 0.14) * deg_to_rad(0.45)
	var target_rot := Vector3(
		_base_rig_rot.x - deg_to_rad(_mouse_offset.y * mouse_parallax_strength.y),
		_base_rig_rot.y - deg_to_rad(_mouse_offset.x * mouse_parallax_strength.x),
		_base_rig_rot.z + subtle_bank
	)
	camera_rig.rotation = target_rot


func _update_relic(delta: float) -> void:
	floating_relic.rotate_y(relic_spin_speed * delta)
	floating_relic.position.y = _base_relic_y + sin(_elapsed * 1.55) * relic_bob_height
	relic_light.light_energy = 2.4 + sin(_elapsed * 2.2) * 0.35


func _update_lights() -> void:
	left_brazier_light.light_energy = 2.3 + sin(_elapsed * 6.9) * 0.22 + sin(_elapsed * 12.7) * 0.1
	right_brazier_light.light_energy = 2.3 + cos(_elapsed * 6.3 + 1.2) * 0.22 + sin(_elapsed * 11.4) * 0.1
	arcane_light.light_energy = 1.75 + sin(_elapsed * 1.3 + 0.5) * 0.3


func _update_trees() -> void:
	for i in _tree_nodes.size():
		var base := _tree_base_rot[i]
		var phase := float(i) * 0.85
		var sway_z := sin(_elapsed * 0.75 + phase) * 0.018
		var sway_x := cos(_elapsed * 0.55 + phase) * 0.012
		_tree_nodes[i].rotation = Vector3(base.x + sway_x, base.y, base.z + sway_z)
