extends Node3D
## Controls a multi-mirror 3D light-reflection puzzle from Emitter -> Mirrors -> Crystal Receiver.

signal puzzle_updated(message: String)
signal puzzle_solved(message: String)

@export var puzzle_name: String = "Crystal Light Beam"
@export var emitter_path: NodePath
@export var mirror_paths: Array[NodePath] = []
@export var receiver_path: NodePath

var _emitter: Node3D
var _mirrors: Array[Node] = []
var _receiver: Node3D
var _beam_meshes: Array[MeshInstance3D] = []
var _is_solved: bool = false


func _ready() -> void:
	_emitter = get_node_or_null(emitter_path) as Node3D
	_receiver = get_node_or_null(receiver_path) as Node3D
	_mirrors.clear()
	for mp in mirror_paths:
		var m := get_node_or_null(mp)
		if m != null:
			_mirrors.append(m)
			if m.has_signal("rotated"):
				m.rotated.connect(_on_mirror_rotated)

	_recompute_beam(false)


func is_solved() -> bool:
	return _is_solved


func _on_mirror_rotated(_mirror: Node) -> void:
	_recompute_beam(true)


func _recompute_beam(emit_events: bool) -> void:
	for bm in _beam_meshes:
		if is_instance_valid(bm):
			bm.queue_free()
	_beam_meshes.clear()

	if _emitter == null or _receiver == null:
		return

	var prev_point := _emitter.global_position + Vector3(0.0, 1.1, 0.0)
	var chain_lit := true
	var aligned_count := 0

	for i in _mirrors.size():
		var m := _mirrors[i] as Node3D
		if m == null:
			continue
		var m_point := m.global_position + Vector3(0.0, 1.1, 0.0)
		if m.has_method("set_beam_lit"):
			m.set_beam_lit(chain_lit)
		if chain_lit:
			_spawn_beam_segment(prev_point, m_point, Color(0.28, 0.94, 0.96, 0.92))
			if m.has_method("is_correctly_aimed") and m.is_correctly_aimed():
				aligned_count += 1
				prev_point = m_point
			else:
				chain_lit = false

	if chain_lit and _mirrors.size() > 0:
		var recv_point := _receiver.global_position + Vector3(0.0, 1.1, 0.0)
		_spawn_beam_segment(prev_point, recv_point, Color(0.38, 1.0, 0.85, 1.0))
		_light_receiver(true)
		if not _is_solved:
			_is_solved = true
			if emit_events:
				puzzle_solved.emit("%s Aligned! The crystal path is energized!" % puzzle_name)
	else:
		_light_receiver(false)
		if emit_events and not _is_solved:
			puzzle_updated.emit("%s: %d / %d Mirrors Aligned" % [puzzle_name, aligned_count, _mirrors.size()])


func _light_receiver(lit: bool) -> void:
	if _receiver == null:
		return
	var light := _receiver.get_node_or_null("ReceiverLight") as OmniLight3D
	if light != null:
		light.light_energy = 3.2 if lit else 0.4


func _spawn_beam_segment(from_pos: Vector3, to_pos: Vector3, beam_color: Color) -> void:
	var dist := from_pos.distance_to(to_pos)
	if dist < 0.05:
		return
	var mid := (from_pos + to_pos) * 0.5
	var mesh_inst := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.065
	cyl.bottom_radius = 0.065
	cyl.height = dist
	var mat := StandardMaterial3D.new()
	mat.albedo_color = beam_color
	mat.emission_enabled = true
	mat.emission = beam_color
	mat.emission_energy_multiplier = 3.5
	cyl.material = mat
	mesh_inst.mesh = cyl
	add_child(mesh_inst)
	mesh_inst.global_position = mid
	mesh_inst.look_at(to_pos, Vector3.UP)
	mesh_inst.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_beam_meshes.append(mesh_inst)
