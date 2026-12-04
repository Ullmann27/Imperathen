extends SceneTree
var path := ""; var out := ""; var views := []; var _wait := 0; var _cam: Camera3D; var _started := false; var h := 1.7; var lo := 0.0; var hands := []; var hand_shots := 0
func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--glb="): path = a.trim_prefix("--glb=")
		elif a.begins_with("--out="): out = a.trim_prefix("--out=")
	process_frame.connect(_step)
func _step() -> void:
	if not _started:
		_started = true
		var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(.62,.66,.70); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(1,1,1); env.environment.ambient_light_energy = .8; root.add_child(env)
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35,150,0); sun.light_energy = .8; root.add_child(sun)
		var doc := GLTFDocument.new(); var state := GLTFState.new()
		doc.append_from_file(path, state)
		var scene: Node3D = doc.generate_scene(state); root.add_child(scene)
		var box := AABB(); var first := true
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = m.global_transform * m.get_aabb()
			box = b if first else box.merge(b); first = false
		h = box.size.y; lo = box.position.y
		var c := box.get_center()
		scene.position -= Vector3(c.x, lo, c.z)
		_cam = Camera3D.new(); _cam.fov = 30; root.add_child(_cam); _cam.current = true
		views = [["front", 0.5, 2.4, 0.0]]
		# Fingertips: the outermost points of a figure standing with its arms spread.
		var tips := [Vector3(-INF, 0, 0), Vector3(INF, 0, 0)]
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			for surface in m.mesh.get_surface_count():
				for v: Vector3 in m.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					var p: Vector3 = m.global_transform * v
					if p.x > tips[0].x: tips[0] = p
					if p.x < tips[1].x: tips[1] = p
		hands = tips
		return
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var v: Array = views.pop_front()
			root.get_viewport().get_texture().get_image().save_png(out + "_" + str(v[0]) + ".png")
		return
	if views.is_empty():
		if hand_shots >= 4:
			quit(0); return
		var tip: Vector3 = hands[hand_shots / 2]
		var inward := -signf(tip.x)
		var t2 := tip + Vector3(inward * 0.07, 0.02, 0)
		var top := hand_shots % 2 == 0
		_cam.position = t2 + (Vector3(0, 0.45, 0.02) if top else Vector3(-inward * 0.05, -0.05, 0.45))
		_cam.look_at(t2, Vector3(0, 0, -1) if top else Vector3.UP)
		views = [["hand%d_%s" % [hand_shots / 2, "top" if top else "front"], 0, 0, 0]]
		hand_shots += 1
		_wait = 3
		return
	var n: Array = views[0]
	if str(n[0]).begins_with("hand"):
		return
	var t := Vector3(0, h * float(n[1]), 0); var yaw := deg_to_rad(float(n[3]))
	_cam.position = t + Vector3(sin(yaw), 0.05, cos(yaw)) * h * float(n[2]); _cam.look_at(t); _wait = 3
