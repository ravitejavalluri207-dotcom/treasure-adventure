extends PanelContainer
## Placeholder playable stage screen for testing stage completion and treasure unlocks.

signal back_requested

@onready var mode_badge: Label = %ModeBadge
@onready var level_title_label: Label = %LevelTitleLabel
@onready var stage_title_label: Label = %StageTitleLabel
@onready var stage_desc_label: Label = %StageDescLabel
@onready var status_label: Label = %StatusLabel
@onready var complete_stage_button: Button = %CompleteStageButton
@onready var next_stage_button: Button = %NextStageButton
@onready var collect_treasure_button: Button = %CollectTreasureButton
@onready var back_button: Button = %BackButton

var _level_data: LevelData
var _stage_data: StageData
var _next_stage_data: StageData


func _ready() -> void:
	UIEffects.setup_buttons_in_tree(self)
	complete_stage_button.pressed.connect(_on_complete_stage_pressed)
	next_stage_button.pressed.connect(_on_next_stage_pressed)
	collect_treasure_button.pressed.connect(_on_collect_treasure_pressed)
	back_button.pressed.connect(func() -> void: back_requested.emit())


## Loads the selected level and stage details into the placeholder view.
func load_stage(level_data: LevelData, stage_data: StageData) -> void:
	_level_data = level_data
	_stage_data = stage_data
	_next_stage_data = _find_next_stage(level_data, stage_data)
	_refresh_ui()
	focus_default()


## Focuses the primary action button when shown.
func focus_default() -> void:
	if not complete_stage_button.disabled:
		complete_stage_button.grab_focus()
	elif collect_treasure_button.visible and not collect_treasure_button.disabled:
		collect_treasure_button.grab_focus()
	elif next_stage_button.visible:
		next_stage_button.grab_focus()
	else:
		back_button.grab_focus()


func _refresh_ui() -> void:
	if _level_data == null or _stage_data == null:
		return

	mode_badge.text = "%s  •  PLACEHOLDER STAGE" % ProgressionManager.get_mode_display_name()
	level_title_label.text = "%s — %s" % [_level_data.subtitle.to_upper(), _level_data.level_name.to_upper()]
	stage_title_label.text = "Stage %d of %d: %s" % [
		_stage_data.stage_number,
		_level_data.stages.size(),
		_stage_data.stage_name,
	]
	stage_desc_label.text = _stage_data.description

	var completed := ProgressionManager.is_stage_completed(_level_data.level_id, _stage_data.stage_id)
	var all_done := ProgressionManager.are_all_stages_completed(_level_data.level_id)
	var treasure_collected := ProgressionManager.is_treasure_collected(_level_data.level_id)

	complete_stage_button.disabled = completed
	complete_stage_button.text = "STAGE COMPLETED ✓" if completed else "COMPLETE STAGE"

	next_stage_button.visible = completed and _next_stage_data != null
	if _next_stage_data != null:
		next_stage_button.text = "NEXT: %s →" % _next_stage_data.stage_name.to_upper()

	collect_treasure_button.visible = all_done
	collect_treasure_button.disabled = treasure_collected
	if treasure_collected:
		collect_treasure_button.text = "%s COLLECTED ✓" % _level_data.treasure_name.to_upper()
	else:
		collect_treasure_button.text = "COLLECT %s" % _level_data.treasure_name.to_upper()

	if treasure_collected:
		status_label.text = "Main Treasure collected! Returning to Level Select shows your unlocked progression."
	elif all_done:
		status_label.text = "All 4 stages complete! Collect the %s to unlock the next Main Level." % _level_data.treasure_name
	elif completed:
		status_label.text = "Stage %d completed (%d/%d stages done)." % [
			_stage_data.stage_number,
			ProgressionManager.get_completed_stage_count(_level_data.level_id),
			_level_data.stages.size(),
		]
	else:
		status_label.text = "Placeholder environment active. Complete this stage to advance progression."


func _on_complete_stage_pressed() -> void:
	if _level_data == null or _stage_data == null:
		return
	if ProgressionManager.complete_stage(_level_data.level_id, _stage_data.stage_id):
		AudioManager.play_stage_complete()
	_refresh_ui()
	focus_default()


func _on_next_stage_pressed() -> void:
	if _level_data == null or _next_stage_data == null:
		return
	load_stage(_level_data, _next_stage_data)


func _on_collect_treasure_pressed() -> void:
	if _level_data == null:
		return
	var next_id := ProgressionManager.collect_main_treasure(_level_data.level_id)
	AudioManager.play_victory()
	_refresh_ui()
	if not next_id.is_empty():
		var next_level := ProgressionManager.get_level(next_id)
		if next_level != null:
			status_label.text = "Collected %s! %s (%s) is now unlocked!" % [
				_level_data.treasure_name,
				next_level.subtitle,
				next_level.level_name,
			]
	else:
		status_label.text = "Collected %s! You have conquered all 5 Main Levels!" % _level_data.treasure_name
	back_button.grab_focus()


func _find_next_stage(level_data: LevelData, stage_data: StageData) -> StageData:
	if level_data == null or stage_data == null:
		return null
	for i in level_data.stages.size():
		if level_data.stages[i] == stage_data and i + 1 < level_data.stages.size():
			return level_data.stages[i + 1]
	return null
