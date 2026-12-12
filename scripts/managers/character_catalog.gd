class_name CharacterCatalog
extends Resource
## Ordered collection of all playable hero characters in Treasure Adventure.

@export var characters: Array[CharacterData] = []


## Returns the CharacterData matching `character_id`, or null.
func get_character(character_id: String) -> CharacterData:
	for c in characters:
		if c != null and c.character_id == character_id:
			return c
	return null


## Returns the first character unlocked by default.
func get_default_character() -> CharacterData:
	for c in characters:
		if c != null and c.unlocked_by_default:
			return c
	return characters[0] if not characters.is_empty() else null
