extends RefCounted
## Existing recovered-source ownership, shared by measurement and rendering.
const FACTORY_PATH := "res://scripts/character_core/meshy_core_adapter.gd"
const Factory = preload(FACTORY_PATH)
const Registry = preload("res://scripts/visuals/meshy_character_registry.gd")
const Person = preload("res://scripts/visuals/village_person.gd")


static func describe(path: String) -> Dictionary:
	var source := path.trim_prefix("res://")
	if source.get_base_dir() != "assets/meshy/characters" or source.get_extension() != "glb":
		return {}
	var stem := source.get_file().get_basename()
	if stem.length() < 3 or stem.substr(stem.length()-2,1) != "_" or not stem.right(1).is_valid_int():
		return {}
	var level := int(stem.right(1))
	var family := stem.substr(0,stem.length()-2)
	if level not in [0,1,2,3] or family not in Factory.FAMILIES:
		return {}
	var owner := String(Registry.OWNER_STORY.find_key(family)) if family in Registry.OWNER_STORY.values() else ""
	return {"path":source,"source":"res://"+source,"family":family,"lod":level,"owner":owner}


static func uses_core(path: String) -> bool:
	var source := describe(path)
	return not source.is_empty() and String(source.owner).is_empty()


static func uses_owner(path: String) -> bool:
	var source := describe(path)
	return not source.is_empty() and not String(source.owner).is_empty()


static func instantiate(path: String) -> CharacterCore:
	var source := describe(path)
	if source.is_empty() or not String(source.owner).is_empty():
		return null
	return Factory.instantiate_family(String(source.family),int(source.lod))


static func configure_owner(actor: Person, path: String) -> bool:
	var source := describe(path)
	if source.is_empty() or String(source.owner).is_empty():
		return false
	actor.configure_resident("italia",32,"civilian_man",0,null,"vil:"+String(source.owner))
	actor._reload(int(source.lod))
	return actor.resident_id == String(source.owner) and actor._uses_owner_civilian() and actor.active_model_path == String(source.source)


static func command(actor: CharacterCore, action: String) -> bool:
	if not actor.is_character_ready():
		return false
	actor.clear_upper_body()
	if action in ["march","run","lod"]:
		return actor.request_motion(Vector3.FORWARD,1.0,CharacterCore.Gait.RUN if action=="run" else CharacterCore.Gait.WALK)
	actor.stop_motion()
	if action in ["idle","stop"]:
		return true
	if action in ["talk","work","block","attack","hit"]:
		return actor.set_upper_body_clip(StringName(action),1.0)
	return false


static func add_floor(stage: Node3D) -> StaticBody3D:
	var floor := StaticBody3D.new()
	floor.collision_layer = 1
	floor.collision_mask = 0
	floor.position.y = -.1
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80,.2,80)
	collider.shape = box
	floor.add_child(collider)
	stage.add_child(floor)
	return floor
