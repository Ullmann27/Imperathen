extends SceneTree
## Named residents walk the rounds they decided on, and come back.
##
## Checks the rule on two plain bodies on the real village walk grid: someone
## looking for company walks to the neighbour and stops at talking distance;
## a changed mind or the story needing them sends them home to the exact post;
## nobody sets out who may not leave; a neighbour too far away is not visited;
## at leisure people stroll to open places, apart, and come back.
## Headless, no figures needed. It does not judge how the walk looks.
const Rounds := preload("res://scripts/world/village/resident_rounds.gd")
const POST := Vector3(8.0, 0.0, 18.0)
const NEIGHBOUR := Vector3(2.0, 0.0, 9.0)

var checks := 0
var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("RESIDENT_ROUNDS_FAIL: " + label)


func _body(at: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.position = at
	root.add_child(body)
	return body


func _run() -> void:
	var rounds := Rounds.new()
	var visitor := _body(POST)
	var neighbours := {"host":NEIGHBOUR}
	var now := 0.0
	var step := 1.0 / 60.0

	rounds.advance("guest", visitor, POST, "socialize", false, neighbours, now, step)
	_check(not rounds.away("guest"), "who may not leave stays at the post")
	# Work keeps a person at the post except in the windows drawn for a short
	# stroll; one not drawn is looked for here.
	var worker := _body(POST)
	var calm := 0.0
	while Rounds.wants_stroll("worker", "work", calm):
		calm += Rounds.STROLL_WINDOW
	rounds.advance("worker", worker, POST, "work", true, neighbours, calm, step)
	_check(not rounds.away("worker"), "who is at work and not drawn for a stroll stays at the post")
	rounds.advance("eater", _body(POST), POST, "meal", true, neighbours, now, step)
	_check(not rounds.away("eater"), "a meal is eaten where one is")
	rounds.advance("guest", visitor, POST, "socialize", true, {"far":Vector3(60.0, 0.0, 60.0)}, now, step)
	_check(not rounds.away("guest"), "a neighbour beyond reach is not visited")

	rounds.advance("guest", visitor, POST, "socialize", true, neighbours, now, step)
	_check(rounds.phase("guest") == "going" and rounds.host("guest") == "host", "looking for company, the resident sets out to the neighbour")
	var top_speed := 0.0
	for frame in 1800:
		now += step
		top_speed = maxf(top_speed, rounds.advance("guest", visitor, POST, "socialize", true, neighbours, now, step))
		if rounds.phase("guest") == "there":
			break
	var gap := Vector2(visitor.position.x - NEIGHBOUR.x, visitor.position.z - NEIGHBOUR.z).length()
	_check(rounds.phase("guest") == "there", "the visitor arrives (%.1f s)" % now)
	_check(gap >= 1.0 and gap <= Rounds.VISIT_GAP + Rounds.ARRIVAL + 0.05, "and stops at talking distance: %.2f m" % gap)
	_check(top_speed > 0.8 and top_speed <= Rounds.WALK_SPEED + 0.01, "at a walk, never faster: %.2f m/s" % top_speed)
	_check(is_zero_approx(visitor.position.y), "on the ground")

	# The story needs the visitor at the post.
	rounds.advance("guest", visitor, POST, "socialize", false, neighbours, now, step)
	_check(rounds.phase("guest") == "returning", "needed by the story, the visitor turns home at once")
	for frame in 1800:
		now += step
		rounds.advance("guest", visitor, POST, "socialize", false, neighbours, now, step)
		if not rounds.away("guest"):
			break
	_check(not rounds.away("guest") and visitor.position.is_equal_approx(POST), "and stands on the exact post again: %s" % visitor.position)
	rounds.advance("guest", visitor, POST, "socialize", true, neighbours, now + 1.0, step)
	_check(not rounds.away("guest"), "back home there is a pause before the next round")

	# A changed mind on the way.
	var second := _body(POST)
	rounds.advance("other", second, POST, "socialize", true, neighbours, now, step)
	for frame in 120:
		now += step
		rounds.advance("other", second, POST, "socialize", true, neighbours, now, step)
	for frame in int((Rounds.PATIENCE + 0.5) * 60.0):
		now += step
		rounds.advance("other", second, POST, "work", true, neighbours, now, step)
	_check(rounds.phase("other") in ["returning", "home"], "back at work in the head, the body turns round too: " + rounds.phase("other"))

	# The story moves the post: the round is over.
	_check(rounds.keeps_post("guest", POST) and not rounds.keeps_post("other", POST + Vector3(3.0, 0.0, 0.0)) or not rounds.away("other"), "a moved post is noticed")
	rounds.forget("other")
	_check(not rounds.away("other"), "and ends the round where the story says")

	# The guard at the square's edge (Severus stands 7 m from it) walks his beat
	# along the ring and comes back; he used to stand still for good.
	var guard_post := Vector3(0.0, 0.0, -7.0)
	var guard := _body(guard_post)
	var beats := Rounds.beat_goals(Vector2(guard_post.x, guard_post.z), 0.0)
	var other_side := Rounds.beat_goals(Vector2(guard_post.x, guard_post.z), Rounds.REST_SECONDS + Rounds.BEAT_PAUSE)
	_check(beats.size() == 2 and beats[0].distance_to(other_side[1]) < 0.01, "the beat changes sides from one round to the next")
	for beat: Vector2 in beats:
		_check(beat.length() > 6.5, "the beat never leads into the square: %.2f m from it" % beat.length())
	rounds.advance("guard", guard, guard_post, "patrol", true, {}, now, step)
	_check(rounds.phase("guard") == "going", "the guard near the square sets out on his beat")
	var furthest := 0.0
	for frame in 1800:
		now += step
		rounds.advance("guard", guard, guard_post, "patrol", true, {}, now, step)
		furthest = maxf(furthest, guard.position.distance_to(guard_post))
		if rounds.phase("guard") == "there":
			break
	_check(rounds.phase("guard") == "there" and furthest >= 4.0, "and really walks it: %.2f m" % furthest)
	for frame in 1800:
		now += step
		rounds.advance("guard", guard, guard_post, "patrol", true, {}, now, step)
		if not rounds.away("guard"):
			break
	_check(not rounds.away("guard") and guard.position.is_equal_approx(guard_post), "then stands on his exact post again: %s" % guard.position)

	# Nobody stands on one spot all day (owner feedback 06.12.2026): at leisure
	# a person strolls to an open place, stays a while and walks back.
	var drawn := 0
	for window in 400:
		drawn += 1 if Rounds.wants_stroll("someone", "rest", window * Rounds.STROLL_WINDOW) else 0
	_check(drawn > 120 and drawn < 280, "a rest leads out about every second window: %d of 400" % drawn)
	_check(Rounds.wants_stroll("someone", "rest", 40.0) == Rounds.wants_stroll("someone", "rest", 40.0), "the same window draws the same way on every run")
	_check(Rounds.wants_stroll("curious", "explore", now) and not Rounds.wants_stroll("hungry", "meal", now), "curiosity always goes out, a meal never")
	var stroller := _body(POST)
	var second_stroller := _body(POST + Vector3(0.6, 0.0, 0.0))
	rounds.advance("stroller", stroller, POST, "explore", true, {}, now, step)
	rounds.advance("companion", second_stroller, POST + Vector3(0.6, 0.0, 0.0), "explore", true, {}, now, step)
	_check(rounds.phase("stroller") == "going" and rounds.phase("companion") == "going", "two curious people both set out")
	var stroll_speed := 0.0
	var arrived := {}
	for frame in 3600:
		now += step
		# Halfway the mind turns from curiosity to a rest: the stroll goes on.
		var mind := "explore" if frame < 300 else "rest"
		stroll_speed = maxf(stroll_speed, rounds.advance("stroller", stroller, POST, mind, true, {}, now, step))
		rounds.advance("companion", second_stroller, POST + Vector3(0.6, 0.0, 0.0), "explore", true, {}, now, step)
		for id: String in ["stroller", "companion"]:
			var arrival := rounds.take_arrival(id)
			if not arrival.is_empty():
				arrived[id] = arrival
		if rounds.phase("stroller") == "there" and rounds.phase("companion") == "there":
			break
	_check(rounds.phase("stroller") == "there" and rounds.phase("companion") == "there", "both arrive (%.1f s)" % now)
	_check(str(arrived.get("stroller", {}).get("kind", "")) == "stroll" and rounds.take_arrival("stroller").is_empty(), "the arrival is told once, as a stroll")
	var place_one := Vector2.INF
	var place_two := Vector2.INF
	for place: Vector2 in Rounds.STROLL_PLACES:
		if place.distance_to(Vector2(stroller.position.x, stroller.position.z)) < Rounds.ARRIVAL + 0.05:
			place_one = place
		if place.distance_to(Vector2(second_stroller.position.x, second_stroller.position.z)) < Rounds.ARRIVAL + 0.05:
			place_two = place
	_check(place_one != Vector2.INF and place_two != Vector2.INF, "each stands at one of the open places: %s, %s" % [stroller.position, second_stroller.position])
	_check(place_one.distance_to(place_two) >= Rounds.STROLL_SPACING, "and never at the same one: %.1f m apart" % place_one.distance_to(place_two))
	_check(stroller.position.distance_to(POST) > 3.0, "the stroll really leads away: %.1f m" % stroller.position.distance_to(POST))
	_check(stroll_speed > 0.8 and stroll_speed <= Rounds.WALK_SPEED + 0.01, "at a walk: %.2f m/s" % stroll_speed)
	var stayed := 0.0
	for frame in 4800:
		now += step
		stayed += step
		rounds.advance("stroller", stroller, POST, "rest", true, {}, now, step)
		if rounds.phase("stroller") != "there":
			break
	_check(stayed >= Rounds.STROLL_STAY.x - 0.1 and stayed <= Rounds.STROLL_STAY.y + 0.1, "stays a while: %.1f s" % stayed)
	for frame in 3600:
		now += step
		rounds.advance("stroller", stroller, POST, "rest", true, {}, now, step)
		if not rounds.away("stroller"):
			break
	_check(not rounds.away("stroller") and stroller.position.is_equal_approx(POST), "and walks back to the exact post: %s" % stroller.position)
	rounds.advance("companion", second_stroller, POST + Vector3(0.6, 0.0, 0.0), "meal", true, {}, now, step)
	for frame in int((Rounds.PATIENCE + 0.5) * 60.0):
		now += step
		rounds.advance("companion", second_stroller, POST + Vector3(0.6, 0.0, 0.0), "meal", true, {}, now, step)
	_check(rounds.phase("companion") in ["returning", "home"], "mealtime calls the stroller home: " + rounds.phase("companion"))

	print("RESIDENT_ROUNDS_RESULT checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("RESIDENT_ROUNDS_PASS")
	quit(0 if failures.is_empty() else 1)
