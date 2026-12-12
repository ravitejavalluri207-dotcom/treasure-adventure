extends BaseStageController
## Configurable stage controller for distinct multi-mechanic 3D stages across Levels 2-5.

@export var track_symbols: bool = true
@export var symbols_label: String = "Ancient Relics"
@export var track_switches: bool = false
@export var switches_label: String = "Mechanisms"
@export var track_light_puzzle: bool = false
@export var light_label: String = "Light Beam"
@export var track_sequence_puzzle: bool = false
@export var sequence_label: String = "Rune Sequence"
@export var track_defeat_guardians: bool = false
@export var guardians_label: String = "Defeat Guardians"
@export var seal_gate_path: NodePath


func _on_stage_ready() -> void:
	if track_symbols:
		var symbols: Array[Node] = []
		_find_with_signal(self, "symbol_discovered", symbols)
		if not symbols.is_empty():
			register_objective("symbols", symbols_label, symbols.size())
			for s in symbols:
				s.symbol_discovered.connect(func(_n: String) -> void: advance_objective("symbols", 1))

	if track_switches:
		var switches: Array[Node] = []
		_find_with_signal(self, "activated", switches)
		if not switches.is_empty():
			register_objective("switches", switches_label, switches.size())
			for sw in switches:
				sw.activated.connect(func(_n: Node) -> void: advance_objective("switches", 1))

	if track_light_puzzle:
		var lights: Array[Node] = []
		_find_with_signal(self, "puzzle_solved", lights)
		if not lights.is_empty():
			register_objective("light", light_label, lights.size())
			for lp in lights:
				lp.puzzle_solved.connect(func(_m: String) -> void: advance_objective("light", 1))

	if track_sequence_puzzle:
		var seqs: Array[Node] = []
		_find_with_signal(self, "sequence_solved", seqs)
		if not seqs.is_empty():
			register_objective("sequence", sequence_label, seqs.size())
			for sq in seqs:
				sq.sequence_solved.connect(func(_m: String) -> void: advance_objective("sequence", 1))

	if track_defeat_guardians:
		var guards: Array[Node] = []
		_find_with_signal(self, "defeated", guards)
		if not guards.is_empty():
			register_objective("guardians", guardians_label, guards.size())
			for g in guards:
				g.defeated.connect(func(_nm: String) -> void: advance_objective("guardians", 1))


func _find_with_signal(root_node: Node, sig_name: String, out_list: Array[Node]) -> void:
	for child in root_node.get_children():
		if child.has_signal(sig_name):
			out_list.append(child)
		if child.get_child_count() > 0:
			_find_with_signal(child, sig_name, out_list)
