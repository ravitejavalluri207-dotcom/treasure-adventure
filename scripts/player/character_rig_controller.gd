class_name CharacterRigController
extends Node3D
## Reusable animation & visual controller for semi-realistic playable character rigs and imported .glb models.

const _CharBuilder := preload("res://scripts/visuals/realistic_character_builder.gd")

@export var build_procedural_rig: bool = true
@export var is_female_character: bool = false
@export var idle_anim_name: String = "idle"
@export var walk_anim_name: String = "walk"
@export var run_anim_name: String = "run"
@export var jump_anim_name: String = "jump"
@export var attack_anim_name: String = "attack"

var hips_joint: Node3D
var chest_joint: Node3D
var head_joint: Node3D
var left_arm_joint: Node3D
var right_arm_joint: Node3D
var left_elbow_joint: Node3D
var right_elbow_joint: Node3D
var left_leg_joint: Node3D
var right_leg_joint: Node3D
var left_knee_joint: Node3D
var right_knee_joint: Node3D
var left_foot_joint: Node3D
var right_foot_joint: Node3D
var cloak_joint: Node3D
var cloak_lower_joint: Node3D

var _anim_player: AnimationPlayer
var _cycle: float = 0.0
var _idle_t: float = 0.0
var _base_hips_y: float = 0.90
var _cached_materials: Dictionary = {}
var _silhouette_active: bool = false
var _sprint_blend: float = 0.0
var _attack_timer: float = 0.0
var _attack_duration: float = 0.36
var _interact_timer: float = 0.0
var _interact_duration: float = 0.28
var _land_timer: float = 0.0
var _land_duration: float = 0.24
var _driven_externally: bool = false


func _ready() -> void:
	if build_procedural_rig:
		_CharBuilder.build_character_rig(self, is_female_character)
	_bind_joints()
	if hips_joint != null:
		_base_hips_y = hips_joint.position.y
	_anim_player = _find_animation_player(self)
	play_idle()


func _process(delta: float) -> void:
	if _driven_externally:
		_driven_externally = false
		return
	# Keep character preview (e.g., Character Select turntable) naturally breathing in idle
	if _anim_player == null or _anim_player.current_animation.is_empty():
		_animate_joints(delta, 0.0, 0.0, true)


func _bind_joints() -> void:
	hips_joint = get_node_or_null("Hips") as Node3D
	chest_joint = get_node_or_null("Hips/Chest") as Node3D
	head_joint = get_node_or_null("Hips/Chest/Head") as Node3D
	left_arm_joint = get_node_or_null("Hips/Chest/LeftArm") as Node3D
	right_arm_joint = get_node_or_null("Hips/Chest/RightArm") as Node3D
	left_elbow_joint = get_node_or_null("Hips/Chest/LeftArm/LeftElbow") as Node3D
	right_elbow_joint = get_node_or_null("Hips/Chest/RightArm/RightElbow") as Node3D
	left_leg_joint = get_node_or_null("Hips/LeftLeg") as Node3D
	right_leg_joint = get_node_or_null("Hips/RightLeg") as Node3D
	left_knee_joint = get_node_or_null("Hips/LeftLeg/LeftKnee") as Node3D
	right_knee_joint = get_node_or_null("Hips/RightLeg/RightKnee") as Node3D
	left_foot_joint = get_node_or_null("Hips/LeftLeg/LeftKnee/LeftFoot") as Node3D
	right_foot_joint = get_node_or_null("Hips/RightLeg/RightKnee/RightFoot") as Node3D
	cloak_joint = get_node_or_null("Hips/Chest/Cloak") as Node3D
	cloak_lower_joint = get_node_or_null("Hips/Chest/Cloak/CloakLower") as Node3D


## Plays the idle animation cleanly (used in character preview and while standing still).
func play_idle() -> void:
	var clip := _resolve_anim_name([idle_anim_name, "Idle", "IDLE"])
	if _anim_player != null and not clip.is_empty():
		if _anim_player.current_animation != clip:
			_anim_player.play(clip, 0.22)


## Triggers a grounded sword/strike animation on the character rig.
func trigger_attack() -> void:
	_attack_timer = _attack_duration
	var aclip := _resolve_anim_name([attack_anim_name, "Attack", "ATTACK", "Slash"])
	if _anim_player != null and not aclip.is_empty():
		_anim_player.play(aclip, 0.08)


## Triggers a natural reach/interact gesture on the right arm and torso.
func trigger_interact() -> void:
	_interact_timer = _interact_duration


## Triggers a realistic knee/hip weight absorption when landing from a jump.
func trigger_land() -> void:
	_land_timer = _land_duration


## Updates locomotion/idle/jump/action animations smoothly from velocity and grounded state.
func update_locomotion(delta: float, velocity: Vector3, grounded: bool, preview_mode: bool = false, is_sprinting: bool = false) -> void:
	_driven_externally = true
	if _attack_timer > 0.0:
		_attack_timer = maxf(_attack_timer - delta, 0.0)
	if _interact_timer > 0.0:
		_interact_timer = maxf(_interact_timer - delta, 0.0)
	if _land_timer > 0.0:
		_land_timer = maxf(_land_timer - delta, 0.0)

	var speed := Vector2(velocity.x, velocity.z).length()
	var wants_sprint := is_sprinting or speed > 7.2
	var target_sprint := 1.0 if (grounded and speed > 0.5 and wants_sprint) else 0.0
	_sprint_blend = lerpf(_sprint_blend, target_sprint, clampf(delta * 8.0, 0.0, 1.0))

	if _anim_player != null and _attack_timer <= 0.05:
		if not grounded and not preview_mode:
			var jclip := _resolve_anim_name([jump_anim_name, "Jump", "JUMP", "Fall"])
			if not jclip.is_empty() and _anim_player.current_animation != jclip:
				_anim_player.play(jclip, 0.14)
			_anim_player.speed_scale = 1.0
		elif speed > 0.35:
			var rclip := _resolve_anim_name([run_anim_name, "Run", "RUN"]) if wants_sprint else ""
			var wclip := rclip if not rclip.is_empty() else _resolve_anim_name([walk_anim_name, "Walk", "Run", "WALK"])
			if not wclip.is_empty():
				if _anim_player.current_animation != wclip:
					_anim_player.play(wclip, 0.18)
				_anim_player.speed_scale = clampf(speed / (7.5 if wants_sprint else 5.2), 0.78, 1.65)
		else:
			_anim_player.speed_scale = 1.0
			play_idle()

	_animate_joints(delta, speed, velocity.y, grounded or preview_mode)


## Applies or clears a dark silhouette material override (for locked preview characters).
func set_locked_silhouette(locked: bool) -> void:
	if _silhouette_active == locked:
		return
	_silhouette_active = locked
	var sil_mat: StandardMaterial3D = null
	if locked:
		sil_mat = StandardMaterial3D.new()
		sil_mat.albedo_color = Color(0.06, 0.08, 0.12, 1.0)
		sil_mat.roughness = 0.62
		sil_mat.metallic = 0.18
		sil_mat.rim_enabled = true
		sil_mat.rim = 0.38
		sil_mat.rim_tint = 0.55
	_apply_silhouette_recursive(self, locked, sil_mat)


## Applies a subtle secondary player clasp/lantern accent in co-op if both players pick the same hero.
func apply_coop_accent_badge(enabled: bool) -> void:
	if not enabled:
		return
	var lamp := find_child("LanternOrb", true, false) as MeshInstance3D
	if lamp != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.86, 0.66, 0.28, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.82, 0.56, 0.20, 1.0)
		mat.emission_energy_multiplier = 1.4
		lamp.material_override = mat


func _animate_joints(delta: float, speed: float, vertical_vel: float, grounded: bool) -> void:
	if hips_joint == null:
		return

	var k := clampf(delta * 13.0, 0.0, 1.0)
	var slow_k := clampf(delta * 6.5, 0.0, 1.0)
	var land_dip := 0.0
	if _land_timer > 0.0:
		var lt := 1.0 - (_land_timer / _land_duration)
		land_dip = sin(lt * PI) * 0.11

	var target_hips_y := _base_hips_y - land_dip
	var target_hips_rot_y := 0.0
	var target_hips_rot_z := 0.0
	var target_chest_x := -land_dip * 1.15 # Forward lean on landing absorption
	var target_chest_y := 0.0
	var target_head_x := 0.0
	var target_head_y := 0.0

	var target_arm_l_x := -0.04
	var target_arm_r_x := 0.03
	var target_arm_l_z := 0.07
	var target_arm_r_z := -0.07
	var target_elbow_l_x := 0.24
	var target_elbow_r_x := 0.22

	var target_leg_l_x := 0.0
	var target_leg_r_x := 0.0
	var target_knee_l_x := -0.04 - land_dip * 3.8
	var target_knee_r_x := -0.04 - land_dip * 3.8
	var target_foot_l_x := land_dip * 1.8
	var target_foot_r_x := land_dip * 1.8

	var target_cloak_x := -0.07
	var target_cloak_lower_x := -0.04

	if not grounded:
		# Athletic mid-air jump / fall pose
		var rising := clampf(vertical_vel / 7.0, -1.0, 1.0)
		var rise_t := (rising + 1.0) * 0.5
		target_hips_y = _base_hips_y + 0.03
		target_chest_x = lerpf(-0.18, -0.06, rise_t)
		target_head_x = lerpf(0.08, -0.04, rise_t)
		target_arm_l_x = lerpf(0.28, 0.65, rise_t)
		target_arm_r_x = lerpf(-0.18, -0.26, rise_t)
		target_arm_l_z = 0.22
		target_arm_r_z = -0.22
		target_elbow_l_x = lerpf(0.65, 0.85, rise_t)
		target_elbow_r_x = lerpf(0.55, 0.72, rise_t)
		target_leg_l_x = lerpf(0.28, 0.55, rise_t)
		target_leg_r_x = lerpf(-0.15, -0.30, rise_t)
		target_knee_l_x = lerpf(-0.55, -0.92, rise_t)
		target_knee_r_x = lerpf(-0.35, -0.45, rise_t)
		target_foot_l_x = -0.25
		target_foot_r_x = -0.20
		target_cloak_x = -0.58 if rising < 0.0 else -0.30
		target_cloak_lower_x = -0.35 if rising < 0.0 else -0.18
	elif speed > 0.35:
		# Grounded human walk / jog / sprint with realistic knee flexion & pelvic counter-rotation
		var stride_rate := lerpf(1.32, 1.56, _sprint_blend)
		_cycle += delta * speed * stride_rate
		var s := sin(_cycle)
		var c := cos(_cycle)
		var double_step := absf(c)

		var leg_amp := lerpf(0.46, 0.72, _sprint_blend)
		var arm_amp := lerpf(0.38, 0.68, _sprint_blend)
		var bob := -double_step * lerpf(0.028, 0.055, _sprint_blend)

		target_hips_y = _base_hips_y + bob - land_dip
		target_hips_rot_y = s * lerpf(0.055, 0.095, _sprint_blend)
		target_hips_rot_z = c * lerpf(0.025, 0.042, _sprint_blend)

		target_chest_x = lerpf(-0.07, -0.20, _sprint_blend) - land_dip * 0.7
		target_chest_y = -s * lerpf(0.075, 0.13, _sprint_blend)
		target_head_x = -target_chest_x * 0.68

		# Thigh stride
		target_leg_l_x = s * leg_amp
		target_leg_r_x = -s * leg_amp

		# Knee bends strongly during forward swing phase (c > 0 when leg moves back->front) and absorbs heel strike
		var l_swing := clampf(c, 0.0, 1.0)
		var r_swing := clampf(-c, 0.0, 1.0)
		var l_stance_yield := clampf(-s, 0.0, 1.0) * 0.16
		var r_stance_yield := clampf(s, 0.0, 1.0) * 0.16
		target_knee_l_x = -lerpf(0.06, 0.12, _sprint_blend) - l_swing * lerpf(0.68, 1.05, _sprint_blend) - l_stance_yield - land_dip * 2.5
		target_knee_r_x = -lerpf(0.06, 0.12, _sprint_blend) - r_swing * lerpf(0.68, 1.05, _sprint_blend) - r_stance_yield - land_dip * 2.5

		# Ankle pitch: toes lift on heel strike, push off at back
		target_foot_l_x = s * 0.24 - l_swing * 0.22
		target_foot_r_x = -s * 0.24 - r_swing * 0.22

		# Natural opposing arm swing with realistic elbow bend
		target_arm_l_x = -s * arm_amp
		target_arm_r_x = s * arm_amp
		target_arm_l_z = lerpf(0.08, 0.14, _sprint_blend)
		target_arm_r_z = -lerpf(0.08, 0.14, _sprint_blend)
		target_elbow_l_x = lerpf(0.32, 0.92, _sprint_blend) + clampf(-s, 0.0, 1.0) * 0.28
		target_elbow_r_x = lerpf(0.32, 0.92, _sprint_blend) + clampf(s, 0.0, 1.0) * 0.28

		# Two-segment cloak trail & rhythmic lag
		target_cloak_x = -lerpf(0.22, 0.50, _sprint_blend) - double_step * 0.10
		target_cloak_lower_x = -lerpf(0.10, 0.28, _sprint_blend) - absf(sin(_cycle - 0.7)) * 0.14
	else:
		# Grounded relaxed adventurer idle (subtle breathing, asymmetric stance weight, gentle head look)
		_idle_t += delta
		var breath := sin(_idle_t * 1.85)
		var shift := sin(_idle_t * 0.55)
		target_hips_y = _base_hips_y + breath * 0.008 - land_dip
		target_hips_rot_z = shift * 0.018
		target_hips_rot_y = 0.04 + shift * 0.025
		target_chest_x = -0.02 + breath * 0.015 - land_dip * 0.5
		target_chest_y = -0.03 + sin(_idle_t * 0.75) * 0.022
		target_head_x = sin(_idle_t * 1.1) * 0.018
		target_head_y = sin(_idle_t * 0.62) * 0.055
		target_arm_l_x = -0.04 + breath * 0.015
		target_arm_r_x = 0.03 - breath * 0.015
		target_arm_l_z = 0.075
		target_arm_r_z = -0.075
		target_elbow_l_x = 0.24 + breath * 0.02
		target_elbow_r_x = 0.22 + breath * 0.02
		target_leg_l_x = 0.03
		target_leg_r_x = -0.03
		target_knee_l_x = -0.05 - land_dip * 3.0
		target_knee_r_x = -0.04 - land_dip * 3.0
		target_cloak_x = -0.07 - breath * 0.02
		target_cloak_lower_x = -0.04 - sin(_idle_t * 1.85 - 0.8) * 0.025

	# Upper-body slash / interact overlay
	var blend_speed := k
	if _attack_timer > 0.0:
		var ap := 1.0 - (_attack_timer / _attack_duration)
		var swing_curve := sin(ap * PI)
		var windup := -0.45 if ap < 0.24 else 0.0
		target_arm_r_x = lerpf(target_arm_r_x, 1.35 - ap * 0.85 + windup, clampf(swing_curve * 1.35, 0.0, 1.0))
		target_arm_r_z = lerpf(target_arm_r_z, -0.42 * swing_curve, 0.85)
		target_elbow_r_x = lerpf(target_elbow_r_x, 0.45 + 0.55 * (1.0 - ap), 0.9)
		target_arm_l_x = lerpf(target_arm_l_x, -0.28 * swing_curve, 0.7)
		target_chest_y += lerpf(-0.28, 0.48, ap) * swing_curve
		target_chest_x -= 0.16 * swing_curve
		blend_speed = clampf(delta * 22.0, 0.0, 1.0)
	elif _interact_timer > 0.0:
		var ip := sin((1.0 - (_interact_timer / _interact_duration)) * PI)
		target_arm_r_x = lerpf(target_arm_r_x, 0.88, ip)
		target_elbow_r_x = lerpf(target_elbow_r_x, 0.48, ip)
		target_chest_x -= 0.10 * ip
		blend_speed = clampf(delta * 16.0, 0.0, 1.0)

	hips_joint.position.y = lerpf(hips_joint.position.y, target_hips_y, blend_speed)
	hips_joint.rotation.y = lerpf(hips_joint.rotation.y, target_hips_rot_y, blend_speed)
	hips_joint.rotation.z = lerpf(hips_joint.rotation.z, target_hips_rot_z, blend_speed)

	if chest_joint != null:
		chest_joint.rotation.x = lerpf(chest_joint.rotation.x, target_chest_x, blend_speed)
		chest_joint.rotation.y = lerpf(chest_joint.rotation.y, target_chest_y, blend_speed)
	if head_joint != null:
		head_joint.rotation.x = lerpf(head_joint.rotation.x, target_head_x, slow_k)
		head_joint.rotation.y = lerpf(head_joint.rotation.y, target_head_y, slow_k)
	if left_arm_joint != null:
		left_arm_joint.rotation.x = lerpf(left_arm_joint.rotation.x, target_arm_l_x, blend_speed)
		left_arm_joint.rotation.z = lerpf(left_arm_joint.rotation.z, target_arm_l_z, slow_k)
	if right_arm_joint != null:
		right_arm_joint.rotation.x = lerpf(right_arm_joint.rotation.x, target_arm_r_x, blend_speed)
		right_arm_joint.rotation.z = lerpf(right_arm_joint.rotation.z, target_arm_r_z, slow_k)
	if left_elbow_joint != null:
		left_elbow_joint.rotation.x = lerpf(left_elbow_joint.rotation.x, target_elbow_l_x, blend_speed)
	if right_elbow_joint != null:
		right_elbow_joint.rotation.x = lerpf(right_elbow_joint.rotation.x, target_elbow_r_x, blend_speed)
	if left_leg_joint != null:
		left_leg_joint.rotation.x = lerpf(left_leg_joint.rotation.x, target_leg_l_x, blend_speed)
	if right_leg_joint != null:
		right_leg_joint.rotation.x = lerpf(right_leg_joint.rotation.x, target_leg_r_x, blend_speed)
	if left_knee_joint != null:
		left_knee_joint.rotation.x = lerpf(left_knee_joint.rotation.x, target_knee_l_x, blend_speed)
	if right_knee_joint != null:
		right_knee_joint.rotation.x = lerpf(right_knee_joint.rotation.x, target_knee_r_x, blend_speed)
	if left_foot_joint != null:
		left_foot_joint.rotation.x = lerpf(left_foot_joint.rotation.x, target_foot_l_x, blend_speed)
	if right_foot_joint != null:
		right_foot_joint.rotation.x = lerpf(right_foot_joint.rotation.x, target_foot_r_x, blend_speed)
	if cloak_joint != null:
		cloak_joint.rotation.x = lerpf(cloak_joint.rotation.x, target_cloak_x, slow_k)
	if cloak_lower_joint != null:
		cloak_lower_joint.rotation.x = lerpf(cloak_lower_joint.rotation.x, target_cloak_lower_x, slow_k)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _resolve_anim_name(candidates: Array[String]) -> String:
	if _anim_player == null:
		return ""
	for c in candidates:
		if not c.is_empty() and _anim_player.has_animation(c):
			return c
	return ""


func _apply_silhouette_recursive(node: Node, locked: bool, sil_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var key := mi.get_instance_id()
		if locked:
			if not _cached_materials.has(key):
				_cached_materials[key] = mi.material_override
			mi.material_override = sil_mat
		elif _cached_materials.has(key):
			mi.material_override = _cached_materials[key]
	for child in node.get_children():
		_apply_silhouette_recursive(child, locked, sil_mat)
