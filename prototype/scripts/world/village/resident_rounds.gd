extends RefCounted
## Named residents act out what they decided: a visit next door, a guard's beat.
##
## The behaviour model already chooses "socialize" and "patrol" for the named
## people of Valdora; their bodies used to stay at the post all the same. Here
## the body follows the decision. Someone looking for company walks over to the
## nearest neighbour and stays for the talk; the guard walks a short beat.
##
## The post stays the person's place in the story. Nobody leaves it while the
## story needs them there, and everybody walks back to it. Presentation only:
## nothing is saved and no trust, goods or quest progress depends on a round.
const Route := preload("res://scripts/world/village/mission_route.gd")

const WALK_SPEED := 1.15
## A neighbour further away than this is not "next door".
const VISIT_REACH := 14.0
## Close enough to talk (the talks need 1.6 m), not in each other's face.
const VISIT_GAP := 1.3
const VISIT_SECONDS := 50.0
const BEAT_METRES := 6.0
const BEAT_PAUSE := 6.0
const ARRIVAL := 0.18
## How long a walker may make no headway before the round is given up.
const STUCK_SECONDS := 2.0
const STUCK_METRES := 0.25
## At the post between two rounds.
const REST_SECONDS := 22.0
## A decision has to hold this long before the body turns round for it.
const PATIENCE := 4.0

var _rounds: Dictionary = {}


func away(id: String) -> bool:
	return str(_rounds.get(id, {}).get("phase", "home")) != "home"


func walking(id: String) -> bool:
	return str(_rounds.get(id, {}).get("phase", "home")) in ["going", "returning"]


func phase(id: String) -> String:
	return str(_rounds.get(id, {}).get("phase", "home"))


func host(id: String) -> String:
	return str(_rounds.get(id, {}).get("host", "")) if away(id) else ""


## The story moved this person, or took them over: the round is over where it stands.
func forget(id: String) -> void:
	_rounds.erase(id)


func keeps_post(id: String, post: Vector3) -> bool:
	return not _rounds.has(id) or (_rounds[id].get("post", post) as Vector3).distance_to(post) < 0.05


## One step of this person's round. `neighbours` are the people who stand at
## their own post right now, by id, with their place. Returns the walking speed
## the body really made, for its gait.
func advance(id: String, actor: CharacterBody3D, post: Vector3, activity: String, may_leave: bool, neighbours: Dictionary, now: float, delta: float) -> float:
	var round: Dictionary = _rounds.get(id, {})
	var here := Vector2(actor.position.x, actor.position.z)
	match str(round.get("phase", "home")):
		"home":
			if not may_leave or now < float(round.get("rest_until", 0.0)):
				return 0.0
			var goal := Vector2.INF
			var host_id := ""
			var path := PackedVector2Array()
			if activity == "socialize":
				host_id = _next_door(id, here, neighbours)
				if not host_id.is_empty():
					var there: Vector3 = neighbours[host_id]
					var from_host := here - Vector2(there.x, there.z)
					goal = Vector2(there.x, there.z) + from_host.normalized() * VISIT_GAP
					path = _path(here, goal)
			elif activity == "patrol":
				var beats := beat_goals(here, now)
				for beat: Vector2 in beats:
					path = _path(here, beat)
					if not path.is_empty():
						break
				goal = beats[0]
			if goal == Vector2.INF:
				return 0.0
			if path.is_empty():
				_rounds[id] = {"phase":"home", "rest_until":now + REST_SECONDS}
				return 0.0
			_rounds[id] = {"phase":"going", "kind":activity, "host":host_id, "post":post, "path":path, "index":0,
				"headway_at":now, "headway_from":here, "changed_at":-1.0, "turn":actor.rotation.y}
			return 0.0
		"going":
			if not may_leave or _changed_mind(round, activity, now):
				_turn_home(id, actor, now)
				return 0.0
			if _stuck(round, here, now):
				_turn_home(id, actor, now)
				return 0.0
			var speed := _walk(actor, round, delta)
			if int(round.index) >= (round.path as PackedVector2Array).size():
				round.phase = "there"
				round.until = now + (BEAT_PAUSE if str(round.kind) == "patrol" else VISIT_SECONDS)
			return speed
		"there":
			var host_id := str(round.get("host", ""))
			var host_left := not host_id.is_empty() and not neighbours.has(host_id)
			if not host_id.is_empty() and not host_left:
				var there: Vector3 = neighbours[host_id]
				var to_host := Vector2(there.x, there.z) - here
				if to_host.length() > 0.1:
					actor.rotation.y = rotate_toward(actor.rotation.y, atan2(-to_host.x, -to_host.y), minf(delta, 0.1) * 3.2)
			if not may_leave or host_left or now >= float(round.until) or _changed_mind(round, activity, now):
				_turn_home(id, actor, now)
			return 0.0
		"returning":
			if _stuck(round, here, now):
				round.tries = int(round.get("tries", 0)) + 1
				if int(round.tries) >= 2:
					_arrive_home(id, actor, now)
					return 0.0
				round.path = _path(here, Vector2((round.post as Vector3).x, (round.post as Vector3).z))
				round.index = 0
			var speed := _walk(actor, round, delta)
			if int(round.index) >= (round.path as PackedVector2Array).size():
				_arrive_home(id, actor, now)
			return speed
	return 0.0


## Where a guard's beat may lead, best first. From an outlying post it goes a
## short way in toward the square. A post close to the square (Severus stands
## exactly 7 m from it) walks along the ring instead, to one side and on the
## next round to the other; it never leads into the square itself.
static func beat_goals(here: Vector2, now: float) -> Array[Vector2]:
	var inward := -here
	if inward.length() > BEAT_METRES + 1.0:
		return [here + inward.normalized() * BEAT_METRES]
	var along := Vector2(-inward.y, inward.x).normalized() if inward.length() > 0.01 else Vector2.RIGHT
	var side := 1.0 if int(floor(now / (REST_SECONDS + BEAT_PAUSE))) % 2 == 0 else -1.0
	return [here + along * side * BEAT_METRES, here - along * side * BEAT_METRES]


## The nearest person standing at their own post, within reach.
func _next_door(id: String, here: Vector2, neighbours: Dictionary) -> String:
	var best := ""
	var best_distance := VISIT_REACH
	var ids: Array = neighbours.keys()
	ids.sort()
	for other: String in ids:
		if other == id:
			continue
		var there: Vector3 = neighbours[other]
		var distance := here.distance_to(Vector2(there.x, there.z))
		if distance < best_distance and distance > VISIT_GAP + 0.6:
			best = other
			best_distance = distance
	return best


func _path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var path := Route.local_path(from, to)
	if path.is_empty():
		return path
	var length := 0.0
	for index in range(1, path.size()):
		length += path[index - 1].distance_to(path[index])
	# A way that leads round half the village is no walk next door.
	if length > from.distance_to(to) * 2.0 + 4.0:
		return PackedVector2Array()
	if path[-1].distance_to(to) > 0.05:
		path.append(to)
	return path


func _changed_mind(round: Dictionary, activity: String, now: float) -> bool:
	if activity == str(round.kind):
		round.changed_at = -1.0
		return false
	if float(round.changed_at) < 0.0:
		round.changed_at = now
	return now - float(round.changed_at) >= PATIENCE


func _stuck(round: Dictionary, here: Vector2, now: float) -> bool:
	if now - float(round.headway_at) < STUCK_SECONDS:
		return false
	var made := here.distance_to(round.headway_from)
	round.headway_at = now
	round.headway_from = here
	return made < STUCK_METRES


func _walk(actor: CharacterBody3D, round: Dictionary, delta: float) -> float:
	var path: PackedVector2Array = round.path
	var here := Vector2(actor.position.x, actor.position.z)
	while int(round.index) < path.size() and here.distance_to(path[int(round.index)]) < ARRIVAL:
		round.index = int(round.index) + 1
	if int(round.index) >= path.size() or delta <= 0.0:
		return 0.0
	var step := (path[int(round.index)] - here).limit_length(WALK_SPEED * delta)
	actor.rotation.y = rotate_toward(actor.rotation.y, atan2(-step.x, -step.y), minf(delta, 0.1) * 5.0)
	var before := actor.position
	# Walls and people stop the body; it never passes through them.
	actor.move_and_collide(Vector3(step.x, 0.0, step.y))
	actor.position.y = before.y
	return Vector2(actor.position.x - before.x, actor.position.z - before.z).length() / delta


func _turn_home(id: String, actor: CharacterBody3D, now: float) -> void:
	var round: Dictionary = _rounds[id]
	var post: Vector3 = round.post
	var here := Vector2(actor.position.x, actor.position.z)
	round.phase = "returning"
	round.path = _path(here, Vector2(post.x, post.z))
	round.index = 0
	round.headway_at = now
	round.headway_from = here
	if (round.path as PackedVector2Array).is_empty():
		_arrive_home(id, actor, now)


func _arrive_home(id: String, actor: CharacterBody3D, now: float) -> void:
	var round: Dictionary = _rounds[id]
	actor.position = round.post
	actor.rotation.y = float(round.get("turn", actor.rotation.y))
	_rounds[id] = {"phase":"home", "rest_until":now + REST_SECONDS}
