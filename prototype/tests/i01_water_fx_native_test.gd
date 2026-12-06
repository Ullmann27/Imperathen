extends SceneTree
## Isolated presentation regression on the production I-01 props and real GLBs.
## No character rig, mission booking, save system or full village is instantiated.
const Props = preload("res://scripts/world/village/i01_props.gd")
const Water = preload("res://scripts/world/village/i01_water_motion.gd")
const I01 = preload("res://scripts/story/i01_three_cups.gd")
const STEP := 1.0 / 60.0

class RegionFixture extends Node3D:
	var water_well: Node3D
class WorldFixture extends Node3D:
	var regional: Node3D

var checks: int = 0
var failures: Array[String] = []
var outcomes: Array[Dictionary] = []
var max_stream_error_m: float = 0.0
var well_flow_samples: int = 0
var cup_flow_samples: Dictionary = {}
var vessel_clearances: Dictionary = {}
var max_well_ripple_m: float = 0.0
var max_cup_ripple_m: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("I01_NATIVE_FX_FAIL: " + label)

func _stream_check(props: Node3D, from: Vector3, to: Vector3) -> void:
	var first: MeshInstance3D
	var last: MeshInstance3D
	for item: MeshInstance3D in props._water_motion.stream:
		if item.visible:
			if first == null:
				first = item
			last = item
	_check(first != null and last != null, "Active splash has stream meshes")
	if first == null or last == null:
		return
	var err := maxf(first.to_global(Vector3(0,-.5,0)).distance_to(from), last.to_global(Vector3(0,.5,0)).distance_to(to))
	max_stream_error_m = maxf(max_stream_error_m,err)
	_check(err < .001,"Stream meets both original prop anchors")

## Measure the real imported mouth vertices, including the offset player cup.
func _mouth_clearance(prop: Node3D, mouth: Vector3) -> float:
	var minimum := INF
	for mesh: MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh == null or mesh.name == "Water":
			continue
		for vertex: Vector3 in mesh.mesh.get_faces():
			var local := prop.to_local(mesh.to_global(vertex))
			if absf(local.y-mouth.y)<.008:
				minimum = minf(minimum,Vector2(local.x-mouth.x,local.z-mouth.z).length())
	return minimum

## The cup GLBs keep their authored geometry; the props scale their mesh parts
## (i01_props.gd CUP_SCALE). Measure the rim in the mesh's own, authored space
## around the authored mouth, then express the clearance in world metres.
func _cup_mouth_clearance(cup: Node3D, authored_mouth: Vector3) -> Dictionary:
	var minimum := INF
	var horizontal := 1.0
	for mesh: MeshInstance3D in cup.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh == null or mesh.name == "Water":
			continue
		horizontal = mesh.global_basis.x.length()
		for vertex: Vector3 in mesh.mesh.get_faces():
			if absf(vertex.y-authored_mouth.y)<.008:
				minimum = minf(minimum,Vector2(vertex.x-authored_mouth.x,vertex.z-authored_mouth.z).length())
	return {"authored":minimum,"metres":minimum*horizontal}

## A point of the cup root expressed in the cup mesh's authored space.
func _cup_authored(cup: Node3D, point: Vector3) -> Vector3:
	for mesh: MeshInstance3D in cup.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh != null and mesh.name != "Water":
			var mesh_in_cup: Transform3D = cup.global_transform.affine_inverse() * mesh.global_transform
			return mesh_in_cup.affine_inverse() * point
	return Vector3.INF

func _no_fx(props: Node3D) -> bool:
	var s: Node3D = props._water_motion.splash
	if s.active() or s.droplets.visible:
		return false
	for item: MeshInstance3D in props._water_motion.stream:
		if item.visible:
			return false
	return true

func _run() -> void:
	var world := WorldFixture.new()
	root.add_child(world)
	var region := RegionFixture.new()
	world.add_child(region)
	world.regional = region
	var original := load("res://assets/architecture/village_well.glb") as PackedScene
	_check(original != null,"Original well is imported")
	if original == null:
		world.free()
		quit(1)
		return
	var well := original.instantiate() as Node3D
	region.add_child(well)
	well.position = Vector3(12,0,-9)
	well.rotation.y = .73
	region.water_well = well
	var props := Props.new()
	world.add_child(props)
	props.set_world_active(false)
	props._build()
	props.set_process(false)
	props.jug_action_finished.connect(func(action: String, completed: bool) -> void:
		outcomes.append({"action":action,"completed":completed}))
	var s: Node3D = props._water_motion.splash
	_check(is_instance_valid(s),"Production props created splash")
	_check(not s.can_process() and is_zero_approx(s.droplets.speed_scale),"Inactive initial world freezes a newly created effect")
	for owner: String in I01.CUPS:
		var cup: Node3D = props.cup_node(owner)
		_check(is_instance_valid(cup) and cup.scene_file_path.ends_with("cup_"+owner+".glb"),"Original cup scene "+owner)
	_check(props.jug_node().scene_file_path.ends_with("water_pitcher.glb"),"Original jug scene")
	vessel_clearances["jug"] = _mouth_clearance(props.jug_node(),Props.JUG_MOUTH)
	_check(is_finite(vessel_clearances["jug"]) and vessel_clearances["jug"]>.04,"Real jug opening has measurable clearance")
	for owner: String in I01.CUPS:
		var opening := _cup_mouth_clearance(props.cup_node(owner),Vector3(.033 if owner=="player" else 0,.147,0))
		vessel_clearances[owner] = opening.metres
		_check(is_finite(opening.authored) and opening.authored>.072,"Real cup opening has measurable clearance: "+owner)
		max_cup_ripple_m[owner] = 0.0
	var droplet_material: StandardMaterial3D = s.droplets.mesh.material
	var droplet_texture: Texture2D = droplet_material.albedo_texture
	_check(droplet_texture != null,"Droplet billboard uses a shape mask instead of an opaque rectangle")
	if droplet_texture != null:
		var image := droplet_texture.get_image()
		_check(image != null and not image.is_empty(),"Droplet alpha mask is readable")
		if image != null and not image.is_empty():
			var center := Vector2i(image.get_width()/2,image.get_height()/2)
			_check(image.get_pixel(0,0).a < .01 and image.get_pixel(image.get_width()-1,0).a < .01 and image.get_pixel(0,image.get_height()-1).a < .01 and image.get_pixel(image.get_width()-1,image.get_height()-1).a < .01,"All four billboard corners are transparent")
			_check(image.get_pixelv(center).a>.95,"Droplet centre is visible")
	props.set_world_active(true)
	_check(s.can_process() and is_equal_approx(s.droplets.speed_scale,1.0),"World activation enables native FX")
	props._jug_action = "i01_well"
	props._jug_duration = Props.WELL_DURATION
	props._well_started = true
	props._well_ready = true
	props._jug_clock = 7.9
	for frame: int in 108:
		props._jug_clock = 7.9 + frame*STEP
		props._sample_water_action()
		await process_frame
		if s.droplets.emitting:
			well_flow_samples += 1
			max_well_ripple_m = maxf(max_well_ripple_m,s.ring.scale.x)
			_check(s.ring.scale.x <= float(vessel_clearances["jug"])-.003,"Jug ripple stays inside the measured mouth")
			var entry: Dictionary = props._water_motion.parts[0]
			var bucket: Node3D = entry.node
			var offset: Transform3D = entry.offset
			var pose: Transform3D = bucket.global_transform*offset.affine_inverse()
			_stream_check(props,pose*Water.BUCKET_LIP,props.jug_node().to_global(Props.JUG_MOUTH))
			if well_flow_samples == 12:
				var before: float = props._jug_clock
				var ripple: float = s._ring_clock
				var transform_before: Transform3D = s.ring.transform
				var jug_before: Transform3D = props.jug_node().global_transform
				props.set_world_active(false)
				_check(not s.can_process() and is_zero_approx(s.droplets.speed_scale),"Well pause freezes clocks")
				for pause_frame: int in 12:
					props._process(STEP)
					await process_frame
				_check(is_equal_approx(props._jug_clock,before),"Paused well timeline unchanged")
				_check(is_equal_approx(s._ring_clock,ripple) and s.ring.transform.is_equal_approx(transform_before),"Paused native ripple transform unchanged")
				_check(props.jug_node().global_transform.is_equal_approx(jug_before),"Paused original jug transform unchanged")
				props.set_world_active(true)
				await process_frame
				await process_frame
				_check(s.can_process() and is_equal_approx(s.droplets.speed_scale,1.0),"Well resume restores native clocks")
				_check(not is_equal_approx(s._ring_clock,ripple),"Resumed ripple advances")
	_check(well_flow_samples >= 10,"Actual well timeline has sustained flow")
	props.cancel_water_presentation()
	_check(_no_fx(props) and not props.jug_animating(),"Cancelling well restores original assembly and clears FX")
	_check(outcomes == [{"action":"i01_well","completed":false}],"Well cancellation exactly once")
	# Set the three original cups on their production table slots.
	for owner: String in I01.CUPS:
		props._place(props.cup_node(owner),Props.world_point(Props.TABLE_SLOTS[owner]),Basis.IDENTITY)
		cup_flow_samples[owner] = 0
		# A Roman beaker in a child's hand: about 7-11 cm across its bowl and
		# 8-10 cm tall, not the authored 21 x 15 cm flowerpot.
		var box := AABB()
		var first := true
		for mesh: MeshInstance3D in props.cup_node(owner).find_children("*","MeshInstance3D",true,false):
			if mesh.mesh != null and mesh.name != "Water":
				var part: AABB = mesh.global_transform * mesh.get_aabb()
				box = part if first else box.merge(part)
				first = false
		print("I01_NATIVE_FX_CUP_SIZE %s bowl_m=%.4f height_m=%.4f" % [owner,box.size.z,box.size.y])
		_check(box.size.z >= .07 and box.size.z <= .11 and box.size.y >= .08 and box.size.y <= .10,"Family cup has a real beaker size: "+owner)
	props.set_world_active(false)
	props._jug_action = "i01_pour"
	props._jug_duration = Props.POUR_DURATION
	props._jug_clock = 0.0
	props.begin_film_pour()
	_check(s.can_process() and is_equal_approx(s.droplets.speed_scale,1.0),"Film owns the FX clock while gameplay inactive")
	for owner: String in I01.CUPS:
		var index: int = I01.CUPS.find(owner)
		for sample: int in 60:
			var seconds: float = Props.POUR_START + index*Props.POUR_CUP_SPAN + float(sample)/60.0*Props.POUR_CUP_SPAN
			props.sample_film_pour(seconds)
			await process_frame
			if s.droplets.emitting:
				cup_flow_samples[owner] += 1
				max_cup_ripple_m[owner] = maxf(max_cup_ripple_m[owner],s.ring.scale.x)
				_check(s.ring.scale.x <= float(vessel_clearances[owner])-.003,"Cup ripple stays inside the measured mouth: "+owner)
				_stream_check(props,props.jug_node().to_global(Props.JUG_POUR_LIP),props._cup_mouth(owner))
		_check(cup_flow_samples[owner]>=10,"Sustained original cup pour: "+owner)
		_check(props._water[owner].visible and is_equal_approx(_cup_authored(props.cup_node(owner),props._water[owner].position).y,.118),"Cup fills to calibrated surface: "+owner)
	props.settle_film_pour()
	_check(_no_fx(props),"Film completion clears effects")
	_check(not s.can_process() and is_zero_approx(s.droplets.speed_scale),"Film completion restores inactive world clock")
	_check(outcomes == [{"action":"i01_well","completed":false},{"action":"i01_pour","completed":true}],"Film completion exactly once")
	props.set_world_active(true)
	props._jug_action = "i01_well"
	props._jug_duration = Props.WELL_DURATION
	props._jug_clock = 8.6
	props._well_started = true
	props._well_ready = true
	props._sample_water_action()
	_check(s.active(),"Reentry starts actual water FX")
	props.cancel_water_presentation()
	_check(_no_fx(props),"Reentry cancellation clears FX")
	world.free()
	print("I01_NATIVE_FX_RESULT "+JSON.stringify({"checks":checks,"failures":failures,"well_flow_samples":well_flow_samples,"cup_flow_samples":cup_flow_samples,"max_stream_error_m":max_stream_error_m,"vessel_clearances_m":vessel_clearances,"max_well_ripple_m":max_well_ripple_m,"max_cup_ripple_m":max_cup_ripple_m,"scope":"original props; isolated presentation fixture; no character"}))
	if failures.is_empty():
		print("I01_NATIVE_FX_PASS")
	quit(0 if failures.is_empty() else 1)
