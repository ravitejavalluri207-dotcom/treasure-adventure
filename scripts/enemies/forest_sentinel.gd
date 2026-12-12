extends CharacterBody3D
## Host-authoritative patrol-and-attack sentinel synchronized across Single Player and Multiplayer.

signal health_changed(current_hp: int, max_hp: int)
signal defeated(guardian_name: String)

enum State { PATROL, CHASE, COOLDOWN }

const SYNC_INTERVAL := 0.04 # ~25 Hz transform sync
const _Materials := preload("res://scripts/visuals/realistic_materials.gd")
const _MeshFactory := preload("res://scripts/visuals/realistic_mesh_factory.gd")

@export var guardian_name: String = "Forest Sentinel"
@export var max_health: int = 75
@export var visual_scale: float = 1.0
@export var is_boss: bool = false
@export var patrol_offset := Vector3(6.0, 0.0, 0.0)
@export var patrol_speed: float = 2.4
@export var chase_speed: float = 3.9
@export var attack_range: float = 1.9
@export var max_leash_distance: float = 11.5
@export var attack_damage: int = 25
@export var attack_cooldown: float = 1.35

@onready var visual_root: Node3D = $VisualRoot
@onready var detection_area: Area3D = $DetectionArea
@onready var eye_glow: OmniLight3D = $VisualRoot/EyeGlow

var current_health: int = 75
var _is_defeated: bool = false
var _hp_label: Label3D
var _state: State = State.PATROL
var _spawn_pos: Vector3
var _patrol_target: Vector3
var _going_to_offset: bool = true
var _players_in_range: Array[PlayerController] = []
var _player_target: PlayerController = null
var _cooldown_timer: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var _sync_timer: float = 0.0
var _net_pos: Vector3 = Vector3.ZERO
var _net_yaw: float = 0.0
var _net_aggro: bool = false
var _net_initialized: bool = false
var _hit_tween: Tween


func _ready() -> void:
	add_to_group("enemies")
	current_health = max_health
	if not is_equal_approx(visual_scale, 1.0):
		scale = Vector3.ONE * visual_scale
	_spawn_pos = global_position
	_patrol_target = _spawn_pos + patrol_offset
	_net_pos = global_position
	_net_yaw = visual_root.rotation.y
	detection_area.body_entered.connect(_on_detection_entered)
	detection_area.body_exited.connect(_on_detection_exited)
	_build_guardian_visuals()
	_setup_hp_label()


func _build_guardian_visuals() -> void:
	if visual_root == null:
		return
	for child in visual_root.get_children():
		if child != eye_glow:
			child.queue_free()

	var stone_mat := _Materials.get_stone_material("sentinel_stone", Color(0.22, 0.27, 0.28, 1.0), Color(0.14, 0.24, 0.17, 1.0), 0.90, 0.55, 6.0)
	var bronze_mat := _Materials.get_metal_material("sentinel_bronze", Color(0.52, 0.42, 0.25, 1.0), 0.78, 0.42)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(0.95, 0.36, 0.18, 1.0)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(0.92, 0.26, 0.12, 1.0)
	ember_mat.emission_energy_multiplier = 2.2

	# Sculpted stone golem torso & shoulders
	var torso_profile: Array[Dictionary] = [
		{"y": 0.42, "rx": 0.28, "rz": 0.20},
		{"y": 0.85, "rx": 0.34, "rz": 0.24},
		{"y": 1.32, "rx": 0.46, "rz": 0.30},
		{"y": 1.52, "rx": 0.36, "rz": 0.24},
	]
	var torso := MeshInstance3D.new()
	torso.mesh = _MeshFactory.create_lofted_mesh(torso_profile, 8, stone_mat)
	visual_root.add_child(torso)

	# Stone monolith head + recessed ember visor slit
	var head := MeshInstance3D.new()
	head.mesh = _MeshFactory.get_craggy_boulder_mesh("sentinel_head_stone", 0.26, stone_mat, 89, 1.08)
	head.position = Vector3(0.0, 1.72, 0.0)
	visual_root.add_child(head)

	var visor := MeshInstance3D.new()
	var visor_box := BoxMesh.new()
	visor_box.size = Vector3(0.26, 0.045, 0.06)
	visor_box.material = ember_mat
	visor.mesh = visor_box
	visor.position = Vector3(0.0, 1.74, -0.22)
	visual_root.add_child(visor)

	# Chest bronze seal
	var seal := MeshInstance3D.new()
	var seal_cyl := CylinderMesh.new()
	seal_cyl.top_radius = 0.14
	seal_cyl.bottom_radius = 0.14
	seal_cyl.height = 0.05
	seal_cyl.radial_segments = 8
	seal_cyl.material = bronze_mat
	seal.mesh = seal_cyl
	seal.rotation.x = PI * 0.5
	seal.position = Vector3(0.0, 1.12, -0.27)
	visual_root.add_child(seal)

	var core := MeshInstance3D.new()
	var core_s := SphereMesh.new()
	core_s.radius = 0.075
	core_s.height = 0.15
	core_s.material = ember_mat
	core.mesh = core_s
	core.position = Vector3(0.0, 1.12, -0.29)
	visual_root.add_child(core)

	# Heavy stone arms & legs
	var arm_profile: Array[Dictionary] = [
		{"y": -0.45, "rx": 0.13, "rz": 0.13},
		{"y": -0.15, "rx": 0.11, "rz": 0.11},
		{"y": 0.18, "rx": 0.16, "rz": 0.16},
	]
	var arm_mesh := _MeshFactory.create_lofted_mesh(arm_profile, 8, stone_mat)
	for sx: float in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		arm.mesh = arm_mesh
		arm.position = Vector3(sx * 0.54, 1.15, 0.0)
		arm.rotation.z = sx * 0.08
		visual_root.add_child(arm)

		var leg := MeshInstance3D.new()
		var leg_box := BoxMesh.new()
		leg_box.size = Vector3(0.22, 0.52, 0.24)
		leg_box.material = stone_mat
		leg.mesh = leg_box
		leg.position = Vector3(sx * 0.18, 0.26, 0.0)
		visual_root.add_child(leg)

	if eye_glow != null:
		eye_glow.light_color = Color(0.95, 0.36, 0.16, 1.0)
		eye_glow.light_energy = 0.95


## Requests damage onto this Sentinel/Guardian (Host-authoritative in multiplayer).
func request_damage(amount: int, attacker_pos: Vector3 = Vector3.ZERO) -> void:
	if _is_defeated or amount <= 0:
		return
	if NetworkManager.is_multiplayer_active():
		_rpc_request_damage.rpc_id(1, amount, attacker_pos)
	else:
		_apply_damage_authority(amount, attacker_pos)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_damage(amount: int, attacker_pos: Vector3) -> void:
	if not multiplayer.is_server() or _is_defeated:
		return
	_apply_damage_authority(amount, attacker_pos)


func _apply_damage_authority(amount: int, attacker_pos: Vector3) -> void:
	if _is_defeated:
		return
	current_health = maxi(current_health - amount, 0)
	if attacker_pos != Vector3.ZERO:
		var push := global_position - attacker_pos
		push.y = 0.0
		if push.length() > 0.01:
			push = push.normalized()
			velocity.x = push.x * 5.2
			velocity.z = push.z * 5.2

	if NetworkManager.is_multiplayer_active():
		_rpc_sync_damage.rpc(current_health)
	else:
		_apply_damage_visuals(current_health)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_damage(hp: int) -> void:
	_apply_damage_visuals(hp)


func _apply_damage_visuals(hp: int) -> void:
	if _is_defeated:
		return
	current_health = hp
	_refresh_hp_label()
	health_changed.emit(current_health, max_health)

	var audio := get_node_or_null("/root/AudioManager")
	if current_health <= 0:
		_is_defeated = true
		if audio != null and audio.has_method("play_enemy_defeat"):
			audio.play_enemy_defeat()
		var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col != null:
			col.set_deferred("disabled", true)
		if _hit_tween != null and _hit_tween.is_valid():
			_hit_tween.kill()
		_hit_tween = create_tween()
		_hit_tween.set_trans(Tween.TRANS_BACK)
		_hit_tween.set_ease(Tween.EASE_IN)
		_hit_tween.tween_property(visual_root, "scale", Vector3(1.2, 0.1, 1.2), 0.25)
		_hit_tween.parallel().tween_property(visual_root, "rotation:y", visual_root.rotation.y + PI, 0.25)
		_hit_tween.tween_callback(func() -> void:
			defeated.emit(guardian_name)
			queue_free()
		)
	else:
		if audio != null and audio.has_method("play_enemy_hit"):
			audio.play_enemy_hit()
		if _hit_tween != null and _hit_tween.is_valid():
			_hit_tween.kill()
		visual_root.scale = Vector3.ONE
		_hit_tween = create_tween()
		_hit_tween.tween_property(visual_root, "scale", Vector3(1.12, 0.9, 1.12), 0.06)
		_hit_tween.tween_property(visual_root, "scale", Vector3.ONE, 0.12)


func _setup_hp_label() -> void:
	_hp_label = Label3D.new()
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.position = Vector3(0.0, 2.38, 0.0)
	_hp_label.font_size = 34 if is_boss else 26
	_hp_label.outline_size = 8
	_hp_label.modulate = Color(1.0, 0.55, 0.36, 1.0) if is_boss else Color(0.95, 0.78, 0.45, 0.95)
	add_child(_hp_label)
	_refresh_hp_label()


func _refresh_hp_label() -> void:
	if _hp_label == null:
		return
	if is_boss:
		_hp_label.text = "%s\nHP: %d / %d" % [guardian_name.to_upper(), current_health, max_health]
		_hp_label.visible = true
	else:
		_hp_label.text = "%s (%d/%d)" % [guardian_name, current_health, max_health]
		_hp_label.visible = current_health < max_health or _state != State.PATROL


func _physics_process(delta: float) -> void:
	if _is_defeated:
		return
	if not NetworkManager.is_host_or_offline():
		if _net_initialized:
			global_position = global_position.lerp(_net_pos, clampf(delta * 14.0, 0.0, 1.0))
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, _net_yaw, clampf(delta * 14.0, 0.0, 1.0))
		eye_glow.light_energy = 2.4 if _net_aggro else 1.2
		return

	if not is_on_floor():
		velocity.y -= _gravity * 2.0 * delta
	else:
		velocity.y = 0.0

	_player_target = _pick_closest_player()

	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
		if _cooldown_timer <= 0.0 and _state == State.COOLDOWN:
			_state = State.CHASE if _can_chase_player() else State.PATROL

	match _state:
		State.PATROL:
			_process_patrol(delta)
			if _can_chase_player():
				_state = State.CHASE
		State.CHASE:
			if not _can_chase_player():
				_state = State.PATROL
			else:
				_process_chase(delta)
		State.COOLDOWN:
			velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
			if _player_target != null and is_instance_valid(_player_target):
				_face_towards(_player_target.global_position, delta)

	move_and_slide()
	eye_glow.light_energy = 2.4 if _state != State.PATROL else 1.2
	_broadcast_state(delta)


func _broadcast_state(delta: float) -> void:
	if not NetworkManager.is_multiplayer_active():
		return
	_sync_timer += delta
	if _sync_timer >= SYNC_INTERVAL:
		_sync_timer = 0.0
		_rpc_sync_state.rpc(global_position, visual_root.rotation.y, _state != State.PATROL)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_state(pos: Vector3, visual_yaw: float, aggro: bool) -> void:
	_net_pos = pos
	_net_yaw = visual_yaw
	_net_aggro = aggro
	if not _net_initialized:
		_net_initialized = true
		global_position = pos
		visual_root.rotation.y = visual_yaw


func _process_patrol(delta: float) -> void:
	var flat_pos := Vector2(global_position.x, global_position.z)
	var flat_target := Vector2(_patrol_target.x, _patrol_target.z)
	if flat_pos.distance_to(flat_target) < 0.45:
		_going_to_offset = not _going_to_offset
		_patrol_target = (_spawn_pos + patrol_offset) if _going_to_offset else _spawn_pos

	_move_towards(_patrol_target, patrol_speed, delta)


func _process_chase(delta: float) -> void:
	if _player_target == null or not is_instance_valid(_player_target):
		_state = State.PATROL
		return

	var dist := global_position.distance_to(_player_target.global_position)
	if dist <= attack_range:
		_perform_attack()
	else:
		_move_towards(_player_target.global_position, chase_speed, delta)


func _perform_attack() -> void:
	_state = State.COOLDOWN
	_cooldown_timer = attack_cooldown
	velocity.x = 0.0
	velocity.z = 0.0

	if NetworkManager.is_multiplayer_active():
		_rpc_play_attack_lunge.rpc()
	else:
		_play_attack_lunge()

	if _player_target != null and is_instance_valid(_player_target):
		if global_position.distance_to(_player_target.global_position) <= attack_range + 0.45:
			_player_target.request_damage(attack_damage, global_position)


@rpc("authority", "call_local", "reliable")
func _rpc_play_attack_lunge() -> void:
	_play_attack_lunge()


func _play_attack_lunge() -> void:
	var tween := create_tween()
	tween.tween_property(visual_root, "position:z", -0.35, 0.1)
	tween.tween_property(visual_root, "position:z", 0.0, 0.16)


func _pick_closest_player() -> PlayerController:
	var best: PlayerController = null
	var best_dist := INF
	for i in range(_players_in_range.size() - 1, -1, -1):
		var p := _players_in_range[i]
		if not is_instance_valid(p) or not p.is_inside_tree():
			_players_in_range.remove_at(i)
			continue
		if not p.controls_enabled or not p.is_alive():
			continue
		var d := global_position.distance_squared_to(p.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	return best


func _can_chase_player() -> bool:
	if _player_target == null or not is_instance_valid(_player_target):
		return false
	if not _player_target.controls_enabled or not _player_target.is_alive():
		return false
	return global_position.distance_to(_spawn_pos) <= max_leash_distance


func _move_towards(target: Vector3, speed: float, delta: float) -> void:
	var dir := target - global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	dir = dir.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	_face_towards(target, delta)


func _face_towards(target: Vector3, delta: float) -> void:
	var dir := target - global_position
	dir.y = 0.0
	if dir.length() > 0.01:
		var target_yaw := atan2(-dir.x, -dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(delta * 9.0, 0.0, 1.0))


func _on_detection_entered(body: Node3D) -> void:
	if body is PlayerController and not _players_in_range.has(body):
		_players_in_range.append(body)


func _on_detection_exited(body: Node3D) -> void:
	if body is PlayerController:
		_players_in_range.erase(body)
