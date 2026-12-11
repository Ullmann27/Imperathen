extends SceneTree
## Resource-backed agreement between the displayed original body and the
## authoritative contact family, including every installed LOD and adulthood.
const Person := preload("res://scripts/visuals/village_person.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Combat := preload("res://scripts/domain/combat_actions.gd")
const Tracks := preload("res://scripts/domain/melee/melee_tracks.gd")
const Outfit := preload("res://scripts/visuals/youth_outfit.gd")
const MeshyCharacters := preload("res://scripts/visuals/meshy_character_registry.gd")
var checks := 0
var failures: Array[String] = []
var records: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _run() -> void:
	for outfit: String in ["civil", "armoured"]:
		var model := Model.new()
		model.new_game("italia", true, outfit == "civil", true)
		var before := JSON.stringify(model.data)
		var actor := Person.new()
		root.add_child(actor)
		actor.set_process(false)
		actor.set_physics_process(false)
		actor.configure("player", "italia", 12)
		# The childhood asks for the Meshy boy (checked below); the wool-tunic
		# boy is requested by name, as runtime_outfit does when he stands in.
		_check(Outfit.for_state(model.data) == (Outfit.MESHY if outfit == "civil" else outfit), "The campaign state asks for its own youth: " + outfit)
		_check(actor.configure_meshy_youth(true, outfit), "Actual original outfit is installed: " + outfit)
		var count := 0
		var imported_pairs := 0
		var procedural_pairs := 0
		for level in 4:
			actor._reload(level)
			_check(actor.active_model_path == String(Outfit.RESOURCES[outfit].path) % level, "Displayed body agrees with the selected family at LOD%d" % level)
			_check(actor._motion.skeleton != null and actor._motion.skeleton.get_bone_count() == 35, "The original 35-joint skin is actually bound")
			for technique: String in Combat.TECHNIQUES:
				if Combat.is_armed(technique):
					continue
				count += 1
				var family := Combat.strike_kit(technique, model.data)
				# The game shows the wool-tunic boy for the childhood only while
				# the Meshy boy is not installed (YouthOutfit.runtime_outfit);
				# with him installed the Meshy boy plays it and strikes on his
				# own measured clips (_check_meshy_boy).
				var shown := Outfit.runtime_outfit("italia", 12, Outfit.for_state(model.data))
				var expected := _meshy_family(technique) if shown == Outfit.MESHY else "youth_" + outfit
				_check(shown == outfit or shown == Outfit.MESHY, "The runtime shows this youth or the Meshy boy for the state: " + outfit)
				_check(family == expected, "Combat uses the displayed family for " + technique)
				var authored := technique in ["jab_left", "jab_right", "hook_left", "hook_right", "uppercut_left", "uppercut_right", "front_kick", "side_kick"]
				_check(actor.animator.has_animation(technique) == authored and technique in actor.CharacterMotion.TECHNIQUES, "The measured source route is explicit: eight captured clips and four existing procedural techniques")
				if authored:
					imported_pairs += 1
				else:
					procedural_pairs += 1
				_check(Tracks.has_move(family, technique) and str(Tracks.kit(family).get("rig", "")) == _rig_of(family, shown if shown == Outfit.MESHY else outfit), "Contact data identifies the actual original source rig")
				_check(is_equal_approx(Combat.strike_scale(model.data, technique), 1.0), "Original youth contact is not scaled as an adult")
		_check(count == 48, "All twelve unarmed techniques were inspected at four LODs")
		_check(imported_pairs == 32 and procedural_pairs == 16, "The test cannot report authored mocap for the four procedural techniques")
		_check(JSON.stringify(model.data) == before, "Profile selection and presentation never write campaign state")
		records.append({"outfit": outfit, "lods": 4, "technique_lod_pairs": count, "imported_clip_pairs": imported_pairs, "procedural_pairs": procedural_pairs, "model": actor.active_model_path})
		for age in [18, 30]:
			model.data.player.age = age
			actor.configure("player", "italia", age)
			_check(not actor.configure_meshy_youth(true, outfit), "Adult cannot retain the original adolescent skin")
			_check(not actor.active_model_path.begins_with("res://assets/characters/hero_meshy_italia_"), "Actual adult body leaves the adolescent family")
			# The grown player on his own Meshy figure (combat_hero) strikes
			# on the library clip measured on that figure, at its own size;
			# without it the generic adult kit at the measured adult scale.
			if MeshyCharacters.has_complete_set(str(MeshyCharacters.COMBAT_CAST.player)):
				_check(Combat.strike_kit("jab_left", model.data) == Tracks.PLAYER_HERO_MESHY and str(Tracks.kit(Tracks.PLAYER_HERO_MESHY).get("rig", "")) == MeshyCharacters.family_prefix(str(MeshyCharacters.COMBAT_CAST.player)) + "0.glb" and is_equal_approx(Combat.strike_scale(model.data, "jab_left"), 1.0), "Grown player's contact is measured on his own Meshy figure")
			else:
				_check(Combat.strike_kit("jab_left", model.data) == Tracks.PLAYER_UNARMED and is_equal_approx(Combat.strike_scale(model.data, "jab_left"), 1.14), "Adult contact uses the measured generic adult scale")
		model.data.origin_id = "gallia"
		model.data.player.age = 12
		_check(Combat.strike_kit("jab_left", model.data) == Tracks.PLAYER_UNARMED, "Another origin cannot silently use Italian original contact geometry")
		_check(Combat.strike_kit("thrust", model.data) == Tracks.PLAYER_ARMED, "Armed contact stays in its existing measured family")
		actor.free()
	if Outfit.installed(Outfit.MESHY):
		_check_meshy_boy()
	var report := {"checks": checks, "failures": failures, "profiles": records, "visual_quality_approved": false, "android_device_test": false}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			var file := FileAccess.open(arg.trim_prefix("--output="), FileAccess.WRITE)
			if file == null:
				_check(false, "Cannot write the native profile receipt")
			else:
				file.store_string(JSON.stringify(report, "\t") + "\n")
	print("YOUTH_COMBAT_PROFILE_RESULT ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)


## Contact family of the Meshy boy for a technique: his own measured clip, else
## the wool-tunic boy's tracks.
func _meshy_family(technique: String) -> String:
	return Tracks.PLAYER_YOUTH_MESHY if Tracks.has_move(Tracks.PLAYER_YOUTH_MESHY, technique) else "youth_" + Outfit.CIVIL


## LOD0 rig a contact family was measured on.
func _rig_of(family: String, outfit: String) -> String:
	if family == "youth_" + Outfit.CIVIL:
		return String(Outfit.RESOURCES[Outfit.CIVIL].path) % 0
	return String(Outfit.RESOURCES[outfit].path) % 0


## The Meshy boy who plays the childhood: his own rig at every LOD, a Meshy
## library clip for every technique he offers (none for the headbutt), and
## contact on the measured tracks of the wool-tunic boy (combat_actions.gd).
func _check_meshy_boy() -> void:
	var model := Model.new()
	model.new_game("italia", true, true, true)
	var before := JSON.stringify(model.data)
	var actor := Person.new()
	root.add_child(actor)
	actor.set_process(false)
	actor.set_physics_process(false)
	actor.configure("player", "italia", 12)
	_check(actor.configure_meshy_youth(true, Outfit.for_state(model.data)), "The Meshy boy is installed for the childhood")
	var offered := 0
	for level in 4:
		actor._reload(level)
		_check(actor.active_model_path == String(Outfit.RESOURCES[Outfit.MESHY].path) % level, "Displayed body is the Meshy boy at LOD%d" % level)
		var skeleton: Skeleton3D = actor._motion.skeleton
		_check(skeleton != null and skeleton.find_bone("Pelvis") >= 0 and skeleton.find_bone("Hand_R") >= 0, "The Meshy boy's own skin is bound at LOD%d" % level)
	for technique: String in Combat.TECHNIQUES:
		if Combat.is_armed(technique):
			continue
		# His own clips at their own speed (11.12.2026): contact measured on
		# them as shown (kit youth_meshy, his own rig). A technique without
		# such a measurement (parked: village_person.gd NATURAL_TEMPO_PARKED;
		# no clip: the headbutt) keeps the wool-tunic boy's measured tracks.
		_check(Combat.strike_kit(technique, model.data) == _meshy_family(technique), "Meshy boy contact uses the tracks measured on what he shows for " + technique)
		_check(Tracks.has_move(Tracks.PLAYER_YOUTH_MESHY, technique) == (Person.PLAYER_YOUTH_TECHNIQUES.has(technique) and technique not in Person.NATURAL_TEMPO_PARKED), "Every Meshy boy technique outside the parked list is measured on his own clip: " + technique)
		_check(is_equal_approx(Combat.strike_scale(model.data, technique), 1.0), "Meshy boy contact is not scaled as an adult")
		var strike: Array = actor._youth_strike(technique)
		if technique in Outfit.MESHY_WITHOUT_CLIP:
			_check(not Outfit.shows_technique(model.data, technique) and strike.is_empty(), "The Meshy boy does not offer " + technique)
			continue
		offered += 1
		_check(Outfit.shows_technique(model.data, technique) and strike.size() == 5, "The Meshy boy offers " + technique)
		if strike.size() != 5:
			continue
		_check(actor._take_strike_clip(strike), "Meshy library clip is carried onto the boy for " + technique)
		var clip: Animation = actor.animator.get_animation(str(strike[0])) if actor.animator.has_animation(str(strike[0])) else null
		_check(clip != null and float(strike[1]) < float(strike[2]) and float(strike[2]) < float(strike[3]) and float(strike[3]) <= clip.length + 0.02, "Strike window lies inside the Meshy clip for " + technique)
	_check(offered == 11, "Eleven unarmed techniques have a Meshy clip")
	_check(JSON.stringify(model.data) == before, "The Meshy boy's presentation never writes campaign state")
	records.append({"outfit": Outfit.MESHY, "lods": 4, "offered_techniques": offered, "model": actor.active_model_path})
	actor.free()
