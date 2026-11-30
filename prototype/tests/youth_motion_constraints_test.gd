extends "res://tests/motion_quality_measurement.gd"
## Focused read-only proof over the actual Godot-imported youth derivatives.
## Uses the existing skin/contact fixture and unchanged numerical limits.


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var result := {"engine": Engine.get_version_info(), "fixtures": {}, "subjects": [],
		"failures": [], "sample_hz": 60, "release_approved": false, "device_acceptance": false}
	for fixture: String in ["res://tests/motion_quality_measurement.gd", "res://tests/motion_skin_measurement.gd"]:
		result.fixtures[fixture] = FileAccess.get_sha256(fixture)
	for outfit: String in ["", "civil_"]:
		for level in 4:
			var path := "res://assets/characters/hero_meshy_italia_%s%d.glb" % [outfit, level]
			var record := {"path": path, "sha256": FileAccess.get_sha256(path), "clips": []}
			var packed := load(path) as PackedScene
			if packed == null:
				result.failures.append("Missing imported PackedScene: " + path)
				continue
			var scene := packed.instantiate() as Node3D
			root.add_child(scene)
			var rigs := scene.find_children("*", "Skeleton3D", true, false)
			var players := scene.find_children("*", "AnimationPlayer", true, false)
			if rigs.size() != 1 or players.size() != 1:
				result.failures.append("Unexpected actual skeleton/player inventory: " + path)
				scene.free()
				continue
			var rig := rigs[0] as Skeleton3D
			var player := players[0] as AnimationPlayer
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			var skin := SkinMeasurement.new()
			skin.bind(scene)
			if not skin.errors.is_empty():
				result.failures.append_array(skin.errors)
			for action: String in ["run", "hook_left", "front_kick", "side_kick", "death"]:
				if not player.has_animation(action):
					result.failures.append("Missing animation " + action + ": " + path)
					continue
				var clip := player.get_animation(action)
				var seconds := clip.length
				var previous_loop := clip.loop_mode
				clip.loop_mode = Animation.LOOP_NONE
				player.play(action)
				var sampler := func(phase: float) -> void:
					player.seek(phase * seconds, true)
					player.advance(0.0)
				var contact := {"gait": false, "require_both_feet": true} if action == "death" else {}
				var observed := _sample(rig, sampler, action, seconds, false, true, skin, contact)
				record.clips.append(observed)
				if not bool(observed.finite) or not observed.errors.is_empty():
					result.failures.append("Invalid actual imported pose/contact: " + path + " " + action)
				if int(observed.surface_metrics.skin_edge_violations) != 0:
					result.failures.append("Skin edge violation: " + path + " " + action)
				if action == "death":
					if float(observed.surface_metrics.max_support_slip_m) > .015:
						result.failures.append("Death sole slip exceeds 15 mm: " + path)
					if float(observed.surface_metrics.max_sole_penetration_m) > .01:
						result.failures.append("Death sole penetration exceeds 10 mm: " + path)
				clip.loop_mode = previous_loop
				player.stop()
			result.subjects.append(record)
			scene.free()
			print("YOUTH_NATIVE_CONSTRAINT_SUBJECT ", path, " failures=", result.failures.size())
	result["passed"] = result.failures.is_empty() and result.subjects.size() == 8
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify(result, "  ") + "\n")
	file.close()
	print("YOUTH_NATIVE_CONSTRAINT_PASS" if result.passed else "YOUTH_NATIVE_CONSTRAINT_FAIL")
	quit(0 if result.passed else 1)
