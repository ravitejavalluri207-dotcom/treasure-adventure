extends Node3D
## Reusable stone/rune barrier gate that opens once all linked PuzzleSwitches are activated.

signal progress_updated(message: String)
signal gate_opened(message: String)

@export var gate_name: String = "Ancient Rune Gate"
@export var linked_switches: Array[NodePath] = []

@onready var barrier_body: StaticBody3D = $GateBarrier
@onready var barrier_collision: CollisionShape3D = $GateBarrier/CollisionShape3D
@onready var indicator_row: HBoxContainer = null
@onready var indicator_gems_root: Node3D = $IndicatorGems

var _switches: Array[Node] = []
var _is_open: bool = false
var _gem_meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	_bind_switches()
	_build_indicator_gems()
	_refresh_gems()


func _bind_switches() -> void:
	_switches.clear()
	for path in linked_switches:
		var sw := get_node_or_null(path)
		if sw != null:
			_switches.append(sw)
			if sw.has_signal("activated"):
				sw.activated.connect(_on_switch_activated)


func _build_indicator_gems() -> void:
	for child in indicator_gems_root.get_children():
		child.queue_free()
	_gem_meshes.clear()

	var total := _switches.size()
	if total <= 0:
		return

	var off_mat := StandardMaterial3D.new()
	off_mat.albedo_color = Color(1, 0.45, 0.2, 1)
	off_mat.emission_enabled = true
	off_mat.emission = Color(1, 0.35, 0.14, 1)
	off_mat.emission_energy_multiplier = 2.0

	var gem_mesh := SphereMesh.new()
	gem_mesh.radius = 0.22
	gem_mesh.height = 0.44
	gem_mesh.material = off_mat

	var spacing := 0.85
	var start_x := -0.5 * float(total - 1) * spacing
	for i in total:
		var gem := MeshInstance3D.new()
		gem.mesh = gem_mesh
		gem.position = Vector3(start_x + float(i) * spacing, 0.0, 0.0)
		indicator_gems_root.add_child(gem)
		_gem_meshes.append(gem)


func _on_switch_activated(_switch_node: Node) -> void:
	_refresh_gems()
	var active_count := _get_active_count()
	var total := _switches.size()

	if active_count >= total and not _is_open:
		_open_gate()
	else:
		progress_updated.emit("%s: %d / %d Rune Switches Activated!" % [gate_name, active_count, total])


func _get_active_count() -> int:
	var count := 0
	for sw in _switches:
		if sw.get("is_activated") == true:
			count += 1
	return count


func _refresh_gems() -> void:
	var active_count := _get_active_count()
	var on_mat := StandardMaterial3D.new()
	on_mat.albedo_color = Color(0.35, 0.96, 0.86, 1)
	on_mat.emission_enabled = true
	on_mat.emission = Color(0.22, 0.92, 0.82, 1)
	on_mat.emission_energy_multiplier = 3.0

	for i in _gem_meshes.size():
		_gem_meshes[i].material_override = on_mat if i < active_count else null


func _open_gate() -> void:
	_is_open = true
	barrier_collision.set_deferred("disabled", true)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_door_unlock"):
		audio.play_door_unlock()
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(barrier_body, "position:y", -3.6, 0.7)
	gate_opened.emit("%s Unlocked! The path ahead is now open." % gate_name)
