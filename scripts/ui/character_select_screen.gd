extends Control
## Interactive 3D Character Selection screen with rotatable hero preview, unlock animations, and SELECT/CONTINUE flow.

signal character_chosen(character_id: String)
signal continue_requested
signal back_requested

@onready var roster_row: HBoxContainer = %RosterRow
@onready var preview_frame: PanelContainer = %PreviewFrame
@onready var preview_vp_container: SubViewportContainer = %PreviewViewportContainer
@onready var turntable: Node3D = %Turntable
@onready var rim_light: OmniLight3D = %RimLight
@onready var rotate_left_button: Button = %RotateLeftButton
@onready var rotate_right_button: Button = %RotateRightButton
@onready var details_panel: PanelContainer = %DetailsPanel
@onready var char_title_label: Label = %CharTitleLabel
@onready var char_name_label: Label = %CharNameLabel
@onready var char_desc_label: Label = %CharDescLabel
@onready var abilities_list: VBoxContainer = %AbilitiesList
@onready var unlock_status_label: Label = %UnlockStatusLabel
@onready var placeholder_note_label: Label = %PlaceholderNoteLabel
@onready var feedback_label: Label = %FeedbackLabel
@onready var back_button: Button = %BackButton
@onready var select_button: Button = %SelectButton
@onready var continue_button: Button = %ContinueButton

var _preview_character_id: String = "kaelen"
var _roster_entries: Dictionary = {}
var _active_rig: CharacterRigController
var _is_dragging: bool = false
var _manual_yaw: float = -0.35
var _feedback_tween: Tween
var _switch_tween: Tween


func _ready() -> void:
	preview_frame.set_meta("skip_ornate_panel", true)
	UIEffects.apply_ornate_panel(details_panel)
	UIEffects.setup_button_hover(rotate_left_button)
	UIEffects.setup_button_hover(rotate_right_button)
	UIEffects.setup_button_hover(back_button)
	UIEffects.setup_button_hover(select_button, true)
	UIEffects.setup_button_hover(continue_button, true)

	rotate_left_button.pressed.connect(func() -> void: _rotate_preview(-0.55))
	rotate_right_button.pressed.connect(func() -> void: _rotate_preview(0.55))
	back_button.pressed.connect(func() -> void: back_requested.emit())
	select_button.pressed.connect(_on_select_pressed)
	continue_button.pressed.connect(_on_continue_pressed)

	preview_vp_container.gui_input.connect(_on_preview_gui_input)
	ProgressionManager.character_unlocked.connect(func(_id: String) -> void: refresh())
	ProgressionManager.character_selected.connect(func(_id: String) -> void: refresh())

	_build_roster_cards()
	refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	if Input.is_key_pressed(KEY_Q):
		_manual_yaw -= 2.0 * delta
	elif Input.is_key_pressed(KEY_E):
		_manual_yaw += 2.0 * delta
	elif not _is_dragging:
		_manual_yaw += 0.25 * delta
	turntable.rotation.y = lerp_angle(turntable.rotation.y, _manual_yaw, clampf(delta * 10.0, 0.0, 1.0))


## Refreshes roster cards, 3D model preview, ability list, and button states.
func refresh() -> void:
	if not is_node_ready():
		return

	var chars := ProgressionManager.get_characters()
	if chars.is_empty():
		return

	var new_unlock := ProgressionManager.newly_unlocked_character_id
	if not new_unlock.is_empty() and ProgressionManager.is_character_unlocked(new_unlock):
		_preview_character_id = new_unlock
	elif ProgressionManager.get_character(_preview_character_id) == null:
		_preview_character_id = ProgressionManager.get_selected_character_id()

	_refresh_roster_cards(chars)
	_refresh_details_panel()
	_spawn_preview_model()


## Plays entrance & optional newly-unlocked hero celebration when shown.
func focus_default() -> void:
	_preview_character_id = ProgressionManager.get_selected_character_id()
	var new_unlock := ProgressionManager.newly_unlocked_character_id
	if not new_unlock.is_empty() and ProgressionManager.is_character_unlocked(new_unlock):
		_preview_character_id = new_unlock

	refresh()
	if not new_unlock.is_empty() and ProgressionManager.is_character_unlocked(new_unlock):
		var c := ProgressionManager.get_character(new_unlock)
		if c != null:
			_play_unlock_celebration(c)
		ProgressionManager.newly_unlocked_character_id = ""
	else:
		feedback_label.text = ""
		feedback_label.modulate.a = 0.0

	continue_button.grab_focus()


func _build_roster_cards() -> void:
	for child in roster_row.get_children():
		child.queue_free()
	_roster_entries.clear()

	for c in ProgressionManager.get_characters():
		if c == null:
			continue
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(260, 68)
		card.set_meta("skip_ornate_panel", true)

		var hit_btn := Button.new()
		hit_btn.flat = true
		hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.add_child(hit_btn)

		var vbox := VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 2)
		card.add_child(vbox)

		var name_lbl := Label.new()
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color(0.97, 0.87, 0.54, 1))
		name_lbl.text = c.display_name
		vbox.add_child(name_lbl)

		var badge_lbl := Label.new()
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.add_theme_font_size_override("font_size", 11)
		vbox.add_child(badge_lbl)

		roster_row.add_child(card)
		UIEffects.setup_card_hover(card, hit_btn)
		hit_btn.pressed.connect(_on_roster_card_pressed.bind(c.character_id))
		hit_btn.focus_entered.connect(_on_roster_card_pressed.bind(c.character_id))

		_roster_entries[c.character_id] = {
			"data": c,
			"card": card,
			"button": hit_btn,
			"badge": badge_lbl,
		}


func _refresh_roster_cards(chars: Array[CharacterData]) -> void:
	var active_selected_id := ProgressionManager.get_selected_character_id()
	for c in chars:
		if c == null or not _roster_entries.has(c.character_id):
			continue
		var entry: Dictionary = _roster_entries[c.character_id]
		var card: PanelContainer = entry["card"]
		var btn: Button = entry["button"]
		var badge: Label = entry["badge"]

		var unlocked := ProgressionManager.is_character_unlocked(c.character_id)
		var is_equipped := (c.character_id == active_selected_id)
		var is_previewed := (c.character_id == _preview_character_id)

		card.modulate = Color.WHITE if unlocked else Color(0.65, 0.67, 0.74, 0.9)
		UIEffects.set_card_selected(card, is_previewed, btn)

		if not unlocked:
			badge.text = "LOCKED (CLEAR LEVEL 2)"
			badge.add_theme_color_override("font_color", Color(0.75, 0.68, 0.62, 0.92))
		elif is_equipped:
			badge.text = "EQUIPPED ✓"
			badge.add_theme_color_override("font_color", Color(0.36, 0.94, 0.84, 1))
		else:
			badge.text = "UNLOCKED"
			badge.add_theme_color_override("font_color", Color(0.95, 0.84, 0.48, 1))


func _refresh_details_panel() -> void:
	var c := ProgressionManager.get_character(_preview_character_id, true)
	if c == null:
		return

	var unlocked := ProgressionManager.is_character_unlocked(c.character_id)
	var is_equipped := (ProgressionManager.get_selected_character_id() == c.character_id)

	char_title_label.text = c.title
	char_title_label.add_theme_color_override("font_color", c.accent_color if unlocked else Color(0.66, 0.68, 0.74, 1))
	char_name_label.text = c.display_name if unlocked else "%s (Locked)" % c.display_name
	char_desc_label.text = c.description

	for child in abilities_list.get_children():
		child.queue_free()
	for ab: String in c.abilities:
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.82, 0.95) if unlocked else Color(0.66, 0.68, 0.74, 0.85))
		lbl.text = "◆  %s" % ab
		abilities_list.add_child(lbl)

	if not unlocked:
		unlock_status_label.text = "Locked — %s" % c.unlock_hint
		unlock_status_label.add_theme_color_override("font_color", Color(0.96, 0.56, 0.42, 1))
		select_button.text = "LOCKED"
		select_button.disabled = true
	elif is_equipped:
		unlock_status_label.text = "Unlocked & Currently Active for Gameplay"
		unlock_status_label.add_theme_color_override("font_color", Color(0.36, 0.94, 0.84, 1))
		select_button.text = "SELECTED ✓"
		select_button.disabled = true
	else:
		unlock_status_label.text = "Unlocked — Click SELECT HERO to play as %s" % c.display_name
		unlock_status_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.48, 1))
		select_button.text = "SELECT HERO"
		select_button.disabled = false

	placeholder_note_label.visible = c.is_placeholder_model
	if c.is_placeholder_model:
		placeholder_note_label.text = "Model Status: %s" % c.placeholder_note


func _spawn_preview_model() -> void:
	var c := ProgressionManager.get_character(_preview_character_id, true)
	if c == null or c.model_scene == null:
		return

	if _active_rig != null and is_instance_valid(_active_rig) and _active_rig.get_meta("char_id", "") == c.character_id:
		_active_rig.set_locked_silhouette(not ProgressionManager.is_character_unlocked(c.character_id))
		return

	for child in turntable.get_children():
		child.queue_free()

	var inst := c.model_scene.instantiate()
	turntable.add_child(inst)
	if inst is CharacterRigController:
		_active_rig = inst as CharacterRigController
	else:
		_active_rig = null

	if _active_rig != null:
		_active_rig.set_meta("char_id", c.character_id)
		_active_rig.rotation.y = PI # Face +Z toward PreviewCamera
		_active_rig.set_locked_silhouette(not ProgressionManager.is_character_unlocked(c.character_id))
	elif inst is Node3D:
		(inst as Node3D).set_meta("char_id", c.character_id)
		(inst as Node3D).rotation.y = PI

	rim_light.light_color = c.accent_color
	_play_switch_animation(inst as Node3D)


func _play_switch_animation(target: Node3D) -> void:
	if target == null:
		return
	if _switch_tween != null and _switch_tween.is_valid():
		_switch_tween.kill()
	target.scale = Vector3(0.86, 0.86, 0.86)
	target.position.y = -0.08
	_switch_tween = create_tween()
	_switch_tween.set_trans(Tween.TRANS_BACK)
	_switch_tween.set_ease(Tween.EASE_OUT)
	_switch_tween.tween_property(target, "scale", Vector3.ONE, 0.30)
	_switch_tween.parallel().tween_property(target, "position:y", 0.0, 0.28)


func _play_unlock_celebration(c: CharacterData) -> void:
	_show_feedback("★ NEW CHARACTER UNLOCKED: %s! Select & equip her anytime! ★" % c.display_name)
	AudioManager.play_victory()
	rim_light.light_energy = 4.6
	var tw := create_tween()
	tw.tween_property(rim_light, "light_energy", 2.4, 0.9)


func _on_roster_card_pressed(character_id: String) -> void:
	if _preview_character_id == character_id:
		return
	_preview_character_id = character_id
	refresh()
	var c := ProgressionManager.get_character(character_id)
	if c != null and not ProgressionManager.is_character_unlocked(character_id):
		_show_feedback("%s is locked — %s" % [c.display_name, c.unlock_hint])
	else:
		feedback_label.text = ""


func _on_select_pressed() -> void:
	var c := ProgressionManager.get_character(_preview_character_id)
	if c == null:
		return
	if not ProgressionManager.set_selected_character(c.character_id):
		_show_feedback("%s is locked — %s" % [c.display_name, c.unlock_hint])
		return
	NetworkManager.notify_character_changed(c.character_id)
	character_chosen.emit(c.character_id)
	refresh()
	_show_feedback("%s equipped as your active adventurer!" % c.display_name)
	if _active_rig != null and is_instance_valid(_active_rig):
		_play_switch_animation(_active_rig)


func _on_continue_pressed() -> void:
	if ProgressionManager.is_character_unlocked(_preview_character_id):
		ProgressionManager.set_selected_character(_preview_character_id)
		NetworkManager.notify_character_changed(_preview_character_id)
	continue_requested.emit()


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_is_dragging = event.pressed
	elif event is InputEventMouseMotion and _is_dragging:
		_manual_yaw += event.relative.x * 0.014


func _rotate_preview(delta_rad: float) -> void:
	_manual_yaw += delta_rad


func _show_feedback(message: String) -> void:
	feedback_label.text = message
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	feedback_label.modulate.a = 0.0
	_feedback_tween = create_tween()
	_feedback_tween.set_trans(Tween.TRANS_CUBIC)
	_feedback_tween.set_ease(Tween.EASE_OUT)
	_feedback_tween.tween_property(feedback_label, "modulate:a", 1.0, 0.22)
