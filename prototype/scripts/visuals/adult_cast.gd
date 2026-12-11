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


## Whether a village roster resident of this id is cast in Valdora. A port or
## school figure (Characters.PORT_CAST) belongs to that journey's person and
## never counts for a villager who shares the key.
static func complete_in_village(actor_id: String) -> bool:
	return complete(actor_id) and not Characters.PORT_CAST.has(actor_id)


## Combat roles are cast separately from named residents (COMBAT_CAST): the
## same exact-tier rule, a separate table, so no resident check is widened.
static func combat_asset(role_id: String) -> String:
	return str(Characters.COMBAT_CAST.get(role_id, ""))


static func accepts_combat(role_id: String, path: String) -> bool:
	var asset := combat_asset(role_id)
	if asset.is_empty():
		return false
	for tier in 4:
		if path == Characters.PATH % [asset, tier]:
			return true
	return false


static func combat_complete(role_id: String) -> bool:
	var asset := combat_asset(role_id)
	return not asset.is_empty() and Characters.has_complete_set(asset)
