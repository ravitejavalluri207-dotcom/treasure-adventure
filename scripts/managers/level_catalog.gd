class_name LevelCatalog
extends Resource
## Ordered collection of all main levels in Treasure Adventure.

@export var levels: Array[LevelData] = []


## Returns the LevelData matching `level_id`, or null if not found.
func get_level(level_id: String) -> LevelData:
	for level in levels:
		if level != null and level.level_id == level_id:
			return level
	return null


## Returns the next LevelData after `level_id`, or null if it is the final level.
func get_next_level(level_id: String) -> LevelData:
	for i in levels.size():
		if levels[i] != null and levels[i].level_id == level_id and i + 1 < levels.size():
			return levels[i + 1]
	return null
