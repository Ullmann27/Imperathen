extends SceneTree
## Owner decision of 11.12.2026: an APK shows the released Meshy boy or it is
## not built. tools/characters/verify_youth_release.py matches the staged files
## with the release (bytes, mesh, rig, four levels); this test checks what the
## game itself then loads. With IMPERATHEN_REQUIRE_MESHY_YOUTH=1 it fails unless
## the four released levels are imported, the childhood shows them on the
## player at every detail level with the released joints, and neither the
## wool-tunic nor the armoured original youth stands in for him.
const Person := preload("res://scripts/visuals/village_person.gd")
const YouthOutfit := preload("res://scripts/visuals/youth_outfit.gd")
const MeshyCharacters := preload("res://scripts/visuals/meshy_character_registry.gd")
const CHILDHOOD := {"village": {"childhood": {}}}
const RELEASE := "../tools/characters/story_player_youth_release.json"
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures.append(why)


func released_joints() -> PackedStringArray:
	var path := ProjectSettings.globalize_path("res://").path_join(RELEASE).simplify_path()
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("rig")) != TYPE_DICTIONARY:
		return PackedStringArray()
	# Godot's glTF import names a bone like its node, with ':' and '/' (not
	# allowed in bone names) written as '_': mixamorig:LeftHandThumb4 becomes
	# mixamorig_LeftHandThumb4. Nothing else of the name changes.
	var names := PackedStringArray()
	for joint: Variant in data.rig.get("joint_names", []):
		names.append(String(joint).replace(":", "_").replace("/", "_"))
	return names


func skeleton_of(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child: Node in node.get_children():
		var found := skeleton_of(child)
		if found != null:
			return found
	return null


func _run() -> void:
	var required := OS.get_environment("IMPERATHEN_REQUIRE_MESHY_YOUTH") == "1"
	var installed := YouthOutfit.installed(YouthOutfit.MESHY)
	if not required and not installed:
		print("MESHY_YOUTH_RELEASE_SKIPPED the Meshy boy is not staged and not required")
		quit(0)
		return
	check(installed, "MESHY_YOUTH_MISSING: the four imported levels of story_player_youth are not in the project")
	check(MeshyCharacters.has_complete_set(MeshyCharacters.PLAYER_YOUTH), "The registry finds all four levels of the boy")
	check(YouthOutfit.for_state(CHILDHOOD) == YouthOutfit.MESHY, "The childhood asks for the Meshy boy")
	check(YouthOutfit.runtime_outfit("italia", 12, YouthOutfit.MESHY) == YouthOutfit.MESHY,
		"NO_STAND_IN: the childhood shows the Meshy boy, not the wool-tunic or armoured youth")
	var joints := released_joints()
	check(joints.size() == 70, "The release reference names the 70 joints of the released rig")
	if not installed:
		_finish()
		return
	var actor := Person.new()
	root.add_child(actor)
	actor.configure("player", "italia", 12)
	check(actor.configure_meshy_youth(true, YouthOutfit.for_state(CHILDHOOD)), "The player figure takes the Meshy boy")
	check(actor.youth_outfit == YouthOutfit.MESHY and actor.meshy_asset_id == MeshyCharacters.PLAYER_YOUTH,
		"NO_STAND_IN: the player figure carries the boy's own id and outfit")
	for level in 4:
		actor._reload(level)
		var path := actor.active_model_path
		check(path == MeshyCharacters.family_prefix(MeshyCharacters.PLAYER_YOUTH) + "%d.glb" % level,
			"Detail level %d shows story_player_youth_%d.glb, found %s" % [level, level, path])
		var skeleton := skeleton_of(actor.body) if is_instance_valid(actor.body) else null
		check(skeleton != null, "Detail level %d has a skeleton" % level)
		if skeleton == null:
			continue
		var names := PackedStringArray()
		for bone in skeleton.get_bone_count():
			names.append(skeleton.get_bone_name(bone))
		var first := -1
		for index in maxi(names.size(), joints.size()):
			if index >= names.size() or index >= joints.size() or names[index] != joints[index]:
				first = index
				break
		check(first < 0, "Detail level %d carries exactly the released joints in order (%d bones; first difference at %d: %s / released %s)"
			% [level, names.size(), first, names[first] if first in range(names.size()) else "-",
			joints[first] if first in range(joints.size()) else "-"])
	actor.free()
	Person.settle_background_work()
	_finish()


func _finish() -> void:
	for failure in failures:
		push_error(failure)
	print("MESHY_YOUTH_RELEASE ", checks, " checks; ", failures.size(), " failed")
	if failures.is_empty():
		print("MESHY_YOUTH_RELEASE_PASS")
	quit(0 if failures.is_empty() else 1)
