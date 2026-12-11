extends SceneTree
## A resident carries the basket by its handle, not next to it.
##
## Measured on the approved figure and the real basket, in the nearest detail
## level and after the change to the next one: the fingers are closed to a
## hook; the handle lies inside it, between knuckles and fingertips, with
## finger skin under it; the handle's surface touches the hand; it enters the
## skin by no more than MAX_IN_SKIN_M and stands clear of the four fingers by
## no more than MAX_GAP_M. The handle is read from the basket's own surface,
## the hand from the figure's own triangles in the pose it is shown in.
##
## resident_activity_test keeps checking that the basket stays with its
## bearer; this one checks the grip. Needs the private figure: without it
## the test fails, it does not pass.

const Person := preload("res://scripts/visuals/village_person.gd")
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
const Hook := preload("res://scripts/visuals/handle_hook.gd")

const MIN_FINGER_BEND_DEG := 100.0
const TOUCH_M := 0.002
const MAX_IN_SKIN_M := 0.002
const MAX_GAP_M := 0.002
## Skin counts as lying around the handle within this distance of its line.
const AROUND_M := 0.02
const MIN_AROUND_DEG := 180.0
const MAX_MOVED_ON_DETAIL_CHANGE_M := 0.003
## Half the width of the four fingers on the handle.
const FINGERS_HALF_M := 0.03

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)


func _measure(actor: Node3D, level: String) -> Vector3:
	var skeleton: Skeleton3D = actor._motion.skeleton
	var prop: Node3D = actor._resident_prop
	var size := skeleton.global_basis.get_scale().y
	var to_skeleton := skeleton.global_transform.affine_inverse()
	var triangles := Hook.hand_triangles(actor.body, skeleton, "L")
	var handle: Dictionary = Hook.handle(prop, "basket", Person.BASKET_HANDLE_FROM_M, Person.BASKET_HANDLE_HALF_M)
	var radius := float(handle.radius) * Person.BASKET_SIZE / size
	var middle := to_skeleton * (prop.global_transform * Vector3(handle.middle))
	var bends := 0.0
	var chain: Array[Vector3] = []
	for joint in [1, 2, 3]:
		var bone := skeleton.find_bone("LeftHandMiddle%d" % joint)
		bends += rad_to_deg((skeleton.get_bone_rest(bone).basis.get_rotation_quaternion().inverse() * skeleton.get_bone_pose_rotation(bone)).normalized().get_angle())
		chain.append(skeleton.get_bone_global_pose(bone).origin)
	chain.append(skeleton.get_bone_global_pose(skeleton.find_bone("LeftHand_End")).origin if skeleton.find_bone("LeftHand_End") >= 0 else chain[2] * 2.0 - chain[1])
	_check(bends >= MIN_FINGER_BEND_DEG, "%s: the fingers are closed to a hook (%.0f degrees over the middle finger's joints)" % [level, bends])
	var back := chain[3].z - chain[0].z
	var along := (middle.z - chain[0].z) / back if absf(back) > 0.001 else -1.0
	_check(along > 0.0 and along < 1.0 and middle.y > chain[1].y and middle.y < chain[0].y + 0.02,
		"%s: the handle lies inside the hook, between knuckles and fingertips (%.0f %% of the way, %.0f mm above the middle joint)" % [level, along * 100.0, (middle.y - chain[1].y) * size * 1000.0])
	# Skin around the handle's line under the hand, and how close it comes.
	var sectors := {}
	var below := false
	var touch := INF
	var deepest := 0.0
	var widest := 0.0
	var table := ""
	for point: Vector3 in handle.line:
		var at := to_skeleton * (prop.global_transform * point)
		var offset := (at.x - middle.x) * size
		var nearest := INF
		var toward := Vector3.ZERO
		for corner in range(0, triangles.size(), 3):
			var on := Hook.nearest_on_triangle(at, triangles[corner], triangles[corner + 1], triangles[corner + 2])
			var away := on - at
			away.x = 0.0
			if absf(on.x - at.x) < 0.004 and away.length() < AROUND_M / size:
				sectors[int(floor(rad_to_deg(atan2(away.y, away.z) + PI) / 20.0)) % 18] = true
				if absf(offset) <= FINGERS_HALF_M and away.y < -0.001:
					below = true
			if at.distance_to(on) < nearest:
				nearest = at.distance_to(on)
				toward = on - at
		var gap := (nearest - radius) * size
		touch = minf(touch, absf(gap))
		deepest = maxf(deepest, -gap)
		if absf(offset) <= FINGERS_HALF_M:
			widest = maxf(widest, gap)
		table += "%+.0f:%+.1f " % [offset * 1000.0, gap * 1000.0]
	print("BASKET_GRIP %s handle line (mm from its middle : mm between its surface and the skin, minus = inside): %s" % [level, table])
	_check(below, "%s: finger skin lies under the handle" % level)
	_check(sectors.size() * 20.0 >= MIN_AROUND_DEG, "%s: the hand lies around the handle (%d of 360 degrees)" % [level, sectors.size() * 20])
	_check(touch <= TOUCH_M, "%s: the handle's surface touches the hand (nearest %.1f mm)" % [level, touch * 1000.0])
	_check(deepest <= MAX_IN_SKIN_M, "%s: the handle enters the skin by %.1f mm at most (allowed %.0f mm)" % [level, deepest * 1000.0, MAX_IN_SKIN_M * 1000.0])
	_check(widest <= MAX_GAP_M, "%s: the handle stands clear of the four fingers by %.1f mm at most (allowed %.0f mm)" % [level, widest * 1000.0, MAX_GAP_M * 1000.0])
	print("BASKET_GRIP %s bend=%.0f around=%d touch_mm=%.1f in_skin_mm=%.1f gap_mm=%.1f hand_triangles=%d" % [level, bends, sectors.size() * 20, touch * 1000.0, deepest * 1000.0, widest * 1000.0, triangles.size() / 3])
	return skeleton.get_bone_global_pose(skeleton.find_bone("Hand_L")).affine_inverse() * middle * size


func _run() -> void:
	var approved := AdultCast.complete("gaius")
	_check(approved, "The approved figure of the basket's bearer is installed")
	if not approved:
		_finish()
		return
	var actor := Person.new()
	root.add_child(actor)
	actor.configure_resident("italia", 35, "civilian_man", 3, null, "vil:gaius")
	actor.set_resident_prop("basket")
	actor.drive(0.0)
	for frame in 20:
		actor._process(1.0 / 60.0)
		await process_frame
	_check(is_instance_valid(actor._resident_prop) and actor._resident_prop.visible and Hook.fits(actor._motion.skeleton), "The bearer is shown with the real basket and has finger joints")
	if not (is_instance_valid(actor._resident_prop) and Hook.fits(actor._motion.skeleton)):
		_finish()
		return
	var previous := Vector3.INF
	for level in 4:
		actor._reload(level)
		actor._check_lod = 100000.0
		for step in 4:
			actor.drive(0.0 if step == 0 else 1.15)
			for frame in 9:
				actor._process(1.0 / 60.0)
			var at := _measure(actor,"LOD %d / %s" % [level,"idle" if step == 0 else "walk %d" % step])
			if previous.is_finite():
				_check(previous.distance_to(at) <= MAX_MOVED_ON_DETAIL_CHANGE_M,
					"The handle keeps its place across walking and detail changes (%.2f mm)" % (previous.distance_to(at)*1000.0))
			previous = at
	actor.free()
	_finish()


func _finish() -> void:
	print("RESIDENT_BASKET_GRIP_RESULT checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("RESIDENT_BASKET_GRIP_PASS")
	quit(0 if failures.is_empty() else 1)
