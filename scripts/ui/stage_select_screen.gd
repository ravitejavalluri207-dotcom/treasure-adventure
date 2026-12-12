extends Control
## Separate Adventure Map stage selection screen showing 4 connected stages and the Main Treasure node.

signal stage_selected(level_data: LevelData, stage_data: StageData)
signal back_requested

@onready var level_banner: PanelContainer = %LevelBanner
@onready var level_icon: TextureRect = %LevelIcon
@onready var level_title_label: Label = %LevelTitleLabel
@onready var level_desc_label: Label = %LevelDescLabel
@onready var stage_progress_label: Label = %StageProgressLabel
@onready var stage_progress_bar: ProgressBar = %StageProgressBar
@onready var adventure_map_panel: PanelContainer = %AdventureMapPanel
@onready var map_subtitle: Label = %MapSubtitle
@onready var map_flow_container: HBoxContainer = %MapFlowContainer
@onready var selected_stage_panel: PanelContainer = %SelectedStagePanel
@onready var selected_stage_art: TextureRect = %SelectedStageArt
@onready var selected_stage_title: Label = %SelectedStageTitle
@onready var selected_stage_desc: Label = %SelectedStageDesc
@onready var selected_stage_meta: Label = %SelectedStageMeta
@onready var action_button: Button = %ActionButton
@onready var status_label: Label = %StatusLabel
@onready var back_to_levels_button: Button = %BackToLevelsButton

var _level_data: LevelData
var _selected_stage_id: String = ""
var _selected_is_treasure: bool = false
var _stage_entries: Array[Dictionary] = []
var _connector_bars: Array[ProgressBar] = []
var _treasure_entry: Dictionary = {}
var _status_tween: Tween
var _map_tween: Tween


func _ready() -> void:
	UIEffects.apply_ornate_panel(level_banner)
	UIEffects.apply_ornate_panel(adventure_map_panel)
	UIEffects.apply_ornate_panel(selected_stage_panel)
	UIEffects.setup_button_hover(action_button, true)
	UIEffects.setup_button_hover(back_to_levels_button)

	action_button.pressed.connect(_on_action_button_pressed)
	back_to_levels_button.pressed.connect(func() -> void: back_requested.emit())
	ProgressionManager.progression_updated.connect(_on_progression_updated)


## Loads `level_data`, rebuilds the connected 4-stage + Main Treasure adventure map, and picks default selection.
func load_level(level_data: LevelData) -> void:
	_level_data = level_data
	if _level_data == null:
		return

	_selected_is_treasure = false
	_selected_stage_id = _pick_default_stage_id(_level_data)
	_build_adventure_map()
	refresh()


## Refreshes header, map cards, connectors, treasure node, and detail banner.
func refresh() -> void:
	if not is_node_ready() or _level_data == null:
		return

	_level_data = ProgressionManager.get_level(_level_data.level_id)
	if _level_data == null:
		return

	var mode_name := ProgressionManager.get_mode_display_name()
	var done_count := ProgressionManager.get_completed_stage_count(_level_data.level_id)
	var total_count := _level_data.stages.size()

	level_icon.texture = _level_data.icon
	level_title_label.text = "%s – %s" % [_level_data.subtitle.to_upper(), _level_data.level_name]
	level_desc_label.text = _level_data.description
	stage_progress_label.text = "%s  •  %d / %d Stages Completed" % [mode_name, done_count, total_count]
	stage_progress_bar.max_value = maxf(float(total_count), 1.0)
	stage_progress_bar.value = float(done_count)
	map_subtitle.text = "%s EXPEDITION ROUTE  •  4 STAGES + MAIN TREASURE" % _level_data.level_name.to_upper()

	_refresh_map_nodes()
	_refresh_selected_detail_banner()


## Plays the adventure map open animation (staggered stage cards + animated path connections + unlock highlight).
func focus_default() -> void:
	refresh()
	status_label.text = ""
	status_label.modulate.a = 0.0
	_play_map_open_animation()

	var focus_btn: Button = null
	if _selected_is_treasure and _treasure_entry.has("button"):
		focus_btn = _treasure_entry["button"]
	else:
		for entry in _stage_entries:
			var st: StageData = entry["stage"]
			if st != null and st.stage_id == _selected_stage_id:
				focus_btn = entry["button"]
				break
	if focus_btn != null:
		focus_btn.grab_focus()
	else:
		back_to_levels_button.grab_focus()


func _pick_default_stage_id(level: LevelData) -> String:
	var new_stage := ProgressionManager.newly_unlocked_stage_id
	if not new_stage.is_empty():
		for st in level.stages:
			if st != null and st.stage_id == new_stage and ProgressionManager.is_stage_unlocked(level.level_id, st.stage_id):
				return new_stage

	if ProgressionManager.is_treasure_unlocked(level.level_id) and not ProgressionManager.is_treasure_collected(level.level_id):
		_selected_is_treasure = true
		return ""

	var fallback := ""
	for st in level.stages:
		if st == null:
			continue
		if fallback.is_empty():
			fallback = st.stage_id
		if ProgressionManager.is_stage_unlocked(level.level_id, st.stage_id) and not ProgressionManager.is_stage_completed(level.level_id, st.stage_id):
			return st.stage_id
	return fallback


func _build_adventure_map() -> void:
	for child in map_flow_container.get_children():
		child.queue_free()
	_stage_entries.clear()
	_connector_bars.clear()
	_treasure_entry.clear()

	if _level_data == null:
		return

	for i in _level_data.stages.size():
		var stage := _level_data.stages[i]
		if stage == null:
			continue

		var card := _create_stage_map_card(stage)
		map_flow_container.add_child(card["card"])
		_stage_entries.append(card)

		var conn := _create_connector_bar()
		map_flow_container.add_child(conn)
		_connector_bars.append(conn)

	var treasure_node := _create_treasure_map_card()
	map_flow_container.add_child(treasure_node["card"])
	_treasure_entry = treasure_node


func _create_stage_map_card(stage: StageData) -> Dictionary:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(182, 206)
	card.set_meta("skip_ornate_panel", true)

	var hit_btn := Button.new()
	hit_btn.flat = true
	hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_child(hit_btn)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	var top_lbl := Label.new()
	top_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_lbl.add_theme_font_size_override("font_size", 11)
	top_lbl.add_theme_color_override("font_color", _level_data.accent_color)
	top_lbl.text = "STAGE %d" % stage.stage_number
	vbox.add_child(top_lbl)

	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(148, 84)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var art_key := stage.artwork_id if not stage.artwork_id.is_empty() else stage.stage_id
	art.texture = LevelArtwork.get_stage_thumbnail(art_key)
	vbox.add_child(art)

	var name_lbl := Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.custom_minimum_size = Vector2(150, 34)
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", Color(0.97, 0.87, 0.54, 1))
	name_lbl.text = stage.stage_name
	vbox.add_child(name_lbl)

	var status_lbl := Label.new()
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 11)
	vbox.add_child(status_lbl)

	hit_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	card.pivot_offset = card.size * 0.5
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)

	hit_btn.mouse_entered.connect(func() -> void:
		UIEffects._play_ui_sound("play_ui_hover")
		_animate_card_hover(card, hit_btn, true)
	)
	hit_btn.mouse_exited.connect(func() -> void:
		_animate_card_hover(card, hit_btn, hit_btn.has_focus())
	)
	hit_btn.focus_entered.connect(func() -> void:
		_select_stage(stage.stage_id, false)
	)
	hit_btn.pressed.connect(func() -> void:
		UIEffects._play_ui_sound("play_ui_click")
		_on_stage_node_pressed(stage, card)
	)

	return {
		"stage": stage,
		"card": card,
		"button": hit_btn,
		"status_label": status_lbl,
	}


func _create_treasure_map_card() -> Dictionary:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(174, 206)
	card.set_meta("skip_ornate_panel", true)

	var hit_btn := Button.new()
	hit_btn.flat = true
	hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_child(hit_btn)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var top_lbl := Label.new()
	top_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_lbl.add_theme_font_size_override("font_size", 11)
	top_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.48, 1))
	top_lbl.text = "MAIN TREASURE"
	vbox.add_child(top_lbl)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(74, 74)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = LevelArtwork.get_treasure_icon(_level_data.level_id)
	vbox.add_child(icon)

	var name_lbl := Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.custom_minimum_size = Vector2(142, 34)
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.54, 1))
	name_lbl.text = _level_data.treasure_name
	vbox.add_child(name_lbl)

	var status_lbl := Label.new()
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 11)
	vbox.add_child(status_lbl)

	hit_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	card.pivot_offset = card.size * 0.5
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)

	hit_btn.mouse_entered.connect(func() -> void:
		UIEffects._play_ui_sound("play_ui_hover")
		_animate_card_hover(card, hit_btn, true)
	)
	hit_btn.mouse_exited.connect(func() -> void:
		_animate_card_hover(card, hit_btn, hit_btn.has_focus())
	)
	hit_btn.focus_entered.connect(func() -> void:
		_select_treasure_node(false)
	)
	hit_btn.pressed.connect(func() -> void:
		UIEffects._play_ui_sound("play_ui_click")
		_on_treasure_node_pressed(card)
	)

	return {
		"card": card,
		"button": hit_btn,
		"status_label": status_lbl,
	}


func _create_connector_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(26, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.max_value = 100.0
	bar.value = 0.0
	bar.show_percentage = false

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.09, 0.18, 0.9)
	bg.border_width_top = 1
	bg.border_width_bottom = 1
	bg.border_color = Color(0.45, 0.37, 0.22, 0.7)
	bg.corner_radius_top_left = 3
	bg.corner_radius_top_right = 3
	bg.corner_radius_bottom_right = 3
	bg.corner_radius_bottom_left = 3

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.32, 0.90, 0.80, 1.0)
	fill.corner_radius_top_left = 3
	fill.corner_radius_top_right = 3
	fill.corner_radius_bottom_right = 3
	fill.corner_radius_bottom_left = 3

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _refresh_map_nodes() -> void:
	if _level_data == null:
		return

	var new_stage := ProgressionManager.newly_unlocked_stage_id
	for i in _stage_entries.size():
		var entry := _stage_entries[i]
		var stage: StageData = entry["stage"]
		var card: PanelContainer = entry["card"]
		var status_lbl: Label = entry["status_label"]

		var unlocked := ProgressionManager.is_stage_unlocked(_level_data.level_id, stage.stage_id)
		var completed := ProgressionManager.is_stage_completed(_level_data.level_id, stage.stage_id)
		var is_selected := (not _selected_is_treasure) and (stage.stage_id == _selected_stage_id)
		var is_new := unlocked and stage.stage_id == new_stage

		card.modulate = Color.WHITE if unlocked else Color(0.60, 0.63, 0.72, 0.88)
		if completed:
			status_lbl.text = "COMPLETED ✓"
			status_lbl.add_theme_color_override("font_color", Color(0.36, 0.94, 0.84, 1))
		elif is_new:
			status_lbl.text = "★ NEWLY UNLOCKED"
			status_lbl.add_theme_color_override("font_color", Color(0.38, 0.96, 0.86, 1))
		elif unlocked:
			status_lbl.text = "UNLOCKED"
			status_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.46, 1))
		else:
			status_lbl.text = "LOCKED"
			status_lbl.add_theme_color_override("font_color", Color(0.7, 0.67, 0.64, 0.88))

		_apply_map_card_style(card, unlocked, completed, is_selected, is_new)
		card.scale = Vector2(1.05, 1.05) if is_selected else Vector2.ONE

		if i < _connector_bars.size():
			_connector_bars[i].set_meta("target_value", 100.0 if completed else 0.0)

	if not _treasure_entry.is_empty():
		var t_card: PanelContainer = _treasure_entry["card"]
		var t_lbl: Label = _treasure_entry["status_label"]
		var t_unlocked := ProgressionManager.is_treasure_unlocked(_level_data.level_id)
		var t_claimed := ProgressionManager.is_treasure_collected(_level_data.level_id)

		t_card.modulate = Color.WHITE if t_unlocked else Color(0.58, 0.61, 0.70, 0.88)
		if t_claimed:
			t_lbl.text = "CLAIMED ✓"
			t_lbl.add_theme_color_override("font_color", Color(0.36, 0.94, 0.84, 1))
		elif t_unlocked:
			t_lbl.text = "READY TO CLAIM!"
			t_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.46, 1))
		else:
			t_lbl.text = "LOCKED (4 Stages)"
			t_lbl.add_theme_color_override("font_color", Color(0.7, 0.67, 0.64, 0.88))

		_apply_map_card_style(t_card, t_unlocked, t_claimed, _selected_is_treasure, t_unlocked and not t_claimed)
		t_card.scale = Vector2(1.05, 1.05) if _selected_is_treasure else Vector2.ONE


func _apply_map_card_style(card: PanelContainer, unlocked: bool, completed: bool, selected: bool, highlighted: bool) -> void:
	var style: StyleBoxFlat = card.get_theme_stylebox("panel") as StyleBoxFlat
	if style == null or not card.has_theme_stylebox_override("panel"):
		style = StyleBoxFlat.new()
		style.corner_radius_top_left = 10
		style.corner_radius_top_right = 10
		style.corner_radius_bottom_right = 10
		style.corner_radius_bottom_left = 10
		style.border_width_left = 2
		style.border_width_top = 2
		style.border_width_right = 2
		style.border_width_bottom = 2
		style.content_margin_left = 12
		style.content_margin_top = 10
		style.content_margin_right = 12
		style.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", style)

	var base_tint := _level_data.card_tint if _level_data != null else Color(0.06, 0.1, 0.2, 1)
	base_tint.a = 0.94
	style.bg_color = base_tint.lightened(0.16 if selected else 0.0) if unlocked else Color(0.045, 0.055, 0.095, 0.88)

	if selected:
		style.border_color = Color(0.98, 0.86, 0.48, 1.0)
		style.shadow_color = Color(0.32, 0.92, 0.82, 0.34)
		style.shadow_size = 16
	elif highlighted:
		style.border_color = Color(0.32, 0.94, 0.84, 1.0)
		style.shadow_color = Color(0.32, 0.94, 0.84, 0.28)
		style.shadow_size = 12
	elif completed:
		style.border_color = Color(0.30, 0.84, 0.76, 0.88)
		style.shadow_color = Color(0.01, 0.02, 0.05, 0.55)
		style.shadow_size = 8
	elif unlocked:
		style.border_color = Color(0.76, 0.61, 0.29, 0.9)
		style.shadow_color = Color(0.01, 0.02, 0.05, 0.55)
		style.shadow_size = 8
	else:
		style.border_color = Color(0.38, 0.34, 0.26, 0.6)
		style.shadow_color = Color(0.01, 0.02, 0.05, 0.45)
		style.shadow_size = 5


func _animate_card_hover(card: PanelContainer, hit_btn: Button, hovered: bool) -> void:
	if not card.is_inside_tree():
		return
	var is_sel := false
	if not _treasure_entry.is_empty() and _treasure_entry["card"] == card:
		is_sel = _selected_is_treasure
	else:
		for entry in _stage_entries:
			if entry["card"] == card and entry["stage"] != null:
				is_sel = (not _selected_is_treasure) and (entry["stage"].stage_id == _selected_stage_id)
				break
	var target := Vector2(1.06, 1.06) if (is_sel or hovered or hit_btn.has_focus()) else Vector2.ONE
	card.pivot_offset = card.size * 0.5
	var tw := card.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", target, 0.13)


func _play_map_open_animation() -> void:
	if _map_tween != null and _map_tween.is_valid():
		_map_tween.kill()

	var nodes: Array[Control] = []
	for e in _stage_entries:
		nodes.append(e["card"])
	if not _treasure_entry.is_empty():
		nodes.append(_treasure_entry["card"])

	for bar in _connector_bars:
		bar.value = 0.0

	_map_tween = create_tween()
	_map_tween.set_trans(Tween.TRANS_CUBIC)
	_map_tween.set_ease(Tween.EASE_OUT)

	for i in nodes.size():
		var card := nodes[i]
		card.pivot_offset = card.size * 0.5
		var end_alpha := card.modulate.a
		var end_scale := card.scale
		card.modulate.a = 0.0
		card.scale = Vector2(0.88, 0.88)
		_map_tween.tween_property(card, "modulate:a", end_alpha, 0.18)
		_map_tween.parallel().tween_property(card, "scale", end_scale, 0.22)
		if i < _connector_bars.size():
			var target_val := float(_connector_bars[i].get_meta("target_value", 0.0))
			if target_val > 0.0:
				_map_tween.tween_property(_connector_bars[i], "value", target_val, 0.16)

	if not ProgressionManager.newly_unlocked_stage_id.is_empty():
		ProgressionManager.newly_unlocked_stage_id = ""


func _select_stage(stage_id: String, emit_sound: bool) -> void:
	_selected_is_treasure = false
	_selected_stage_id = stage_id
	_refresh_map_nodes()
	_refresh_selected_detail_banner()
	if emit_sound:
		UIEffects._play_ui_sound("play_ui_hover")


func _select_treasure_node(emit_sound: bool) -> void:
	_selected_is_treasure = true
	_refresh_map_nodes()
	_refresh_selected_detail_banner()
	if emit_sound:
		UIEffects._play_ui_sound("play_ui_hover")


func _refresh_selected_detail_banner() -> void:
	if _level_data == null:
		return

	if _selected_is_treasure:
		selected_stage_art.texture = LevelArtwork.get_treasure_icon(_level_data.level_id)
		selected_stage_title.text = "MAIN TREASURE — %s" % _level_data.treasure_name
		var t_unlocked := ProgressionManager.is_treasure_unlocked(_level_data.level_id)
		var t_claimed := ProgressionManager.is_treasure_collected(_level_data.level_id)
		if t_claimed:
			selected_stage_desc.text = "You have already claimed the %s and mastered %s!" % [_level_data.treasure_name, _level_data.level_name]
			selected_stage_meta.text = "Status: Claimed ✓  •  Main Level Completed"
			action_button.text = "TREASURE CLAIMED ✓"
			action_button.disabled = true
		elif t_unlocked:
			selected_stage_desc.text = "All 4 stages complete! Claim the %s to finish %s and unlock the next realm." % [_level_data.treasure_name, _level_data.level_name]
			selected_stage_meta.text = "Status: Ready to Claim ★"
			action_button.text = "CLAIM MAIN TREASURE"
			action_button.disabled = false
		else:
			var done := ProgressionManager.get_completed_stage_count(_level_data.level_id)
			selected_stage_desc.text = "Complete all 4 stages in %s to unlock this treasure." % _level_data.level_name
			selected_stage_meta.text = "Status: Locked (%d / 4 Stages Complete)" % done
			action_button.text = "LOCKED"
			action_button.disabled = true
		return

	var stage := ProgressionManager.get_stage(_level_data.level_id, _selected_stage_id)
	if stage == null and not _level_data.stages.is_empty():
		stage = _level_data.stages[0]
		_selected_stage_id = stage.stage_id
	if stage == null:
		return

	var art_key := stage.artwork_id if not stage.artwork_id.is_empty() else stage.stage_id
	selected_stage_art.texture = LevelArtwork.get_stage_thumbnail(art_key)
	selected_stage_title.text = "STAGE %d — %s" % [stage.stage_number, stage.stage_name]
	selected_stage_desc.text = stage.description

	var unlocked := ProgressionManager.is_stage_unlocked(_level_data.level_id, stage.stage_id)
	var completed := ProgressionManager.is_stage_completed(_level_data.level_id, stage.stage_id)
	if completed:
		selected_stage_meta.text = "Status: Completed ✓  •  Replayable"
		action_button.text = "REPLAY STAGE →"
		action_button.disabled = false
	elif unlocked:
		selected_stage_meta.text = "Status: Unlocked  •  Ready to Play"
		action_button.text = "ENTER STAGE →"
		action_button.disabled = false
	else:
		selected_stage_meta.text = "Status: Locked  •  Clear Stage %d to Unlock" % maxi(stage.stage_number - 1, 1)
		action_button.text = "STAGE LOCKED"
		action_button.disabled = true


func _on_stage_node_pressed(stage: StageData, card: PanelContainer) -> void:
	if not ProgressionManager.is_stage_unlocked(_level_data.level_id, stage.stage_id):
		_select_stage(stage.stage_id, false)
		_show_status("Stage %d (%s) is locked! Complete Stage %d first." % [stage.stage_number, stage.stage_name, maxi(stage.stage_number - 1, 1)])
		_play_locked_shake(card)
		return

	if _selected_is_treasure or _selected_stage_id != stage.stage_id:
		_select_stage(stage.stage_id, false)
		_show_status("Selected Stage %d: %s — Click again or press ENTER STAGE →" % [stage.stage_number, stage.stage_name])
		return

	stage_selected.emit(_level_data, stage)


func _on_treasure_node_pressed(card: PanelContainer) -> void:
	_select_treasure_node(false)
	if not ProgressionManager.is_treasure_unlocked(_level_data.level_id):
		_show_status("Complete all 4 stages of %s before claiming the %s." % [_level_data.level_name, _level_data.treasure_name])
		_play_locked_shake(card)
		return
	if ProgressionManager.is_treasure_collected(_level_data.level_id):
		_show_status("%s has already been claimed!" % _level_data.treasure_name)
		return
	_claim_main_treasure_with_animation(card)


func _on_action_button_pressed() -> void:
	if _level_data == null:
		return
	if _selected_is_treasure:
		if not _treasure_entry.is_empty():
			_on_treasure_node_pressed(_treasure_entry["card"])
		return
	var stage := ProgressionManager.get_stage(_level_data.level_id, _selected_stage_id)
	if stage == null or not ProgressionManager.is_stage_unlocked(_level_data.level_id, stage.stage_id):
		return
	stage_selected.emit(_level_data, stage)


func _claim_main_treasure_with_animation(card: PanelContainer) -> void:
	var next_id := ProgressionManager.collect_main_treasure(_level_data.level_id)
	refresh()
	AudioManager.play_victory()

	var celeb := create_tween()
	celeb.set_trans(Tween.TRANS_BACK)
	celeb.set_ease(Tween.EASE_OUT)
	celeb.tween_property(card, "scale", Vector2(1.16, 1.16), 0.24)
	celeb.tween_property(card, "scale", Vector2(1.05, 1.05), 0.26)

	if not next_id.is_empty():
		var next_lvl := ProgressionManager.get_level(next_id)
		if next_lvl != null:
			_show_status("Claimed %s! %s – %s is now unlocked!" % [_level_data.treasure_name, next_lvl.subtitle, next_lvl.level_name])
			return
	_show_status("Claimed %s! Congratulations—all 5 Main Levels completed!" % _level_data.treasure_name)


func _play_locked_shake(card: PanelContainer) -> void:
	if card == null or not card.is_inside_tree():
		return
	var shake := create_tween()
	shake.tween_property(card, "scale", Vector2(0.95, 0.95), 0.06)
	shake.tween_property(card, "scale", Vector2(1.03, 1.03), 0.07)
	shake.tween_property(card, "scale", Vector2.ONE, 0.08)


func _on_progression_updated(mode: String) -> void:
	if mode == ProgressionManager.get_active_mode() and visible:
		refresh()


func _show_status(message: String) -> void:
	status_label.text = message
	if _status_tween != null and _status_tween.is_valid():
		_status_tween.kill()
	status_label.modulate.a = 0.0
	_status_tween = create_tween()
	_status_tween.set_trans(Tween.TRANS_CUBIC)
	_status_tween.set_ease(Tween.EASE_OUT)
	_status_tween.tween_property(status_label, "modulate:a", 1.0, 0.22)
