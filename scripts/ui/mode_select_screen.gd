extends Control
## Mode selection screen offering Single Player and Multiplayer expedition cards.

signal single_player_selected
signal multiplayer_selected
signal back_requested

const BACKGROUND_SCENE_PATH := "res://scenes/ui/main_menu_background.tscn"
const LEVEL_SELECT_SCENE_PATH := "res://scenes/ui/level_select_screen.tscn"
const LOBBY_SCENE_PATH := "res://scenes/ui/multiplayer_lobby_screen.tscn"

@onready var root_vbox: VBoxContainer = %RootVBox
@onready var cards_grid: GridContainer = %CardsGrid
@onready var single_player_card: PanelContainer = %SinglePlayerCard
@onready var single_player_button: Button = %SinglePlayerButton
@onready var multiplayer_card: PanelContainer = %MultiplayerCard
@onready var multiplayer_button: Button = %MultiplayerButton
@onready var back_button: Button = %BackButton

var _standalone_stage: Control
var _standalone_level_select: Control
var _standalone_lobby: Control
var _is_transitioning: bool = false


func _ready() -> void:
	UIEffects.setup_card_hover(single_player_card, single_player_button)
	UIEffects.setup_card_hover(multiplayer_card, multiplayer_button)
	UIEffects.setup_button_hover(back_button)

	single_player_button.pressed.connect(_on_single_player_pressed)
	multiplayer_button.pressed.connect(_on_multiplayer_pressed)
	back_button.pressed.connect(_on_back_pressed)

	get_viewport().size_changed.connect(_update_responsive_columns)
	_update_responsive_columns()

	if get_tree().current_scene == self:
		_setup_standalone_scene()


## Focuses the primary mode card (or the specified mode) when shown.
func focus_default(prefer_multiplayer: bool = false) -> void:
	if prefer_multiplayer:
		multiplayer_button.grab_focus()
	else:
		single_player_button.grab_focus()


func _on_single_player_pressed() -> void:
	ProgressionManager.set_active_mode(ProgressionManager.MODE_SINGLE_PLAYER)
	single_player_selected.emit()
	if _standalone_level_select != null:
		_switch_standalone_view(root_vbox, _standalone_level_select, _standalone_level_select.focus_default)


func _on_multiplayer_pressed() -> void:
	ProgressionManager.set_active_mode(ProgressionManager.MODE_MULTIPLAYER)
	multiplayer_selected.emit()
	if _standalone_lobby != null:
		_switch_standalone_view(root_vbox, _standalone_lobby, _standalone_lobby.focus_default)


func _on_back_pressed() -> void:
	back_requested.emit()
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _update_responsive_columns() -> void:
	var viewport := get_viewport()
	if viewport == null or cards_grid == null:
		return
	var win := viewport.get_window()
	var width: float = float(win.size.x) if win != null else viewport.get_visible_rect().size.x
	cards_grid.columns = 1 if width < 720.0 else 2


func _setup_standalone_scene() -> void:
	# Allows mode_select_screen.tscn to run directly with the 3D fantasy background.
	var bg_packed := load(BACKGROUND_SCENE_PATH) as PackedScene
	if bg_packed != null:
		var vp_container := SubViewportContainer.new()
		vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
		vp_container.stretch = true
		vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vp_container)
		move_child(vp_container, 0)

		var vp := SubViewport.new()
		vp.handle_input_locally = false
		vp.msaa_3d = Viewport.MSAA_2X
		vp_container.add_child(vp)
		vp.add_child(bg_packed.instantiate())

		var scrim := ColorRect.new()
		scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scrim.color = Color(0.02, 0.03, 0.06, 0.3)
		add_child(scrim)
		move_child(scrim, 1)

	_standalone_stage = CenterContainer.new()
	_standalone_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_standalone_stage)
	root_vbox.reparent(_standalone_stage)

	var level_packed := load(LEVEL_SELECT_SCENE_PATH) as PackedScene
	if level_packed != null:
		_standalone_level_select = level_packed.instantiate()
		_standalone_level_select.hide()
		_standalone_stage.add_child(_standalone_level_select)
		_standalone_level_select.back_requested.connect(func() -> void:
			_switch_standalone_view(_standalone_level_select, root_vbox, focus_default.bind(false))
		)

	var lobby_packed := load(LOBBY_SCENE_PATH) as PackedScene
	if lobby_packed != null:
		_standalone_lobby = lobby_packed.instantiate()
		_standalone_lobby.hide()
		_standalone_stage.add_child(_standalone_lobby)
		_standalone_lobby.back_requested.connect(func() -> void:
			_switch_standalone_view(_standalone_lobby, root_vbox, focus_default.bind(true))
		)

	focus_default()


func _switch_standalone_view(from_view: Control, to_view: Control, on_done: Callable) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	UIEffects.transition_panels(self, from_view, to_view, func() -> void:
		_is_transitioning = false
		if on_done.is_valid():
			on_done.call()
	)
