extends RefCounted
## A visual belongs to one named adult. A job, tint or animation does not assign a face.
const Characters := preload("res://scripts/visuals/meshy_character_registry.gd")

static func accepts(actor_id: String, path: String) -> bool:
	var asset := str(Characters.OWNER_STORY.get(actor_id, ""))
	if asset.is_empty():
		return false
	for tier in 4:
		if path == Characters.PATH % [asset, tier]:
			return true
	return false


static func complete(actor_id: String) -> bool:
	var asset := str(Characters.OWNER_STORY.get(actor_id, ""))
	return not asset.is_empty() and Characters.has_complete_set(asset)
