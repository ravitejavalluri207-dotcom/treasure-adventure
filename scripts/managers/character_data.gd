class_name CharacterData
extends Resource
## Reusable data resource describing a playable character, lore, abilities, unlock requirement, and 3D model scene.

@export var character_id: String = ""
@export var display_name: String = ""
@export var title: String = ""
@export_multiline var description: String = ""
@export var abilities: Array[String] = []
@export var accent_color: Color = Color(0.28, 0.88, 0.80, 1.0)
@export var unlocked_by_default: bool = false
@export var unlock_level_id: String = ""
@export var unlock_hint: String = ""
@export var model_scene: PackedScene
@export var is_placeholder_model: bool = true
@export var placeholder_note: String = "Temporary articulated rig placeholder — replace model_scene with final rigged .glb character."
