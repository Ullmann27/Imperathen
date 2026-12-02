extends SceneTree
## Checks the isolated reference assets against the real CharacterCore and village actor paths.
const CoreScene := preload("res://scenes/character_core/imperathen_character.tscn")
const Core := preload("res://scripts/character_core/character_core.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Village := preload("res://scripts/world/village_life_world.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const SOURCE := "res://tests/republic_reference_assets/"
const CAESAR_PROOF := "res://tests/republic_reference_voice.gd"
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("FAIL: " + label)

func _make_floor() -> StaticBody3D:
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var geometry := BoxShape3D.new()
	geometry.size = Vector3(30.0, 0.2, 30.0)
	shape.shape = geometry
	floor.position.y = -0.1
	floor.add_child(shape)
	return floor

func _skin_uses_hand(mesh: MeshInstance3D, skeleton: Skeleton3D) -> bool:
	if not is_instance_valid(mesh) or mesh.skin == null or not mesh.mesh is ArrayMesh:
		return false
	var saw_hand := false
	for surface: int in range(mesh.mesh.get_surface_count()):
		var arrays: Array = mesh.mesh.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if indices.is_empty() or indices.size() != weights.size():
			return false
		for i: int in range(weights.size()):
			if weights[i] < 0.0001:
				continue
			var index := indices[i]
			if index < 0 or index >= mesh.skin.get_bind_count():
				return false
			var name := mesh.skin.get_bind_name(index)
			if name != &"Hand_R" and (not name.is_empty() or mesh.skin.get_bind_bone(index) != skeleton.find_bone(&"Hand_R")):
				return false
			saw_hand = true
	return saw_hand

func _run() -> void:
	var presets := ConfigFile.new()
	_check(presets.load("res://export_presets.cfg") == OK, "Current shipping export presets are readable")
	for key: String in presets.get_sections():
		if key.begins_with("preset.") and not key.ends_with(".options"):
			_check(SOURCE.begins_with("res://tests/") and str(presets.get_value(key, "exclude_filter", "")).split(",").has("tests/*"), "The review assets stay in the excluded test subtree for " + key)
	var stage := Node3D.new()
	root.add_child(stage)
	stage.add_child(_make_floor())
	for identity: String in ["RP58_Legionary", "RP58_Caesar"]:
		var path: String = SOURCE + identity + ".glb"
		_check(ResourceLoader.exists(path, "PackedScene"), identity + " actual exported GLB is imported")
		if not ResourceLoader.exists(path, "PackedScene"):
			continue
		var asset: PackedScene = load(path) as PackedScene
		var actor: Core = CoreScene.instantiate() as Core
		var wrapper: Node3D = actor.get_node("RigRoot") as Node3D
		wrapper.get_node("OriginalRig").free()
		var rig: Node3D = asset.instantiate() as Node3D
		rig.rotation.y = PI
		rig.name = "OriginalRig"
		wrapper.add_child(rig)
		stage.add_child(actor)
		var player: AnimationPlayer = rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_check(is_instance_valid(player) and player.has_animation("idle") and player.has_animation("march"), identity + " retains real source clips")
		_check(actor.is_character_ready(), identity + " binds the existing CharacterCore")
		if not actor.is_character_ready():
			actor.free()
			continue
		var skeleton: Skeleton3D = actor.get_character_skeleton()
		_check(skeleton.get_bone_count() == 15, identity + " keeps the original bone contract")
		if identity == "RP58_Legionary":
			for component: String in ["RP58_Mail", "RP58_Helmet", "RP58_OvalShield", "RP58_Sword"]:
				_check(rig.find_child(component, true, false) is MeshInstance3D, component + " present as separate geometry")
			var sword: MeshInstance3D = rig.find_child("RP58_Sword", true, false) as MeshInstance3D
			_check(_skin_uses_hand(sword, skeleton), "Every sword-grip surface vertex follows the real Hand_R bone")
			for finger: int in range(4):
				var tip: MeshInstance3D = rig.find_child("RP58_ClosedFinger_%d" % finger, true, false) as MeshInstance3D
				_check(_skin_uses_hand(tip, skeleton), "Closed finger %d moves with the same hand, not the equipment prop" % finger)
		else:
			_check(rig.find_child("RP58_Cloak", true, false) is MeshInstance3D, "Caesar has individual clothing")
			_check(ResourceLoader.exists(CAESAR_PROOF, "Script"), "The Caesar recording verifier exists")
			if ResourceLoader.exists(CAESAR_PROOF, "Script"):
				var voice: Script = load(CAESAR_PROOF) as Script
				var original: Dictionary = voice.verified()
				_check(not original.is_empty() and original.stream is AudioStream and not original.track.is_empty(), "Exact Caesar audio and validated phonemes are admitted")
				var altered: Dictionary = original.get("line", {}).duplicate(true)
				altered["speaker_id"] = "silvanus"
				_check(not voice.matches(altered, str(original.get("sha256", "")), str(original.get("visemes_sha256", ""))), "A different speaker is rejected even with the right media hashes")
				_check(not voice.matches(original.get("line", {}), "0".repeat(64), str(original.get("visemes_sha256", ""))), "A replaced Ogg is refused")
				_check(not voice.matches(original.get("line", {}), str(original.get("sha256", "")), "0".repeat(64)), "A replaced phoneme track is refused")
		for tick: int in range(20):
			await physics_frame
		var before: Vector3 = actor.position
		actor.request_motion(Vector3.FORWARD, 1.0)
		for tick: int in range(60):
			await physics_frame
		_check(actor.position.z < before.z - 0.8 and actor.is_on_floor(), identity + " actually walks on the physics floor")
		actor.stop_motion()
		for tick: int in range(45):
			await physics_frame
		_check(actor.get_planar_speed() < 0.025, identity + " actually stops")
		actor.request_facing(Vector3.RIGHT)
		for tick: int in range(45):
			await physics_frame
		_check((-actor.global_basis.z).dot(Vector3.RIGHT) > 0.95, identity + " actually turns")
		actor.free()
	stage.free()
	var model := Model.new()
	model.new_game("italia", true, true, false, true)
	var before_story: Dictionary = model.data.duplicate(true)
	var village := Village.new()
	root.add_child(village)
	village.set_physics_process(false)
	village.sync_state(model.data, "balanced")
	var sextus: Person = village.get_node_or_null("Resident_sextus/Figure") as Person
	var vibius: Person = village.get_node_or_null("Resident_vibius/Figure") as Person
	_check(is_instance_valid(sextus) and is_instance_valid(vibius), "The actual two named villagers are instantiated")
	if is_instance_valid(sextus) and is_instance_valid(vibius):
		_check(sextus.active_model_path.contains("unit_legacy_blacksmith") and vibius.active_model_path.contains("unit_legacy_tunic_villager"), "Approved resident assets remain distinct")
		village.focus("sextus", vibius.global_position)
		_check(sextus.clip == "talk" and vibius.clip != "talk", "The real dialogue presentation addresses the named smith only")
		village.clear_focus()
	_check(model.data == before_story, "No world, mission or save state mutation")
	village.free()
	print("REPUBLIC_REFERENCE_RESULT checks=", checks, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
