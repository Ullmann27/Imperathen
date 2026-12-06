extends RefCounted
## Named residents act out what they decided: a visit next door, a guard's beat.
##
## The behaviour model already chooses "socialize" and "patrol" for the named
## people of Valdora; their bodies used to stay at the post all the same. Here
## the body follows the decision. Someone looking for company walks over to the
## nearest neighbour and stays for the talk; the guard walks a short beat.
##
## Nobody stands on one spot all day either (owner feedback 06.12.2026: "kein
## normaler Mensch steht 24/7 auf einem Fleck"). Whoever may leave and is not
## out to visit or on a beat takes a stroll now and then: to the square, to a
## neighbour's door, to Cassia's stall, stays there a while (the figure's own
## Meshy idle breaks: looking about, breathing, scratching the head; an errand
## stoops for something) and walks back. Curious people and errands always
## go, a rest sometimes, work rarely; a meal is eaten where one is. Each
## stroll is drawn from the person's id and the time, so it is the same on
## every run, and two people never head for the same spot.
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
## Share of the stroll windows in which a person sets out, by activity.
const STROLL_CHANCE := {"explore":1.0, "errand":1.0, "rest":0.5, "work":0.3}
## A window in which nobody set out is drawn again after this long.
const STROLL_WINDOW := 20.0
## How far a stroll may lead from the post: errands and curiosity further.
const STROLL_REACH := {"explore":24.0, "errand":24.0, "rest":13.0, "work":11.0}
const STROLL_STAY := Vector2(20.0, 40.0)
## Two strollers never stand closer than this at their goals.
const STROLL_SPACING := 2.2
## Open places of Valdora a stroll may lead to: the market square, the lanes
## in front of the neighbours' doors, Cassia's stall, the north and south
## squares. All on the open walk grid, none at the well (the player's water
## task needs it free) and none inside a house.
const STROLL_PLACES: Array[Vector2] = [Vector2(-5.0, 0.5), Vector2(-9.5, -3.0), Vector2(-2.0, 3.5), Vector2(3.0, 2.2),
	Vector2(1.0, 11.0), Vector2(6.5, 15.5), Vector2(0.0, -10.0), Vector2(-8.5, -11.0), Vector2(12.0, -22.5),
	Vector2(4.0, 22.5), Vector2(17.5, 15.0), Vector2(-3.5, -6.5), Vector2(10.0, 9.0)]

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
			elif STROLL_CHANCE.has(activity):
				if not wants_stroll(id, activity, now):
					_rounds[id] = {"phase":"home", "rest_until":now + STROLL_WINDOW}
					return 0.0
				for place: Vector2 in stroll_goals(id, here, activity, now):
					if _claimed(id, place):
						continue
					path = _path(here, place)
					if not path.is_empty():
						goal = place
						break
				if goal == Vector2.INF:
					_rounds[id] = {"phase":"home", "rest_until":now + STROLL_WINDOW}
					return 0.0
			if goal == Vector2.INF:
				return 0.0
			if path.is_empty():
				_rounds[id] = {"phase":"home", "rest_until":now + REST_SECONDS}
				return 0.0
			var kind := activity if activity in ["socialize", "patrol"] else "stroll"
			_rounds[id] = {"phase":"going", "kind":kind, "for":activity, "goal":goal, "host":host_id, "post":post, "path":path, "index":0,
				"headway_at":now, "headway_from":here, "changed_at":-1.0, "turn":actor.rotation.y, "arrived":false}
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
				round.arrived = true
				match str(round.kind):
					"patrol": round.until = now + BEAT_PAUSE
					"stroll": round.until = now + lerpf(STROLL_STAY.x, STROLL_STAY.y, _draw(id, "stay", now))
					_: round.until = now + VISIT_SECONDS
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


## The kind of round this person just arrived at ("stroll", "socialize",
## "patrol") and what it was for, once: the figure plays its arrival there.
func take_arrival(id: String) -> Dictionary:
	var round: Dictionary = _rounds.get(id, {})
	if not bool(round.get("arrived", false)):
		return {}
	round.arrived = false
	return {"kind":str(round.kind), "for":str(round.get("for", round.kind))}


## Whether this person sets out on a stroll in the window `now` falls in.
static func wants_stroll(id: String, activity: String, now: float) -> bool:
	return _draw(id, activity, floorf(now / STROLL_WINDOW)) < float(STROLL_CHANCE.get(activity, 0.0))


## The open places within this person's reach, in the order they try them:
## a different order for every person and every window.
static func stroll_goals(id: String, here: Vector2, activity: String, now: float) -> Array[Vector2]:
	var reach := float(STROLL_REACH.get(activity, 11.0))
	var window := floorf(now / STROLL_WINDOW)
	var found: Array = []
	for place: Vector2 in STROLL_PLACES:
		var distance := here.distance_to(place)
		if distance <= reach and distance > 3.0:
			found.append([_draw(id, str(place), window), place])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var result: Array[Vector2] = []
	for entry: Array in found:
		result.append(entry[1])
	return result


## A number in [0, 1) fixed by the person, a topic and a time window. The
## string hash counts up with the last character (window 1, 2, 3 gave
## neighbouring numbers), so it is mixed before use.
static func _draw(id: String, topic: String, window: float) -> float:
	var mixed := hash("%s|%s|%d" % [id, topic, int(window)])
	mixed = (((mixed >> 16) ^ mixed) * 0x45d9f3b) & 0xFFFFFFFF
	mixed = (((mixed >> 16) ^ mixed) * 0x45d9f3b) & 0xFFFFFFFF
	mixed = (mixed >> 16) ^ mixed
	return float(mixed & 0xFFFF) / 65536.0


func _claimed(id: String, place: Vector2) -> bool:
	for other: String in _rounds:
		var round: Dictionary = _rounds[other]
		if other != id and str(round.get("phase", "home")) in ["going", "there"] and round.has("goal") \
				and (round.goal as Vector2).distance_to(place) < STROLL_SPACING:
			return true
	return false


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
	var meant := str(round.get("for", round.kind))
	# A stroll goes on while the person stays at leisure; it ends for a talk,
	# a beat or a meal like any other round.
	if activity == meant or str(round.kind) == "stroll" and STROLL_CHANCE.has(activity):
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
