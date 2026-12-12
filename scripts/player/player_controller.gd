class_name PlayerController
extends CharacterBody3D
## Third-person 3D explorer controller supporting Single Player and Godot 4 multiplayer authority.

signal health_changed(current_health: int, max_health: int)
signal coins_changed(total_coins: int)
signal keys_changed(keys: Array[String])
signal interaction_prompt_changed(prompt_text: String)
signal checkpoint_activated(checkpoint_name: String)
signal player_died

const SYNC_INTERVAL := 0.033 # ~30 Hz unreliable_ordered transform replication
const CAMERA_PIVOT_HEIGHT := 1.56
const BASE_FOV := 62.0
const SPRINT_FOV := 68.0

@export var walk_speed: float = 6.3
@export var sprint_speed: float = 9.4
@export var acceleration: float = 16.0
@export var deceleration: float = 18.0
@export var air_control: float = 0.52
@export var jump_velocity: float = 7.1
@export var gravity_multiplier: float = 2.0
@export var mouse_sensitivity: float = 0.0028
@export var camera_look_speed: float = 2.4
@export var min_pitch_degrees: float = -52.0
@export var max_pitch_degrees: float = 28.0
@export var rotation_speed: float = 12.5
@export var max_health: int = 100
@export var invulnerability_duration: float = 1.1
@export var attack_damage: int = 35
@export var attack_range: float = 3.0
@export var attack_cooldown: float = 0.42

@onready var visual_root: Node3D = $VisualRoot
@onready var model_mount: Node3D = $VisualRoot/ModelMount
@onready var nameplate: Label3D = $Nameplate
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var player_camera: Camera3D = $CameraPivot/SpringArm3D/PlayerCamera

var controls_enabled: bool = true
var current_health: int = 100
var coins: int = 0
var keys: Array[String] = []
var key_display_names: Dictionary = {}
var player_display_name: String = "Explorer"
var character_id: String = ""

var _rig_controller: CharacterRigController

var _yaw: float = 0.0
var _pitch: float = -0.22
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _walk_cycle: float = 0.0
var _idle_time: float = 0.0
var _was_on_floor: bool = true
var _invulnerable_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _is_dead: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var _checkpoint_position: Vector3 = Vector3.ZERO
var _checkpoint_yaw: float = 0.0
var _interactables: Array[Node] = []
var _last_prompt: String = ""

var _sync_timer: float = 0.0
var _net_target_pos: Vector3 = Vector3.ZERO
var _net_target_vel: Vector3 = Vector3.ZERO
var _net_target_yaw: float = 0.0
var _net_initialized: bool = false
var _mouse_sens_mult: float = 1.0
var _camera_sens_mult: float = 1.0
var _invert_camera_y: bool = false
var _cam_follow_pos: Vector3 = Vector3.ZERO
var _scale_tween: Tween


func _ready() -> void:
	_ensure_input_actions()
	add_to_group("players")
	current_health = max_health
	_checkpoint_position = global_position
	_checkpoint_yaw = rotation.y
	_yaw = rotation.y
	_net_target_pos = global_position
	_net_target_yaw = visual_root.rotation.y
	_cam_follow_pos = global_position + Vector3(0.0, CAMERA_PIVOT_HEIGHT, 0.0)
	camera_pivot.global_position = _cam_follow_pos
	camera_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
	camera_pivot.global_rotation.y = _yaw
	spring_arm.add_excluded_object(get_rid())
	_bind_existing_rig()
	_sync_camera_settings()
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_signal("settings_updated"):
		audio.settings_updated.connect(_sync_camera_settings)
	_apply_camera_ownership()
	emit_initial_stats()


## Configures network authority, 3D nameplate, and selected character rig.
func set_player_identity(peer_id: int, display_name: String, is_second_player: bool, selected_char_id: String = "") -> void:
	set_multiplayer_authority(peer_id)
	player_display_name = display_name
	if nameplate != null:
		nameplate.text = display_name
		nameplate.visible = not is_local_player() or NetworkManager.is_multiplayer_active()
		nameplate.modulate = Color(0.52, 0.94, 0.98, 1) if is_second_player else Color(0.98, 0.88, 0.52, 1)

	var target_char_id := selected_char_id
	if target_char_id.is_empty():
		target_char_id = ProgressionManager.get_selected_character_id()
	apply_character_visual(target_char_id, is_second_player)

	_apply_camera_ownership()


## Swaps the 3D character model mounted under VisualRoot/ModelMount to match `target_char_id`.
func apply_character_visual(target_char_id: String, is_second_player: bool = false) -> void:
	if model_mount == null:
		return
	var char_data := ProgressionManager.get_character(target_char_id, true)
	if char_data == null or char_data.model_scene == null:
		_bind_existing_rig()
		return
	if character_id == char_data.character_id and _rig_controller != null and is_instance_valid(_rig_controller):
		_rig_controller.apply_coop_accent_badge(is_second_player)
		return

	character_id = char_data.character_id
	for child in model_mount.get_children():
		child.queue_free()

	var inst := char_data.model_scene.instantiate()
	model_mount.add_child(inst)
	if inst is CharacterRigController:
		_rig_controller = inst as CharacterRigController
	else:
		_rig_controller = _find_rig_controller(inst)
	if _rig_controller != null:
		_rig_controller.apply_coop_accent_badge(is_second_player)


func _bind_existing_rig() -> void:
	if model_mount != null:
		_rig_controller = _find_rig_controller(model_mount)


func _find_rig_controller(root_node: Node) -> CharacterRigController:
	if root_node is CharacterRigController:
		return root_node as CharacterRigController
	for child in root_node.get_children():
		var found := _find_rig_controller(child)
		if found != null:
			return found
	return null


## Returns true if this peer owns and controls this player instance.
func is_local_player() -> bool:
	return not NetworkManager.is_multiplayer_active() or is_multiplayer_authority()


func _apply_camera_ownership() -> void:
	if player_camera == null:
		return
	var local := is_local_player()
	player_camera.current = local
	camera_pivot.visible = local


func _unhandled_input(event: InputEvent) -> void:
	if not is_local_player() or not controls_enabled or _is_dead:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			perform_attack()
			get_viewport().set_input_as_handled()

	if event is InputEventMouseMotion:
		var can_look := Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if can_look:
			var eff_sens := mouse_sensitivity * _mouse_sens_mult
			var y_sign := -1.0 if _invert_camera_y else 1.0
			_yaw -= event.relative.x * eff_sens
			_pitch = clampf(
				_pitch - event.relative.y * eff_sens * y_sign,
				deg_to_rad(min_pitch_degrees),
				deg_to_rad(max_pitch_degrees)
			)
			camera_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
			camera_pivot.global_rotation.y = _yaw


func _physics_process(delta: float) -> void:
	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(_attack_cooldown_timer - delta, 0.0)

	if _invulnerable_timer > 0.0:
		_invulnerable_timer = maxf(_invulnerable_timer - delta, 0.0)
		visual_root.visible = fmod(_invulnerable_timer, 0.16) > 0.06
	elif not visual_root.visible:
		visual_root.visible = true

	if not is_local_player():
		_process_remote_interpolation(delta)
		return

	if not controls_enabled or _is_dead:
		velocity = Vector3.ZERO
		move_and_slide()
		_update_camera_follow(delta, false)
		_send_network_state(delta)
		return

	_handle_keyboard_camera_look(delta)
	if Input.is_action_just_pressed("attack"):
		perform_attack()
	if Input.is_action_just_pressed("interact"):
		try_interact()
	_apply_gravity_and_jump(delta)
	_apply_movement(delta)
	move_and_slide()
	var grounded := is_on_floor()
	if grounded and not _was_on_floor:
		_play_land_squash()
	_was_on_floor = grounded
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var is_sprinting_now := Input.is_action_pressed("sprint") and horiz_speed > 5.0
	_update_camera_follow(delta, is_sprinting_now)
	_update_visual_animation(delta, velocity, grounded, is_sprinting_now)
	_refresh_interaction_prompt()
	_send_network_state(delta)


func _process_remote_interpolation(delta: float) -> void:
	if _net_initialized:
		global_position = global_position.lerp(_net_target_pos, clampf(delta * 16.0, 0.0, 1.0))
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, _net_target_yaw, clampf(delta * 16.0, 0.0, 1.0))
	_update_visual_animation(delta, _net_target_vel, absf(_net_target_vel.y) < 0.35)


func _send_network_state(delta: float) -> void:
	if not NetworkManager.is_multiplayer_active():
		return
	_sync_timer += delta
	if _sync_timer >= SYNC_INTERVAL:
		_sync_timer = 0.0
		_rpc_sync_transform.rpc(global_position, velocity, visual_root.rotation.y)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_transform(pos: Vector3, vel: Vector3, visual_yaw: float) -> void:
	_net_target_pos = pos
	_net_target_vel = vel
	_net_target_yaw = visual_yaw
	if not _net_initialized:
		_net_initialized = true
		global_position = pos
		visual_root.rotation.y = visual_yaw


## Emits current health, coin, and key values so a newly bound HUD syncs immediately.
func emit_initial_stats() -> void:
	health_changed.emit(current_health, max_health)
	coins_changed.emit(coins)
	keys_changed.emit(_get_key_names_list())


## Enables or disables player movement and camera input.
func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	if not enabled:
		velocity = Vector3.ZERO


## Aligns player facing and camera yaw to a spawn transform.
func reset_orientation(target_yaw: float) -> void:
	_yaw = target_yaw
	visual_root.rotation.y = target_yaw
	_cam_follow_pos = global_position + Vector3(0.0, CAMERA_PIVOT_HEIGHT, 0.0)
	camera_pivot.global_position = _cam_follow_pos
	camera_pivot.global_rotation = Vector3(_pitch, _yaw, 0.0)
	if player_camera != null:
		player_camera.fov = BASE_FOV


## Adds gold coins to the player's inventory.
func add_coins(amount: int) -> void:
	coins += maxi(amount, 0)
	coins_changed.emit(coins)
	if is_local_player() and amount > 0:
		_play_audio("play_coin")


## Adds a named key to the player's inventory.
func add_key(key_id: String, display_name: String = "") -> void:
	if key_id.is_empty():
		return
	var is_new := not keys.has(key_id)
	if is_new:
		keys.append(key_id)
	key_display_names[key_id] = key_id if display_name.is_empty() else display_name
	keys_changed.emit(_get_key_names_list())
	if is_local_player() and is_new:
		_play_audio("play_key")


## Returns true if the player holds `key_id`.
func has_key(key_id: String) -> bool:
	return keys.has(key_id)


## Removes `key_id` from inventory when unlocking a door.
func consume_key(key_id: String) -> bool:
	if not keys.has(key_id):
		return false
	keys.erase(key_id)
	key_display_names.erase(key_id)
	keys_changed.emit(_get_key_names_list())
	return true


## Restores health up to `max_health`.
func heal(amount: int) -> void:
	if _is_dead or amount <= 0:
		return
	current_health = mini(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)
	if NetworkManager.is_multiplayer_active() and is_local_player():
		_rpc_sync_health.rpc(current_health, _is_dead)


## Host-callable damage entry point that routes damage to the owning peer.
func request_damage(amount: int, source_position: Vector3 = Vector3.ZERO) -> void:
	if is_local_player():
		take_damage(amount, source_position)
	elif NetworkManager.is_multiplayer_active() and multiplayer.is_server():
		_rpc_apply_damage.rpc_id(get_multiplayer_authority(), amount, source_position)


@rpc("any_peer", "reliable")
func _rpc_apply_damage(amount: int, source_position: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not is_local_player():
		return
	take_damage(amount, source_position)


## Applies damage and optional horizontal knockback to the player.
func take_damage(amount: int, source_position: Vector3 = Vector3.ZERO) -> bool:
	if _is_dead or _invulnerable_timer > 0.0 or amount <= 0:
		return false

	current_health = maxi(current_health - amount, 0)
	_invulnerable_timer = invulnerability_duration
	health_changed.emit(current_health, max_health)
	if is_local_player():
		_play_audio("play_hurt")

	if source_position != Vector3.ZERO:
		var push_dir := global_position - source_position
		push_dir.y = 0.0
		if push_dir.length() > 0.01:
			push_dir = push_dir.normalized()
			velocity.x = push_dir.x * 6.0
			velocity.z = push_dir.z * 6.0
			velocity.y = 3.2

	if current_health <= 0:
		_is_dead = true
		controls_enabled = false
		_invulnerable_timer = 0.0
		visual_root.visible = true
		_update_prompt("")
		player_died.emit()

	if NetworkManager.is_multiplayer_active() and is_local_player():
		_rpc_sync_health.rpc(current_health, _is_dead)

	return true


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_health(hp: int, dead_state: bool) -> void:
	current_health = hp
	_is_dead = dead_state
	health_changed.emit(current_health, max_health)


## Returns true if the player is alive.
func is_alive() -> bool:
	return not _is_dead


## Saves a new respawn checkpoint transform.
func set_checkpoint(spawn_pos: Vector3, spawn_yaw: float, checkpoint_name: String) -> void:
	_checkpoint_position = spawn_pos
	_checkpoint_yaw = spawn_yaw
	if is_local_player():
		_play_audio("play_checkpoint")
		checkpoint_activated.emit(checkpoint_name)


## Respawns the player at the latest checkpoint with full health.
func respawn_at_checkpoint() -> void:
	_is_dead = false
	_invulnerable_timer = 0.8
	current_health = max_health
	velocity = Vector3.ZERO
	global_position = _checkpoint_position
	reset_orientation(_checkpoint_yaw)
	controls_enabled = true
	visual_root.visible = true
	health_changed.emit(current_health, max_health)
	_refresh_interaction_prompt()
	if NetworkManager.is_multiplayer_active() and is_local_player():
		_rpc_sync_health.rpc(current_health, _is_dead)


## Resets health, inventory, and checkpoint back to initial stage spawn values.
func reset_for_new_stage_run(spawn_pos: Vector3, spawn_yaw: float) -> void:
	_is_dead = false
	_invulnerable_timer = 0.0
	current_health = max_health
	coins = 0
	keys.clear()
	key_display_names.clear()
	_checkpoint_position = spawn_pos
	_checkpoint_yaw = spawn_yaw
	global_position = spawn_pos
	_net_target_pos = spawn_pos
	_net_target_yaw = spawn_yaw
	velocity = Vector3.ZERO
	reset_orientation(spawn_yaw)
	controls_enabled = true
	visual_root.visible = true
	emit_initial_stats()
	_refresh_interaction_prompt()


## Registers a nearby interactable object so the local player can trigger it with E.
func register_interactable(target: Node) -> void:
	if not is_local_player():
		return
	if target != null and not _interactables.has(target):
		_interactables.append(target)
	_refresh_interaction_prompt()


## Unregisters an interactable object when the local player leaves or it finishes.
func unregister_interactable(target: Node) -> void:
	if not is_local_player():
		return
	_interactables.erase(target)
	_refresh_interaction_prompt()


## Performs a melee/arcane Relic Strike damaging nearby enemies and guardians.
func perform_attack() -> void:
	if not is_local_player() or not controls_enabled or _is_dead or _attack_cooldown_timer > 0.0:
		return
	_attack_cooldown_timer = attack_cooldown

	if NetworkManager.is_multiplayer_active():
		_rpc_play_attack_fx.rpc()
	else:
		_play_attack_fx()

	var forward := -visual_root.global_transform.basis.z
	forward.y = 0.0
	if forward.length() > 0.01:
		forward = forward.normalized()

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not (enemy is Node3D):
			continue
		var enemy_node := enemy as Node3D
		var delta_vec := enemy_node.global_position - global_position
		var flat := Vector3(delta_vec.x, 0.0, delta_vec.z)
		var dist := flat.length()
		if dist <= attack_range and absf(delta_vec.y) <= 2.4:
			var in_arc := dist <= 1.75 or (flat.normalized().dot(forward) >= -0.15)
			if in_arc and enemy_node.has_method("request_damage"):
				enemy_node.request_damage(attack_damage, global_position)


@rpc("authority", "call_local", "reliable")
func _rpc_play_attack_fx() -> void:
	_play_attack_fx()


func _play_attack_fx() -> void:
	if is_local_player():
		_play_audio("play_attack")
	if _rig_controller != null and is_instance_valid(_rig_controller):
		_rig_controller.trigger_attack()

	var arc := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 1.05
	torus.rings = 18
	torus.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.82, 0.72, 0.42)
	mat.emission_enabled = true
	mat.emission = Color(0.75, 0.68, 0.52, 1.0)
	mat.emission_energy_multiplier = 0.85
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	torus.material = mat
	arc.mesh = torus
	arc.position = Vector3(0.0, 1.05, -0.78)
	arc.rotation = Vector3(0.18, 0.0, -0.35)
	arc.scale = Vector3(0.55, 0.35, 0.55)
	visual_root.add_child(arc)

	var fx := create_tween()
	fx.tween_property(arc, "scale", Vector3(1.35, 0.25, 1.35), 0.16)
	fx.parallel().tween_property(arc, "rotation:y", 0.65, 0.16)
	fx.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.16)
	fx.tween_callback(arc.queue_free)


## Triggers interaction on the closest registered interactable.
func try_interact() -> bool:
	var target := _get_closest_interactable()
	if target == null:
		return false
	if target.has_method("interact"):
		if _rig_controller != null and is_instance_valid(_rig_controller):
			_rig_controller.trigger_interact()
		target.interact(self)
		_refresh_interaction_prompt()
		return true
	return false


func _get_closest_interactable() -> Node:
	var best: Node = null
	var best_dist := INF
	for i in range(_interactables.size() - 1, -1, -1):
		var obj := _interactables[i]
		if not is_instance_valid(obj) or not obj.is_inside_tree():
			_interactables.remove_at(i)
			continue
		if obj.has_method("can_interact") and not obj.can_interact(self):
			continue
		if obj is Node3D:
			var dist := global_position.distance_squared_to((obj as Node3D).global_position)
			if dist < best_dist:
				best_dist = dist
				best = obj
	return best


func _refresh_interaction_prompt() -> void:
	if not is_local_player() or _is_dead or not controls_enabled:
		_update_prompt("")
		return
	var target := _get_closest_interactable()
	if target != null and target.has_method("get_interaction_prompt"):
		var prompt := String(target.get_interaction_prompt(self))
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("get_action_key_label") and prompt.begins_with("[E] "):
			prompt = "[%s] %s" % [String(audio.get_action_key_label("interact")), prompt.substr(4)]
		_update_prompt(prompt)
	else:
		_update_prompt("")


func _update_prompt(text: String) -> void:
	if text == _last_prompt:
		return
	_last_prompt = text
	interaction_prompt_changed.emit(text)


func _get_key_names_list() -> Array[String]:
	var result: Array[String] = []
	for k in keys:
		result.append(String(key_display_names.get(k, k)))
	return result


func _sync_camera_settings() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio == null:
		return
	_mouse_sens_mult = clampf(float(audio.get("mouse_sensitivity_mult")), 0.2, 2.5)
	_camera_sens_mult = clampf(float(audio.get("camera_sensitivity_mult")), 0.3, 2.5)
	_invert_camera_y = bool(audio.get("invert_camera_y"))


func _update_camera_follow(delta: float, is_sprinting: bool) -> void:
	var target_pos := global_position + Vector3(0.0, CAMERA_PIVOT_HEIGHT, 0.0)
	_cam_follow_pos.x = target_pos.x
	_cam_follow_pos.z = target_pos.z
	_cam_follow_pos.y = lerpf(_cam_follow_pos.y, target_pos.y, clampf(delta * 16.0, 0.0, 1.0))
	camera_pivot.global_position = _cam_follow_pos
	if player_camera != null:
		var target_fov := SPRINT_FOV if is_sprinting else BASE_FOV
		player_camera.fov = lerpf(player_camera.fov, target_fov, clampf(delta * 7.5, 0.0, 1.0))


func _handle_keyboard_camera_look(delta: float) -> void:
	var yaw_input := Input.get_axis("camera_left", "camera_right")
	var pitch_input := Input.get_axis("camera_up", "camera_down") if InputMap.has_action("camera_up") else 0.0
	if not is_zero_approx(yaw_input) or not is_zero_approx(pitch_input):
		var speed := camera_look_speed * _camera_sens_mult * delta
		var y_sign := -1.0 if _invert_camera_y else 1.0
		_yaw -= yaw_input * speed
		_pitch = clampf(
			_pitch - pitch_input * speed * 0.72 * y_sign,
			deg_to_rad(min_pitch_degrees),
			deg_to_rad(max_pitch_degrees)
		)
		camera_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
		camera_pivot.global_rotation.y = _yaw


func _apply_gravity_and_jump(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = 0.14
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= _gravity * gravity_multiplier * delta

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = 0.14
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		_play_audio("play_jump")


func _apply_movement(delta: float) -> void:
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var cam_basis := Basis(Vector3.UP, _yaw)
	var move_dir := (cam_basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

	var target_speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	var rate := acceleration if move_dir.length() > 0.01 else deceleration
	if not is_on_floor():
		rate *= air_control

	velocity.x = move_toward(velocity.x, move_dir.x * target_speed, rate * delta)
	velocity.z = move_toward(velocity.z, move_dir.z * target_speed, rate * delta)

	if move_dir.length() > 0.05:
		var target_angle := atan2(-move_dir.x, -move_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_angle, clampf(rotation_speed * delta, 0.0, 1.0))

	camera_pivot.global_rotation.y = _yaw


func _update_visual_animation(delta: float, vel: Vector3, grounded: bool, is_sprinting: bool = false) -> void:
	_idle_time += delta
	if _rig_controller != null and is_instance_valid(_rig_controller):
		_rig_controller.update_locomotion(delta, vel, grounded, false, is_sprinting)
		return
	var horiz_speed := Vector2(vel.x, vel.z).length()
	if grounded and horiz_speed > 0.25:
		_walk_cycle += delta * horiz_speed * 2.0
		visual_root.position.y = absf(sin(_walk_cycle)) * 0.045
	else:
		visual_root.position.y = sin(_idle_time * 2.2) * 0.02


func _play_land_squash() -> void:
	if _rig_controller != null and is_instance_valid(_rig_controller):
		_rig_controller.trigger_land()


func _tween_visual_scale(start_scale: Vector3, duration: float) -> void:
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	visual_root.scale = start_scale
	_scale_tween = create_tween()
	_scale_tween.set_trans(Tween.TRANS_CUBIC)
	_scale_tween.set_ease(Tween.EASE_OUT)
	_scale_tween.tween_property(visual_root, "scale", Vector3.ONE, duration)


func _play_audio(method_name: String) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method(method_name):
		audio.call(method_name)


func _ensure_input_actions() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("ensure_input_actions"):
		audio.ensure_input_actions()
		return
	_register_key_action("move_forward", [KEY_W, KEY_UP])
	_register_key_action("move_backward", [KEY_S, KEY_DOWN])
	_register_key_action("move_left", [KEY_A, KEY_LEFT])
	_register_key_action("move_right", [KEY_D, KEY_RIGHT])
	_register_key_action("jump", [KEY_SPACE])
	_register_key_action("sprint", [KEY_SHIFT])
	_register_key_action("interact", [KEY_E])
	_register_key_action("attack", [KEY_F])
	_register_key_action("camera_left", [KEY_Q])
	_register_key_action("camera_right", [KEY_R])


func _register_key_action(action_name: String, keys_list: Array[Key]) -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	for key_code in keys_list:
		var ev := InputEventKey.new()
		ev.physical_keycode = key_code
		InputMap.action_add_event(action_name, ev)
