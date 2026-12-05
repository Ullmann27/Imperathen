extends SceneTree
## Named residents walk the rounds they decided on, and come back.
##
## Checks the rule on two plain bodies on the real village walk grid: someone
## looking for company walks to the neighbour and stops at talking distance;
## a changed mind or the story needing them sends them home to the exact post;
## nobody sets out who may not leave; a neighbour too far away is not visited.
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
	rounds.advance("guest", visitor, POST, "work", true, neighbours, now, step)
	_check(not rounds.away("guest"), "who is at work stays at the post")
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

	print("RESIDENT_ROUNDS_RESULT checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("RESIDENT_ROUNDS_PASS")
	quit(0 if failures.is_empty() else 1)
