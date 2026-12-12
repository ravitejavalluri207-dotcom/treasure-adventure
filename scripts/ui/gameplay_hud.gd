extends CanvasLayer
## Reusable gameplay HUD showing health, coins, keys, interaction prompts, and menus.

signal resume_requested
signal checkpoint_restart_requested
signal next_stage_requested
signal next_level_requested
signal restart_stage_requested
signal exit_to_menu_requested
signal graphics_quality_changed(quality_index: int)

@onready var mode_label: Label = %ModeLabel
@onready var title_label: Label = %TitleLabel
@onready var objective_label: Label = %ObjectiveLabel
@onready var health_bar: ProgressBar = %HealthBar
@onready var health_value_label: Label = %HealthValueLabel
@onready var coins_label: Label = %CoinsLabel
@onready var keys_label: Label = %KeysLabel

@onready var interact_prompt_panel: PanelContainer = %InteractPromptPanel
@onready var interact_prompt_label: Label = %InteractPromptLabel
@onready var event_toast_panel: PanelContainer = %EventToastPanel
@onready var event_toast_label: Label = %EventToastLabel

@onready var pause_panel: PanelContainer = %PausePanel
@onready var resume_button: Button = %ResumeButton
@onready var pause_settings_button: Button = %PauseSettingsButton
@onready var pause_restart_button: Button = %PauseRestartButton
@onready var pause_exit_button: Button = %PauseExitButton
@onready var pause_settings_panel: PanelContainer = %PauseSettingsPanel

@onready var failure_panel: PanelContainer = %FailurePanel
@onready var checkpoint_button: Button = %CheckpointButton
@onready var fail_restart_button: Button = %FailRestartButton
@onready var fail_exit_button: Button = %FailExitButton

@onready var complete_panel: PanelContainer = %StageCompletePanel
@onready var complete_subtitle: Label = %CompleteSubtitle
@onready var next_stage_button: Button = %NextStageButton
@onready var continue_button: Button = %ContinueButton
@onready var replay_button: Button = %ReplayButton

@onready var victory_scrim: ColorRect = %VictoryScrim
@onready var victory_panel: PanelContainer = %VictoryPanel
@onready var victory_banner_tag: Label = %VictoryBannerTag
@onready var victory_title: Label = %VictoryTitle
@onready var victory_level_label: Label = %VictoryLevelLabel
@onready var victory_icon: TextureRect = %VictoryIcon
@onready var victory_reward_label: Label = %VictoryRewardLabel
@onready var victory_summary_box: PanelContainer = %VictorySummaryBox
@onready var victory_stages_label: Label = %VictoryStagesLabel
@onready var victory_rewards_summary_label: Label = %VictoryRewardsSummaryLabel
@onready var victory_unlock_banner: PanelContainer = %VictoryUnlockBanner
@onready var victory_unlock_label: Label = %VictoryUnlockLabel
@onready var start_next_level_button: Button = %StartNextLevelButton
@onready var victory_continue_button: Button = %VictoryContinueButton
@onready var victory_replay_button: Button = %VictoryReplayButton

var _toast_tween: Tween
var _victory_icon_tween: Tween


func _ready() -> void:
	for compact_panel_path: String in [
		"RootUI/TopLeftMargin/InfoPanel",
		"RootUI/BottomStack/EventToastPanel",
		"RootUI/BottomStack/InteractPromptPanel",
	]:
		var cp := get_node_or_null(compact_panel_path) as PanelContainer
		if cp != null:
			cp.set_meta("skip_ornate_panel", true)
			var compact_style := StyleBoxFlat.new()
			compact_style.bg_color = Color(0.043, 0.067, 0.133, 0.90)
			compact_style.border_width_left = 2
			compact_style.border_width_top = 2
			compact_style.border_width_right = 2
			compact_style.border_width_bottom = 2
			compact_style.border_color = Color(0.76, 0.60, 0.28, 0.88)
			compact_style.corner_radius_top_left = 7
			compact_style.corner_radius_top_right = 7
			compact_style.corner_radius_bottom_right = 7
			compact_style.corner_radius_bottom_left = 7
			compact_style.content_margin_left = 18.0
			compact_style.content_margin_top = 10.0
			compact_style.content_margin_right = 18.0
			compact_style.content_margin_bottom = 10.0
			cp.add_theme_stylebox_override("panel", compact_style)

	victory_summary_box.set_meta("skip_ornate_panel", true)
	victory_unlock_banner.set_meta("skip_ornate_panel", true)
	UIEffects.setup_buttons_in_tree($RootUI)
	UIEffects.setup_button_hover(start_next_level_button, true)

	victory_scrim.hide()
	pause_panel.hide()
	pause_settings_panel.hide()
	failure_panel.hide()
	complete_panel.hide()
	victory_panel.hide()
	interact_prompt_panel.hide()
	event_toast_panel.hide()

	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	pause_settings_button.pressed.connect(_open_pause_settings)
	pause_restart_button.pressed.connect(func() -> void: restart_stage_requested.emit())
	pause_exit_button.pressed.connect(func() -> void: exit_to_menu_requested.emit())
	pause_settings_panel.back_requested.connect(_close_pause_settings)
	pause_settings_panel.graphics_quality_changed.connect(func(q: int) -> void: graphics_quality_changed.emit(q))

	checkpoint_button.pressed.connect(func() -> void: checkpoint_restart_requested.emit())
	fail_restart_button.pressed.connect(func() -> void: restart_stage_requested.emit())
	fail_exit_button.pressed.connect(func() -> void: exit_to_menu_requested.emit())

	next_stage_button.pressed.connect(func() -> void: next_stage_requested.emit())
	continue_button.pressed.connect(func() -> void: exit_to_menu_requested.emit())
	replay_button.pressed.connect(func() -> void: restart_stage_requested.emit())

	start_next_level_button.pressed.connect(func() -> void: next_level_requested.emit())
	victory_continue_button.pressed.connect(func() -> void: exit_to_menu_requested.emit())
	victory_replay_button.pressed.connect(func() -> void: restart_stage_requested.emit())


## Binds a PlayerController to keep health, coins, keys, and interaction prompts synced.
func bind_player(player: PlayerController) -> void:
	if player == null:
		return
	player.health_changed.connect(_on_health_changed)
	player.coins_changed.connect(_on_coins_changed)
	player.keys_changed.connect(_on_keys_changed)
	player.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
	player.checkpoint_activated.connect(func(cp_name: String) -> void:
		show_toast("Checkpoint Activated: %s" % cp_name)
	)
	player.emit_initial_stats()


## Updates the stage header text and objective line.
func set_stage_info(mode_text: String, stage_title: String, objective_text: String) -> void:
	mode_label.text = mode_text
	title_label.text = stage_title
	objective_label.text = objective_text


## Updates the live objective line with counter progress (e.g., "Symbols: 2/3 • Gate Open").
func set_objective_progress(text: String) -> void:
	objective_label.text = text


## Shows a transient bottom notification toast.
func show_toast(message: String) -> void:
	event_toast_label.text = message
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	event_toast_panel.modulate.a = 0.0
	event_toast_panel.show()
	_toast_tween = create_tween()
	_toast_tween.tween_property(event_toast_panel, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_interval(3.2)
	_toast_tween.tween_property(event_toast_panel, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(event_toast_panel.hide)


## Shows or hides the Pause menu.
func set_paused(is_paused: bool) -> void:
	pause_settings_panel.hide()
	pause_panel.visible = is_paused
	if is_paused:
		pause_panel.pivot_offset = pause_panel.size * 0.5
		pause_panel.modulate.a = 0.0
		pause_panel.scale = Vector2(0.95, 0.95)
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.set_ease(Tween.EASE_OUT)
		tween.tween_property(pause_panel, "modulate:a", 1.0, 0.18)
		tween.parallel().tween_property(pause_panel, "scale", Vector2.ONE, 0.18)
		resume_button.grab_focus()


## Returns true if the in-pause Settings sub-panel is currently open (and closes it).
func try_close_pause_settings() -> bool:
	if pause_settings_panel.visible:
		_close_pause_settings()
		return true
	return false


func _open_pause_settings() -> void:
	UIEffects.transition_panels(self, pause_panel, pause_settings_panel, pause_settings_panel.focus_default)


func _close_pause_settings() -> void:
	UIEffects.transition_panels(self, pause_settings_panel, pause_panel, func() -> void:
		pause_settings_button.grab_focus()
	)


## Shows the failure overlay with Checkpoint Restart option.
func show_failure_screen() -> void:
	pause_panel.hide()
	complete_panel.hide()
	interact_prompt_panel.hide()
	failure_panel.modulate.a = 0.0
	failure_panel.show()
	var tween := create_tween()
	tween.tween_property(failure_panel, "modulate:a", 1.0, 0.25)
	tween.tween_callback(checkpoint_button.grab_focus)


## Shows the Stage Complete overlay, with optional Next Stage button.
func show_stage_complete(subtitle_text: String, next_button_text: String = "") -> void:
	pause_panel.hide()
	failure_panel.hide()
	victory_panel.hide()
	interact_prompt_panel.hide()
	complete_subtitle.text = subtitle_text

	if next_button_text.is_empty():
		next_stage_button.hide()
	else:
		next_stage_button.text = next_button_text
		next_stage_button.show()

	complete_panel.pivot_offset = complete_panel.size * 0.5
	complete_panel.modulate.a = 0.0
	complete_panel.scale = Vector2(0.94, 0.94)
	complete_panel.show()
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_stage_complete"):
		audio.play_stage_complete()
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(complete_panel, "modulate:a", 1.0, 0.3)
	tween.parallel().tween_property(complete_panel, "scale", Vector2.ONE, 0.3)
	tween.tween_callback(func() -> void:
		if next_stage_button.visible:
			next_stage_button.grab_focus()
		else:
			continue_button.grab_focus()
	)


## Shows the cinematic LEVEL COMPLETED (or Final Victory after Level 5) screen.
func show_victory_screen(info: Dictionary) -> void:
	pause_panel.hide()
	pause_settings_panel.hide()
	failure_panel.hide()
	complete_panel.hide()
	interact_prompt_panel.hide()

	var is_final := bool(info.get("is_final_victory", false))
	victory_banner_tag.text = String(info.get("banner_tag", "REALM CONQUERED  •  MAIN LEVEL COMPLETE"))
	victory_title.text = String(info.get("title", "FINAL VICTORY!" if is_final else "LEVEL COMPLETED!"))
	victory_level_label.text = String(info.get("level_name", ""))
	victory_reward_label.text = String(info.get("reward_text", ""))
	victory_stages_label.text = String(info.get("stages_text", ""))
	victory_rewards_summary_label.text = String(info.get("rewards_summary_text", ""))
	victory_unlock_label.text = String(info.get("unlock_text", ""))

	var reward_icon: Texture2D = info.get("reward_icon", null) as Texture2D
	victory_icon.visible = reward_icon != null
	if reward_icon != null:
		victory_icon.texture = reward_icon
		victory_icon.pivot_offset = victory_icon.custom_minimum_size * 0.5

	var next_btn_text := String(info.get("next_level_button_text", ""))
	var can_start_next := bool(info.get("can_start_next_level", true))
	if is_final or next_btn_text.is_empty():
		start_next_level_button.hide()
	else:
		start_next_level_button.text = next_btn_text
		start_next_level_button.disabled = not can_start_next
		start_next_level_button.show()

	victory_scrim.modulate.a = 0.0
	victory_scrim.show()
	victory_unlock_banner.modulate.a = 0.0
	victory_panel.pivot_offset = victory_panel.size * 0.5
	victory_panel.modulate.a = 0.0
	victory_panel.scale = Vector2(0.88, 0.88)
	victory_panel.show()

	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_victory"):
		audio.play_victory()

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(victory_scrim, "modulate:a", 1.0, 0.35)
	tween.parallel().tween_property(victory_panel, "modulate:a", 1.0, 0.42)
	tween.parallel().tween_property(victory_panel, "scale", Vector2.ONE, 0.44)
	if reward_icon != null:
		victory_icon.scale = Vector2(0.65, 0.65)
		tween.parallel().tween_property(victory_icon, "scale", Vector2.ONE, 0.5)
	tween.tween_property(victory_unlock_banner, "modulate:a", 1.0, 0.28)
	tween.tween_callback(func() -> void:
		if start_next_level_button.visible and not start_next_level_button.disabled:
			start_next_level_button.grab_focus()
		else:
			victory_continue_button.grab_focus()
		if reward_icon != null:
			if _victory_icon_tween != null and _victory_icon_tween.is_valid():
				_victory_icon_tween.kill()
			_victory_icon_tween = create_tween().set_loops()
			_victory_icon_tween.set_trans(Tween.TRANS_SINE)
			_victory_icon_tween.set_ease(Tween.EASE_IN_OUT)
			_victory_icon_tween.tween_property(victory_icon, "scale", Vector2(1.07, 1.07), 1.1)
			_victory_icon_tween.tween_property(victory_icon, "scale", Vector2.ONE, 1.1)
	)


## Hides all modal overlays when restarting or respawning.
func hide_all_overlays() -> void:
	if _victory_icon_tween != null and _victory_icon_tween.is_valid():
		_victory_icon_tween.kill()
	victory_scrim.hide()
	pause_panel.hide()
	pause_settings_panel.hide()
	failure_panel.hide()
	complete_panel.hide()
	victory_panel.hide()


## Disables Host-only stage restart/replay buttons when running as a connected Multiplayer Client.
func set_host_restart_enabled(can_restart: bool) -> void:
	pause_restart_button.disabled = not can_restart
	fail_restart_button.disabled = not can_restart
	replay_button.disabled = not can_restart
	victory_replay_button.disabled = not can_restart
	if not can_restart:
		pause_restart_button.text = "RESTART STAGE (HOST ONLY)"
		fail_restart_button.text = "RESTART STAGE (HOST ONLY)"
		replay_button.text = "REPLAY STAGE (HOST ONLY)"
		victory_replay_button.text = "REPLAY STAGE (HOST ONLY)"


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maxf(float(maximum), 1.0)
	health_bar.value = float(current)
	health_value_label.text = "%d / %d" % [current, maximum]


func _on_coins_changed(total: int) -> void:
	coins_label.text = "Coins: %d" % total


func _on_keys_changed(key_names: Array[String]) -> void:
	keys_label.text = "Keys: None" if key_names.is_empty() else "Keys: %s" % ", ".join(key_names)


func _on_interaction_prompt_changed(prompt: String) -> void:
	if prompt.is_empty():
		interact_prompt_panel.hide()
	else:
		interact_prompt_label.text = prompt
		interact_prompt_panel.show()
