extends Control
## Main menu controller handling intro animations, transitions, and sub-screens.

@onready var background_viewport: SubViewport = %BackgroundViewport
@onready var background_scene: Node3D = %MainMenuBackground
@onready var menu_layout: VBoxContainer = %MenuLayout
@onready var header_box: VBoxContainer = %HeaderBox
@onready var title_crest: TextureRect = %TitleCrest
@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var center_gem: Label = $SafeMargin/MenuLayout/HeaderBox/OrnamentDivider/CenterGem
@onready var main_buttons_panel: PanelContainer = %MainButtonsPanel
@onready var play_button: Button = %PlayButton
@onready var characters_button: Button = %CharactersButton
@onready var settings_button: Button = %SettingsButton
@onready var exit_button: Button = %ExitButton
@onready var character_select_screen: Control = %CharacterSelectScreen
@onready var mode_select_screen: Control = %ModeSelectScreen
@onready var level_select_screen: Control = %LevelSelectScreen
@onready var stage_select_screen: Control = %StageSelectScreen
@onready var multiplayer_lobby_screen: PanelContainer = %MultiplayerLobbyScreen
@onready var placeholder_stage: PanelContainer = %PlaceholderStage
@onready var settings_panel: PanelContainer = %SettingsPanel
@onready var fade_overlay: ColorRect = %FadeOverlay

var _active_panel: Control
var _level_select_origin: Control
var _character_select_origin: Control
var _character_continue_target: Control
var _last_main_button: Button
var _last_mode_multiplayer: bool = false
var _is_transitioning: bool = false
var _intro_tween: Tween


func _ready() -> void:
	_active_panel = main_buttons_panel
	_level_select_origin = multiplayer_lobby_screen if ProgressionManager.pending_return_to_lobby else mode_select_screen
	_character_select_origin = main_buttons_panel
	_character_continue_target = mode_select_screen
	_last_main_button = play_button
	character_select_screen.hide()
	mode_select_screen.hide()
	level_select_screen.hide()
	stage_select_screen.hide()
	multiplayer_lobby_screen.hide()
	placeholder_stage.hide()
	settings_panel.hide()

	_setup_title_crest()
	UIEffects.apply_ornate_panel(main_buttons_panel)
	UIEffects.setup_button_hover(play_button, true)
	UIEffects.setup_button_hover(characters_button, true)
	UIEffects.setup_button_hover(settings_button, true)
	UIEffects.setup_button_hover(exit_button, true)
	UIEffects.setup_buttons_in_tree(main_buttons_panel)
	_connect_signals()
	_apply_graphics_quality(settings_panel.quality_option.selected)
	AudioManager.play_music("menu")
	_start_gem_pulse()

	if ProgressionManager.pending_return_to_level_select:
		ProgressionManager.pending_return_to_level_select = false
		ProgressionManager.pending_return_to_lobby = false
		main_buttons_panel.hide()
		_active_panel = level_select_screen
		level_select_screen.show()
		_update_responsive_layout()
		_update_camera_for_panel(level_select_screen)
		level_select_screen.focus_default()
		fade_overlay.hide()
	elif ProgressionManager.pending_return_to_lobby:
		ProgressionManager.pending_return_to_lobby = false
		main_buttons_panel.hide()
		_active_panel = multiplayer_lobby_screen
		multiplayer_lobby_screen.show()
		_update_responsive_layout()
		_update_camera_for_panel(multiplayer_lobby_screen)
		multiplayer_lobby_screen.focus_default()
		fade_overlay.hide()
	else:
		_update_responsive_layout()
		_update_camera_for_panel(main_buttons_panel)
		_play_intro_animation()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _is_transitioning:
		if _active_panel == placeholder_stage:
			_return_to_level_select()
			get_viewport().set_input_as_handled()
		elif _active_panel == character_select_screen:
			_return_from_character_select()
			get_viewport().set_input_as_handled()
		elif _active_panel == stage_select_screen:
			_return_to_level_select()
			get_viewport().set_input_as_handled()
		elif _active_panel == level_select_screen:
			_return_from_level_select()
			get_viewport().set_input_as_handled()
		elif _active_panel == multiplayer_lobby_screen:
			_return_to_mode_select()
			get_viewport().set_input_as_handled()
		elif _active_panel != main_buttons_panel:
			_return_to_main_buttons()
			get_viewport().set_input_as_handled()


func _connect_signals() -> void:
	play_button.pressed.connect(_on_play_pressed)
	characters_button.pressed.connect(_on_characters_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

	character_select_screen.continue_requested.connect(_on_character_continue_requested)
	character_select_screen.back_requested.connect(_return_from_character_select)

	mode_select_screen.single_player_selected.connect(_on_single_player_selected)
	mode_select_screen.multiplayer_selected.connect(_on_multiplayer_selected)
	mode_select_screen.back_requested.connect(_return_to_main_buttons)

	level_select_screen.level_selected.connect(_on_level_selected)
	level_select_screen.change_character_requested.connect(_open_character_select_from.bind(level_select_screen, level_select_screen))
	level_select_screen.back_requested.connect(_return_from_level_select)

	stage_select_screen.stage_selected.connect(_on_stage_selected)
	stage_select_screen.back_requested.connect(_return_to_level_select)

	multiplayer_lobby_screen.select_levels_requested.connect(_on_multiplayer_levels_requested)
	multiplayer_lobby_screen.change_character_requested.connect(_open_character_select_from.bind(multiplayer_lobby_screen, multiplayer_lobby_screen))
	multiplayer_lobby_screen.back_requested.connect(_return_to_mode_select)

	placeholder_stage.back_requested.connect(_return_from_placeholder_stage)

	settings_panel.back_requested.connect(_return_to_main_buttons)
	settings_panel.graphics_quality_changed.connect(_apply_graphics_quality)

	get_viewport().size_changed.connect(_update_responsive_layout)


func _play_intro_animation() -> void:
	fade_overlay.show()
	fade_overlay.modulate.a = 1.0
	header_box.modulate.a = 0.0
	if title_crest != null:
		title_crest.modulate.a = 0.0
	title_label.pivot_offset = title_label.size * 0.5
	title_label.scale = Vector2(1.04, 1.04)
	if subtitle_label != null:
		subtitle_label.modulate.a = 0.0
	main_buttons_panel.modulate.a = 0.0

	var menu_buttons: Array[Button] = [play_button, characters_button, settings_button, exit_button]
	for btn in menu_buttons:
		btn.modulate.a = 0.0
		btn.scale = Vector2(0.95, 0.95)

	_intro_tween = create_tween()
	_intro_tween.set_trans(Tween.TRANS_CUBIC)
	_intro_tween.set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(fade_overlay, "modulate:a", 0.0, 0.42)
	_intro_tween.parallel().tween_property(header_box, "modulate:a", 1.0, 0.48)
	_intro_tween.parallel().tween_property(title_label, "scale", Vector2.ONE, 0.52)
	if title_crest != null:
		_intro_tween.parallel().tween_property(title_crest, "modulate:a", 1.0, 0.45)
	if subtitle_label != null:
		_intro_tween.tween_property(subtitle_label, "modulate:a", 1.0, 0.30)
	_intro_tween.tween_property(main_buttons_panel, "modulate:a", 1.0, 0.28)
	for btn in menu_buttons:
		_intro_tween.tween_property(btn, "modulate:a", 1.0, 0.14)
		_intro_tween.parallel().tween_property(btn, "scale", Vector2.ONE, 0.16)
	_intro_tween.tween_callback(func() -> void:
		fade_overlay.hide()
		play_button.grab_focus()
	)


func _setup_title_crest() -> void:
	if title_crest == null:
		return
	var crest_svg := """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="56" viewBox="0 0 96 56">
<path d="M6,28 L34,28 M62,28 L90,28" stroke="#D2AC52" stroke-width="1.6" stroke-linecap="round"/>
<path d="M16,28 L22,23 M16,28 L22,33 M80,28 L74,23 M80,28 L74,33" stroke="#8C6E2E" stroke-width="1.3" stroke-linecap="round"/>
<polygon points="48,4 58,28 48,52 38,28" fill="#13264F" stroke="#F4D37B" stroke-width="1.8"/>
<polygon points="48,14 54,28 48,42 42,28" fill="#46D8C8"/>
<polygon points="48,18 51,28 48,38 45,28" fill="#B7FFF5" fill-opacity="0.7"/>
<circle cx="30" cy="28" r="2.2" fill="#F4D37B"/>
<circle cx="66" cy="28" r="2.2" fill="#F4D37B"/>
</svg>"""
	title_crest.texture = UIEffects.make_svg_texture(crest_svg, 2.0)


func _update_camera_for_panel(target_panel: Control) -> void:
	if background_scene != null and background_scene.has_method("set_camera_focus_offset"):
		var offset := Vector3.ZERO if target_panel == main_buttons_panel else Vector3(1.8, -0.25, -1.1)
		background_scene.set_camera_focus_offset(offset)


func _start_gem_pulse() -> void:
	if center_gem == null:
		return
	center_gem.pivot_offset = center_gem.size * 0.5
	var pulse := create_tween().set_loops()
	pulse.set_trans(Tween.TRANS_SINE)
	pulse.set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(center_gem, "modulate", Color(0.75, 1.0, 0.95, 1.0), 1.4)
	pulse.parallel().tween_property(center_gem, "scale", Vector2(1.18, 1.18), 1.4)
	pulse.tween_property(center_gem, "modulate", Color(0.45, 0.94, 0.84, 0.85), 1.4)
	pulse.parallel().tween_property(center_gem, "scale", Vector2.ONE, 1.4)


func _on_play_pressed() -> void:
	_last_main_button = play_button
	_last_mode_multiplayer = false
	_open_character_select_from(main_buttons_panel, mode_select_screen)


func _on_characters_pressed() -> void:
	_last_main_button = characters_button
	_open_character_select_from(main_buttons_panel, main_buttons_panel)


func _open_character_select_from(origin: Control, continue_target: Control) -> void:
	_character_select_origin = origin
	_character_continue_target = continue_target
	_switch_to_panel(character_select_screen, character_select_screen.focus_default)


func _on_character_continue_requested() -> void:
	if _character_continue_target == mode_select_screen:
		_switch_to_panel(mode_select_screen, mode_select_screen.focus_default.bind(false))
	elif _character_continue_target == level_select_screen:
		_return_to_level_select()
	elif _character_continue_target == multiplayer_lobby_screen:
		_switch_to_panel(multiplayer_lobby_screen, multiplayer_lobby_screen.focus_default)
	else:
		_return_to_main_buttons()


func _return_from_character_select() -> void:
	if _character_select_origin == level_select_screen:
		_return_to_level_select()
	elif _character_select_origin == multiplayer_lobby_screen:
		_switch_to_panel(multiplayer_lobby_screen, multiplayer_lobby_screen.focus_default)
	else:
		_return_to_main_buttons()


func _on_single_player_selected() -> void:
	if NetworkManager.is_multiplayer_active():
		NetworkManager.leave_game()
	_last_mode_multiplayer = false
	ProgressionManager.set_active_mode(ProgressionManager.MODE_SINGLE_PLAYER)
	ProgressionManager.pending_return_to_lobby = false
	_level_select_origin = mode_select_screen
	_switch_to_panel(level_select_screen, level_select_screen.focus_default)


func _on_multiplayer_selected() -> void:
	_last_mode_multiplayer = true
	ProgressionManager.set_active_mode(ProgressionManager.MODE_MULTIPLAYER)
	_switch_to_panel(multiplayer_lobby_screen, multiplayer_lobby_screen.focus_default)


func _on_multiplayer_levels_requested() -> void:
	ProgressionManager.set_active_mode(ProgressionManager.MODE_MULTIPLAYER)
	ProgressionManager.pending_return_to_lobby = true
	_level_select_origin = multiplayer_lobby_screen
	_switch_to_panel(level_select_screen, level_select_screen.focus_default)


func _on_level_selected(level_data: LevelData) -> void:
	stage_select_screen.load_level(level_data)
	_switch_to_panel(stage_select_screen, stage_select_screen.focus_default)


func _on_stage_selected(level_data: LevelData, stage_data: StageData) -> void:
	if (
		stage_data != null
		and stage_data.scene_path != "res://scenes/levels/placeholder_stage.tscn"
		and ResourceLoader.exists(stage_data.scene_path)
	):
		_launch_stage_scene(stage_data.scene_path, level_data.level_id, stage_data.stage_id)
		return
	placeholder_stage.load_stage(level_data, stage_data)
	_switch_to_panel(placeholder_stage, placeholder_stage.focus_default)


func _launch_stage_scene(scene_path: String, level_id: String, stage_id: String) -> void:
	if _is_transitioning:
		return
	if NetworkManager.is_multiplayer_active() and not NetworkManager.is_host_or_offline():
		return
	_is_transitioning = true
	if NetworkManager.is_multiplayer_active():
		NetworkManager.start_stage_for_all(scene_path, level_id, stage_id)
	else:
		var stage_data := ProgressionManager.get_stage(level_id, stage_id)
		var msg := "Entering %s..." % (stage_data.stage_name if stage_data != null else "Expedition")
		SceneTransition.transition_to_scene(scene_path, msg)


func _return_from_placeholder_stage() -> void:
	if not ProgressionManager.newly_unlocked_level_id.is_empty():
		_return_to_level_select()
		return
	var lvl := ProgressionManager.get_level(ProgressionManager.last_viewed_level_id)
	if lvl != null:
		stage_select_screen.load_level(lvl)
		_switch_to_panel(stage_select_screen, stage_select_screen.focus_default)
	else:
		_return_to_level_select()


func _return_to_level_select() -> void:
	_switch_to_panel(level_select_screen, level_select_screen.focus_default)


func _return_from_level_select() -> void:
	if _level_select_origin == multiplayer_lobby_screen:
		_switch_to_panel(multiplayer_lobby_screen, multiplayer_lobby_screen.focus_default)
	else:
		_return_to_mode_select()


func _return_to_mode_select() -> void:
	_switch_to_panel(mode_select_screen, mode_select_screen.focus_default.bind(_last_mode_multiplayer))


func _on_settings_pressed() -> void:
	_last_main_button = settings_button
	_switch_to_panel(settings_panel, settings_panel.focus_default)


func _on_exit_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	fade_overlay.show()
	fade_overlay.modulate.a = 0.0
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(fade_overlay, "modulate:a", 1.0, 0.28)
	tween.tween_callback(func() -> void:
		get_tree().quit()
	)


func _return_to_main_buttons() -> void:
	_switch_to_panel(main_buttons_panel, func() -> void:
		if _last_main_button != null:
			_last_main_button.grab_focus()
	)


func _switch_to_panel(target_panel: Control, focus_callback: Callable) -> void:
	if _is_transitioning or _active_panel == target_panel:
		return
	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()
		fade_overlay.hide()
		header_box.modulate.a = 1.0
		if title_crest != null:
			title_crest.modulate.a = 1.0
		if subtitle_label != null:
			subtitle_label.modulate.a = 1.0
		title_label.scale = Vector2.ONE
		main_buttons_panel.modulate.a = 1.0
		play_button.modulate.a = 1.0
		play_button.scale = Vector2.ONE
		characters_button.modulate.a = 1.0
		characters_button.scale = Vector2.ONE
		settings_button.modulate.a = 1.0
		settings_button.scale = Vector2.ONE
		exit_button.modulate.a = 1.0
		exit_button.scale = Vector2.ONE
	_is_transitioning = true
	var previous := _active_panel
	_active_panel = target_panel
	_update_responsive_layout()
	_update_camera_for_panel(target_panel)
	UIEffects.transition_panels(self, previous, target_panel, func() -> void:
		_is_transitioning = false
		if focus_callback.is_valid():
			focus_callback.call()
	)


func _apply_graphics_quality(quality_index: int) -> void:
	if background_viewport == null:
		return
	match quality_index:
		0:
			background_viewport.msaa_3d = Viewport.MSAA_DISABLED
			_set_environment_quality(false, false)
		1:
			background_viewport.msaa_3d = Viewport.MSAA_2X
			_set_environment_quality(true, false)
		_:
			background_viewport.msaa_3d = Viewport.MSAA_4X
			_set_environment_quality(true, true)


func _set_environment_quality(glow_on: bool, volumetric_on: bool) -> void:
	var world_env := background_scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null or world_env.environment == null:
		return
	world_env.environment.glow_enabled = glow_on
	world_env.environment.volumetric_fog_enabled = volumetric_on


func _update_responsive_layout() -> void:
	var viewport := get_viewport()
	if viewport == null or title_label == null:
		return
	var view_size := viewport.get_visible_rect().size
	var target_title_size := clampi(int(round(view_size.x * 0.036)), 30, 56)
	title_label.add_theme_font_size_override("font_size", target_title_size)

	if header_box != null:
		header_box.visible = _active_panel != character_select_screen and _active_panel != level_select_screen and _active_panel != stage_select_screen and _active_panel != placeholder_stage

	if menu_layout != null:
		var wide_subscreen := _active_panel == character_select_screen or _active_panel == mode_select_screen or _active_panel == level_select_screen or _active_panel == stage_select_screen or _active_panel == multiplayer_lobby_screen or _active_panel == placeholder_stage
		if view_size.x < 820.0 or wide_subscreen:
			menu_layout.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		else:
			menu_layout.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
