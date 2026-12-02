extends SceneTree
## Trigger the same household interaction as touch/E. The only fixture
## placement puts the original player at the edge of the real household stool.
const World := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const DT := 1.0 / 60.0
var issues: Array[String] = []
var report := {}
var frames := ""
var reference := false
var contact_camera := false
var camera: Camera3D
var viewport: SubViewport

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--frames="):
			frames = a.trim_prefix("--frames=")
		if a == "--contact-camera":
			contact_camera = true
		if a == "--before":
			reference = true
	if not frames.is_empty():
		OS.set_environment("IMPERATHEN_VEGETATION_SAFE", "1")
		RenderingServer.render_loop_enabled = false
		root.disable_3d = true
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		issues.append(label)

func run() -> void:
	var model := Model.new()
	model.new_game("italia",true,true,false,true)
	var world := World.new()
	root.add_child(world)
	world.set_physics_process(false)
	world.setup(model.data)
	world.set_active(true)
	var figure: Node3D = world._figure
	figure._reload(0)
	figure._check_lod = 1000000.0
	var rig := figure.body.find_child("Skeleton3D", true, false) as Skeleton3D
	if not rig:
		rig = figure.body.find_children("*","Skeleton3D", true, false)[0]
	check(figure.active_model_path.ends_with("hero_meshy_italia_civil_0.glb") and rig.get_bone_count() == 35, "Originaler ziviler Spielerjunge")
	var room: Node3D = world.regional.get_node("baker_home/Interior")
	var seat_position := Vector3.INF
	for record: Dictionary in world.regional.get_node("HouseInteriors").manifest.baker_home:
		if record.prop == "stool_three":
			seat_position = room.to_global(record.transform * Vector3(0,0.455,0))
			break
	if not seat_position.is_finite():
		check(false, "Hocker des Elternhauses")
		finish(world)
		return
	await physics_frame
	await physics_frame
	var settled := false
	for offset: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT, Vector3(1,0,1).normalized(), Vector3(-1,0,1).normalized()]:
		var initial := seat_position + offset * 0.52 + Vector3.UP * 0.48
		var fit := PhysicsShapeQueryParameters3D.new()
		fit.shape = (world._player.get_child(0) as CollisionShape3D).shape
		fit.transform = Transform3D(Basis.IDENTITY, initial)
		fit.collision_mask = world._player.collision_mask
		fit.exclude = [world._player.get_rid()]
		if not world.get_world_3d().direct_space_state.intersect_shape(fit, 1).is_empty():
			continue
		world._player.global_position = initial
		world._figure.global_rotation.y = atan2(-offset.x, -offset.z)
		world._player.velocity = Vector3.ZERO
		for i in 18:
			await physics_frame
			world._move_player(DT)
		if world._player.is_on_floor():
			settled = true
			break
	check(settled, "Kollisionskapsel vor dem Hocker geerdet")
	var start: Vector3 = world._player.global_position
	var pelvis := rig.find_bone("Pelvis")
	var left := rig.find_bone("Foot_L")
	var right := rig.find_bone("Foot_R")
	var feet_before := [rig.to_global(rig.get_bone_global_pose(left).origin),rig.to_global(rig.get_bone_global_pose(right).origin)]
	var before := rig.to_global(rig.get_bone_global_pose(pelvis).origin)
	var saved := JSON.stringify(model.data)
	if not frames.is_empty():
		viewport = SubViewport.new()
		viewport.size = Vector2i(640, 360)
		viewport.world_3d = world.get_world_3d()
		root.add_child(viewport)
		camera = Camera3D.new()
		viewport.add_child(camera)
		camera.fov = 54
		var outward := (start - seat_position).slide(Vector3.UP).normalized()
		camera.global_position = seat_position + outward.rotated(Vector3.UP, deg_to_rad(-80.0)) * 1.65 + Vector3.UP * 0.60
		camera.look_at(seat_position + Vector3.UP * 0.25 + outward * 0.16, Vector3.UP)
		if contact_camera:
			camera.fov = 70
			camera.global_position = seat_position + outward.rotated(Vector3.UP, deg_to_rad(-89.0)) * 1.18 + Vector3.UP * 0.77
			camera.look_at(seat_position + Vector3.UP * 0.18 + outward * 0.25, Vector3.UP)
		report["camera"] = {"position":str(camera.global_position),"fov":camera.fov,"physics_hz":60,"ticks_per_frame":4}
		camera.current = true
		world.set_presentation_time(14)
	if not reference:
		var near: Node3D = world.get("_seat").nearest(world._player)
		world._update_context_hint()
		report["entry_state"] = {"mode":world._mode,"floor":world._player.is_on_floor(),"can_sit":world.call("_can_sit"),"speed":figure.speed,"seat_count":get_nodes_in_group("valdora_seats").size(),"nearest":str(near.get_path()) if near else "", "hint":world._hint.text}
	world.perform_interaction()
	var min_height := before.y
	var support_drift := 0.0
	var visited: Array[String] = []
	for i in 120:
		await physics_frame
		world._move_player(DT)
		world._animate_figure()
		var point := rig.to_global(rig.get_bone_global_pose(pelvis).origin)
		min_height = minf(min_height, point.y)
		if not reference:
			var current: String = world.get("_seat").state
			if current not in visited:
				visited.append(current)
			if current in ["sit", "seated"]:
				for foot: int in [left, right]:
					var sole_at: Vector3 = rig.to_global(rig.get_bone_global_pose(foot).origin)
					support_drift = maxf(support_drift, sole_at.distance_to(feet_before[0 if foot == left else 1]))
		if not frames.is_empty() and i % 4 == 0:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			RenderingServer.force_draw(false)
			viewport.get_texture().get_image().save_png(frames.path_join("seat_%03d.png" % i))
		if i == 62:
			report["pelvis_relative_to_seat"] = str(point - seat_position)
			var contact := seat_skin(figure.body, rig, seat_position)
			report["seat_skin"] = contact
			if not reference:
				check(contact.samples > 6 and absf(float(contact.get("p01_m", 999))) <= 0.018, "Belastete Hautpunkte tragen auf der Sitzfläche")
			if not reference:
				check(world.get("_seat").state == "seated", "Sitz konnte vollständig erreicht werden")
				check(float(contact.get("whole_min_m", -999)) >= -0.02 and absf(float(contact.get("whole_p01_m", 999))) <= 0.018, "Auch am Rand trägt das Originalgewand auf dem Holz")
				var outward := (start - seat_position).slide(Vector3.UP).normalized()
				for side in ["L","R"]:
					var hip := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Thigh_" + side)).origin)
					var knee := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Shin_" + side)).origin)
					var ankle := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Foot_" + side)).origin)
					var angle := rad_to_deg((hip-knee).angle_to(ankle-knee))
					report["knee_" + side] = {"angle_deg":angle,"past_stool_edge_m":(knee-seat_position).dot(outward)-0.165}
					check(angle >= 85.0 and angle <= 130.0 and (knee-seat_position).dot(outward) > 0.28, "Gebeugtes Knie vor der Sitzkante " + side)
				var heading: Vector3 = -figure.global_transform.basis.z
				check(heading.dot((start - seat_position).slide(Vector3.UP).normalized()) > 0.98, "Blick aus dem Hocker zur Standposition")
		if i == 69:
			world.perform_interaction()
	if not reference:
		check(world.get("_seat").state.is_empty() and figure.is_processing(), "Wieder aufgestanden und Gehsteuerung aktiv")
		check("sit" in visited and "seated" in visited and "rise" in visited, "Vollständiger Bewegungsablauf")
		check(before.y - min_height > 0.14, "Originalbecken sinkt im Sitz ab")
		check(support_drift < 0.035, "Standfüße bleiben beim Absenken und Aufrichten verankert")
		check(start.distance_to(world._player.global_position) < 0.025, "Kollisionskörper bleibt vor dem Hocker")
		# From a different distance the ordinary collision body walks the
		# short approach, turns, then plants its feet at the seated stance.
		var outward := (start - seat_position).slide(Vector3.UP).normalized()
		world._player.global_position += outward * 0.075
		world._figure.global_rotation.y += PI
		world.perform_interaction()
		check(world._seat.state == "approach", "Weiterer Einstieg benutzt den Gehcontroller")
		var approached := false
		for i in 235:
			await physics_frame
			world._move_player(DT)
			world._animate_figure()
			if world._seat.state == "seated":
				approached = true
				break
		check(approached, "Weiterer Einstieg endet gedreht und sitzend")
		report["approached"] = approached
		world.perform_interaction()
		for i in 40:
			await physics_frame
			world._move_player(DT)
		var water := model.data.duplicate(true)
		water.village.childhood.screenplay.i01_water = "jug"
		world.i01_props.sync_state(water, figure)
		check(world.i01_props.jug_in_hand() and not world._can_sit(), "Getragener I-01-Familienkrug schließt Sitzen aus")
		world.i01_props.sync_state(model.data, figure)
		var errand := model.data.duplicate(true)
		errand.village.childhood.carried.append("stall_water")
		world.i03_props.sync_state(errand, figure)
		check(world.i03_props.jug_in_hand() and not world._can_sit(), "Getragener I-03-Marktkrug schließt Sitzen aus")
		world.i03_props.sync_state(model.data, figure)
		world.perform_interaction()
		for i in 14:
			await physics_frame
			world._move_player(DT)
		world.set_mode("map")
		check(world.get("_seat").state.is_empty() and figure.is_processing(), "Abbruch beim Kartenwechsel gibt das Rig frei")
	check(JSON.stringify(model.data) == saved, "Sitzen erzeugt keinen Missions- oder Speichervorgang")
	report.merge({"model":figure.active_model_path, "joints":rig.get_bone_count(),"seat":str(seat_position),"entry":str(before),"root":str(start),"pelvis_drop_m":before.y-min_height,"max_foot_displacement_m":support_drift, "states":visited})
	finish(world)

# Independently deform the original skin just once at full seat contact.
# Include pelvis and proximal-thigh weights inside the actual stool top.
func seat_skin(body: Node3D, rig: Skeleton3D, top: Vector3) -> Dictionary:
	var heights: Array[float] = []
	var outer: Array[float] = []
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null or mesh.skin == null or mesh.get_node_or_null(mesh.skeleton) != rig:
			continue
		var transforms: Array[Transform3D] = []
		var relevant: Array[bool] = []
		for i: int in mesh.skin.get_bind_count():
			var name := mesh.skin.get_bind_name(i)
			var bone := rig.find_bone(name) if not name.is_empty() else mesh.skin.get_bind_bone(i)
			if bone < 0:
				continue
			transforms.append(rig.global_transform * rig.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(i))
			relevant.append(rig.get_bone_name(bone) in ["Pelvis", "Thigh_L", "Thigh_R"])
		if transforms.size() != mesh.skin.get_bind_count():
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if verts.is_empty() or not arrays[Mesh.ARRAY_BONES] is PackedInt32Array:
				continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per_vertex := roundi(float(bones.size()) / verts.size())
			for v: int in verts.size():
				var amount := 0.0
				var position := Vector3.ZERO
				var total := 0.0
				for slot: int in per_vertex:
					var index := v * per_vertex + slot
					var joint := bones[index]
					total += weights[index]
					position += (transforms[joint] * verts[v]) * weights[index]
					if relevant[joint]:
						amount += weights[index]
				if total < 0.0001:
					continue
				position /= total
				var delta := position - top
				if amount / total > 0.65 and delta.y < 0.18:
					var radius := Vector2(delta.x, delta.z).length()
					if radius < 0.125:
						heights.append(delta.y)
					# The original stool has a 20-sided top, radius 0.165 m.
					if radius < 0.165 * cos(PI / 20.0):
						outer.append(delta.y)
	heights.sort()
	outer.sort()
	if heights.is_empty():
		return {"samples":0}
	return {"samples":heights.size(),"whole_samples":outer.size(),"whole_min_m":outer[0],"whole_p01_m":outer[floori(0.01 * outer.size())],"min_m":heights[0],"p01_m":heights[floori(0.01 * heights.size())],"p10_m":heights[floori(0.1 * heights.size())]}

func finish(world: Node3D) -> void:
	print("VALDORA_SEAT_RESULT ", JSON.stringify(report), " failures=", issues.size())
	for issue: String in issues:
		printerr(issue)
	world.free()
	quit(0 if issues.is_empty() else 1)
