extends RefCounted
## Select actual production battle families for measurement and visual review.
## The only exported-source override remains the existing Roman fallback.

const Soldier = preload("res://scripts/visuals/soldier_visual.gd")
const Tribal = preload("res://scripts/visuals/valley_tribal_soldier.gd")
const Catalog = preload("res://scripts/battle/troop_catalog.gd")

class ExportedSoldier extends Soldier:
	var exact_source := ""
	func _body_scene() -> PackedScene:
		return load(exact_source) as PackedScene


static func describe(path: String) -> Dictionary:
	var source := path.trim_prefix("res://")
	var stem := source.get_file().get_basename()
	if source.get_extension() != "glb":
		return {}
	if source.get_base_dir() == "assets/germanic_warriors":
		var suffix := "_far" if stem.ends_with("_far") else ("_0" if stem.ends_with("_0") else "_1" if stem.ends_with("_1") else "")
		if suffix.is_empty():
			return {}
		var family := stem.trim_suffix(suffix)
		if family not in Tribal.FAMILIES.values():
			return {}
		var troop_id := String(Tribal.FAMILIES.find_key(family))
		var catalog := Catalog.load_default()
		if not bool(catalog.get("ok", false)):
			return {}
		var troop := Catalog.troop(catalog, troop_id)
		var role := String(troop.get("visual", {}).get("battle_role", ""))
		if role not in Soldier.ROLES:
			return {}
		return {"path": source, "source": "res://" + source, "tribal": true,
			"family": family, "role": role, "troop_id": troop_id,
			"lod": 2 if suffix == "_far" else int(suffix.right(1))}
	if source.get_base_dir() == "assets/soldiers":
		for level in Soldier.LODS.size():
			var suffix := "_" + String(Soldier.LODS[level])
			if not stem.ends_with(suffix):
				continue
			var role := stem.trim_suffix(suffix)
			if role in Soldier.ROLES:
				return {"path": source, "source": "res://" + source, "tribal": false,
					"family": role, "role": role, "lod": level}
	return {}


static func create_rig(path: String) -> Soldier:
	var info := describe(path)
	if info.is_empty() or int(info.lod) not in [0, 1] or not ResourceLoader.exists(info.source, "PackedScene"):
		return null
	var actor: Soldier
	if bool(info.tribal):
		var selected := Tribal.new()
		selected.family = String(info.family)
		actor = selected
	else:
		var selected := ExportedSoldier.new()
		selected.exact_source = String(info.source)
		actor = selected
	actor.role = String(info.role)
	actor.detail = int(info.lod)
	return actor


static func lod_peer(path: String) -> String:
	var info := describe(path)
	if info.is_empty() or int(info.lod) not in [0, 1]:
		return ""
	var other := 1 - int(info.lod)
	if bool(info.tribal):
		return "assets/germanic_warriors/%s_%d.glb" % [info.family, other]
	return "assets/soldiers/%s_%s.glb" % [info.role, Soldier.LODS[other]]


static func switch_lod(actor: Soldier, path: String) -> bool:
	var info := describe(path)
	if info.is_empty() or int(info.lod) not in [0, 1] or actor.role != String(info.role):
		return false
	if bool(info.tribal):
		var tribal := actor as Tribal
		if tribal == null or tribal.family != String(info.family):
			return false
	else:
		var exported := actor as ExportedSoldier
		if exported == null:
			return false
		exported.exact_source = String(info.source)
	actor.set_detail(int(info.lod))
	return actor._body != null and actor._body.scene_file_path == String(info.source)


static func far_paths() -> Array[String]:
	var paths: Array[String] = []
	for role: String in Soldier.ROLES:
		paths.append("assets/soldiers/%s_far.glb" % role)
	for family: String in Tribal.FAMILIES.values():
		paths.append("assets/germanic_warriors/%s_far.glb" % family)
	return paths


static func far_mesh(path: String) -> Mesh:
	var info := describe(path)
	if info.is_empty() or int(info.lod) != 2 or not ResourceLoader.exists(info.source, "PackedScene"):
		return null
	return Tribal.silhouette(String(info.family)) if bool(info.tribal) else Soldier.far_mesh(String(info.role))


static func create_distant_near(path: String) -> Soldier:
	var info := describe(path)
	if info.is_empty() or int(info.lod) != 2:
		return null
	if bool(info.tribal):
		return create_rig("assets/germanic_warriors/%s_1.glb" % info.family)
	# Preserve the live Roman preference for its Frontier replacement.
	var actor := Soldier.new()
	actor.role = String(info.role)
	actor.detail = 1
	return actor
