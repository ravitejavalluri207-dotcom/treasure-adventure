class_name StageData
extends Resource
## Reusable data resource describing a single stage inside a main level.

@export var stage_id: String = ""
@export_range(1, 4) var stage_number: int = 1
@export var stage_name: String = ""
@export var description: String = ""
@export var artwork_id: String = ""
@export var is_treasure_stage: bool = false
@export var scene_path: String = "res://scenes/levels/placeholder_stage.tscn"
