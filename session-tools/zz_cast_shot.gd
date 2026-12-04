extends SceneTree
## Scratch viewer: one imported figure, chosen clips at chosen times, real renderer.
var model := ""
var out := ""
var raw := false
var asset := "shot"
var shots: Array = []
var _scene: Node3D
var _player: AnimationPlayer
var _camera: Camera3D
var _wait := 0
var _started := false
var _face_height := 1.55

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--model="): model = arg.trim_prefix("--model=")
		elif arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		elif arg.begins_with("--asset="): asset = arg.trim_prefix("--asset=")
		elif arg == "--raw": raw = true
		elif arg.begins_with("--shots="):
			for part: String in arg.trim_prefix("--shots=").split(","):
				var bits := part.split("@")
				shots.append({"clip": bits[0], "at": float(bits[1]), "yaw": float(bits[2]) if bits.size() > 2 else 0.0, "zoom": bits[3] if bits.size() > 3 else "body"})
	process_frame.connect(_step)

func _step() -> void:
	if not _started:
		_started = true
		DirAccess.make_dir_recursive_absolute(out)
		var environment := WorldEnvironment.new()
		environment.environment = Environment.new()
		environment.environment.background_mode = Environment.BG_COLOR
		environment.environment.background_color = Color(.62, .66, .70)
		environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.environment.ambient_light_color = Color(1, 1, 1)
		environment.environment.ambient_light_energy = .55
		root.add_child(environment)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-35, 150, 0)
		sun.light_energy = 1.1
		root.add_child(sun)
		var floor_mesh := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(8, 8)
		floor_mesh.mesh = plane
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(.45, .42, .38)
		floor_mesh.material_override = material
		root.add_child(floor_mesh)
		_scene = (load(model) as PackedScene).instantiate()
		root.add_child(_scene)
		_player = _scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var ground_library = load("res://scripts/visuals/meshy_motion_library.gd")
		ground_library.raw_ground = raw
		if not asset.is_empty():
			ground_library.ground_own(_player, _scene.find_children("*", "Skeleton3D", true, false)[0], asset)
		print("CLIPS ", _player.get_animation_list() if _player else [])
		var skeleton := _scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		print("BONES ", skeleton.get_bone_count(), " head y ", skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin.y)
		_face_height = skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin.y + 0.10
		_camera = Camera3D.new()
		_camera.fov = 30
		root.add_child(_camera)
		_camera.current = true
		return
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var shot: Dictionary = shots.pop_front()
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%s_%.1f_%d_%s.png" % [out, model.get_file().get_basename(), shot.clip, shot.at, int(shot.yaw), shot.zoom])
		return
	if shots.is_empty():
		quit(0)
		return
	var next: Dictionary = shots[0]
	if _player and not _player.has_animation(next.clip):
		var library = load("res://scripts/visuals/meshy_motion_library.gd")
		var skeleton: Skeleton3D = _player.get_parent().find_children("*", "Skeleton3D", true, false)[0]
		library.ensure(_player, skeleton, asset, next.clip)
	if _player and _player.has_animation(next.clip):
		_player.play(next.clip)
		_player.seek(float(next.at), true)
		_player.pause()
		if not OS.get_cmdline_user_args().has("--notwist"):
			load("res://scripts/visuals/forearm_twist.gd").attach(_player.get_parent().find_children("*", "Skeleton3D", true, false)[0])
	var yaw := deg_to_rad(float(next.yaw))
	var target := Vector3(0, 0.85, 0)
	var distance := 4.2
	if str(next.zoom) == "face":
		target = Vector3(0, _face_height, 0)
		distance = 1.1
	elif str(next.zoom) == "feet":
		target = Vector3(0, 0.07, 0)
		distance = 1.25
	elif str(next.zoom) == "hands":
		target = Vector3(0.0, _face_height * 0.50, 0)
		distance = 1.5
	if str(next.zoom) in ["handL", "handR"]:
		var sk: Skeleton3D = _scene.find_children("*", "Skeleton3D", true, false)[0]
		var side := "L" if str(next.zoom) == "handL" else "R"
		var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hand_" + side))
		var elbow := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Forearm_" + side))
		target = hand.origin + (hand.origin - elbow.origin).normalized() * 0.05
		var outward := 1.0 if hand.origin.x > 0.0 else -1.0
		_camera.position = target + Vector3(outward * 0.42 * cos(yaw), 0.10, 0.50 + 0.2 * sin(yaw))
		_camera.look_at(target)
		_wait = 3
		return
	_camera.position = target + Vector3(sin(yaw), 0.02 if str(next.zoom) == "feet" else 0.08, cos(yaw)) * distance
	_camera.look_at(target)
	_wait = 3
