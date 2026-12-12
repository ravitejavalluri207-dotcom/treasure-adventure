extends PanelContainer
## Settings panel for Master/Music/SFX audio, display mode, VSync, quality, sensitivity, and basic controls.

signal back_requested
signal graphics_quality_changed(quality_index: int)

const DEFAULT_SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_VOLUME := 80.0
const DEFAULT_MUSIC_VOLUME := 70.0
const DEFAULT_SFX_VOLUME := 85.0
const DEFAULT_WINDOW_MODE := 0
const DEFAULT_VSYNC := true
const DEFAULT_QUALITY := 1
const DEFAULT_MOUSE_SENS := 1.0
const DEFAULT_CAMERA_SENS := 1.0
const DEFAULT_INVERT_Y := false

@onready var volume_slider: HSlider = %VolumeSlider
@onready var volume_value_label: Label = %VolumeValueLabel
@onready var music_slider: HSlider = %MusicSlider
@onready var music_value_label: Label = %MusicValueLabel
@onready var sfx_slider: HSlider = %SfxSlider
@onready var sfx_value_label: Label = %SfxValueLabel
@onready var window_mode_option: OptionButton = %WindowModeOption
@onready var vsync_check: CheckButton = %VSyncCheck
@onready var quality_option: OptionButton = %QualityOption
@onready var mouse_sens_slider: HSlider = %MouseSensSlider
@onready var mouse_sens_value_label: Label = %MouseSensValueLabel
@onready var camera_sens_slider: HSlider = %CameraSensSlider
@onready var camera_sens_value_label: Label = %CameraSensValueLabel
@onready var invert_y_check: CheckButton = %InvertYCheck
@onready var bind_jump_button: Button = %BindJumpButton
@onready var bind_sprint_button: Button = %BindSprintButton
@onready var bind_interact_button: Button = %BindInteractButton
@onready var bind_attack_button: Button = %BindAttackButton
@onready var feedback_label: Label = %FeedbackLabel
@onready var defaults_button: Button = %DefaultsButton
@onready var back_button: Button = %BackButton

var _feedback_tween: Tween
var _listening_action: String = ""
var _settings_path: String = DEFAULT_SETTINGS_PATH


func _ready() -> void:
	UIEffects.setup_buttons_in_tree(self)
	_populate_options()
	_load_settings()
	_connect_signals()
	_apply_all_settings(false)
	vsync_check.text = "Enabled" if vsync_check.button_pressed else "Disabled"
	invert_y_check.text = "On" if invert_y_check.button_pressed else "Off"
	feedback_label.modulate.a = 0.0


## Overrides settings file location for automated tests.
func set_settings_path_for_tests(path: String) -> void:
	_settings_path = path if not path.is_empty() else DEFAULT_SETTINGS_PATH


## Gives keyboard/controller focus to the first setting control when shown.
func focus_default() -> void:
	_listening_action = ""
	_load_settings()
	_apply_all_settings(false)
	feedback_label.text = ""
	feedback_label.modulate.a = 0.0
	volume_slider.grab_focus()


func _input(event: InputEvent) -> void:
	if _listening_action.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		var target := _listening_action
		_listening_action = ""
		get_viewport().set_input_as_handled()
		if kev.physical_keycode == KEY_ESCAPE:
			_refresh_keybind_labels()
			_show_feedback("Keybind change cancelled")
			return
		var keycode := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		var audio := get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("set_custom_keybind"):
			audio.set_custom_keybind(target, int(keycode))
		_refresh_keybind_labels()
		_save_settings()
		_show_feedback("%s bound to %s" % [target.capitalize(), OS.get_keycode_string(keycode)])


func _populate_options() -> void:
	window_mode_option.clear()
	window_mode_option.add_item("Windowed", 0)
	window_mode_option.add_item("Fullscreen", 1)
	window_mode_option.add_item("Borderless", 2)

	quality_option.clear()
	quality_option.add_item("Low", 0)
	quality_option.add_item("Medium", 1)
	quality_option.add_item("High", 2)


func _connect_signals() -> void:
	volume_slider.value_changed.connect(_on_volume_changed)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	window_mode_option.item_selected.connect(_on_window_mode_selected)
	vsync_check.toggled.connect(_on_vsync_toggled)
	quality_option.item_selected.connect(_on_quality_selected)
	mouse_sens_slider.value_changed.connect(_on_mouse_sens_changed)
	camera_sens_slider.value_changed.connect(_on_camera_sens_changed)
	invert_y_check.toggled.connect(_on_invert_y_toggled)
	bind_jump_button.pressed.connect(func() -> void: _start_rebind("jump", bind_jump_button))
	bind_sprint_button.pressed.connect(func() -> void: _start_rebind("sprint", bind_sprint_button))
	bind_interact_button.pressed.connect(func() -> void: _start_rebind("interact", bind_interact_button))
	bind_attack_button.pressed.connect(func() -> void: _start_rebind("attack", bind_attack_button))
	defaults_button.pressed.connect(_on_defaults_pressed)
	back_button.pressed.connect(_on_back_pressed)


func _start_rebind(action_name: String, btn: Button) -> void:
	_listening_action = action_name
	_refresh_keybind_labels()
	btn.text = "Press key (Esc = cancel)..."
	_show_feedback("Press a key for %s" % action_name.capitalize())


func _on_volume_changed(value: float) -> void:
	_apply_bus_volume("Master", volume_value_label, value)
	_save_settings()
	_show_feedback("Master volume updated")


func _on_music_changed(value: float) -> void:
	_apply_bus_volume("Music", music_value_label, value)
	_save_settings()
	_show_feedback("Music volume updated")


func _on_sfx_changed(value: float) -> void:
	_apply_bus_volume("SFX", sfx_value_label, value)
	_save_settings()
	_show_feedback("SFX volume updated")


func _on_window_mode_selected(index: int) -> void:
	_apply_window_mode(index)
	_save_settings()
	_show_feedback("Display mode updated")


func _on_vsync_toggled(enabled: bool) -> void:
	_apply_vsync(enabled)
	_save_settings()
	_show_feedback("VSync %s" % ("enabled" if enabled else "disabled"))


func _on_quality_selected(index: int) -> void:
	graphics_quality_changed.emit(index)
	_save_settings()
	_show_feedback("Graphics quality set to %s" % quality_option.get_item_text(index))


func _on_mouse_sens_changed(value: float) -> void:
	_apply_camera_settings()
	_save_settings()
	_show_feedback("Mouse sensitivity: %.2fx" % value)


func _on_camera_sens_changed(value: float) -> void:
	_apply_camera_settings()
	_save_settings()
	_show_feedback("Camera sensitivity: %.2fx" % value)


func _on_invert_y_toggled(enabled: bool) -> void:
	invert_y_check.text = "On" if enabled else "Off"
	_apply_camera_settings()
	_save_settings()
	_show_feedback("Invert Camera Y %s" % ("enabled" if enabled else "disabled"))


func _on_defaults_pressed() -> void:
	_listening_action = ""
	volume_slider.set_value_no_signal(DEFAULT_VOLUME)
	music_slider.set_value_no_signal(DEFAULT_MUSIC_VOLUME)
	sfx_slider.set_value_no_signal(DEFAULT_SFX_VOLUME)
	window_mode_option.select(DEFAULT_WINDOW_MODE)
	vsync_check.set_pressed_no_signal(DEFAULT_VSYNC)
	quality_option.select(DEFAULT_QUALITY)
	mouse_sens_slider.set_value_no_signal(DEFAULT_MOUSE_SENS)
	camera_sens_slider.set_value_no_signal(DEFAULT_CAMERA_SENS)
	invert_y_check.set_pressed_no_signal(DEFAULT_INVERT_Y)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("reset_default_keybinds"):
		audio.reset_default_keybinds()
	_apply_all_settings(true)
	_save_settings()
	_show_feedback("Default settings restored")


func _on_back_pressed() -> void:
	_listening_action = ""
	_save_settings()
	back_requested.emit()


func _apply_all_settings(emit_feedback_signals: bool) -> void:
	_apply_bus_volume("Master", volume_value_label, volume_slider.value)
	_apply_bus_volume("Music", music_value_label, music_slider.value)
	_apply_bus_volume("SFX", sfx_value_label, sfx_slider.value)
	_apply_window_mode(window_mode_option.selected)
	_apply_vsync(vsync_check.button_pressed)
	_apply_camera_settings()
	_refresh_keybind_labels()
	if emit_feedback_signals:
		graphics_quality_changed.emit(quality_option.selected)


func _apply_camera_settings() -> void:
	mouse_sens_value_label.text = "%.2fx" % mouse_sens_slider.value
	camera_sens_value_label.text = "%.2fx" % camera_sens_slider.value
	invert_y_check.text = "On" if invert_y_check.button_pressed else "Off"
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("set_camera_preferences"):
		audio.set_camera_preferences(mouse_sens_slider.value, camera_sens_slider.value, invert_y_check.button_pressed)


func _refresh_keybind_labels() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("get_action_key_label"):
		bind_jump_button.text = String(audio.get_action_key_label("jump"))
		bind_sprint_button.text = String(audio.get_action_key_label("sprint"))
		bind_interact_button.text = String(audio.get_action_key_label("interact"))
		bind_attack_button.text = String(audio.get_action_key_label("attack"))


func _apply_bus_volume(bus_name: String, label: Label, percent: float) -> void:
	label.text = "%d%%" % int(round(percent))
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("set_bus_percent"):
		audio.set_bus_percent(bus_name, percent)
	else:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx != -1:
			var linear := clampf(percent / 100.0, 0.0, 1.0)
			AudioServer.set_bus_mute(idx, linear <= 0.001)
			if linear > 0.001:
				AudioServer.set_bus_volume_db(idx, linear_to_db(linear))


func _apply_window_mode(index: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	match index:
		0:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		1:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)


func _apply_vsync(enabled: bool) -> void:
	vsync_check.text = "Enabled" if enabled else "Disabled"
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(mode)


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", volume_slider.value)
	config.set_value("audio", "music_volume", music_slider.value)
	config.set_value("audio", "sfx_volume", sfx_slider.value)
	config.set_value("display", "window_mode", window_mode_option.selected)
	config.set_value("display", "vsync", vsync_check.button_pressed)
	config.set_value("graphics", "quality", quality_option.selected)
	config.set_value("controls", "mouse_sensitivity", mouse_sens_slider.value)
	config.set_value("controls", "camera_sensitivity", camera_sens_slider.value)
	config.set_value("controls", "invert_y", invert_y_check.button_pressed)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		var binds: Dictionary = audio.get("custom_keybinds")
		for k: String in binds.keys():
			config.set_value("controls", "key_%s" % k, int(binds[k]))
	config.save(_settings_path)


func _load_settings() -> void:
	var config := ConfigFile.new()
	var err := config.load(_settings_path)
	if err != OK:
		volume_slider.set_value_no_signal(DEFAULT_VOLUME)
		music_slider.set_value_no_signal(DEFAULT_MUSIC_VOLUME)
		sfx_slider.set_value_no_signal(DEFAULT_SFX_VOLUME)
		window_mode_option.select(DEFAULT_WINDOW_MODE)
		vsync_check.set_pressed_no_signal(DEFAULT_VSYNC)
		quality_option.select(DEFAULT_QUALITY)
		mouse_sens_slider.set_value_no_signal(DEFAULT_MOUSE_SENS)
		camera_sens_slider.set_value_no_signal(DEFAULT_CAMERA_SENS)
		invert_y_check.set_pressed_no_signal(DEFAULT_INVERT_Y)
		return

	volume_slider.set_value_no_signal(clampf(float(config.get_value("audio", "master_volume", DEFAULT_VOLUME)), 0.0, 100.0))
	music_slider.set_value_no_signal(clampf(float(config.get_value("audio", "music_volume", DEFAULT_MUSIC_VOLUME)), 0.0, 100.0))
	sfx_slider.set_value_no_signal(clampf(float(config.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 100.0))
	window_mode_option.select(clampi(int(config.get_value("display", "window_mode", DEFAULT_WINDOW_MODE)), 0, 2))
	vsync_check.set_pressed_no_signal(bool(config.get_value("display", "vsync", DEFAULT_VSYNC)))
	quality_option.select(clampi(int(config.get_value("graphics", "quality", DEFAULT_QUALITY)), 0, 2))
	mouse_sens_slider.set_value_no_signal(clampf(float(config.get_value("controls", "mouse_sensitivity", DEFAULT_MOUSE_SENS)), 0.2, 2.5))
	camera_sens_slider.set_value_no_signal(clampf(float(config.get_value("controls", "camera_sensitivity", DEFAULT_CAMERA_SENS)), 0.3, 2.5))
	invert_y_check.set_pressed_no_signal(bool(config.get_value("controls", "invert_y", DEFAULT_INVERT_Y)))


func _show_feedback(message: String) -> void:
	feedback_label.text = message
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	feedback_label.modulate.a = 1.0
	_feedback_tween = create_tween()
	_feedback_tween.tween_interval(1.4)
	_feedback_tween.tween_property(feedback_label, "modulate:a", 0.0, 0.35)
