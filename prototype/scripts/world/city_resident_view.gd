extends Node3D
const PedestrianStep := preload("res://scripts/world/pedestrian_step.gd")
## Spatial presentation of the saved population. The commuter's clock, route,
## place of work and identity all belong to CityLife. Only nearby bodies exist.
const Life = preload("res://scripts/domain/city_life.gd")
const Population = preload("res://scripts/domain/city_population.gd")
const Figure = preload("res://scripts/visuals/village_person.gd")
const CastReport := preload("res://scripts/visuals/adult_cast_report.gd")
const Activities := preload("res://scripts/visuals/resident_activity.gd")
# Higher profiles allow denser true simulated people, not duplicate extras.
# The limits are QA candidates, not verified Fold7 frame-time claims.
const LIMITS := {"low": 3, "balanced": 8, "high": 16, "very_high": 24}
const ENTER_RANGE := 48.0
const LEAVE_RANGE := 58.0
const SCAN_PER_STEP := 24
const SEARCH_BUDGET_USEC := 450

var life: Life
var observer: CharacterBody3D
var camera: Camera3D
var profile := "balanced"
var actors := {}
var _cursor := 0
var _social_clock := 0.0
var _capsule := CapsuleShape3D.new()

func setup(source: Life, player: CharacterBody3D, view: Camera3D, quality: String) -> void:
	life = source
	observer = player
	camera = view
	profile = quality
	_capsule.radius = 0.25
	_capsule.height = 1.68

func _physics_process(delta: float) -> void:
	if life == null or not is_instance_valid(observer):
		return
	if not is_finite(delta) or delta <= 0.0:
		return
	var now := int(life.state.t)
	# A graphics downgrade must actually reduce the active pool. Retire at
	# most one distant body per frame; the underlying residents remain saved.
	var limit := int(LIMITS.get(profile,8))
	if actors.size() > limit:
		var furthest := -1
		var farthest_distance := -1.0
		for person: int in actors:
			var body: CharacterBody3D = actors[person]
			var distance := observer.global_position.distance_squared_to(body.global_position)
			if distance > farthest_distance or (distance == farthest_distance and person > furthest):
				farthest_distance = distance
				furthest = person
		if furthest >= 0:
			_retire(furthest)
	for person: int in actors.keys():
		var actor: CharacterBody3D = actors[person]
		if life.is_indoors(person, now) or observer.global_position.distance_squared_to(actor.global_position) > LEAVE_RANGE * LEAVE_RANGE:
			_retire(person)
			continue
		# CityLife anchors are city-local; physics velocities use world axes.
		var target := to_global(_target(person, now))
		var way := target - actor.global_position
		way.y = 0.0
		# A long calendar skip changes the projection immediately. Re-stream
		# the person at the new place instead of crossing intervening walls.
		if way.length_squared() > 36.0:
			_retire(person)
			continue
		var speed := float(life.walk_speed_cm(person)) / 100.0
		var figure: Figure = actor.get_node("Figure")
		var local_way := global_transform.basis.inverse() * way
		var remaining := INF if life.is_walking(person, now) else way.length()
		# When a scheduled journey opens, the first foot can take a short
		# weight-transfer step as the torso turns (at most 0.5 mm at 60 Hz).
		var step := global_transform.basis * PedestrianStep.toward(figure, local_way.limit_length(speed * delta), figure.speed, delta, 4.5, remaining, 0.03)
		actor.velocity = Vector3(step.x / delta, -0.4 if actor.is_on_floor() else actor.velocity.y - 19.6 * delta, step.z / delta)
		var before_world := actor.global_position
		actor.move_and_slide()
		var world_movement := actor.global_position - before_world
		var actual_speed := Vector2(world_movement.x,world_movement.z).length() / delta
		figure.drive(actual_speed)
		actor.set_meta("actual_speed",actual_speed)
	_social_clock += delta
	var refresh_contact := _social_clock >= 0.20
	if refresh_contact:
		_social_clock = 0.0
	_update_visible_activities(now,delta,refresh_contact)
	# Bound the search independently of total city size and spread model
	# instantiation across physics frames.
	var count: int = life.state.residents.size()
	var started := Time.get_ticks_usec()
	for scan in mini(count, SCAN_PER_STEP):
		if scan > 0 and Time.get_ticks_usec() - started >= SEARCH_BUDGET_USEC:
			break
		var person := _cursor
		_cursor = (_cursor + 1) % count
		if actors.has(person) or life.is_indoors(person, now):
			continue
		var resident: Dictionary = life.state.residents[person]
		if life.age(resident) < 18:
			continue # The current resident rig has adult proportions.
		var foot := life.position_of(person, now)
		var distance := observer.global_position.distance_squared_to(to_global(foot))
		if distance > ENTER_RANGE * ENTER_RANGE:
			continue
		var replace := -1
		if actors.size() > limit:
			break
		if actors.size() >= limit:
			# A closer pedestrian can enter a full pool. The margin keeps
			# neighbours at nearly equal distances from trading slots.
			var worst := distance + 36.0
			for other: int in actors:
				var d := observer.global_position.distance_squared_to((actors[other] as Node3D).global_position)
				if d > worst:
					worst = d
					replace = other
			if replace < 0:
				continue
		if _materialize(person, resident, foot):
			if replace >= 0:
				_retire(replace)
			break

func _update_visible_activities(now: int, delta: float, refresh_contact: bool) -> void:
	# Only the bounded pool of actual streamed residents is considered.
	# A buyer can address a vendor even though the vendor's domain with
	# field is not reciprocal; never invent a partner from proximity alone.
	var requests := {}
	var buyers := {}
	for person: int in actors:
		var resident: Dictionary = life.state.residents[person]
		var peer := Activities.partner_id(resident,now)
		if peer < 0 or peer == person or not actors.has(peer):
			continue
		var actor: CharacterBody3D = actors[person]
		var other_body: CharacterBody3D = actors[peer]
		if life.is_walking(person,now) or life.is_walking(peer,now) or float(actor.get_meta("actual_speed",0.0)) > 0.06 or float(other_body.get_meta("actual_speed",0.0)) > 0.06:
			continue
		if actor.global_position.distance_to(other_body.global_position) > 2.8 or not actor.is_visible_in_tree() or not other_body.is_visible_in_tree():
			continue
		requests[person] = peer
		if resident.get("act","") == "shop" and int(resident.get("step",0)) == 2:
			buyers[person] = true
	var pairs := Activities.conversation_pairs(requests,buyers)
	for person: int in actors:
		var resident: Dictionary = life.state.residents[person]
		var actor: CharacterBody3D = actors[person]
		var figure: Figure = actor.get_node("Figure")
		var moving := float(actor.get_meta("actual_speed",0.0)) > 0.06 or life.is_walking(person,now)
		figure.set_resident_prop(Activities.city_prop(resident,now))
		var other := int(pairs.get(person,-1))
		var partner: Figure
		if not moving and other >= 0 and actors.has(other):
			var other_body: CharacterBody3D = actors[other]
			if float(other_body.get_meta("actual_speed",0.0)) <= 0.06 and not life.is_walking(other,now) and actor.global_position.distance_to(other_body.global_position) <= 2.8:
				var other_figure := other_body.get_node("Figure") as Figure
				var start := figure.gaze_anchor()
				var finish := other_figure.gaze_anchor()
				if start.is_finite() and finish.is_finite():
					if refresh_contact or int(actor.get_meta("contact_peer",-1)) != other:
						var exclusions: Array[RID] = [actor.get_rid(),other_body.get_rid()]
						var ray := PhysicsRayQueryParameters3D.create(start,finish,1,exclusions)
						var torso_ray := PhysicsRayQueryParameters3D.create(actor.global_position + Vector3.UP * 0.85,other_body.global_position + Vector3.UP * 0.85,1,exclusions)
						var space := get_world_3d().direct_space_state
						actor.set_meta("contact_clear",space.intersect_ray(ray).is_empty() and space.intersect_ray(torso_ray).is_empty())
						actor.set_meta("contact_peer",other)
					if bool(actor.get_meta("contact_clear",false)):
						partner = other_figure
		if moving or other < 0 or not actors.has(other):
			actor.set_meta("contact_peer",-1)
		figure.set_gaze_target(partner)
		var talking := is_instance_valid(partner) and Activities.speaker(person,other,now) == person
		if bool(actor.get_meta("activity_speaking",false)) and not talking:
			figure.set_conversation_focus(false)
		actor.set_meta("activity_speaking",talking)
		if is_instance_valid(partner):
			var offset := partner.global_position - figure.global_position
			if Vector2(offset.x,offset.z).length() > .12:
				figure.rotation.y = rotate_toward(figure.rotation.y,atan2(-offset.x,-offset.z),delta*2.8)
			if talking:
				figure.keep_talking()
		elif not moving and Activities.standing_work(resident,now):
			figure.keep_working()
		actor.set_meta("visible_activity","walking" if moving else str(resident.act))


func _target(person: int, now: int) -> Vector3:
	var resident: Dictionary = life.state.residents[person]
	if now >= int(resident.arr):
		return life.slot_position(resident.at, int(resident.slot))
	# A loaded porter can wait 60 seconds before departure. is_walking()
	# is false during loading, but the actor is still at the source, not at
	# the destination slot. Respect that phase and never prematurely re-stream.
	if now < int(resident.dep):
		return life.position_of(person, now)
	# Follow toward the next simulation sample only after actual departure.
	return life.position_of(person, now + 1)

func _materialize(person: int, resident: Dictionary, point: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var world_point := to_global(point)
	var ray := PhysicsRayQueryParameters3D.create(world_point + Vector3.UP * 0.65, world_point + Vector3.DOWN * 0.95, 1)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.70:
		return false
	var foot: Vector3 = hit.position
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = _capsule
	fit.collision_mask = 3
	fit.transform.origin = foot + Vector3.UP * (0.5 * _capsule.height + 0.012)
	if not space.intersect_shape(fit, 1).is_empty():
		return false
	var actor := CharacterBody3D.new()
	actor.name = Population.resident_id(person)
	actor.set_meta("resident_name", str(resident.name))
	actor.collision_layer = 2
	actor.collision_mask = 3
	actor.floor_snap_length = 0.24
	actor.position = to_local(foot + Vector3.UP * 0.003)
	var shape := CollisionShape3D.new()
	shape.shape = _capsule
	shape.position.y = _capsule.height / 2.0
	actor.add_child(shape)
	add_child(actor)
	var figure := Figure.new()
	figure.name = "Figure"
	figure.profile = profile
	figure.position.y = 0.90
	figure.rotation.y = life.slot_facing(resident.at, int(resident.slot))
	actor.add_child(figure)
	var appearance := "civilian_woman" if resident.female else ("elder" if life.age(resident) >= 62 else "civilian_man")
	figure.configure_resident(resident.origin, life.age(resident), appearance, int(resident.look), camera, Population.resident_id(person), str(resident.role), int(resident.tier))
	if life.age(resident) >= 18:
		CastReport.note_unnamed(figure, "city_residents", str(resident.role), Population.resident_id(person))
	actor.set_meta("profession",str(resident.role))
	actors[person] = actor
	return true

func _retire(person: int) -> void:
	var actor: CharacterBody3D = actors[person]
	actors.erase(person)
	remove_child(actor)
	actor.queue_free()
