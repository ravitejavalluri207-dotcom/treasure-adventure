class_name LevelData
extends Resource
## Reusable data resource describing a main level, its 4 stages, theme styling, and main treasure.

@export var level_id: String = ""
@export_range(1, 5) var level_number: int = 1
@export var level_name: String = ""
@export var subtitle: String = ""
@export_multiline var description: String = ""
@export var treasure_name: String = ""
@export var accent_color: Color = Color(0.28, 0.88, 0.80, 1.0)
@export var card_tint: Color = Color(0.06, 0.11, 0.22, 1.0)
@export var icon: Texture2D
@export var stages: Array[StageData] = []
