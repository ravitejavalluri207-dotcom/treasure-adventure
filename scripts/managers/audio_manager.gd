extends Node
## Procedural audio manager providing fantasy background music, SFX, and saved audio/display settings.

signal settings_updated

const SAMPLE_RATE := 22050
const SETTINGS_PATH := "user://settings.cfg"

const DEFAULT_KEYBINDS := {
	"jump": KEY_SPACE,
	"sprint": KEY_SHIFT,
	"interact": KEY_E,
	"attack": KEY_F,
}

var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _streams: Dictionary = {}
var _current_bgm_id: String = ""

var mouse_sensitivity_mult: float = 1.0
var camera_sensitivity_mult: float = 1.0
var invert_camera_y: bool = false
var custom_keybinds: Dictionary = DEFAULT_KEYBINDS.duplicate()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_setup_players()
	_generate_audio_library()
	apply_saved_settings()


## Plays a named sound effect on the SFX bus.
func play_sfx(sfx_id: String, pitch_jitter: float = 0.0) -> void:
	if not _streams.has(sfx_id) or _sfx_pool.is_empty():
		return
	var player := _sfx_pool[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_pool.size()
	player.stream = _streams[sfx_id]
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.play()


## Plays or cross-fades looping background music ("menu" or "gameplay").
func play_music(track_id: String) -> void:
	if _current_bgm_id == track_id and _bgm_player.playing:
		return
	if not _streams.has(track_id):
		return
	_current_bgm_id = track_id
	_bgm_player.stream = _streams[track_id]
	_bgm_player.volume_db = -18.0
	_bgm_player.play()
	var tween := create_tween()
	tween.tween_property(_bgm_player, "volume_db", -6.0, 0.85)


func play_ui_hover() -> void:
	play_sfx("ui_hover", 0.03)


func play_ui_click() -> void:
	play_sfx("ui_click", 0.02)


func play_coin() -> void:
	play_sfx("coin", 0.04)


func play_key() -> void:
	play_sfx("key")


func play_chest_open() -> void:
	play_sfx("chest")


func play_switch() -> void:
	play_sfx("switch")


func play_door_unlock() -> void:
	play_sfx("door")


func play_checkpoint() -> void:
	play_sfx("checkpoint")


func play_jump() -> void:
	play_sfx("jump", 0.05)


func play_hurt() -> void:
	play_sfx("hurt", 0.04)


func play_stage_complete() -> void:
	play_sfx("stage_complete")


func play_victory() -> void:
	play_sfx("victory")


func play_attack() -> void:
	play_sfx("attack", 0.06)


func play_enemy_hit() -> void:
	play_sfx("enemy_hit", 0.05)


func play_enemy_defeat() -> void:
	play_sfx("enemy_defeat")


func play_trap() -> void:
	play_sfx("trap_snap", 0.05)


func play_error() -> void:
	play_sfx("puzzle_error")


## Sets a named audio bus volume from a 0..100 percentage.
func set_bus_percent(bus_name: String, percent: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var linear := clampf(percent / 100.0, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	if linear > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear))


## Loads user://settings.cfg (or custom_path) and applies audio, display, sensitivity, and keybind settings.
func apply_saved_settings(custom_path: String = "") -> void:
	var path := SETTINGS_PATH if custom_path.is_empty() else custom_path
	var config := ConfigFile.new()
	if config.load(path) != OK:
		set_bus_percent("Master", 80.0)
		set_bus_percent("Music", 70.0)
		set_bus_percent("SFX", 85.0)
		mouse_sensitivity_mult = 1.0
		camera_sensitivity_mult = 1.0
		invert_camera_y = false
		custom_keybinds = DEFAULT_KEYBINDS.duplicate()
		ensure_input_actions()
		settings_updated.emit()
		return

	set_bus_percent("Master", float(config.get_value("audio", "master_volume", 80.0)))
	set_bus_percent("Music", float(config.get_value("audio", "music_volume", 70.0)))
	set_bus_percent("SFX", float(config.get_value("audio", "sfx_volume", 85.0)))

	mouse_sensitivity_mult = clampf(float(config.get_value("controls", "mouse_sensitivity", 1.0)), 0.2, 2.5)
	camera_sensitivity_mult = clampf(float(config.get_value("controls", "camera_sensitivity", 1.0)), 0.3, 2.5)
	invert_camera_y = bool(config.get_value("controls", "invert_y", false))

	custom_keybinds = DEFAULT_KEYBINDS.duplicate()
	for action_name: String in DEFAULT_KEYBINDS.keys():
		var saved_key := int(config.get_value("controls", "key_%s" % action_name, int(DEFAULT_KEYBINDS[action_name])))
		if saved_key > 0:
			custom_keybinds[action_name] = saved_key
	ensure_input_actions()

	if DisplayServer.get_name() != "headless":
		var win_mode := int(config.get_value("display", "window_mode", 0))
		match win_mode:
			1:
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			2:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			_:
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var vsync := bool(config.get_value("display", "vsync", true))
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

	settings_updated.emit()


## Updates sensitivity and Invert-Y live without needing a restart.
func set_camera_preferences(mouse_mult: float, cam_mult: float, invert_y: bool) -> void:
	mouse_sensitivity_mult = clampf(mouse_mult, 0.2, 2.5)
	camera_sensitivity_mult = clampf(cam_mult, 0.3, 2.5)
	invert_camera_y = invert_y
	settings_updated.emit()


## Updates a single remappable basic action keybind while preserving joypad events.
func set_custom_keybind(action_name: String, keycode: int) -> void:
	if not DEFAULT_KEYBINDS.has(action_name) or keycode <= 0:
		return
	custom_keybinds[action_name] = keycode
	_apply_action_bindings(action_name, [keycode as Key], _get_joy_events_for_action(action_name))
	settings_updated.emit()


## Restores all basic keybinds to defaults.
func reset_default_keybinds() -> void:
	custom_keybinds = DEFAULT_KEYBINDS.duplicate()
	ensure_input_actions()
	settings_updated.emit()


## Returns human-readable key text for an action (e.g. "Space", "Shift", "E", "F").
func get_action_key_label(action_name: String) -> String:
	var code := int(custom_keybinds.get(action_name, DEFAULT_KEYBINDS.get(action_name, 0)))
	if code <= 0:
		return "Unset"
	return OS.get_keycode_string(code as Key)


## Registers and refreshes full keyboard + controller InputMap actions across menus & gameplay.
func ensure_input_actions() -> void:
	_apply_action_bindings("move_forward", [KEY_W, KEY_UP], [_joy_axis(JOY_AXIS_LEFT_Y, -1.0)])
	_apply_action_bindings("move_backward", [KEY_S, KEY_DOWN], [_joy_axis(JOY_AXIS_LEFT_Y, 1.0)])
	_apply_action_bindings("move_left", [KEY_A, KEY_LEFT], [_joy_axis(JOY_AXIS_LEFT_X, -1.0)])
	_apply_action_bindings("move_right", [KEY_D, KEY_RIGHT], [_joy_axis(JOY_AXIS_LEFT_X, 1.0)])

	_apply_action_bindings("camera_left", [KEY_Q], [_joy_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_apply_action_bindings("camera_right", [KEY_R], [_joy_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_apply_action_bindings("camera_up", [], [_joy_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_apply_action_bindings("camera_down", [], [_joy_axis(JOY_AXIS_RIGHT_Y, 1.0)])

	for action_name: String in DEFAULT_KEYBINDS.keys():
		var kcode := int(custom_keybinds.get(action_name, DEFAULT_KEYBINDS[action_name])) as Key
		_apply_action_bindings(action_name, [kcode], _get_joy_events_for_action(action_name))

	if InputMap.has_action("ui_cancel"):
		var has_start := false
		for ev in InputMap.action_get_events("ui_cancel"):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_START:
				has_start = true
				break
		if not has_start:
			InputMap.action_add_event("ui_cancel", _joy_btn(JOY_BUTTON_START))


func _apply_action_bindings(action_name: String, keys_list: Array[Key], joy_events: Array[InputEvent]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.18)
	else:
		InputMap.action_erase_events(action_name)
	for key_code in keys_list:
		var kev := InputEventKey.new()
		kev.physical_keycode = key_code
		InputMap.action_add_event(action_name, kev)
	for jev in joy_events:
		InputMap.action_add_event(action_name, jev)


func _get_joy_events_for_action(action_name: String) -> Array[InputEvent]:
	match action_name:
		"jump":
			return [_joy_btn(JOY_BUTTON_A)]
		"attack":
			return [_joy_btn(JOY_BUTTON_X)]
		"interact":
			return [_joy_btn(JOY_BUTTON_Y)]
		"sprint":
			return [_joy_btn(JOY_BUTTON_LEFT_SHOULDER), _joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)]
	return []


func _joy_btn(idx: JoyButton) -> InputEventJoypadButton:
	var jb := InputEventJoypadButton.new()
	jb.button_index = idx
	return jb


func _joy_axis(axis: JoyAxis, axis_val: float) -> InputEventJoypadMotion:
	var jm := InputEventJoypadMotion.new()
	jm.axis = axis
	jm.axis_value = axis_val
	return jm


func _ensure_audio_buses() -> void:
	for bus_name: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _setup_players() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Music"
	add_child(_bgm_player)

	for i in range(8):
		var sfx := AudioStreamPlayer.new()
		sfx.bus = "SFX"
		add_child(sfx)
		_sfx_pool.append(sfx)


func _generate_audio_library() -> void:
	_streams["ui_hover"] = _synth_notes([880.0], [0.045], 0.14)
	_streams["ui_click"] = _synth_notes([587.33, 880.0], [0.045, 0.08], 0.22)
	_streams["coin"] = _synth_notes([987.77, 1318.51], [0.06, 0.16], 0.28)
	_streams["key"] = _synth_notes([523.25, 659.25, 783.99, 1046.5], [0.07, 0.07, 0.07, 0.22], 0.28)
	_streams["chest"] = _synth_notes([523.25, 659.25, 783.99, 1046.5], [0.09, 0.09, 0.09, 0.35], 0.32)
	_streams["switch"] = _synth_notes([329.63, 493.88], [0.08, 0.16], 0.28)
	_streams["door"] = _synth_notes([196.0, 293.66, 440.0], [0.12, 0.14, 0.24], 0.3)
	_streams["checkpoint"] = _synth_notes([440.0, 554.37, 659.25], [0.09, 0.09, 0.25], 0.28)
	_streams["jump"] = _synth_sweep(220.0, 460.0, 0.14, 0.2)
	_streams["hurt"] = _synth_sweep(190.0, 75.0, 0.2, 0.36)
	_streams["stage_complete"] = _synth_notes([523.25, 659.25, 783.99, 1046.5], [0.11, 0.11, 0.11, 0.4], 0.32)
	_streams["victory"] = _synth_notes([523.25, 659.25, 783.99, 1046.5, 1318.51], [0.1, 0.1, 0.1, 0.14, 0.55], 0.35)
	_streams["attack"] = _synth_sweep(420.0, 180.0, 0.14, 0.28)
	_streams["enemy_hit"] = _synth_sweep(260.0, 110.0, 0.12, 0.32)
	_streams["enemy_defeat"] = _synth_notes([392.0, 329.63, 261.63, 196.0], [0.08, 0.08, 0.09, 0.25], 0.32)
	_streams["trap_snap"] = _synth_sweep(340.0, 95.0, 0.16, 0.30)
	_streams["puzzle_error"] = _synth_notes([220.0, 185.0], [0.11, 0.18], 0.28)

	_streams["menu"] = _synth_ambient_loop([293.66, 349.23, 440.0, 523.25, 440.0, 349.23, 329.63, 293.66], 0.85, 0.14)
	_streams["gameplay"] = _synth_ambient_loop([261.63, 329.63, 392.0, 440.0, 392.0, 329.63, 293.66, 246.94], 0.75, 0.12)
	_streams["cavern"] = _synth_ambient_loop([196.0, 233.08, 293.66, 349.23, 293.66, 233.08, 220.0, 196.0], 0.9, 0.12)
	_streams["temple"] = _synth_ambient_loop([220.0, 261.63, 329.63, 392.0, 329.63, 293.66, 246.94, 220.0], 0.85, 0.12)
	_streams["desert"] = _synth_ambient_loop([293.66, 311.13, 392.0, 440.0, 392.0, 349.23, 311.13, 293.66], 0.8, 0.12)
	_streams["frozen"] = _synth_ambient_loop([329.63, 392.0, 493.88, 587.33, 493.88, 392.0, 349.23, 329.63], 0.9, 0.11)
	_streams["shadow"] = _synth_ambient_loop([164.81, 196.0, 233.08, 293.66, 233.08, 196.0, 174.61, 164.81], 0.95, 0.12)


func _synth_notes(freqs: Array[float], durations: Array[float], volume: float) -> AudioStreamWAV:
	var total_samples := 0
	for d in durations:
		total_samples += int(d * SAMPLE_RATE)

	var data := PackedByteArray()
	data.resize(total_samples * 2)

	var sample_idx := 0
	for n in freqs.size():
		var freq: float = freqs[n]
		var count: int = int(durations[n] * SAMPLE_RATE)
		for i in count:
			var t := float(i) / float(SAMPLE_RATE)
			var progress := float(i) / float(maxi(count, 1))
			var env := minf(progress / 0.08, 1.0) * pow(1.0 - progress, 1.4)
			var wave := sin(TAU * freq * t) * 0.75 + sin(TAU * freq * 2.0 * t) * 0.25
			var val := clampi(int(wave * env * volume * 32767.0), -32767, 32767)
			data.encode_s16(sample_idx * 2, val)
			sample_idx += 1

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream


func _synth_sweep(start_freq: float, end_freq: float, duration: float, volume: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)

	var phase := 0.0
	for i in count:
		var progress := float(i) / float(maxi(count, 1))
		var freq := lerpf(start_freq, end_freq, progress)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(progress / 0.08, 1.0) * (1.0 - progress)
		var val := clampi(int(sin(phase) * env * volume * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, val)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream


func _synth_ambient_loop(arp_freqs: Array[float], note_dur: float, volume: float) -> AudioStreamWAV:
	var note_samples := int(note_dur * SAMPLE_RATE)
	var total_samples := note_samples * arp_freqs.size()
	var data := PackedByteArray()
	data.resize(total_samples * 2)

	var idx := 0
	for freq in arp_freqs:
		for i in note_samples:
			var t := float(i) / float(SAMPLE_RATE)
			var progress := float(i) / float(maxi(note_samples, 1))
			var env := sin(PI * progress)
			var pad := sin(TAU * (freq * 0.5) * t) * 0.45 + sin(TAU * freq * t) * 0.4 + sin(TAU * (freq * 1.5) * t) * 0.15
			var val := clampi(int(pad * env * volume * 32767.0), -32767, 32767)
			data.encode_s16(idx * 2, val)
			idx += 1

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = total_samples
	stream.data = data
	return stream
