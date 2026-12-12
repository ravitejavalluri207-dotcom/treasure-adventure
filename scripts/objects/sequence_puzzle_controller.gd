extends Node3D
## Coordinates an ordered N-step rune sequence puzzle synced across Single Player and Multiplayer.

signal sequence_progress(message: String)
signal sequence_solved(message: String)

@export var puzzle_name: String = "Sanctum Sequence"
@export var rune_paths: Array[NodePath] = []

var _runes: Array[Node] = []
var _next_index: int = 0
var _is_solved: bool = false


func _ready() -> void:
	_runes.clear()
	for rp in rune_paths:
		var r := get_node_or_null(rp)
		if r != null:
			_runes.append(r)
			if r.has_signal("rune_pressed"):
				r.rune_pressed.connect(_on_rune_pressed)


func is_solved() -> bool:
	return _is_solved


func _on_rune_pressed(rune_node: Node) -> void:
	if _is_solved or rune_node == null:
		return
	var idx := _runes.find(rune_node)
	if idx == -1:
		return
	if NetworkManager.is_multiplayer_active():
		_rpc_request_press.rpc_id(1, idx)
	else:
		_apply_press(idx)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_press(idx: int) -> void:
	if not multiplayer.is_server() or _is_solved:
		return
	_rpc_confirm_press.rpc(idx)


@rpc("authority", "call_local", "reliable")
func _rpc_confirm_press(idx: int) -> void:
	if _is_solved:
		return
	_apply_press(idx)


func _apply_press(idx: int) -> void:
	if idx < 0 or idx >= _runes.size():
		return
	var rune := _runes[idx]
	var audio := get_node_or_null("/root/AudioManager")
	if int(rune.get("order_index")) == _next_index:
		if rune.has_method("set_lit"):
			rune.set_lit(true)
		if audio != null and audio.has_method("play_switch"):
			audio.play_switch()
		_next_index += 1
		if _next_index >= _runes.size():
			_is_solved = true
			sequence_solved.emit("%s Completed!" % puzzle_name)
		else:
			var next_name := String(_runes[_next_index].get("rune_name"))
			sequence_progress.emit("%s (%d/%d) — Next: %s" % [puzzle_name, _next_index, _runes.size(), next_name])
	else:
		if audio != null and audio.has_method("play_error"):
			audio.play_error()
		_next_index = 0
		for r in _runes:
			if r.has_method("flash_error"):
				r.flash_error()
		var first_name := String(_runes[0].get("rune_name")) if not _runes.is_empty() else "First Rune"
		sequence_progress.emit("Wrong order! Sequence reset — begin with %s." % first_name)
