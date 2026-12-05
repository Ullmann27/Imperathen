extends SceneTree
## The well errand of the original civil youth, measured on his real finger
## joints: a hand reaches open, closes as it arrives, only then moves what it
## holds, and opens before it leaves. Being near a handle is not a grip.
## Real GameWorld movement authority, imported youth and imported well.
## Headless measurement; with --frames-dir the same run is drawn by the real
## renderer. No device, emulator or Android proof.
const Props = preload("res://scripts/world/village/i01_props.gd")
const Water = preload("res://scripts/world/village/i01_water_motion.gd")
const HandPose = preload("res://scripts/visuals/hand_pose.gd")
const STEP := 1.0 / 60.0
const CLOSED := 0.85
# A bucket tipped to pour turns the palm that bears it by up to 15 degrees a
# sample; a hand that flips on its handle turns by 90 to 180.
const MAX_HAND_TURN_DEG := 25.0
const MAX_WRIST_STEP_M := 0.04
const OPEN := -0.25
const MOVED_M := 0.0006
# Half thickness taken for a handle the fist closes around (bail, jug handle).
const THIN_HALF_M := 0.009
const MIN_AROUND_DEG := 160.0
const MAX_SUNK_SHARE := 0.15
# Skin this far inside the bar's inscribed circle counts as sunk into it.
const SUNK_TOLERANCE_M := 0.005
const AT_HANDLE_M := 0.02
## The carrier's trunk, head and legs stay out of the bucket he holds: its
## staves as a cylinder in the bucket's own space, and the deepest skin allowed.
const ARM_JOINTS := ["Arm_", "UpperArmTwist_", "Forearm_", "ForearmTwist_", "Hand_", "Palm_", "FingerCurl_", "Thumb_"]
const HAND_JOINTS := ["Hand_", "Palm_", "FingerCurl_", "Thumb_"]
const BUCKET_RADIUS_M := 0.17
const BUCKET_FLOOR_M := 0.0075
const BUCKET_RIM_M := 0.3075
const MAX_BODY_IN_BUCKET_M := 0.01
## Skin pressed on a surface it holds gives this much; deeper, it has passed
## through the real triangles of crank, bail, bucket, jug, axle, post or stone.
const MAX_SKIN_IN_SOLID_M := 0.002
## What the held bucket must stay clear of at the well, in the well's own
## space as measured on village_well.glb in its working size: the winding axle
## along X and the two posts that carry it.
const AXLE_HEIGHT_M := 1.30
const AXLE_RADIUS_M := 0.09
const AXLE_HALF_M := 0.73
const POST_NEAR_M := 0.58
const POST_FAR_M := 0.67
const POST_HALF_M := 0.06
const POST_TOP_M := 1.80
const BAIL_HALF_M := 0.19
## Bail and rope count as struck when skin comes this near their middle line.
const BAR_REACH_M := 0.02
## The head is turned to the work when it points within this angle of it, and
## it never swings faster than this between two samples.
const GAZE_ON_WORK_DEG := 30.0
const MIN_GAZE_SHARE := 0.75
const MAX_HEAD_STEP_DEG := 6.0
## Who holds what: the hand that must be closed while the object moves.
## Six ways out of a solid, none along an edge of a box.
const RAYS: Array[Vector3] = [Vector3(0.36, 0.48, 0.8), Vector3(-0.8, 0.36, 0.48), Vector3(0.48, -0.8, 0.36), Vector3(-0.36, -0.48, -0.8), Vector3(0.8, -0.36, -0.48), Vector3(-0.48, 0.8, -0.36)]
const REACH := {"reach_crank": "R", "reach_bucket": "R", "grasp_full_jug": "L"}
const RELEASE := {"release_jug": "L", "release_crank": "R", "release_bucket": "R"}
const CRANK := ["lower_bucket", "raise_bucket", "secure_bucket"]
const BUCKET_IN_HAND := ["recover_bucket", "support_bucket", "pour_into_jug", "return_grip", "return_bucket"]
const BUCKET_AT_BODY := ["reach_bucket", "recover_bucket", "support_bucket", "pour_into_jug", "return_grip", "return_bucket", "release_bucket"]
const JUG_IN_HAND := ["place_jug", "lift_full_jug"]

class MovementFixture:
	extends "res://scripts/world/game_world.gd"
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)
		set_process_unhandled_input(false)

var checks := 0
var failures: Array[String] = []
var output := ""
var frames_dir := ""
var camera_mode := "close"
var every := 2
var open_hands := false
## Closing sense of each hand, as the figure's own hand pose measured it.
var _bend := {}
var no_work_gaze := false
var camera: Camera3D
var shot := 0
var stills: Array = []
var calibrate := false
var wrap_calibration := false
var markers := {}
## Review aid: --dump-solid=<mesh> stores, for the deepest frame of every skin
## group in that mesh, each skin point inside it and the mesh's own corners,
## both in the space of the hand joint that carries the deepest point.
var dump_solid := ""
var dumps := {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		elif arg.begins_with("--frames-dir="):
			frames_dir = arg.trim_prefix("--frames-dir=")
		elif arg.begins_with("--camera="):
			camera_mode = arg.trim_prefix("--camera=")
		elif arg.begins_with("--every="):
			every = maxi(1, int(arg.trim_prefix("--every=")))
		elif arg.begins_with("--stills="):
			for value: String in arg.trim_prefix("--stills=").split(","):
				stills.append(float(value))
		elif arg.begins_with("--dump-solid="):
			dump_solid = arg.trim_prefix("--dump-solid=")
		elif arg == "--calibrate":
			calibrate = true
		elif arg == "--calibrate-wrap":
			wrap_calibration = true
		elif arg == "--probe-no-work-gaze":
			# Negative probe: the head as it was before, never turned to the work.
			no_work_gaze = true
		elif arg == "--probe-open-hands":
			# Negative probe: the errand as it was before, wrists placed and fingers never closing.
			open_hands = true
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("Run isolated: IMPERATHEN_ISOLATED_TEST=1")
		quit(2)
		return
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: " + label)


## Measured closure of a hand from its live finger joint: -1 flat open,
## 0 hanging loose, 1 closed.
func _flexion(skeleton: Skeleton3D, side: String) -> float:
	var bone := skeleton.find_bone("FingerCurl_" + side)
	if bone < 0:
		return 0.0
	var bend := (skeleton.get_bone_rest(bone).basis.get_rotation_quaternion().inverse() * skeleton.get_bone_pose_rotation(bone)).normalized()
	var degrees := rad_to_deg(bend.get_angle()) * signf(bend.get_axis().dot(Vector3.RIGHT)) * float(_bend.get(side, HandPose.BEND[side]))
	return HandPose.degrees_closure(degrees)


## Side of the hand joint (its own Z) on which the modelled fingers lie: the
## side they close toward. Read from the skinned mesh itself.
func _finger_side(body: Node, skeleton: Skeleton3D, side: String) -> float:
	var target := skeleton.find_bone("FingerCurl_" + side)
	var inverse := skeleton.get_bone_global_rest(skeleton.find_bone("Hand_" + side)).affine_inverse()
	var sum := 0.0
	var count := 0
	for instance: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var mesh := instance.mesh as ArrayMesh
		if mesh == null or instance.skin == null:
			continue
		var bind := {}
		for index in instance.skin.get_bind_count():
			var name := instance.skin.get_bind_name(index)
			bind[index] = skeleton.find_bone(name) if not name.is_empty() else instance.skin.get_bind_bone(index)
		var to_skeleton := skeleton.global_transform.affine_inverse() * instance.global_transform
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / maxi(vertices.size(), 1)
			for vertex in vertices.size():
				var weight := 0.0
				for slot in per:
					if int(bind.get(bones[vertex * per + slot], -1)) == target:
						weight += weights[vertex * per + slot]
				if weight >= 0.45:
					sum += (inverse * (to_skeleton * vertices[vertex])).z
					count += 1
	return sum / float(count) if count >= 20 else 0.0


## Skin of one hand, read once: every vertex that palm, fingers or thumb move.
func _hand_skin(body: Node, skeleton: Skeleton3D, side: String) -> Array:
	var wanted := {}
	for joint: String in HAND_JOINTS:
		wanted[skeleton.find_bone(joint + side)] = true
	return _skin(body, skeleton, wanted, 0.8, 2.0, 1)


## Skin of trunk, head and legs, read once: every third vertex the arms do not move.
func _body_skin(body: Node, skeleton: Skeleton3D) -> Array:
	var arms := {}
	for joint: String in ARM_JOINTS:
		for side: String in ["L", "R"]:
			arms[skeleton.find_bone(joint + side)] = true
	return _skin(body, skeleton, arms, -1.0, 0.5, 3)


## Vertices whose weight on the wanted joints lies between least and most, as
## [joint, bind pose * vertex, weight] per influence.
func _skin(body: Node, skeleton: Skeleton3D, wanted: Dictionary, least: float, most: float, stride: int) -> Array:
	var skin: Array = []
	for instance: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var mesh := instance.mesh as ArrayMesh
		if mesh == null or instance.skin == null:
			continue
		var bind := {}
		for index in instance.skin.get_bind_count():
			var name := instance.skin.get_bind_name(index)
			bind[index] = {"bone": skeleton.find_bone(name) if not name.is_empty() else instance.skin.get_bind_bone(index), "pose": instance.skin.get_bind_pose(index)}
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / maxi(vertices.size(), 1)
			for vertex in range(0, vertices.size(), stride):
				var share := 0.0
				var mix: Array = []
				for slot in per:
					var weight := weights[vertex * per + slot]
					if weight <= 0.0:
						continue
					var entry: Dictionary = bind[bones[vertex * per + slot]]
					mix.append([entry.bone, entry.pose * vertices[vertex], weight])
					if wanted.has(entry.bone):
						share += weight
				if share >= least and share <= most:
					skin.append(mix)
	return skin


## World points of a mesh, at most about `limit` of them.
func _mesh_points(node: Node, limit: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	for instance: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		for surface in instance.mesh.get_surface_count():
			var vertices: PackedVector3Array = instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in range(0, vertices.size(), maxi(vertices.size() / limit, 1)):
				points.append(node.global_transform.affine_inverse() * (instance.global_transform * vertices[vertex]))
	return points


## How deep the held bucket is in the jug, the axle or a post, in metres. The
## jug is read as its own vertices inside the bucket; axle and posts have too
## few vertices for that and are met by points on the bucket's shell and bail.
func _bucket_in_world(bucket: Transform3D, well: Node3D, jug: Node3D, jug_points: PackedVector3Array) -> Dictionary:
	var deepest := 0.0
	var what := ""
	var into := bucket.affine_inverse() * jug.global_transform
	for point: Vector3 in jug_points:
		var local := into * point
		var depth := minf(BUCKET_RADIUS_M - Vector2(local.x, local.z).length(), minf(local.y - BUCKET_FLOOR_M, BUCKET_RIM_M - local.y))
		if depth > deepest:
			deepest = depth
			what = "jug"
	var shell: Array[Vector3] = [Vector3(0, BUCKET_FLOOR_M, 0)]
	for height: float in [BUCKET_FLOOR_M, (BUCKET_FLOOR_M + BUCKET_RIM_M) * 0.5, BUCKET_RIM_M]:
		for step in 24:
			shell.append(Vector3(cos(step * TAU / 24.0) * BUCKET_RADIUS_M, height, sin(step * TAU / 24.0) * BUCKET_RADIUS_M))
	for step in 9:
		shell.append(Water.BUCKET_HANDLE + Vector3(lerpf(-BAIL_HALF_M, BAIL_HALF_M, step / 8.0), 0, 0))
	var from_world := well.global_transform.affine_inverse() * bucket
	for point: Vector3 in shell:
		var local := from_world * point
		var axle := minf(AXLE_RADIUS_M - Vector2(local.y - AXLE_HEIGHT_M, local.z).length(), AXLE_HALF_M - absf(local.x))
		if axle > deepest:
			deepest = axle
			what = "winding axle"
		var post := minf(minf(absf(local.x) - POST_NEAR_M, POST_FAR_M - absf(local.x)), minf(POST_HALF_M - absf(local.z), POST_TOP_M - local.y))
		if post > deepest:
			deepest = post
			what = "post"
	return {"depth_m": deepest, "what": what}


func _from_segment(point: Vector3, start: Vector3, finish: Vector3) -> float:
	var along := finish - start
	return point.distance_to(start + along * clampf((point - start).dot(along) / maxf(along.length_squared(), 0.000001), 0.0, 1.0))


## Deepest body skin inside the winding axle or one of its posts, in metres.
func _body_in_well(skeleton: Skeleton3D, skin: Array, well: Node3D) -> Dictionary:
	var poses: Array = []
	for bone in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_global_pose(bone))
	var into := well.global_transform.affine_inverse() * skeleton.global_transform
	var deepest := 0.0
	var what := ""
	var joint := -1
	for mix: Array in skin:
		var point := Vector3.ZERO
		for part: Array in mix:
			point += ((poses[part[0]] as Transform3D) * (part[1] as Vector3)) * float(part[2])
		var local := into * point
		var axle := minf(AXLE_RADIUS_M - Vector2(local.y - AXLE_HEIGHT_M, local.z).length(), AXLE_HALF_M - absf(local.x))
		var post := minf(minf(absf(local.x) - POST_NEAR_M, POST_FAR_M - absf(local.x)), minf(POST_HALF_M - absf(local.z), POST_TOP_M - local.y))
		if maxf(axle, post) > deepest:
			deepest = maxf(axle, post)
			what = "winding axle" if axle > post else "post"
			joint = int((mix[0] as Array)[0])
	return {"depth_m": deepest, "what": what, "joint": skeleton.get_bone_name(joint) if joint >= 0 else ""}


## Deepest body skin inside the held bucket, its bail or the rope it hangs on,
## in metres, and the joint that moves it. `rope_top` is where the rope leaves
## the spool, in world space.
func _body_in_bucket(skeleton: Skeleton3D, skin: Array, bucket: Transform3D, rope_top: Vector3) -> Dictionary:
	var top := Water.BUCKET_HANDLE
	var bars: Array = [[top - Vector3(BAIL_HALF_M, 0, 0), top + Vector3(BAIL_HALF_M, 0, 0)], [top, bucket.affine_inverse() * rope_top]]
	for side: float in [-BAIL_HALF_M, BAIL_HALF_M]:
		bars.append([Vector3(side, BUCKET_RIM_M, 0), Vector3(side, top.y, 0)])
	var poses: Array = []
	for bone in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_global_pose(bone))
	var into := bucket.affine_inverse() * skeleton.global_transform
	var deepest := 0.0
	var joint := -1
	var inside := 0
	for mix: Array in skin:
		var point := Vector3.ZERO
		for part: Array in mix:
			point += ((poses[part[0]] as Transform3D) * (part[1] as Vector3)) * float(part[2])
		var local := into * point
		var depth := minf(BUCKET_RADIUS_M - Vector2(local.x, local.z).length(), minf(local.y - BUCKET_FLOOR_M, BUCKET_RIM_M - local.y))
		for bar: Array in bars:
			depth = maxf(depth, BAR_REACH_M - _from_segment(local, bar[0], bar[1]))
		if depth <= 0.0:
			continue
		inside += 1
		if depth > deepest:
			deepest = depth
			joint = int((mix[0] as Array)[0])
			for part: Array in mix:
				if float(part[2]) > 0.5:
					joint = int(part[0])
	return {"depth_m": deepest, "points": inside, "joint": skeleton.get_bone_name(joint) if joint >= 0 else ""}


## How far the live hand reaches around a bar, in degrees about its axis, and
## the share of its skin that is sunk into the bar. Read from the skinned mesh:
## a fist that only touches a bar covers one side of it.
func _enclosure(skeleton: Skeleton3D, skin: Array, at: Vector3, axis: Vector3, span: float) -> Dictionary:
	var bar := axis.normalized()
	var half := maxf(span * 0.5, THIN_HALF_M)
	var first := bar.cross(Vector3.UP if absf(bar.y) < 0.9 else Vector3.RIGHT).normalized()
	var second := bar.cross(first)
	var sectors := {}
	var near := 0
	var sunk := 0
	for mix: Array in skin:
		var point := Vector3.ZERO
		for part: Array in mix:
			point += (skeleton.get_bone_global_pose(part[0]) * (part[1] as Vector3)) * float(part[2])
		var offset := skeleton.global_transform * point - at
		if absf(offset.dot(bar)) > 0.03:
			continue
		var radial := offset - bar * offset.dot(bar)
		if radial.length() > half + 0.02:
			continue
		near += 1
		if radial.length() < half - SUNK_TOLERANCE_M:
			sunk += 1
		sectors[int(floor(rad_to_deg(atan2(radial.dot(second), radial.dot(first)) + PI) / 20.0)) % 18] = true
	return {"around_deg": sectors.size() * 20.0, "sunk_share": float(sunk) / float(maxi(near, 1)), "skin_points": near}


## Every mesh of the well, its bucket and the jug as its real triangles.
## `outer` turns a face's own normal into the one that points out of the solid:
## a ray that leaves a closed solid from one of its faces and meets nothing
## went outward.
func _solids(nodes: Array) -> Array:
	var solids: Array = []
	for node: Node in nodes:
		for instance: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
			if instance.mesh == null:
				continue
			var triangles := instance.mesh.generate_triangle_mesh()
			var faces := triangles.get_faces()
			var count := faces.size() / 3
			var votes := 0
			for face in range(0, count, maxi(count / 48, 1)):
				var normal := _face_normal(faces, face).normalized()
				var middle := (faces[face * 3] + faces[face * 3 + 1] + faces[face * 3 + 2]) / 3.0
				if triangles.intersect_ray(middle + normal * 0.0002, normal).is_empty():
					votes += 1
				if triangles.intersect_ray(middle - normal * 0.0002, -normal).is_empty():
					votes -= 1
			solids.append({"name": String(instance.name), "instance": instance, "triangles": triangles, "faces": faces, "box": instance.mesh.get_aabb(), "outer": signf(votes), "count": count, "votes": votes})
	return solids


## Minimum skin-to-wood gap at the projecting grip. Rays hit the visible
## bevelled peg triangles, limited to the actual length between lever and tip.
func _peg_clearance(points: PackedVector3Array, solid: Dictionary, axis: Vector3) -> float:
	var node: Node3D = solid.instance
	var inverse := node.global_transform.affine_inverse()
	# Resolve the rotating handle centre from the outer cap of the actual mesh.
	var maximum := -INF
	var cap := AABB()
	for local: Vector3 in solid.faces:
		var corner := node.global_transform * local
		var axial := corner.dot(axis)
		if axial > maximum + 0.0001:
			maximum = axial
			cap = AABB(corner,Vector3.ZERO)
		elif absf(axial - maximum) < 0.0001:
			cap = cap.expand(corner)
	var centre := cap.get_center() - axis * (0.15 * Water.FOOTPRINT)
	var nearest := INF
	for point in points:
		var axial := (point - centre).dot(axis)
		if axial < 0.0 or axial > 0.15 * Water.FOOTPRINT:
			continue
		var toward := centre + axis * axial - point
		if toward.length_squared() > 0.042 * 0.042:
			continue
		var hit: Dictionary = solid.triangles.intersect_ray(inverse * point, inverse.basis * toward.normalized())
		if not hit.is_empty():
			nearest = minf(nearest,point.distance_to(node.global_transform * Vector3(hit.position)))
	return nearest


func _face_normal(faces: PackedVector3Array, face: int) -> Vector3:
	return (faces[face * 3 + 1] - faces[face * 3]).cross(faces[face * 3 + 2] - faces[face * 3])


## Skin as world points in this frame.
func _skin_world(skeleton: Skeleton3D, skin: Array, poses: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	points.resize(skin.size())
	var index := 0
	for mix: Array in skin:
		var point := Vector3.ZERO
		for part: Array in mix:
			point += ((poses[part[0]] as Transform3D) * (part[1] as Vector3)) * float(part[2])
		points[index] = skeleton.global_transform * point
		index += 1
	return points


## For every visible solid that skin has entered: the deepest point, in metres.
## A point is inside when rays in most directions leave through the inner side
## of a face; its depth is the nearest of those faces' planes, so never less
## than the true way out.
func _in_solids(points: PackedVector3Array, solids: Array) -> Array:
	var met: Array = []
	for solid: Dictionary in solids:
		var instance: MeshInstance3D = solid.instance
		if not instance.is_visible_in_tree():
			continue
		var to_world := instance.global_transform
		var to_local := to_world.affine_inverse()
		var box: AABB = solid.box
		var triangles: TriangleMesh = solid.triangles
		var faces: PackedVector3Array = solid.faces
		var outer: float = solid.outer
		var deepest := 0.0
		var deepest_index := -1
		var inside_points := 0
		var inside := PackedInt32Array()
		for point_index in points.size():
			var world_point := points[point_index]
			var local := to_local * world_point
			if not box.has_point(local):
				continue
			var votes := 0
			var nearest := INF
			for index in RAYS.size():
				var hit := triangles.intersect_ray(local, RAYS[index])
				if hit.is_empty() or _face_normal(faces, int(hit.face_index)).dot(RAYS[index]) * outer <= 0.0:
					if index == 1 and votes == 0:
						break
					continue
				votes += 1
				var face := int(hit.face_index) * 3
				nearest = minf(nearest, absf(Plane(to_world * faces[face], to_world * faces[face + 1], to_world * faces[face + 2]).distance_to(world_point)))
			if votes < 4:
				continue
			inside_points += 1
			inside.append(point_index)
			if nearest > deepest:
				deepest = nearest
				deepest_index = point_index
		if deepest_index >= 0:
			met.append({"what": str(solid.name), "depth_m": deepest, "points": inside_points, "index": deepest_index, "inside": inside, "solid": solid})
	return met


func _dump(skeleton: Skeleton3D, skin: Array, world_points: PackedVector3Array, met: Dictionary, joint: int, at: String) -> Dictionary:
	var side := skeleton.get_bone_name(joint).right(1)
	var hand := skeleton.find_bone("Hand_" + (side if side in ["L", "R"] else "R"))
	var to_hand := (skeleton.global_transform * skeleton.get_bone_global_pose(hand)).affine_inverse()
	var inside: Array = []
	for index: int in met.inside:
		var mix: Array = skin[index]
		var most: Array = mix[0]
		for part_of: Array in mix:
			if float(part_of[2]) > float(most[2]):
				most = part_of
		var local := to_hand * world_points[index]
		inside.append([skeleton.get_bone_name(int(most[0])), snappedf(local.x, 0.0001), snappedf(local.y, 0.0001), snappedf(local.z, 0.0001)])
	var corners := {}
	var instance: MeshInstance3D = (met.solid as Dictionary).instance
	for vertex: Vector3 in (met.solid as Dictionary).faces:
		var local := to_hand * (instance.global_transform * vertex)
		corners[Vector3i(local * 10000.0)] = [snappedf(local.x, 0.0001), snappedf(local.y, 0.0001), snappedf(local.z, 0.0001)]
	var joints := {}
	for name: String in ["Forearm_", "Palm_", "FingerCurl_", "Thumb_"]:
		var bone := skeleton.find_bone(name + skeleton.get_bone_name(hand).right(1))
		if bone >= 0:
			var local := to_hand * (skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin)
			joints[name] = [snappedf(local.x, 0.0001), snappedf(local.y, 0.0001), snappedf(local.z, 0.0001)]
	return {"at": at, "hand": skeleton.get_bone_name(hand), "inside": inside, "solid": corners.values(), "joints": joints}


## Review aid for HandPose.WRAP: where a round bar finds room in the crook of
## the closing hand without entering its skin. The hand takes a level bar in
## front of the shoulder through the production solver; its skin is read in the
## solver's own hand frame (x along the bar, y along the fingers, z toward the
## palm side), relative to the place the solver holds a thin handle.
func _calibrate_wrap(world: Node, skeleton: Skeleton3D) -> void:
	var figure: Node3D = world._figure
	var size := skeleton.global_basis.get_scale().y
	for side: String in ["L", "R"]:
		var bones := {}
		for joint: String in HAND_JOINTS:
			bones[skeleton.find_bone(joint + side)] = true
		var skin := _skin(figure, skeleton, bones, 0.5, 2.0, 1)
		figure.sample_pose("idle", 0.0)
		var shoulder: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Arm_" + side)).origin)
		var across: Vector3 = figure.hand_medial(side)
		var best_forward := Vector3.ZERO
		var least := INF
		for forward: Vector3 in [across.cross(Vector3.UP).normalized(), -across.cross(Vector3.UP).normalized()]:
			figure.sample_pose("idle", 0.0)
			var grasp := {"at": shoulder + Vector3.DOWN * 0.2 + forward * 0.25, "axis": across, "palm": Vector3.DOWN, "along": forward, "hold": 1.0, "weight": 1.0}
			figure.apply_hand_grasps(grasp if side == "L" else {}, grasp if side == "R" else {}, 0.0)
			var residual: Vector2 = figure.get_meta("water_wrist_residual_m", Vector2.ZERO)
			if (residual.x if side == "L" else residual.y) < least:
				least = residual.x if side == "L" else residual.y
				best_forward = forward
		var at := shoulder + Vector3.DOWN * 0.2 + best_forward * 0.25
		for closure: float in [1.0, 0.9, 0.8, 0.7, 0.6, 0.5, 0.4, 0.3, 0.2]:
			figure.sample_pose("idle", 0.0)
			var grasp := {"at": at, "axis": across, "palm": Vector3.DOWN, "along": best_forward, "hold": closure, "weight": 1.0}
			figure.apply_hand_grasps(grasp if side == "L" else {}, grasp if side == "R" else {}, 0.0)
			var frame: Basis = figure.hand_frame(side, at, across, Vector3.DOWN, best_forward)
			var poses: Array = []
			for bone in skeleton.get_bone_count():
				poses.append(skeleton.get_bone_global_pose(bone))
			var cloud := PackedVector2Array()
			var dump: Array = []
			for point: Vector3 in _skin_world(skeleton, skin, poses):
				var local := frame.inverse() * (point - at) / size
				cloud.append(Vector2(local.y, local.z))
				dump.append([snappedf(local.x, 0.0001), snappedf(local.y, 0.0001), snappedf(local.z, 0.0001)])
			if not output.is_empty():
				var file := FileAccess.open("%s-%s-%d.json" % [output, side, roundi(closure * 10.0)], FileAccess.WRITE)
				file.store_string(JSON.stringify(dump))
			var line := "WRAP %s closure %.1f residual %.1f mm:" % [side, closure, least * 1000.0]
			for radius: float in [0.010, 0.013, 0.017, 0.0205]:
				var chosen := Vector2.INF
				var chosen_cover := -1
				var chosen_slack := INF
				for row in range(-30, 51):
					for column in range(-30, 51):
						var centre := Vector2(row, column) * 0.001
						var clearance := INF
						var sectors := {}
						for point: Vector2 in cloud:
							var distance := point.distance_to(centre)
							if distance < clearance:
								clearance = distance
								if clearance < radius:
									break
							if distance < radius + 0.008:
								sectors[int(floor(rad_to_deg((point - centre).angle() + PI) / 20.0)) % 18] = true
						if clearance < radius:
							continue
						if sectors.size() > chosen_cover or (sectors.size() == chosen_cover and clearance - radius < chosen_slack):
							chosen = centre
							chosen_cover = sectors.size()
							chosen_slack = clearance - radius
				line += " r%.1f -> y %+.0f z %+.0f mm, %d deg, slack %.1f mm;" % [radius * 1000.0, chosen.x * 1000.0, chosen.y * 1000.0, chosen_cover * 20, chosen_slack * 1000.0]
			print(line)
	quit(0)


func _wrist(skeleton: Skeleton3D, side: String) -> Vector3:
	return skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hand_" + side)).origin)


func _stage(world: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	world.add_child(sun)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("9fb4c4")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("c9cfd6")
	environment.ambient_light_energy = 0.75
	var holder := WorldEnvironment.new()
	holder.environment = environment
	world.add_child(holder)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	ground.mesh = plane
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color("8a7a62")
	ground.material_override = soil
	world.add_child(ground)
	camera = Camera3D.new()
	camera.fov = 38.0 if camera_mode == "close" else 55.0
	camera.near = 0.02
	world.add_child(camera)
	camera.make_current()
	if not stills.is_empty():
		# Review aid only: the handle each hand is meant to hold.
		for side: String in ["L", "R"]:
			var marker := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.006
			ball.height = 0.012
			marker.mesh = ball
			var paint := StandardMaterial3D.new()
			paint.albedo_color = Color.RED if side == "L" else Color.BLUE
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint.no_depth_test = true
			marker.material_override = paint
			world.add_child(marker)
			markers[side] = marker


func _draw(path: String) -> void:
	# Camera and marker transforms reach the renderer with the next frame.
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(path)
	shot += 1


## Three looks at one hand: from outside the well, from above, from the far side.
func _still(skeleton: Skeleton3D, second: float, phase: String, contacts: Dictionary) -> void:
	for side: String in ["L", "R"]:
		var contact: Vector3 = contacts.get("left" if side == "L" else "right", Vector3.INF)
		(markers[side] as Node3D).visible = contact.is_finite()
		if contact.is_finite():
			(markers[side] as Node3D).global_position = contact
	for side: String in ["L", "R"]:
		var contact: Vector3 = contacts.get("left" if side == "L" else "right", Vector3.INF)
		var focus := contact if contact.is_finite() else _wrist(skeleton, side)
		var away := Vector3(focus.x, 0, focus.z).normalized()
		var across := away.cross(Vector3.UP)
		var views := {"out": away * 0.42 + Vector3.UP * 0.1, "top": away * 0.12 + Vector3.UP * 0.42, "side": across * 0.42 + Vector3.UP * 0.12, "far": -across * 0.42 + Vector3.UP * 0.12}
		for view: String in views:
			camera.global_position = focus + views[view]
			camera.look_at(focus, Vector3.UP)
			await _draw("%s/still-%05.2f-%s-%s-%s.png" % [frames_dir, second, phase, side, view])


func _aim(skeleton: Skeleton3D, player: Node3D, sides: Array) -> void:
	if camera_mode == "close":
		var focus := Vector3.ZERO
		for side: String in sides:
			focus += _wrist(skeleton, side)
		focus /= float(sides.size())
		# From beside and slightly above the well, across the rim onto the hands.
		var away := Vector3(focus.x, 0, focus.z).normalized()
		var eye := focus + away * 0.25 + away.cross(Vector3.UP) * 0.62 + Vector3.UP * 0.34
		camera.global_position = camera.global_position.lerp(eye, 0.12) if shot > 0 else eye
		camera.look_at(focus, Vector3.UP)
	else:
		# The regular third-person view: behind and above the player.
		var back := player.global_basis.z.normalized()
		var eye := player.global_position + back * 3.1 + Vector3.UP * 1.25
		camera.global_position = camera.global_position.lerp(eye, 0.08) if shot > 0 else eye
		camera.look_at(player.global_position + Vector3.UP * 0.25, Vector3.UP)


func _run() -> void:
	var world := MovementFixture.new()
	root.add_child(world)
	for node: Node in [world.regional, world.population, world.grove, world.scenery, world.look, world.opening_props, world.crops]:
		world.add_child(node)
		node.set_process(false)
		node.set_physics_process(false)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 1, 12)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position.y = -.5
	world.add_child(floor_body)
	world.regional.water_well = load("res://assets/architecture/village_well.glb").instantiate()
	world.regional.add_child(world.regional.water_well)
	Water.configure_operating_geometry(world.regional.water_well)
	Water.configure_ring_collision(world.regional.water_well)
	world._create_player()
	world._player.position = Vector3(-1.65, .91, -.6)
	world._figure.configure_meshy_youth(true, "civil")
	world._figure.set_process(false)
	world._figure.set_physics_process(false)
	world._figure.set_jug_carry(true)
	world._figure._check_lod = 10000.0
	_check(world._figure.active_model_path == "res://assets/characters/hero_meshy_italia_civil_0.glb", "The original civil youth is really loaded, found " + str(world._figure.active_model_path))
	var skeleton: Skeleton3D = world._figure._motion.skeleton
	var jointed: bool = world._figure._hands.jointed() and skeleton.find_bone("Thumb_L") >= 0 and skeleton.find_bone("Thumb_R") >= 0
	_check(jointed, "The figure owns finger and thumb joints on both hands and the grip drives them")
	for side: String in ["L", "R"]:
		var lies := _finger_side(world._figure.body, skeleton, side)
		_bend[side] = world._figure._hands.bend(side)
		_check(absf(lies) > 0.008 and signf(lies) == float(_bend[side]), "%s hand closes toward the side its modelled fingers lie on (%.1f mm)" % [side, lies * 1000.0])
	if not jointed or not failures.is_empty():
		_finish({})
		return
	if open_hands:
		world._figure._hands._joints.clear()
	world._state = {"player": {"age": 12}}
	world._active = true
	var props := Props.new()
	world.i01_props = props
	world.add_child(props)
	props._build()
	props._carrier = world._figure
	props._holding_jug = true
	props._full_jug = true
	props._family_carry = true
	props._jug_mode = "hand"
	props._jug_action = "i01_well"
	props._jug_duration = Props.WELL_DURATION
	props._ensure_hands()
	world._figure.sample_pose("idle", 0.0)
	props._sync_hands()
	props._jug_from = props._jug_goal
	props.set_process(false)
	if not frames_dir.is_empty():
		_stage(world)
	if wrap_calibration:
		_calibrate_wrap(world, skeleton)
		return
	if calibrate:
		# Review aid: the right hand at fixed finger angles, palm and back.
		world._figure.sample_pose("idle", 0.0)
		# Closure -1 flat open, 0 loose, 1 fist, through the production hand pose.
		for hand: String in ["L", "R"]:
			for degrees: int in [-100, -50, 0, 50, 100]:
				world._figure._hands.set_sides(degrees / 100.0, degrees / 100.0)
				skeleton.force_update_all_bone_transforms()
				var focus := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("FingerCurl_" + hand)).origin)
				var outward: Vector3 = world._player.global_basis.x.normalized() * (1.0 if hand == "L" else -1.0)
				if (focus - world._player.global_position).dot(outward) < 0.0:
					outward = -outward
				var front: Vector3 = world._player.global_basis.z.normalized()
				var views := {"front": front * 0.3, "back": -front * 0.3, "outer": outward * 0.3}
				for view: String in views:
					camera.global_position = focus + views[view]
					camera.look_at(focus, Vector3.UP)
					await _draw("%s/cal-%s-%s-%03d.png" % [frames_dir, hand, view, degrees + 100])
		_finish({"frames": shot, "stills_only": true})
		return
	var phases := {}
	var rows: Array = []
	var last_phase := ""
	var last_jug := Transform3D()
	var last_bucket := Transform3D()
	var phase_start_wrist := {}
	var enclosed := {}
	var skins := {"L": _hand_skin(world._figure, skeleton, "L"), "R": _hand_skin(world._figure, skeleton, "R")}
	var body_skin := _body_skin(world._figure, skeleton)
	var bucket_frames := 0
	var gaze := {"samples": 0, "on_work": 0, "sum_deg": 0.0, "worst_deg": 0.0, "worst_at": "", "fastest_step_deg": 0.0, "fastest_at": ""}
	var last_look := Vector3.ZERO
	var last_look_frame := -9
	world._figure.work_gaze_enabled = not no_work_gaze
	var jug_points := _mesh_points(props.jug_node(), 900)
	var through_by_phase := {}
	var arm_bones := {}
	for joint: String in ["Arm_", "UpperArmTwist_", "Forearm_", "ForearmTwist_"]:
		for side: String in ["L", "R"]:
			arm_bones[skeleton.find_bone(joint + side)] = true
	var arm_skin := _skin(world._figure, skeleton, arm_bones, 0.2001, 2.0, 1)
	var solids := _solids([world.regional.water_well, props.jug_node()])
	var whole_hands := {}
	for side: String in ["L", "R"]:
		var hand_bones := {}
		for joint: String in HAND_JOINTS:
			hand_bones[skeleton.find_bone(joint + side)] = true
		whole_hands[side] = _skin(world._figure, skeleton, hand_bones, 0.5, 2.0, 1)
	var in_solid := {}
	var solid_samples := 0
	var winding := {}
	for phase in ["lower_bucket", "fill_bucket", "raise_bucket", "secure_bucket"]:
		winding[phase] = {"frames": 0, "depth_m": 0.0, "near_m": 0.0, "touch_samples": 0}
	var crank_solid: Dictionary = {}
	for solid: Dictionary in solids:
		if solid.name == "Well_Crank":
			crank_solid = solid
			break
	var last_hands := {}
	var last_wrists := {}
	var last_engaged := {}
	var worst := {"hand_turn_deg": 0.0, "hand_turn_at": "", "wrist_step_m": 0.0, "wrist_step_at": "", "moved_while_open": 0.0, "least_closure_while_moving": 1.0, "largest_residual_while_holding_m": 0.0, "handle_outside_crook_m": 0.0, "handle_outside_crook_at": "", "body_in_bucket_m": 0.0, "body_in_bucket_at": "", "body_in_bucket_frames": 0, "bucket_in_world_m": 0.0, "bucket_in_world_at": "", "body_in_well_m": 0.0, "body_in_well_at": ""}
	var previous := world._player.global_position
	for frame in 2400:
		await physics_frame
		world._move_player(STEP)
		var here := world._player.global_position
		var planar := Vector2(here.x - previous.x, here.z - previous.z).length()
		previous = here
		world._figure.drive(planar / STEP, world._turn_rate)
		world._figure._process(STEP)
		props._process(STEP)
		if not props.jug_animating():
			break
		if not props.has_meta("well_phase") or not props._well_ready:
			continue
		var phase := str(props.get_meta("well_phase"))
		var held_at: Dictionary = props.get_meta("hand_contacts", {})
		var spans: Vector2 = held_at.get("spans", Vector2.ZERO)
		# Closure of each hand, of what the thickness of its handle allows.
		var flexion := {"L": _flexion(skeleton, "L"), "R": _flexion(skeleton, "R")}
		for side: String in flexion:
			if float(flexion[side]) > 0.0:
				flexion[side] = float(flexion[side]) / HandPose.wrap_closure(spans.x if side == "L" else spans.y)
		var wrists := {"L": _wrist(skeleton, "L"), "R": _wrist(skeleton, "R")}
		var jug: Transform3D = props.jug_node().global_transform
		var part: Dictionary = props._water_motion.parts[0]
		var bucket: Transform3D = (part.node as Node3D).global_transform
		var contacts: Dictionary = props.get_meta("well_contact_targets", {})
		if props.has_meta("well_work_point"):
			var head_bone := skeleton.find_bone("Head")
			var looks: Vector3 = world._figure._gaze.direction_world(head_bone)
			var head_at: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(head_bone).origin
			var off := rad_to_deg(looks.angle_to(Vector3(props.get_meta("well_work_point")) - head_at))
			gaze.samples += 1
			gaze.on_work += 1 if off <= GAZE_ON_WORK_DEG else 0
			gaze.sum_deg += off
			if off > float(gaze.worst_deg):
				gaze.worst_deg = off
				gaze.worst_at = "%s %.2f s" % [phase, props._jug_clock]
			# Only neighbouring samples: the walk between the two stations is not sampled.
			if last_look_frame == frame - 1:
				var swing := rad_to_deg(looks.angle_to(last_look))
				if swing > float(gaze.fastest_step_deg):
					gaze.fastest_step_deg = swing
					gaze.fastest_at = "%s %.2f s" % [phase, props._jug_clock]
			last_look = looks
			last_look_frame = frame
		var poses: Array = []
		for bone in skeleton.get_bone_count():
			poses.append(skeleton.get_bone_global_pose(bone))
		if winding.has(phase):
			winding[phase].frames += 1
		var groups := {"hand L": whole_hands.L, "hand R": whole_hands.R}
		if frame % 2 == 0:
			groups["arms"] = arm_skin
			groups["trunk, head and legs"] = body_skin
		solid_samples += 1
		for group: String in groups:
			var world_points := _skin_world(skeleton, groups[group], poses)
			if group == "hand R" and winding.has(phase) and frame % 6 == 0 and not crank_solid.is_empty():
				var near := _peg_clearance(world_points, crank_solid, props._water_motion.well.global_basis.x.normalized())
				winding[phase].touch_samples += 1
				winding[phase].near_m = maxf(winding[phase].near_m,near)
			for met: Dictionary in _in_solids(world_points, solids):
				if winding.has(phase) and met.what == "Well_Crank":
					winding[phase].depth_m = maxf(winding[phase].depth_m,float(met.depth_m))
				var key := "%s in %s" % [group, str(met.what)]
				var known: Dictionary = in_solid.get(key, {"depth_m": 0.0, "samples": 0, "over": 0})
				known.samples = int(known.samples) + 1
				if float(met.depth_m) > MAX_SKIN_IN_SOLID_M:
					known.over = int(known.over) + 1
				if float(met.depth_m) > float(known.depth_m):
					var mix: Array = groups[group][int(met.index)]
					var joint := int((mix[0] as Array)[0])
					for part_of: Array in mix:
						if float(part_of[2]) > 0.5:
							joint = int(part_of[0])
					var at: Vector3 = (world.regional.water_well as Node3D).to_local(world_points[int(met.index)])
					if str(met.what) == dump_solid:
						dumps[key] = _dump(skeleton, groups[group], world_points, met, joint, "%s %.2f s" % [phase, props._jug_clock])
					known.merge({"group": group, "what": met.what, "depth_m": met.depth_m, "phase": phase, "second": props._jug_clock, "points": met.points, "joint": skeleton.get_bone_name(joint), "in_well": [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)]}, true)
				in_solid[key] = known
		if frame % 4 == 0:
			var frame_hit := _body_in_well(skeleton, body_skin, props._water_motion.well)
			if float(frame_hit.depth_m) > float(worst.body_in_well_m):
				worst.body_in_well_m = frame_hit.depth_m
				worst.body_in_well_at = "%s %.2f s: %s at %s" % [phase, props._jug_clock, str(frame_hit.what), str(frame_hit.joint)]
		if phase in BUCKET_AT_BODY and frame % 2 == 0:
			bucket_frames += 1
			var bucket_pose := bucket * (part.offset as Transform3D).affine_inverse()
			var well: Node3D = props._water_motion.well
			var through := _body_in_bucket(skeleton, body_skin, bucket_pose, well.to_global(Water.spool_contact(well.to_local(bucket_pose * Water.BUCKET_HANDLE))))
			var struck := _bucket_in_world(bucket_pose, well, props.jug_node(), jug_points)
			if float(struck.depth_m) > float(worst.bucket_in_world_m):
				worst.bucket_in_world_m = struck.depth_m
				worst.bucket_in_world_at = "%s %.2f s: %s" % [phase, props._jug_clock, str(struck.what)]
			if float(through.depth_m) > float(through_by_phase.get(phase, {}).get("depth_m", -1.0)):
				through_by_phase[phase] = {"depth_m": through.depth_m, "second": props._jug_clock, "points": through.points, "joint": through.joint}
			if float(through.depth_m) > MAX_BODY_IN_BUCKET_M:
				worst.body_in_bucket_frames = int(worst.body_in_bucket_frames) + 1
			if float(through.depth_m) > float(worst.body_in_bucket_m):
				worst.body_in_bucket_m = through.depth_m
				worst.body_in_bucket_at = "%s %.2f s, %d skin points, deepest at %s" % [phase, props._jug_clock, int(through.points), str(through.joint)]
		var residual: Vector2 = world._figure.get_meta("water_wrist_residual_m", Vector2.ZERO)
		# A hand on a handle neither flips nor jumps from one 60 Hz sample to the next.
		var hands := {}
		var turns := {"L": 0.0, "R": 0.0}
		for side: String in ["L", "R"]:
			hands[side] = (skeleton.global_basis * skeleton.get_bone_global_pose(skeleton.find_bone("Hand_" + side)).basis).orthonormalized().get_rotation_quaternion()
			var weight: float = contacts.weights.x if side == "L" else contacts.weights.y
			var handle: Vector3 = held_at.get("left" if side == "L" else "right", Vector3.INF)
			var engaged := weight >= .999 and handle.is_finite()
			if not last_phase.is_empty() and engaged and bool(last_engaged.get(side, false)):
				var turn := rad_to_deg(Quaternion(hands[side]).angle_to(last_hands[side]))
				turns[side] = turn
				var step := Vector3(wrists[side]).distance_to(last_wrists[side])
				if turn > float(worst.hand_turn_deg):
					worst.hand_turn_deg = turn
					worst.hand_turn_at = "%s %s %.2f s" % [phase, side, props._jug_clock]
				if step > float(worst.wrist_step_m):
					worst.wrist_step_m = step
					worst.wrist_step_at = "%s %s %.2f s" % [phase, side, props._jug_clock]
			last_engaged[side] = engaged
		last_hands = hands
		last_wrists = wrists.duplicate()
		if phase != last_phase:
			phase_start_wrist = wrists.duplicate()
			phases[phase] = {"first": flexion.duplicate(), "frames": 0, "left_while_open": true, "hand_left": false, "object_moved_m": 0.0}
		var entry: Dictionary = phases[phase]
		entry.frames += 1
		if contacts.weights.x >= .999:
			entry.left_residual_m = maxf(float(entry.get("left_residual_m", 0.0)), residual.x)
		if contacts.weights.y >= .999:
			entry.right_residual_m = maxf(float(entry.get("right_residual_m", 0.0)), residual.y)
		entry.last = flexion.duplicate()
		var jug_moved := jug.origin.distance_to(last_jug.origin) if last_phase == phase else 0.0
		var bucket_moved := bucket.origin.distance_to(last_bucket.origin) + bucket.basis.get_rotation_quaternion().angle_to(last_bucket.basis.get_rotation_quaternion()) * 0.2 if last_phase == phase else 0.0
		# What moves, and which hand must be closed on it at full reach.
		var holders: Array = []
		if phase in JUG_IN_HAND and jug_moved > MOVED_M:
			holders = ["L"]
		elif phase in CRANK and bucket_moved > MOVED_M:
			holders = ["R"]
		elif phase in BUCKET_IN_HAND and bucket_moved > MOVED_M:
			holders = ["L", "R"]
		if not holders.is_empty():
			var best := 0.0
			for side: String in holders:
				var weight: float = contacts.weights.x if side == "L" else contacts.weights.y
				var error := residual.x if side == "L" else residual.y
				if weight >= .999 and error <= AT_HANDLE_M:
					best = maxf(best, float(flexion[side]))
					worst.largest_residual_while_holding_m = maxf(worst.largest_residual_while_holding_m, error)
					# Independent of the solver: where the crook of the live hand really is.
					var handle: Vector3 = held_at.get("left" if side == "L" else "right", Vector3.INF)
					if float(flexion[side]) >= CLOSED and handle.is_finite():
						var span := spans.x if side == "L" else spans.y
						var crook: Vector3 = skeleton.global_transform * (skeleton.get_bone_global_pose(skeleton.find_bone("Hand_" + side)) * world._figure._hands.contact_centre(side, 0.0, span))
						# Once for each phase and hand: the skin itself reaches around the bar.
						var bar: Vector3 = (held_at.get("bars", [Vector3.ZERO, Vector3.ZERO]) as Array)[0 if side == "L" else 1]
						if bar.length_squared() > 0.0001 and not enclosed.has(phase + side) and int(entry.frames) >= 6:
							var measured := _enclosure(skeleton, skins[side], handle, bar, span)
							measured.phase = phase
							measured.side = side
							measured.second = props._jug_clock
							enclosed[phase + side] = measured
						if crook.distance_to(handle) > float(worst.handle_outside_crook_m):
							worst.handle_outside_crook_m = crook.distance_to(handle)
							worst.handle_outside_crook_at = "%s %s %.2f s, wrist %.3f m from the handle" % [phase, side, props._jug_clock, Vector3(wrists[side]).distance_to(handle)]
			worst.least_closure_while_moving = minf(worst.least_closure_while_moving, best)
			if best < CLOSED:
				worst.moved_while_open = maxf(worst.moved_while_open, maxf(jug_moved, bucket_moved))
				if not entry.has("open_carry"):
					entry.open_carry = {"closure": best, "second": props._jug_clock}
		if REACH.has(phase):
			entry.object_moved_m = maxf(entry.object_moved_m, jug_moved if phase == "grasp_full_jug" else bucket_moved)
		if RELEASE.has(phase):
			var side: String = RELEASE[phase]
			if not entry.hand_left and Vector3(wrists[side]).distance_to(phase_start_wrist[side]) > 0.025:
				entry.hand_left = true
				entry.closure_when_leaving = flexion[side]
		rows.append({"second": props._jug_clock, "phase": phase, "left": flexion.L, "right": flexion.R, "left_turn_deg": turns.L, "right_turn_deg": turns.R})
		last_phase = phase
		last_jug = jug
		last_bucket = bucket
		if not frames_dir.is_empty() and not stills.is_empty():
			if props._jug_clock >= float(stills[0]):
				await _still(skeleton, float(stills.pop_front()), phase, props.get_meta("hand_contacts", {}))
				if stills.is_empty():
					break
		elif not frames_dir.is_empty() and frame % every == 0:
			var sides: Array = ["L", "R"]
			if camera_mode == "close" and (phase in ["release_jug", "grasp_full_jug", "place_jug"]):
				sides = ["L"]
			elif camera_mode == "close" and (REACH.has(phase) or RELEASE.has(phase) or phase in CRANK or phase == "fill_bucket"):
				sides = ["R"]
			_aim(skeleton, world._player, sides)
			await _draw("%s/%s-%05d.png" % [frames_dir, camera_mode, shot])
	if not frames_dir.is_empty() and not stills.is_empty() or (stills.is_empty() and shot > 0 and props.jug_animating()):
		_finish({"frames": shot, "stills_only": true})
		return
	_check(not props.jug_animating(), "The complete errand terminates through the real player controller")
	for phase: String in REACH.keys() + RELEASE.keys() + CRANK + ["place_jug", "recover_bucket", "pour_into_jug", "return_bucket", "lift_full_jug"]:
		_check(phases.has(phase), "The errand ran " + phase)
	for phase: String in REACH:
		if not phases.has(phase):
			continue
		var side: String = REACH[phase]
		var entry: Dictionary = phases[phase]
		_check(float(entry.first[side]) <= OPEN, "%s: the %s hand reaches open (closure %.2f)" % [phase, side, entry.first[side]])
		_check(float(entry.last[side]) >= CLOSED, "%s: the %s hand has closed when it arrives (closure %.2f)" % [phase, side, entry.last[side]])
		_check(float(entry.object_moved_m) <= MOVED_M, "%s: nothing moves before the fingers have closed (%.1f mm)" % [phase, float(entry.object_moved_m) * 1000.0])
	for phase: String in RELEASE:
		if not phases.has(phase):
			continue
		var side: String = RELEASE[phase]
		var entry: Dictionary = phases[phase]
		_check(bool(entry.hand_left), "%s: the %s hand leaves the handle" % [phase, side])
		_check(float(entry.get("closure_when_leaving", 1.0)) <= OPEN, "%s: the %s hand has opened before it leaves (closure %.2f)" % [phase, side, float(entry.get("closure_when_leaving", 1.0))])
		_check(float(entry.last[side]) <= OPEN, "%s: the %s hand ends open (closure %.2f)" % [phase, side, entry.last[side]])
	_check(float(worst.moved_while_open) <= 0.0, "Jug, bucket and crank move only in a closed hand at its handle (least closure while moving %.2f)" % float(worst.least_closure_while_moving))
	for phase: String in phases:
		if (phases[phase] as Dictionary).has("open_carry"):
			var carry: Dictionary = phases[phase].open_carry
			_check(false, "%s at %.2f s: the object moves in a hand closed only %.2f" % [phase, float(carry.second), float(carry.closure)])
	_check(float(worst.handle_outside_crook_m) <= 0.015, "Every held handle lies in the crook of the closed hand, not beside the wrist (worst %.1f mm: %s)" % [float(worst.handle_outside_crook_m) * 1000.0, str(worst.handle_outside_crook_at)])
	_check(enclosed.size() >= 8, "The hand's reach around its handle was measured on the skin in %d holds" % enclosed.size())
	for key: String in enclosed:
		var hold: Dictionary = enclosed[key]
		_check(float(hold.around_deg) >= MIN_AROUND_DEG and float(hold.sunk_share) <= MAX_SUNK_SHARE, "%s %s: the hand reaches around its handle and does not sink into it (%.0f degrees of the bar, %.0f %% of the nearby skin sunk into it)" % [hold.phase, hold.side, float(hold.around_deg), float(hold.sunk_share) * 100.0])
	_check(float(worst.hand_turn_deg) <= MAX_HAND_TURN_DEG, "No hand on a handle flips between two samples (worst %.1f degrees: %s)" % [float(worst.hand_turn_deg), str(worst.hand_turn_at)])
	_check(float(worst.wrist_step_m) <= MAX_WRIST_STEP_M, "No wrist on a handle jumps between two samples (worst %.1f mm: %s)" % [float(worst.wrist_step_m) * 1000.0, str(worst.wrist_step_at)])
	_check(body_skin.size() >= 3000 and bucket_frames >= 60, "Trunk, head and legs were measured against the held bucket (%d skin points in %d samples)" % [body_skin.size(), bucket_frames])
	_check(float(worst.body_in_bucket_m) <= MAX_BODY_IN_BUCKET_M, "Bucket, bail and rope never pass through the carrier's trunk, head or legs (deepest %.1f cm in %d samples: %s)" % [float(worst.body_in_bucket_m) * 100.0, int(worst.body_in_bucket_frames), str(worst.body_in_bucket_at)])
	_check(jug_points.size() >= 200, "The jug was measured against the held bucket (%d points)" % jug_points.size())
	_check(float(worst.bucket_in_world_m) <= MAX_BODY_IN_BUCKET_M, "The held bucket never passes through the jug, the winding axle or a post (deepest %.1f cm: %s)" % [float(worst.bucket_in_world_m) * 100.0, str(worst.bucket_in_world_at)])
	_check(float(worst.body_in_well_m) <= MAX_BODY_IN_BUCKET_M, "Trunk, head and legs never pass through the winding axle or its posts (deepest %.1f cm: %s)" % [float(worst.body_in_well_m) * 100.0, str(worst.body_in_well_at)])
	var on_work := float(gaze.on_work) / float(maxi(int(gaze.samples), 1))
	gaze.mean_deg = float(gaze.sum_deg) / float(maxi(int(gaze.samples), 1))
	_check(int(gaze.samples) >= 600 and on_work >= MIN_GAZE_SHARE, "The head is turned to the work in %.0f %% of %d samples (on average %.0f degrees off, at worst %.0f degrees: %s)" % [on_work * 100.0, int(gaze.samples), float(gaze.mean_deg), float(gaze.worst_deg), str(gaze.worst_at)])
	_check(float(gaze.fastest_step_deg) <= MAX_HEAD_STEP_DEG, "The head never snaps between two samples (fastest %.1f degrees: %s)" % [float(gaze.fastest_step_deg), str(gaze.fastest_at)])
	_check(props.full_jug_carried(), "The full jug returns to carry")
	_check(_flexion(skeleton, "L") >= CLOSED, "The carrying left hand stays closed on the jug afterwards (closure %.2f)" % _flexion(skeleton, "L"))
	for phase: String in winding:
		var hold: Dictionary = winding[phase]
		_check(hold.frames >= 30 and hold.touch_samples >= 5 and hold.depth_m <= MAX_SKIN_IN_SOLID_M and hold.near_m <= 0.004, "%s: real hand and arm clear the rotating wood and the skin stays on the finite peg (%d samples, %.1f mm inside, %.1f mm gap)" % [phase,hold.touch_samples,hold.depth_m*1000.0,hold.near_m*1000.0])
	# Real skin against the real triangles of well and jug: the handles' own
	# meshes, not the bars the enclosure pre-check models.
	_check(solids.size() >= 8 and solid_samples >= 600, "The skin was measured against %d closed meshes of well and jug in %d samples" % [solids.size(), solid_samples])
	for group: String in ["hand L", "hand R", "arms", "trunk, head and legs"]:
		var deepest := {"depth_m": 0.0}
		var over := 0
		for key: String in in_solid:
			if str(in_solid[key].get("group", "")) != group:
				continue
			over += int(in_solid[key].over)
			if float(in_solid[key].depth_m) > float(deepest.depth_m):
				deepest = in_solid[key]
		var where := "nothing met" if float(deepest.depth_m) <= 0.0 else "deepest %.1f mm in %s at %s %.2f s, %s, %d samples over %.0f mm" % [float(deepest.depth_m) * 1000.0, str(deepest.what), str(deepest.phase), float(deepest.second), str(deepest.joint), over, MAX_SKIN_IN_SOLID_M * 1000.0]
		_check(float(deepest.depth_m) <= MAX_SKIN_IN_SOLID_M, "The skin of %s never lies inside a solid of well or jug (%s)" % [group, where])
	_finish({"phases": phases, "worst": worst, "enclosure": enclosed.values(), "body_in_bucket": through_by_phase, "gaze": gaze, "body_skin_points": body_skin.size(), "bucket_samples": bucket_frames, "jug_points": jug_points.size(),
		"winding_contact": winding, "skin_in_solids": {"limit_m": MAX_SKIN_IN_SOLID_M, "samples": solid_samples, "meshes": solids.map(func(solid: Dictionary) -> String: return str(solid.name)), "met": in_solid.values()}, "dump": dumps, "timeline": rows, "frames": shot})


func _finish(extra: Dictionary) -> void:
	var report := {"schema": "imperathen.i01-well-grip/v1", "android_device_test": false, "graphical": not frames_dir.is_empty(),
		"probe_open_hands": open_hands, "probe_no_work_gaze": no_work_gaze, "figure": "hero_meshy_italia_civil_0.glb", "checks": checks, "failures": failures}
	report.merge(extra)
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(report, " ") + "\n")
	print("I01_WELL_GRIP_RESULT checks=%d failures=%d frames=%d" % [checks, failures.size(), shot])
	print("I01_WELL_GRIP_PASS" if failures.is_empty() and checks > 0 else "I01_WELL_GRIP_FAIL")
	quit(0 if failures.is_empty() and checks > 0 else 1)
