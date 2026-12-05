extends SceneTree
## Opening and closing of both hands on the civil youth and on the unchanged
## armoured youth, on the near detail levels. HandPose measures the closing
## sense on the bound model; this test measures the skinned finger skin itself
## in each hand's own space: flat open, hanging loose, closed.
##
## Headless measurement; with --frames-dir the same poses are drawn by the
## real renderer for a visual check (no device or emulator evidence).
const HandPose = preload("res://scripts/visuals/hand_pose.gd")
const MODELS := [
	{"path": "res://assets/characters/hero_meshy_italia_civil_0.glb", "bend": {"L": -1.0, "R": -1.0}, "mirrored": true},
	{"path": "res://assets/characters/hero_meshy_italia_civil_1.glb", "bend": {"L": -1.0, "R": -1.0}, "mirrored": true},
	{"path": "res://assets/characters/hero_meshy_italia_0.glb", "bend": {"L": -1.0, "R": 1.0}, "mirrored": false},
	{"path": "res://assets/characters/hero_meshy_italia_1.glb", "bend": {"L": -1.0, "R": 1.0}, "mirrored": false},
]
const CLOSURES := [-1.0, 0.0, 1.0]
## Least way the finger skin's middle travels toward the palm side from flat
## open to closed, and the most the two hands of a mirrored pair may differ.
const MIN_TRAVEL_M := 0.02
const MAX_PAIR_DIFFERENCE_M := 0.004

var checks := 0
var failures: Array[String] = []
var output := ""
var frames_dir := ""
var rows: Array = []
var _queue: Array = []
var _wait := 0
var _camera: Camera3D
var _shown: Node3D
var _measured := false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		elif arg.begins_with("--frames-dir="):
			frames_dir = arg.trim_prefix("--frames-dir=")
	# Bone poses are only solved for a skeleton inside the running tree.
	process_frame.connect(_step)


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _load(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	for player: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		player.stop()
	return scene


## Skin whose strongest joint is this hand's finger joint: [[bone, bind-space point, weight], ...] per vertex.
func _finger_skin(scene: Node3D, skeleton: Skeleton3D, side: String) -> Array:
	var skin: Array = []
	for found: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var instance := found as MeshInstance3D
		var mesh := instance.mesh as ArrayMesh
		if mesh == null or instance.skin == null:
			continue
		var bones_of := PackedInt32Array()
		var binds: Array = []
		var wanted := -1
		for index in instance.skin.get_bind_count():
			var bone := skeleton.find_bone(instance.skin.get_bind_name(index))
			bones_of.append(bone)
			binds.append(instance.skin.get_bind_pose(index))
			if instance.skin.get_bind_name(index) == "FingerCurl_" + side:
				wanted = index
		if wanted < 0:
			continue
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null or vertices.is_empty():
				continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / vertices.size()
			for vertex in vertices.size():
				var strongest := 0
				for slot in per:
					if weights[vertex * per + slot] > weights[vertex * per + strongest]:
						strongest = slot
				if bones[vertex * per + strongest] != wanted:
					continue
				var mix: Array = []
				for slot in per:
					var weight := weights[vertex * per + slot]
					if weight > 0.0 and bones_of[bones[vertex * per + slot]] >= 0:
						mix.append([bones_of[bones[vertex * per + slot]], (binds[bones[vertex * per + slot]] as Transform3D) * vertices[vertex], weight])
				skin.append(mix)
	return skin


## Middle of the finger skin in the hand joint's own space, in the current pose.
func _middle(skeleton: Skeleton3D, skin: Array, side: String) -> Vector3:
	skeleton.force_update_all_bone_transforms()
	var to_hand := skeleton.get_bone_global_pose(skeleton.find_bone("Hand_" + side)).affine_inverse()
	var sum := Vector3.ZERO
	for mix: Array in skin:
		var point := Vector3.ZERO
		var total := 0.0
		for part: Array in mix:
			point += (skeleton.get_bone_global_pose(int(part[0])) * (part[1] as Vector3)) * float(part[2])
			total += float(part[2])
		sum += to_hand * (point / maxf(total, 0.0001))
	return sum / maxf(float(skin.size()), 1.0)


func _measure(model: Dictionary) -> void:
	var path: String = model.path
	var name := path.get_file()
	var scene := _load(path)
	_check(scene != null, "%s is installed" % name)
	if scene == null:
		return
	var hands := HandPose.new()
	hands.bind(scene, path)
	_check(hands.jointed(), "%s closes its hands on finger joints" % name)
	var skeleton: Skeleton3D = hands._skeleton
	if not is_instance_valid(skeleton):
		return
	var travel := {}
	for side: String in ["L", "R"]:
		var skin := _finger_skin(scene, skeleton, side)
		_check(skin.size() >= 8, "%s %s: finger skin is bound to FingerCurl_%s (%d vertices)" % [name, side, side, skin.size()])
		_check(is_equal_approx(hands.bend(side), float(model.bend[side])), "%s %s: closing sense %+.0f as documented for this model (measured %+.0f)" % [name, side, float(model.bend[side]), hands.bend(side)])
		var inward: Array = []
		var middles: Array = []
		for closure: float in CLOSURES:
			hands.held = Vector2(-1.0, -1.0)
			hands.spans = Vector2.ZERO
			hands.set_sides(closure, closure)
			var middle := _middle(skeleton, skin, side)
			middles.append(middle)
			# Palm side of this hand: where its modelled fingers lie.
			inward.append(middle.z * hands.bend(side))
		travel[side] = float(inward[2]) - float(inward[0])
		_check(float(inward[0]) < float(inward[1]) and float(inward[1]) < float(inward[2]), "%s %s: the finger skin moves toward the palm side from flat open over loose to closed (%.1f, %.1f, %.1f mm)" % [name, side, float(inward[0]) * 1000.0, float(inward[1]) * 1000.0, float(inward[2]) * 1000.0])
		_check(float(travel[side]) >= MIN_TRAVEL_M, "%s %s: closing moves the finger skin's middle at least %.0f mm toward the palm side (%.1f mm)" % [name, side, MIN_TRAVEL_M * 1000.0, float(travel[side]) * 1000.0])
		var sideways := absf((middles[2] as Vector3).x - (middles[0] as Vector3).x)
		_check(sideways <= 0.004, "%s %s: the fingers close without swinging sideways (%.1f mm across the hand)" % [name, side, sideways * 1000.0])
		rows.append({"model": name, "side": side, "vertices": skin.size(), "bend": hands.bend(side), "inward_mm": inward.map(func(value: float) -> float: return snappedf(value * 1000.0, 0.1)), "travel_mm": snappedf(float(travel[side]) * 1000.0, 0.1)})
	if bool(model.mirrored):
		_check(absf(float(travel.L) - float(travel.R)) <= MAX_PAIR_DIFFERENCE_M, "%s: the mirrored right hand closes as far as the left (L %.1f mm, R %.1f mm)" % [name, float(travel.L) * 1000.0, float(travel.R) * 1000.0])
	hands.set_sides(0.0, 0.0)
	root.remove_child(scene)
	scene.free()


func _stage() -> void:
	DirAccess.make_dir_recursive_absolute(frames_dir)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(.45, .55, .7)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(.8, .8, .8)
	environment.environment.ambient_light_energy = .7
	root.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	root.add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = 30
	root.add_child(_camera)
	_camera.current = true
	for model: Dictionary in MODELS:
		for side: String in ["L", "R"]:
			var x := 0.25 if side == "L" else -0.25
			for view: Array in [["out", Vector3(signf(x) * 0.5, 0.05, 0.15)], ["front", Vector3(0, 0.05, 0.5)], ["in", Vector3(-signf(x) * 0.5, 0.05, 0.15)]]:
				for closure: float in CLOSURES:
					_queue.append({"path": model.path, "side": side, "view": view[0], "offset": view[1], "at": Vector3(x, 0.70, 0.04), "closure": closure})


func _step() -> void:
	if not _measured:
		_measured = true
		for model: Dictionary in MODELS:
			_measure(model)
		if frames_dir.is_empty():
			_finish()
			return
		_stage()
		return
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var shot: Dictionary = _queue.pop_front()
			var label := "open" if float(shot.closure) < 0.0 else ("loose" if float(shot.closure) == 0.0 else "closed")
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s_%s.png" % [frames_dir, String(shot.path).get_file().get_basename(), shot.side, shot.view, label])
		return
	if _queue.is_empty():
		_finish()
		return
	var next: Dictionary = _queue[0]
	if not is_instance_valid(_shown) or String(_shown.get_meta("path", "")) != String(next.path):
		if is_instance_valid(_shown):
			_shown.queue_free()
		_shown = _load(next.path)
		if _shown == null:
			_queue.pop_front()
			return
		_shown.set_meta("path", next.path)
		var bound := HandPose.new()
		bound.bind(_shown, next.path)
		_shown.set_meta("hands", bound)
	var hands: RefCounted = _shown.get_meta("hands")
	hands.set_sides(float(next.closure), float(next.closure))
	_camera.position = Vector3(next.at) + Vector3(next.offset)
	_camera.look_at(Vector3(next.at))
	_wait = 3


func _finish() -> void:
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema": "imperathen.hand-pose-closure/v1", "android_device_test": false, "graphical": not frames_dir.is_empty(), "checks": checks, "failures": failures, "hands": rows}, " ") + "\n")
		file.close()
	print("HAND_POSE_CLOSURE_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("HAND_POSE_CLOSURE_PASS" if failures.is_empty() else "HAND_POSE_CLOSURE_FAIL")
	quit(0 if failures.is_empty() else 1)
