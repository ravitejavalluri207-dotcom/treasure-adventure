extends BaseStageController
## Stage 4 & Vault Treasure Room controller: enforces Vault challenge + Guardian defeat before claiming the Main Treasure.

@onready var vault_columns: Node3D = get_node_or_null("VaultColumns") as Node3D
@onready var treasure_pedestal: Node3D = find_child("MainTreasurePedestal", true, false) as Node3D

@export var required_guardian_node: NodePath
@export var gate_node: NodePath
@export var switch_paths: Array[NodePath] = []
@export var next_level_id: String = "level_2"


func _on_stage_ready() -> void:
	if level_id == "level_1" and stage_id == "level_1_stage_4":
		stage_title = "TREASURE ROOM"
		objective_text = "Unseal both Vault Switches, defeat the Treasure Guardian, and claim the Emerald Compass!"
		next_stage_id = ""
		music_track = "temple"
		if vault_columns != null and vault_columns.get_child_count() == 0:
			_spawn_vault_columns()

	if treasure_pedestal != null and treasure_pedestal.has_signal("treasure_claimed"):
		treasure_pedestal.treasure_claimed.connect(_on_main_treasure_claimed)
	if hud != null and hud.has_signal("next_level_requested"):
		hud.next_level_requested.connect(_on_next_level_requested)

	# Wire switches / vault seal objective
	var switches: Array[Node] = []
	for sp in switch_paths:
		var sw := get_node_or_null(sp)
		if sw != null:
			switches.append(sw)
	if switches.is_empty():
		_collect_nodes_with_signal(self, "activated", switches)

	if not switches.is_empty():
		register_objective("vault_seals", "Vault Seals", switches.size())
		for sw in switches:
			if sw.has_signal("activated"):
				sw.activated.connect(func(_n: Node) -> void: advance_objective("vault_seals", 1))

	# Wire guardian defeat objective
	var guardians: Array[Node] = []
	var explicit_guardian := get_node_or_null(required_guardian_node)
	if explicit_guardian != null:
		guardians.append(explicit_guardian)
	else:
		_collect_nodes_with_signal(self, "defeated", guardians)

	if not guardians.is_empty():
		register_objective("guardian", "Defeat Guardian", guardians.size())
		for g in guardians:
			if g.has_signal("defeated"):
				g.defeated.connect(func(_name: String) -> void: advance_objective("guardian", 1))


func _collect_nodes_with_signal(root_node: Node, sig_name: String, out_list: Array[Node]) -> void:
	for child in root_node.get_children():
		if child.has_signal(sig_name):
			out_list.append(child)
		if child.get_child_count() > 0:
			_collect_nodes_with_signal(child, sig_name, out_list)


func _on_main_treasure_claimed() -> void:
	complete_current_stage()


func _show_completion_ui() -> void:
	if hud == null:
		return

	var level_data := ProgressionManager.get_level(level_id)
	var unlocked_next_id := ProgressionManager.collect_main_treasure(level_id)
	var next_level := _resolve_next_level(unlocked_next_id)
	var is_final := (next_level == null)
	var is_realm_complete := ProgressionManager.is_level_completed(level_id)

	var level_num := level_data.level_number if level_data != null else 1
	var level_display := ("%s – %s" % [level_data.subtitle, level_data.level_name]) if level_data != null else level_id.to_upper()
	var treasure_title := level_data.treasure_name if level_data != null else "Main Treasure"
	var reward_icon: Texture2D = LevelArtwork.get_treasure_icon(level_id)
	if reward_icon == null and level_data != null:
		reward_icon = level_data.icon

	var banner_tag := "REALM CONQUERED  •  MAIN LEVEL %d COMPLETE" % level_num
	var title_text := "LEVEL COMPLETED!"
	var unlock_text := ""
	var next_button_text := ""
	var can_start_next := NetworkManager.is_host_or_offline()

	if is_final and is_realm_complete:
		banner_tag = "ALL 5 REALMS CONQUERED  •  MASTER OF TREASURE ADVENTURE"
		title_text = "FINAL VICTORY!"
		unlock_text = "★ GRAND ADVENTURE COMPLETE! All 5 Main Levels & Treasures Claimed! ★"
	elif next_level != null and ProgressionManager.is_level_unlocked(next_level.level_id):
		unlock_text = "★ NEXT LEVEL UNLOCKED: %s – %s ★" % [next_level.subtitle, next_level.level_name]
		if can_start_next:
			next_button_text = "START LEVEL %d — %s  →" % [next_level.level_number, next_level.level_name.to_upper()]
		else:
			next_button_text = "START LEVEL %d (HOST ONLY)" % next_level.level_number
	else:
		unlock_text = "Complete all 4 stages in %s to claim the Main Treasure and unlock the next level." % level_display

	if not ProgressionManager.newly_unlocked_character_id.is_empty():
		var new_char := ProgressionManager.get_character(ProgressionManager.newly_unlocked_character_id)
		if new_char != null:
			unlock_text += "\n★ NEW PLAYABLE HERO UNLOCKED: %s ★" % new_char.display_name

	var info := {
		"is_final_victory": is_final and is_realm_complete,
		"banner_tag": banner_tag,
		"title": title_text,
		"level_name": level_display,
		"reward_text": "Treasure Reward: %s" % treasure_title,
		"stages_text": _build_stages_summary_text(level_data),
		"rewards_summary_text": _build_rewards_summary_text(treasure_title, is_final and is_realm_complete),
		"unlock_text": unlock_text,
		"reward_icon": reward_icon,
		"next_level_button_text": next_button_text,
		"can_start_next_level": can_start_next,
	}
	hud.show_victory_screen(info)


func _on_next_level_requested() -> void:
	if NetworkManager.is_multiplayer_active() and not NetworkManager.is_host_or_offline():
		if hud != null:
			hud.show_toast("Only the Host can start the next level in Co-op.")
		return

	var next_level := _resolve_next_level("")
	if next_level == null or next_level.stages.is_empty():
		_return_to_level_select()
		return
	if not ProgressionManager.is_level_unlocked(next_level.level_id):
		if hud != null:
			hud.show_toast("%s is still locked! Complete all 4 stages first." % next_level.subtitle)
		return

	if ProgressionManager.newly_unlocked_level_id == next_level.level_id:
		ProgressionManager.newly_unlocked_level_id = ""

	var first_stage: StageData = next_level.stages[0]
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if NetworkManager.is_multiplayer_active():
		NetworkManager.start_stage_for_all(first_stage.scene_path, next_level.level_id, first_stage.stage_id)
	else:
		SceneTransition.transition_to_scene(
			first_stage.scene_path,
			"Entering %s — %s..." % [next_level.subtitle, first_stage.stage_name]
		)


func _resolve_next_level(unlocked_next_id: String) -> LevelData:
	if not unlocked_next_id.is_empty():
		var direct := ProgressionManager.get_level(unlocked_next_id)
		if direct != null:
			return direct
	if ProgressionManager.catalog != null:
		var catalog_next := ProgressionManager.catalog.get_next_level(level_id)
		if catalog_next != null:
			return catalog_next
	if not next_level_id.is_empty():
		return ProgressionManager.get_level(next_level_id)
	return null


func _build_stages_summary_text(level_data: LevelData) -> String:
	if level_data == null or level_data.stages.is_empty():
		return "Completed Stages:\n✓ Stage 4 – Treasure Room"

	var lines: Array[String] = []
	var completed_count := 0
	for stage in level_data.stages:
		var done := ProgressionManager.is_stage_completed(level_id, stage.stage_id)
		if done:
			completed_count += 1
		var icon := "✓" if done else "○"
		lines.append("%s Stage %d: %s" % [icon, stage.stage_number, stage.stage_name])
	return "Completed Stages (%d / %d):\n%s" % [completed_count, level_data.stages.size(), "\n".join(lines)]


func _build_rewards_summary_text(treasure_title: String, include_all_realms: bool) -> String:
	var coins_run := _local_player.coins if _local_player != null else 0
	var total_coins := ProgressionManager.get_total_saved_coins()
	var lines: Array[String] = [
		"Main Treasure: %s" % treasure_title,
		"Stage Coins: %d  (Realm Total: %d)" % [coins_run, total_coins],
		"Vault Challenge: Cleared",
	]
	if include_all_realms:
		var relic_names: Array[String] = []
		for lvl in ProgressionManager.get_levels():
			if ProgressionManager.is_treasure_collected(lvl.level_id):
				relic_names.append(lvl.treasure_name)
		if not relic_names.is_empty():
			lines.append("Relics Held (%d/5): %s" % [relic_names.size(), ", ".join(relic_names)])
	elif not ProgressionManager.newly_unlocked_character_id.is_empty():
		var new_char := ProgressionManager.get_character(ProgressionManager.newly_unlocked_character_id)
		if new_char != null:
			lines.append("Hero Unlocked: %s" % new_char.display_name)
	return "Collected Rewards:\n" + "\n".join(lines)


func _spawn_vault_columns() -> void:
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.28, 0.25, 0.22, 1)
	stone_mat.roughness = 0.85

	var pillar_mesh := CylinderMesh.new()
	pillar_mesh.top_radius = 0.48
	pillar_mesh.bottom_radius = 0.58
	pillar_mesh.height = 5.0
	pillar_mesh.radial_segments = 10
	pillar_mesh.material = stone_mat

	var pillar_shape := CylinderShape3D.new()
	pillar_shape.radius = 0.58
	pillar_shape.height = 5.0

	for z_pos: float in [13.0, 5.0, -9.0, -16.5]:
		for x_pos: float in [-8.5, 8.5]:
			var body := StaticBody3D.new()
			body.position = Vector3(x_pos, 2.5, z_pos)

			var col := CollisionShape3D.new()
			col.shape = pillar_shape
			body.add_child(col)

			var mesh_inst := MeshInstance3D.new()
			mesh_inst.mesh = pillar_mesh
			body.add_child(mesh_inst)
			vault_columns.add_child(body)
