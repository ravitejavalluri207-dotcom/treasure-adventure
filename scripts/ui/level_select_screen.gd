extends Control
## Main Level Selection screen displaying 5 uniquely styled realms with status, progress, and unlock highlights.

signal level_selected(level_data: LevelData)
signal change_character_requested
signal back_requested

@onready var header_label: Label = %HeaderLabel
@onready var mode_progress_label: Label = %ModeProgressLabel
@onready var levels_grid: GridContainer = %LevelsGrid
@onready var status_label: Label = %StatusLabel
@onready var back_button: Button = %BackButton
@onready var heroes_button: Button = %HeroesButton
@onready var reset_button: Button = %ResetButton

var _selected_level_id: String = "level_1"
var _level_cards: Dictionary = {}
var _status_tween: Tween
var _highlight_tween: Tween


func _ready() -> void:
	UIEffects.setup_button_hover(back_button)
	UIEffects.setup_button_hover(heroes_button)
	UIEffects.setup_button_hover(reset_button)
	UIEffects.apply_ornate_panel($RootVBox/HeaderBanner as PanelContainer)

	back_button.pressed.connect(func() -> void: back_requested.emit())
	heroes_button.pressed.connect(func() -> void: change_character_requested.emit())
	reset_button.pressed.connect(_on_reset_pressed)

	ProgressionManager.progression_updated.connect(_on_progression_updated)
	get_viewport().size_changed.connect(_update_responsive_columns)

	_build_level_cards()
	_update_responsive_columns()
	refresh()


## Refreshes all 5 level cards, progress indicators, and newly-unlocked highlights.
func refresh() -> void:
	if not is_node_ready():
		return

	var levels := ProgressionManager.get_levels()
	if levels.is_empty():
		return

	var new_unlock := ProgressionManager.newly_unlocked_level_id
	if not new_unlock.is_empty() and ProgressionManager.is_level_unlocked(new_unlock):
		_selected_level_id = new_unlock
	elif not ProgressionManager.is_level_unlocked(_selected_level_id):
		_selected_level_id = levels[0].level_id

	var mode_name := ProgressionManager.get_mode_display_name()
	var unlocked_count := ProgressionManager.get_unlocked_level_count()
	var completed_count := 0
	for lvl in levels:
		if lvl != null and ProgressionManager.is_level_completed(lvl.level_id):
			completed_count += 1
	var saved_coins := ProgressionManager.get_total_saved_coins()
	header_label.text = "WORLD ATLAS  •  %s" % mode_name
	mode_progress_label.text = "Realms: %d / %d Unlocked  •  %d Completed  •  Coins: %d" % [
		unlocked_count,
		levels.size(),
		completed_count,
		saved_coins,
	]

	var active_hero := ProgressionManager.get_selected_character()
	if heroes_button != null and active_hero != null:
		if not ProgressionManager.newly_unlocked_character_id.is_empty():
			heroes_button.text = "★ NEW HERO UNLOCKED ★"
		else:
			heroes_button.text = "HERO: %s" % active_hero.display_name.to_upper()

	_refresh_level_cards(levels)


## Animates card entrance and highlights any newly unlocked level when shown.
func focus_default() -> void:
	var new_unlock := ProgressionManager.newly_unlocked_level_id
	var new_char := ProgressionManager.newly_unlocked_character_id
	refresh()
	if not new_char.is_empty():
		var c := ProgressionManager.get_character(new_char)
		if c != null:
			_show_status("NEW LEVEL & HERO UNLOCKED! %s joined your roster — click HERO to equip!" % c.display_name)
			ProgressionManager.newly_unlocked_level_id = ""
	elif not new_unlock.is_empty() and _level_cards.has(new_unlock):
		var unlocked_lvl := ProgressionManager.get_level(new_unlock)
		if unlocked_lvl != null:
			_show_status("NEW REALM UNLOCKED: %s – %s!" % [unlocked_lvl.subtitle, unlocked_lvl.level_name])
			ProgressionManager.newly_unlocked_level_id = ""
	else:
		status_label.text = ""
		status_label.modulate.a = 0.0

	_play_cards_entrance(new_unlock)
	if _level_cards.has(_selected_level_id):
		var btn: Button = _level_cards[_selected_level_id]["button"]
		btn.grab_focus()


func _build_level_cards() -> void:
	for child in levels_grid.get_children():
		child.queue_free()
	_level_cards.clear()

	for level in ProgressionManager.get_levels():
		if level == null:
			continue

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(214, 294)
		card.set_meta("skip_ornate_panel", true)

		var hit_btn := Button.new()
		hit_btn.flat = true
		hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.add_child(hit_btn)

		var vbox := VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override("separation", 6)
		card.add_child(vbox)

		var top_row := HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_theme_constant_override("separation", 6)
		vbox.add_child(top_row)

		var badge_lbl := Label.new()
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		badge_lbl.add_theme_font_size_override("font_size", 12)
		badge_lbl.add_theme_color_override("font_color", level.accent_color)
		badge_lbl.text = level.subtitle.to_upper()
		top_row.add_child(badge_lbl)

		var crest_icon := TextureRect.new()
		crest_icon.custom_minimum_size = Vector2(22, 22)
		crest_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crest_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest_icon.texture = level.icon
		top_row.add_child(crest_icon)

		var thumb_rect := TextureRect.new()
		thumb_rect.custom_minimum_size = Vector2(174, 96)
		thumb_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		thumb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb_rect.texture = LevelArtwork.get_level_thumbnail(level.level_id)
		vbox.add_child(thumb_rect)

		var title_lbl := Label.new()
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_lbl.custom_minimum_size = Vector2(176, 26)
		title_lbl.add_theme_font_size_override("font_size", 16)
		title_lbl.add_theme_color_override("font_color", Color(0.97, 0.87, 0.54, 1))
		title_lbl.text = level.level_name
		vbox.add_child(title_lbl)

		var desc_lbl := Label.new()
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.custom_minimum_size = Vector2(176, 46)
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.83, 0.78, 0.92))
		desc_lbl.text = level.description
		vbox.add_child(desc_lbl)

		var prog_bar := ProgressBar.new()
		prog_bar.custom_minimum_size = Vector2(168, 8)
		prog_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		prog_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prog_bar.max_value = maxf(float(level.stages.size()), 1.0)
		prog_bar.show_percentage = false
		_style_level_progress_bar(prog_bar, level.accent_color)
		vbox.add_child(prog_bar)

		var progress_lbl := Label.new()
		progress_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		progress_lbl.add_theme_font_size_override("font_size", 11)
		progress_lbl.add_theme_color_override("font_color", Color(0.82, 0.85, 0.9, 0.94))
		vbox.add_child(progress_lbl)

		var state_lbl := Label.new()
		state_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		state_lbl.add_theme_font_size_override("font_size", 12)
		vbox.add_child(state_lbl)

		levels_grid.add_child(card)
		_setup_biome_card_interactions(card, hit_btn, level)

		_level_cards[level.level_id] = {
			"level": level,
			"card": card,
			"button": hit_btn,
			"progress_bar": prog_bar,
			"progress_label": progress_lbl,
			"state_label": state_lbl,
		}


func _refresh_level_cards(levels: Array[LevelData]) -> void:
	var new_unlock := ProgressionManager.newly_unlocked_level_id
	for level in levels:
		if level == null or not _level_cards.has(level.level_id):
			continue
		var entry: Dictionary = _level_cards[level.level_id]
		var card: PanelContainer = entry["card"]
		var hit_btn: Button = entry["button"]
		var prog_bar: ProgressBar = entry["progress_bar"]
		var progress_lbl: Label = entry["progress_label"]
		var state_lbl: Label = entry["state_label"]

		var unlocked := ProgressionManager.is_level_unlocked(level.level_id)
		var completed := ProgressionManager.is_level_completed(level.level_id)
		var done_count := ProgressionManager.get_completed_stage_count(level.level_id)
		var total_count := level.stages.size()

		card.set_meta("unlocked", unlocked)
		card.set_meta("completed", completed)
		card.set_meta("newly_unlocked", unlocked and level.level_id == new_unlock)
		card.modulate = Color.WHITE if unlocked else Color(0.62, 0.64, 0.72, 0.88)

		prog_bar.max_value = maxf(float(total_count), 1.0)
		prog_bar.value = float(done_count)
		progress_lbl.text = "%d / %d Stages  •  %s" % [done_count, total_count, level.treasure_name]

		if not unlocked:
			state_lbl.text = "LOCKED"
			state_lbl.add_theme_color_override("font_color", Color(0.72, 0.69, 0.65, 0.9))
		elif level.level_id == new_unlock:
			state_lbl.text = "★ NEWLY UNLOCKED ★"
			state_lbl.add_theme_color_override("font_color", Color(0.36, 0.96, 0.86, 1))
		elif completed:
			state_lbl.text = "COMPLETED ★"
			state_lbl.add_theme_color_override("font_color", Color(0.36, 0.94, 0.84, 1))
		else:
			state_lbl.text = "OPEN REALM →"
			state_lbl.add_theme_color_override("font_color", level.accent_color)

		_sync_biome_card_style(card, level, hit_btn.is_hovered() or hit_btn.has_focus())


func _setup_biome_card_interactions(card: PanelContainer, hit_btn: Button, level: LevelData) -> void:
	hit_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_sync_biome_card_style(card, level, false)
	card.pivot_offset = card.size * 0.5
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)

	hit_btn.mouse_entered.connect(func() -> void:
		UIEffects._play_ui_sound("play_ui_hover")
		_sync_biome_card_style(card, level, true)
		_animate_card_scale(card, Vector2(1.035, 1.035))
	)
	hit_btn.mouse_exited.connect(func() -> void:
		var active := hit_btn.has_focus()
		_sync_biome_card_style(card, level, active)
		_animate_card_scale(card, Vector2(1.035, 1.035) if active else Vector2.ONE)
	)
	hit_btn.focus_entered.connect(func() -> void:
		_sync_biome_card_style(card, level, true)
		_animate_card_scale(card, Vector2(1.035, 1.035))
	)
	hit_btn.focus_exited.connect(func() -> void:
		var active := hit_btn.is_hovered()
		_sync_biome_card_style(card, level, active)
		_animate_card_scale(card, Vector2(1.035, 1.035) if active else Vector2.ONE)
	)
	hit_btn.button_down.connect(func() -> void:
		_animate_card_scale(card, Vector2(0.97, 0.97))
	)
	hit_btn.button_up.connect(func() -> void:
		var active := hit_btn.is_hovered() or hit_btn.has_focus()
		_animate_card_scale(card, Vector2(1.035, 1.035) if active else Vector2.ONE)
	)
	hit_btn.pressed.connect(func() -> void:
		UIEffects._play_ui_sound("play_ui_click")
		_on_level_card_pressed(level, card)
	)


func _sync_biome_card_style(card: PanelContainer, level: LevelData, active: bool) -> void:
	var style: StyleBoxFlat = card.get_theme_stylebox("panel") as StyleBoxFlat
	if style == null or not card.has_theme_stylebox_override("panel"):
		style = StyleBoxFlat.new()
		style.corner_radius_top_left = 10
		style.corner_radius_top_right = 10
		style.corner_radius_bottom_right = 10
		style.corner_radius_bottom_left = 10
		style.border_width_left = 2
		style.border_width_top = 3
		style.border_width_right = 2
		style.border_width_bottom = 2
		style.content_margin_left = 14
		style.content_margin_top = 12
		style.content_margin_right = 14
		style.content_margin_bottom = 12
		card.add_theme_stylebox_override("panel", style)

	var unlocked := bool(card.get_meta("unlocked", true))
	var completed := bool(card.get_meta("completed", false))
	var is_new := bool(card.get_meta("newly_unlocked", false))

	var base_bg := level.card_tint
	base_bg.a = 0.92
	style.bg_color = base_bg.lightened(0.14 if active else 0.0) if unlocked else Color(0.045, 0.055, 0.095, 0.88)

	if not unlocked:
		style.border_color = Color(0.42, 0.37, 0.28, 0.65)
	elif is_new or active:
		style.border_color = Color(0.32, 0.94, 0.84, 1.0) if is_new else Color(0.98, 0.85, 0.48, 1.0)
	elif completed:
		style.border_color = Color(0.30, 0.86, 0.78, 0.92)
	else:
		style.border_color = level.accent_color.lerp(Color(0.84, 0.68, 0.34, 1.0), 0.45)

	style.shadow_color = level.accent_color * Color(1, 1, 1, 0.32 if (active or is_new) else 0.14) if unlocked else Color(0, 0, 0, 0.45)
	style.shadow_size = 16 if (active or is_new) else 8


func _style_level_progress_bar(bar: ProgressBar, accent: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.06, 0.13, 0.95)
	bg.border_width_left = 1
	bg.border_width_top = 1
	bg.border_width_right = 1
	bg.border_width_bottom = 1
	bg.border_color = Color(0.65, 0.52, 0.25, 0.75)
	bg.corner_radius_top_left = 3
	bg.corner_radius_top_right = 3
	bg.corner_radius_bottom_right = 3
	bg.corner_radius_bottom_left = 3

	var fill := StyleBoxFlat.new()
	fill.bg_color = accent
	fill.corner_radius_top_left = 3
	fill.corner_radius_top_right = 3
	fill.corner_radius_bottom_right = 3
	fill.corner_radius_bottom_left = 3

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


func _animate_card_scale(card: PanelContainer, target: Vector2) -> void:
	if not card.is_inside_tree():
		return
	card.pivot_offset = card.size * 0.5
	var tween := card.create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "scale", target, 0.14)


func _play_cards_entrance(new_unlock_id: String) -> void:
	if _highlight_tween != null and _highlight_tween.is_valid():
		_highlight_tween.kill()

	var levels := ProgressionManager.get_levels()
	var idx := 0
	for level in levels:
		if level == null or not _level_cards.has(level.level_id):
			continue
		var card: PanelContainer = _level_cards[level.level_id]["card"]
		card.pivot_offset = card.size * 0.5
		var unlocked := ProgressionManager.is_level_unlocked(level.level_id)
		var end_alpha := 1.0 if unlocked else 0.88
		card.modulate.a = 0.0
		card.scale = Vector2(0.92, 0.92)
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_interval(float(idx) * 0.045)
		tw.tween_property(card, "modulate:a", end_alpha, 0.24)
		tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.26)
		idx += 1

	if not new_unlock_id.is_empty() and _level_cards.has(new_unlock_id):
		var target_card: PanelContainer = _level_cards[new_unlock_id]["card"]
		_highlight_tween = create_tween().set_loops(4)
		_highlight_tween.set_trans(Tween.TRANS_SINE)
		_highlight_tween.set_ease(Tween.EASE_IN_OUT)
		_highlight_tween.tween_property(target_card, "scale", Vector2(1.055, 1.055), 0.38)
		_highlight_tween.tween_property(target_card, "scale", Vector2.ONE, 0.38)


func _on_level_card_pressed(level: LevelData, card: PanelContainer) -> void:
	if not ProgressionManager.is_level_unlocked(level.level_id):
		_show_status("%s – %s is locked! Claim the Main Treasure of the previous level first." % [level.subtitle, level.level_name])
		var shake := create_tween()
		shake.tween_property(card, "scale", Vector2(0.95, 0.95), 0.06)
		shake.tween_property(card, "scale", Vector2(1.02, 1.02), 0.07)
		shake.tween_property(card, "scale", Vector2.ONE, 0.08)
		return
	_selected_level_id = level.level_id
	ProgressionManager.last_viewed_level_id = level.level_id
	level_selected.emit(level)


func _on_reset_pressed() -> void:
	ProgressionManager.reset_progression()
	_selected_level_id = "level_1"
	refresh()
	_show_status("Reset %s progression to LEVEL 1 – The Forgotten Forest." % ProgressionManager.get_mode_display_name())


func _on_progression_updated(mode: String) -> void:
	if mode == ProgressionManager.get_active_mode():
		refresh()


func _update_responsive_columns() -> void:
	if levels_grid == null:
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	var win := viewport.get_window()
	var width: float = float(win.size.x) if win != null else viewport.get_visible_rect().size.x
	if width < 640.0:
		levels_grid.columns = 1
	elif width < 1080.0:
		levels_grid.columns = 3
	else:
		levels_grid.columns = 5


func _show_status(message: String) -> void:
	status_label.text = message
	if _status_tween != null and _status_tween.is_valid():
		_status_tween.kill()
	status_label.modulate.a = 0.0
	_status_tween = create_tween()
	_status_tween.set_trans(Tween.TRANS_CUBIC)
	_status_tween.set_ease(Tween.EASE_OUT)
	_status_tween.tween_property(status_label, "modulate:a", 1.0, 0.22)
