extends SceneTree
## Reproduces the visually rejected 02.12.2026 cast recording for comparison.
## Not a campaign, game combat test or fully accepted motion capture.
const CoreScene := preload("res://scenes/character_core/imperathen_character.tscn")
const SkinProbe := preload("res://tests/motion_skin_measurement.gd")
const Floor := preload("res://tests/motion_core_sources.gd")
const HERO_HASH := "448eef8e689d74723d7533cdd7f4a8d4f4fb42021595f311e3a420cbfa1b4960"
const SEXTUS_HASH := "9087d2b653bde81b6a3542d30561884fabc6b83b9070219922a2dd39e90f0a8d"
const VIBIUS_HASH := "38def67d17497244ea9b066f137480c106f97c40a55e833861253c5e4dece9b0"
const SEXTUS := "res://assets/meshy/characters/unit_legacy_blacksmith_0.glb"
const VIBIUS := "res://assets/meshy/characters/unit_legacy_tunic_villager_0.glb"
var stage: Node3D
var cam: Camera3D
var title: Label
var cue: Label
var results: Dictionary = {}
var failed := false

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or OS.get_cmdline_user_args().size() != 2:
		quit(2)
		return
	_run.call_deferred()

func _setup() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#28313b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e8e9ed")
	env.ambient_light_energy = 0.62
	world.environment = env
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 155, 0)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	stage.add_child(sun)
	var floor := Floor.add_floor(stage)
	var mesh := MeshInstance3D.new()
	var ground := BoxMesh.new()
	ground.size = Vector3(80.0, .2, 80.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#464642")
	material.roughness = 1.0
	mesh.mesh = ground
	mesh.material_override = material
	floor.add_child(mesh)
	cam = Camera3D.new()
	cam.current = true
	cam.fov = 35.0
	stage.add_child(cam)
	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	title = Label.new()
	title.position = Vector2(26, 19)
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color("#FAF0D8"))
	canvas.add_child(title)
	cue = Label.new()
	cue.position = Vector2(27, 55)
	cue.add_theme_color_override("font_color", Color("#e4d4a9"))
	canvas.add_child(cue)

func _new_actor(glb: String) -> CharacterCore:
	if not FileAccess.file_exists(glb):
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(glb), state) != OK:
		return null
	var rig := doc.generate_scene(state) as Node3D
	if rig == null:
		return null
	var actor := CoreScene.instantiate() as CharacterCore
	var socket := actor.get_node("RigRoot") as Node3D
	socket.get_child(0).free()
	rig.name = "OriginalRig"
	rig.rotation.y = PI
	socket.add_child(rig)
	stage.add_child(actor)
	return actor

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if FileAccess.get_sha256(args[0]) != HERO_HASH or FileAccess.get_sha256(SEXTUS) != SEXTUS_HASH or FileAccess.get_sha256(VIBIUS) != VIBIUS_HASH:
		printerr("The exact archived youth and two verified Meshy owner GLBs are required.")
		quit(2)
		return
	_setup()
	await _pass("Junger Held", args[0], &"attack")
	await _pass("Sextus", SEXTUS, &"work")
	await _pass("Vibius", VIBIUS, &"talk")
	var report := FileAccess.open(args[1], FileAccess.WRITE)
	if report == null:
		quit(2)
		return
	report.store_string(JSON.stringify({"scope":"archived cast recording using CharacterCore", "visual_review":"rejected", "motion_accepted":false, "tests":results},"  ") + "\n")
	report.close()
	quit(1 if failed else 0)

func _pass(label: String, glb: String, gesture: StringName) -> void:
	var actor := _new_actor(glb)
	if actor == null or not actor.is_character_ready():
		failed = true
		printerr("Rig did not bind: " + label)
		return
	var skin := SkinProbe.new()
	skin.bind(actor.get_node("RigRoot") as Node3D)
	var sole_samples: int = 0
	var max_sole_penetration: float = 0.0
	var max_support_slip: float = 0.0
	var previous_anchors: Dictionary = {}
	var speeds := {}
	var locks: int = 0
	var max_contact_height_error: float = 0.0
	var stop_mps: float = INF
	var ground := Vector3.ZERO
	var stage_no: int = 0
	var observed: Array[String] = []
	actor.locomotion_phase_changed.connect(func(_before: int, _after: int) -> void: observed.append(actor.get_locomotion_phase_name()))
	var kind := "Sprechgeste ohne Stimme" if gesture == &"talk" else ("Arbeitsgeste aus dem Rig" if gesture == &"work" else "Spielkampf-Animation ohne Gegner")
	title.text = label + "  /  Godot-Bewegungsprobe"
	for section in [["Gehen",32], ["Laufen",26], ["Bremsen",21], ["Drehen",17], [kind,25]]:
		cue.text = section[0]
		match stage_no:
			0: actor.request_motion(Vector3.FORWARD, 1.0)
			1: actor.request_motion(Vector3.FORWARD, 1.0, CharacterCore.Gait.RUN)
			2: actor.stop_motion()
			3: actor.request_facing(Vector3(-.72, 0.0, -1.0))
			4:
				if not actor.set_upper_body_clip(gesture, 1.0):
					failed = true
		var peak: float = 0.0
		for i: int in range(section[1]):
			ground = actor.global_position
			var focus := ground + Vector3(0, .89, 0)
			cam.position = focus + Vector3(-2.70, .31, -2.95)
			cam.look_at(focus)
			await process_frame
			peak = maxf(peak,actor.get_planar_speed())
			if stage_no == 0:
				var sample: Dictionary = skin.sample()
				if bool(sample.get("finite", false)) and sample.get("max_sole_penetration_m") != null:
					sole_samples += 1
					max_sole_penetration = maxf(max_sole_penetration,float(sample.max_sole_penetration_m))
					var anchors: Dictionary = {}
					for key: int in sample.contact_points:
						var side := 1 if key % 2 == 1 else 0
						if not actor.get_foot_contact(side).get("locked", false):
							continue
						var at: Vector3 = sample.contact_points[key]
						var anchor: Vector3 = previous_anchors.get(key,at)
						max_support_slip = maxf(max_support_slip,Vector2(at.x-anchor.x,at.z-anchor.z).length())
						anchors[key] = anchor
					previous_anchors = anchors
				else:
					previous_anchors.clear()
				for side in [0,1]:
					var contact := actor.get_foot_contact(side)
					if contact.get("locked", false) and contact.get("weight", 0.0) > .9:
						locks += 1
						var ankle: Vector3 = contact.solved_ankle
						var point: Vector3 = contact.surface_point
						var to_sole := float(contact.ankle_height) - float(contact.sole_offset)
						max_contact_height_error = maxf(max_contact_height_error, absf(ankle.y - to_sole - point.y))
		speeds[section[0]] = snappedf(peak, .001)
		if stage_no == 2:
			stop_mps = actor.get_planar_speed()
		stage_no += 1
	# Observed phase and speed are evidence, not a pass/fail for the art or sole mesh.
	var bound_motion := float(speeds["Gehen"]) > .8 and float(speeds["Laufen"]) > float(speeds["Gehen"]) and stop_mps < .05 and "brake" in observed and "turn_in_place" in observed and locks > 0 and sole_samples == 32
	if not bound_motion:
		failed = true
	results[label] = {"asset_sha256":FileAccess.get_sha256(glb), "bones":actor.get_character_skeleton().get_bone_count(),
		"peak_mps":speeds, "observed_phases":observed, "locked_walk_side_samples":locks, "max_locked_walk_ankle_height_proxy_error_m":max_contact_height_error if locks > 0 else null, "speed_at_end_of_braking_mps":stop_mps,
		"walk_skinned_sole_samples":sole_samples, "skin_errors":skin.errors, "max_walk_sole_penetration_m":max_sole_penetration if sole_samples > 0 else null,
		"max_locked_walk_sole_patch_slip_m":max_support_slip if sole_samples > 0 else null, "demonstrated_animation":String(gesture), "live_motion_bound":bound_motion}
	actor.free()
