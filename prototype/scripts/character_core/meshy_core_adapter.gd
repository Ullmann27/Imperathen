extends RefCounted
## Existing AETERNA CharacterCore + EquipmentComponent, with only RigRoot's
## imported model changed before _ready. No additional movement/animation owner.
const Scene: PackedScene = preload("res://scenes/character_core/equipment_character.tscn")
const FAMILIES := ["unit_legacy_mail_soldier","unit_legacy_roman_legionary_segmentata",
	"unit_legacy_gladiator","unit_legacy_blacksmith","unit_legacy_tunic_villager"]
const PATH := "res://assets/meshy/characters/%s_%d.glb"

static func has_family(family: String) -> bool:
	if family not in FAMILIES:
		return false
	for level: int in range(4):
		if not ResourceLoader.exists(PATH % [family,level],"PackedScene"):
			return false
	return true

static func instantiate_family(family: String, level: int) -> CharacterCore:
	if not has_family(family) or level < 0 or level > 3:
		return null
	var packed: PackedScene = load(PATH % [family,level]) as PackedScene
	if packed == null:
		return null
	var model: Node3D = packed.instantiate() as Node3D
	if model == null:
		return null
	preload("res://scripts/visuals/meshy_rig_repair.gd").repair(model)
	var actor: CharacterCore = Scene.instantiate() as CharacterCore
	var rig_root: Node3D = actor.get_node("RigRoot") as Node3D
	var previous: Node = rig_root.get_child(0)
	rig_root.remove_child(previous)
	previous.free()
	model.name = "OriginalRig"
	# These exact Blender exports face +Z in glTF; the core's travel is -Z.
	model.rotation.y = PI
	rig_root.add_child(model)
	actor.set_meta("meshy_core_family",family)
	actor.set_meta("meshy_core_lod",level)
	actor.set_meta("meshy_core_path",PATH % [family,level])
	return actor
