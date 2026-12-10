extends RefCounted
## Resolve a camera volume before and after smoothing. Vector3.INF means no
## verified local placement is available; callers must not apply that value.

const RADIUS := 0.24
const MARGIN := 0.015
const CONTACT_GAP := 0.005
const RECOVERY_LIMIT := 1.0
const RECOVERY_STEPS := 8
## Lens feelers: geometry this close in front of the lens at the image edge
## (an open door leaf, a post) covers a large wedge of the frame although the
## boom sweep from the actor to the lens is clear.
const LENS_FEELER_LENGTH := 0.9
const LENS_FEELER_SPREAD: Array[float] = [-0.85, -0.45, 0.45, 0.85]
const LENS_SIDE_STEPS: Array[float] = [0.15, 0.3, 0.45]
const LENS_PUSH_STEPS: Array[float] = [0.2, 0.4, 0.6]
var _shape := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _last_clear := Vector3.INF


func _init() -> void:
	_shape.radius = RADIUS
	_query.shape = _shape
	_query.margin = MARGIN
	_query.collision_mask = 1
	_query.collide_with_areas = false
	_query.collide_with_bodies = true


func reset() -> void:
	_last_clear = Vector3.INF


## Keep the person in frame after the collision solver changes the boom.
## The free shoulder view retains its authored horizon/path composition.
## A short boom needs a closer focus; merely turning the old distant target
## can still push the torso below the image when the lens is near the actor.
static func shoulder_target(anchor: Vector3, wanted: Vector3, placed: Vector3,
		authored_target: Vector3) -> Vector3:
	if not authored_target.is_finite():
		return anchor if anchor.is_finite() else Vector3.ZERO
	if not anchor.is_finite() or not wanted.is_finite() or not placed.is_finite() \
		or not (wanted-anchor).is_finite() or not (placed-anchor).is_finite():
		return authored_target
	if placed.is_equal_approx(wanted):
		return authored_target
	var wanted_planar := Vector3(wanted.x-anchor.x,0.0,wanted.z-anchor.z)
	var placed_planar := Vector3(placed.x-anchor.x,0.0,placed.z-anchor.z)
	var wanted_distance := wanted_planar.length()
	var placed_distance := placed_planar.length()
	if wanted_distance <= 0.0001 or placed_distance <= 0.0001:
		return anchor
	var yaw := wanted_planar.signed_angle_to(placed_planar,Vector3.UP)
	# Preserve the distant look target above 95% of the requested boom.
	# Below 55%, centre the upper body instead of aiming past the person.
	var horizon_weight := smoothstep(0.55,0.95,placed_distance/wanted_distance)
	return anchor+(authored_target-anchor).rotated(Vector3.UP,yaw)*horizon_weight


func place(space: PhysicsDirectSpaceState3D, anchor: Vector3, wanted: Vector3,
		previous: Vector3, smoothing: float, excluded: Array[RID] = [], minimum_planar_distance: float = 0.0,
		look_point: Vector3 = Vector3.INF, half_fov: float = 0.0) -> Vector3:
	_query.exclude = excluded
	if not anchor.is_finite() or not wanted.is_finite() or not is_finite(smoothing):
		return _verified_history(space,previous)
	var sweep_anchor := anchor
	# cast_motion ignores initial overlaps. Retain verified history, or recover
	# a clear origin locally before using any motion cast.
	if not _clear(space,anchor):
		var history := _verified_history(space,previous)
		if history.is_finite():
			return history
		sweep_anchor = _recover_anchor(space,anchor,wanted)
		if not sweep_anchor.is_finite():
			return Vector3.INF
	var safe := _sweep(space,sweep_anchor,wanted)
	# Settle the lens before smoothing so the smoothed camera converges on a
	# stable, unobstructed view instead of oscillating against the feelers.
	if look_point.is_finite() and is_finite(half_fov) and half_fov > 0.0:
		safe = _clear_lens(space,sweep_anchor,anchor,safe,look_point,half_fov,excluded,minimum_planar_distance)
	if previous.is_finite():
		safe = _sweep(space,sweep_anchor,previous.lerp(safe,clampf(smoothing,0.0,1.0)))
	# A world-clear camera can still be unusably close to the excluded
	# player. Try bounded shoulder alternatives only for a normal person
	# camera; every proposed pose must pass the same original volume sweep.
	if is_finite(minimum_planar_distance) and minimum_planar_distance > 0.0 and _planar_distance(safe,anchor) < minimum_planar_distance:
		safe = _spaced_shoulder(space,sweep_anchor,anchor,wanted,previous,safe,minimum_planar_distance)
	_last_clear = safe
	return safe


## Side of the image that world geometry close in front of the lens covers:
## -1 left, 1 right, 2 both, 0 clear. Feelers run at lens height across the
## horizontal field of view and test the same world layer as the volume.
func lens_blocked_side(space: PhysicsDirectSpaceState3D, lens: Vector3, look_point: Vector3,
		half_fov: float, excluded: Array[RID] = []) -> int:
	var forward := look_point-lens
	forward.y = 0.0
	if not lens.is_finite() or not forward.is_finite() or forward.length_squared() < 0.0001 \
			or not is_finite(half_fov) or half_fov <= 0.0:
		return 0
	forward = forward.normalized()
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = _query.collision_mask
	ray.exclude = excluded
	ray.collide_with_areas = false
	ray.collide_with_bodies = true
	var left := false
	var right := false
	for spread: float in LENS_FEELER_SPREAD:
		# A positive rotation about UP turns left; positive spread looks right.
		ray.from = lens
		ray.to = lens+forward.rotated(Vector3.UP,-spread*half_fov)*LENS_FEELER_LENGTH
		if space.intersect_ray(ray).is_empty():
			continue
		if spread < 0.0:
			left = true
		else:
			right = true
	if left and right:
		return 2
	return -1 if left else (1 if right else 0)


## Move a swept camera off geometry that stands in front of the lens: first
## sideways away from the covered image edge, then in along the boom. Every
## candidate must be reachable by the same volume sweep and keep the person
## spacing; when none qualifies the verified placement stays unchanged.
func _clear_lens(space: PhysicsDirectSpaceState3D, sweep_anchor: Vector3, anchor: Vector3,
		placed: Vector3, look_point: Vector3, half_fov: float, excluded: Array[RID],
		minimum_planar_distance: float) -> Vector3:
	var side := lens_blocked_side(space,placed,look_point,half_fov,excluded)
	if side == 0:
		return placed
	var forward := look_point-placed
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return placed
	var right := forward.normalized().cross(Vector3.UP)
	var candidates: Array[Vector3] = []
	if side != 2:
		for step: float in LENS_SIDE_STEPS:
			candidates.append(placed-right*float(side)*step)
	var boom := anchor-placed
	for step: float in LENS_PUSH_STEPS:
		if boom.length() > step+RADIUS:
			candidates.append(placed+boom.normalized()*step)
	for candidate: Vector3 in candidates:
		if minimum_planar_distance > 0.0 and _planar_distance(candidate,anchor) < minimum_planar_distance:
			continue
		# Use the swept point itself: a contact stop can lie within millimetres
		# of an overlapping candidate, and only the swept point is verified.
		var reached := _sweep(space,sweep_anchor,candidate)
		if reached.distance_to(candidate) > 0.01 or not _clear(space,reached):
			continue
		if lens_blocked_side(space,reached,look_point,half_fov,excluded) == 0:
			return reached
	return placed


func _planar_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()


func _spaced_shoulder(space: PhysicsDirectSpaceState3D, sweep_anchor: Vector3,
		anchor: Vector3, wanted: Vector3, previous: Vector3, fallback: Vector3, minimum: float) -> Vector3:
	var planar := Vector3(wanted.x-anchor.x,0.0,wanted.z-anchor.z)
	if planar.length() < minimum:
		return fallback
	# Retain a previous viable shoulder while the direct boom is blocked,
	# but do not retain an arbitrarily distant view after player movement.
	if previous.is_finite() and _planar_distance(previous,anchor) >= minimum and previous.distance_to(anchor) <= wanted.distance_to(anchor)+0.25:
		var retained := _sweep(space,sweep_anchor,previous)
		if retained.distance_to(previous) <= 0.01 and _planar_distance(retained,anchor) >= minimum:
			return retained
	var distance := minf(planar.length(),minimum+0.65)
	var rise := clampf(wanted.y-anchor.y,0.15,0.85)
	for angle: float in [45.0,-45.0,75.0,-75.0,105.0,-105.0]:
		var alternate := anchor+planar.normalized().rotated(Vector3.UP,deg_to_rad(angle))*distance+Vector3.UP*rise
		var candidate := _sweep(space,sweep_anchor,alternate)
		if _planar_distance(candidate,anchor) >= minimum:
			return candidate
	# A truly cramped room may have no spaced pose. Preserve the verified
	# collision-free fallback; never force the camera through a wall.
	return fallback


func _verified_history(space: PhysicsDirectSpaceState3D, previous: Vector3) -> Vector3:
	if previous.is_finite() and _clear(space,previous):
		_last_clear = previous
		return previous
	if _last_clear.is_finite() and _clear(space,_last_clear):
		return _last_clear
	return Vector3.INF


func _recover_anchor(space: PhysicsDirectSpaceState3D, anchor: Vector3,
		wanted: Vector3) -> Vector3:
	var candidate := anchor
	for iteration in RECOVERY_STEPS:
		if _clear(space,candidate):
			return candidate
		# _clear prepared the same stationary query. Contact pairs are ordered
		# query-shape point, obstacle point; their difference separates them.
		var contacts := space.collide_shape(_query,16)
		var correction := Vector3.ZERO
		for pair_index in range(0,contacts.size()-1,2):
			var separation: Vector3 = contacts[pair_index+1]-contacts[pair_index]
			if separation.is_finite() and separation.length_squared() > correction.length_squared():
				correction = separation
		if correction.length_squared() <= 0.00000001:
			break
		candidate += correction + correction.normalized()*(MARGIN+CONTACT_GAP)
		if not candidate.is_finite() or candidate.distance_squared_to(anchor) > RECOVERY_LIMIT*RECOVERY_LIMIT:
			break
	if candidate.is_finite() and candidate.distance_squared_to(anchor) <= RECOVERY_LIMIT*RECOVERY_LIMIT and _clear(space,candidate):
		return candidate
	# Backends may report an overlap without usable contact depths. The fixed
	# local search is bounded; every accepted position is verified separately.
	var preferred := (wanted-anchor).normalized()
	for distance: float in [RADIUS+MARGIN+CONTACT_GAP,0.5,RECOVERY_LIMIT]:
		if preferred.is_finite() and not preferred.is_zero_approx():
			candidate = anchor+preferred*distance
			if _clear(space,candidate):
				return candidate
		for x in range(-1,2):
			for y in range(-1,2):
				for z in range(-1,2):
					if x == 0 and y == 0 and z == 0:
						continue
					candidate = anchor+Vector3(x,y,z).normalized()*distance
					if _clear(space,candidate):
						return candidate
	return Vector3.INF


func _clear(space: PhysicsDirectSpaceState3D, point: Vector3) -> bool:
	if not point.is_finite():
		return false
	_query.transform = Transform3D(Basis.IDENTITY,point)
	_query.motion = Vector3.ZERO
	return space.intersect_shape(_query,1).is_empty()


func _sweep(space: PhysicsDirectSpaceState3D, anchor: Vector3, wanted: Vector3) -> Vector3:
	var motion := wanted-anchor
	var length := motion.length()
	if not is_finite(length) or length <= 0.000001:
		return anchor
	_query.transform = Transform3D(Basis.IDENTITY,anchor)
	_query.motion = motion
	var fractions := space.cast_motion(_query)
	if fractions.size() != 2 or not is_finite(fractions[0]):
		return anchor
	var distance := length*clampf(fractions[0],0.0,1.0)
	if fractions[0] < 1.0:
		distance = maxf(0.0,distance-CONTACT_GAP)
	var candidate := anchor+motion*(distance/length)
	if _clear(space,candidate):
		return candidate
	# The caller verified the origin; narrow the same unobstructed segment.
	var lower := 0.0
	var upper := distance/length
	for iteration in 12:
		var middle := (lower+upper)*0.5
		if _clear(space,anchor+motion*middle):
			lower = middle
		else:
			upper = middle
	return anchor+motion*lower
