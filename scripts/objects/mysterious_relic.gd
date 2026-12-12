extends Node3D
## Mysterious ancient waystone relic that pulses with arcane light and emits discovery lore.

signal discovered(message: String)

@export_multiline var discovery_message: String = "Ancient Waystone: 'Beyond the forest gate lies the Hidden Cave...'"

@onready var floating_shard: Node3D = $FloatingShard
@onready var glow_light: OmniLight3D = $GlowLight
@onready var discovery_area: Area3D = $DiscoveryArea

var _elapsed: float = 0.0
var _base_y: float = 0.0
var _found: bool = false


func _ready() -> void:
	_base_y = floating_shard.position.y
	discovery_area.body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_elapsed += delta
	floating_shard.rotate_y(0.9 * delta)
	floating_shard.position.y = _base_y + sin(_elapsed * 1.9) * 0.12
	glow_light.light_energy = (2.1 if _found else 1.5) + sin(_elapsed * 2.5) * 0.25


func _on_body_entered(body: Node3D) -> void:
	if _found:
		return
	if body is CharacterBody3D:
		_found = true
		discovered.emit(discovery_message)
