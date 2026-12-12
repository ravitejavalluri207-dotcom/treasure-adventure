extends CanvasLayer
## Smooth loading-screen curtain and threaded scene switcher for stage & menu transitions.

const TIPS := [
	"Tip: Sprint with Shift and strike Guardians using F or Left Click.",
	"Tip: Activate Checkpoints along each realm to safeguard your progress.",
	"Tip: Adjust Mouse & Camera Sensitivity or remap keys anytime in Settings.",
	"Tip: Claim all 4 Stage crystals to unseal the Realm's Main Treasure.",
	"Tip: Connect with a partner in Co-op Multiplayer to solve puzzles together.",
]

@onready var root_control: Control = $Root
@onready var card_panel: PanelContainer = $Root/CenterContainer/Card
@onready var status_label: Label = %LoadingStatusLabel
@onready var progress_bar: ProgressBar = %LoadingProgressBar
@onready var gem_label: Label = %LoadingGem
@onready var tip_label: Label = %LoadingTipLabel

var _is_loading: bool = false
var _spin_elapsed: float = 0.0
var _target_progress: float = 0.0
var _tip_index: int = 0
var _queued_scene_path: String = ""
var _queued_message: String = ""


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIEffects.apply_ornate_panel(card_panel)
	gem_label.pivot_offset = Vector2(18, 18)
	root_control.hide()
	root_control.modulate.a = 0.0


func _process(delta: float) -> void:
	if root_control.visible:
		_spin_elapsed += delta
		gem_label.scale = Vector2.ONE * (1.0 + sin(_spin_elapsed * 4.5) * 0.14)
		progress_bar.value = lerpf(progress_bar.value, _target_progress, clampf(delta * 12.0, 0.0, 1.0))


## Smoothly transitions to `scene_path` with a loading bar and fades back in.
func transition_to_scene(scene_path: String, message: String = "Loading Expedition...") -> void:
	if scene_path.is_empty():
		return
	if _is_loading:
		_queued_scene_path = scene_path
		_queued_message = message
		return
	_is_loading = true
	status_label.text = message
	tip_label.text = TIPS[_tip_index % TIPS.size()]
	_tip_index += 1
	_target_progress = 8.0
	progress_bar.value = 0.0

	root_control.modulate.a = 0.0
	root_control.show()
	var fade_in := create_tween()
	fade_in.tween_property(root_control, "modulate:a", 1.0, 0.24)
	await fade_in.finished

	var err := ResourceLoader.load_threaded_request(scene_path)
	if err != OK:
		get_tree().change_scene_to_file(scene_path)
		await _fade_out_curtain()
		return

	var progress_arr := []
	while true:
		var status := ResourceLoader.load_threaded_get_status(scene_path, progress_arr)
		if not progress_arr.is_empty():
			_target_progress = maxf(_target_progress, float(progress_arr[0]) * 100.0)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_target_progress = 100.0
			progress_bar.value = 100.0
			var packed := ResourceLoader.load_threaded_get(scene_path) as PackedScene
			if packed != null:
				get_tree().change_scene_to_packed(packed)
			else:
				get_tree().change_scene_to_file(scene_path)
			break
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			get_tree().change_scene_to_file(scene_path)
			break
		await get_tree().process_frame

	await get_tree().process_frame
	await _fade_out_curtain()


func _fade_out_curtain() -> void:
	var fade_out := create_tween()
	fade_out.tween_property(root_control, "modulate:a", 0.0, 0.28)
	await fade_out.finished
	root_control.hide()
	_is_loading = false
	if not _queued_scene_path.is_empty():
		var next_path := _queued_scene_path
		var next_msg := _queued_message
		_queued_scene_path = ""
		_queued_message = ""
		transition_to_scene(next_path, next_msg)
