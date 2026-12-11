extends SceneTree
## Wave 1 (Bot C): smart objects, water errands, approach barks and splash.
## Presentation contracts only; the domain and the I-01 water booking stay untouched.
const Smart := preload("res://scripts/world/village/village_smart_objects.gd")
const Barks := preload("res://scripts/world/village/village_barks.gd")
const Splash := preload("res://scripts/world/village/well_splash.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const I01 := preload("res://scripts/story/i01_three_cups.gd")
const Props := preload("res://scripts/world/village/i01_props.gd")
var failed := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _run() -> void:
	_stations()
	_water_stages()
	_barks()
	await _splash()
	print("VILLAGE_SMART_OBJECTS_RESULT checks=%d failures=%d" % [checks, failed])
	if failed == 0:
		print("VILLAGE_SMART_OBJECTS_PASS")
	quit(1 if failed else 0)


func _stations() -> void:
	check(Smart.WELL == I01.POINTS.well, "Smart well is the I-01 well")
	var operator := Smart.WELL + Vector2(Props.WELL_OPERATOR.x, Props.WELL_OPERATOR.z)
	var crank := Smart.WELL + Vector2(Props.WELL_CRANK_OPERATOR.x, Props.WELL_CRANK_OPERATOR.z)
	for station: Vector2 in Smart.WELL_STATIONS:
		var radius := station.distance_to(Smart.WELL)
		check(radius >= .49 + Layout.CITIZEN_RADIUS + .1 and radius <= 1.1, "Resident station sits outside the stone ring")
		check(station.x < Smart.WELL.x, "Residents use only the west half of the well")
		# Four body radii: the player fetches the bucket from in front of the
		# windlass post (i01_props WELL_STAGE), 1.25 m from the nearest station,
		# and residents wait while he is within WELL_PLAYER_CLEARANCE anyway.
		check(station.distance_to(operator) > 4.0 * Layout.CITIZEN_RADIUS and station.distance_to(crank) > 1.6, "Resident never stands on a player operator station")
		check(not Layout.reserved(station, 0.0, false), "Station is not inside a house footprint")
	for id: String in Smart.WATER_CARRIERS:
		var item := Layout.resident(id)
		check(not item.is_empty(), "Water carrier %s is an authored resident" % id)
		var start := Vector2(item.at.x, item.at.z)
		var station := Smart.water_station(id)
		var blocked := false
		for i in 41:
			if Layout.reserved(start.lerp(station, float(i) / 40.0), Layout.CITIZEN_RADIUS, false):
				blocked = true
		check(not blocked, "Approach from %s's work spot does not cross a house" % id)
		var leg := Smart.approach_target(id, Vector3(start.x, 0, start.y))
		check(Vector2(leg.x, leg.z).distance_to(start) <= Smart.APPROACH_LEG + .001, "Approach legs stay inside the local planner range")
	check(Smart.water_station("aulus") == Vector2.INF, "Only listed households fetch water")
	check(Smart.work_focus("gaius", "work", Vector3(-16, 0, -24), Vector3(-16, 0, -24)) == Vector2(-14, -24), "Potter faces his wheel while working")
	check(Smart.work_focus("gaius", "rest", Vector3(-16, 0, -24), Vector3(-16, 0, -24)) == Vector2.INF, "No work focus outside work")
	check(Smart.work_focus("gaius", "work", Vector3(-10, 0, -24), Vector3(-16, 0, -24)) == Vector2.INF, "No work focus away from the bench")


func _water_stages() -> void:
	var far := Vector3(30, 0, 30)
	var station := Smart.water_station("flavia")
	var at := Vector3(-16, 0, 7)
	check(Smart.water_stage("flavia", "work", at, far, {}, .1).is_empty(), "No water errand outside the saved errand intent")
	check(Smart.water_stage("aulus", "errand", at, far, {}, .1).is_empty(), "Non-carriers keep their basket errand")
	var stage := Smart.water_stage("flavia", "errand", at, far, {}, .1)
	check(stage.stage == "approach", "Errand starts with the walk to the well")
	check(Smart.water_stage("flavia", "errand", at, Vector3(-6.5, 0, 6.0), stage, .1).stage == "yield", "Residents yield the well to the player")
	var arrived := Vector3(station.x, 0, station.y)
	stage = Smart.water_stage("flavia", "errand", arrived, far, stage, .1)
	check(stage.stage == "draw" and stage.get("burst", false), "Arrival starts drawing water with one splash")
	stage.erase("burst")
	var clock := 0.0
	while stage.stage == "draw" and clock < 10.0:
		stage = Smart.water_stage("flavia", "errand", arrived, far, stage, .25)
		clock += .25
	check(stage.stage == "carry" and absf(clock - Smart.WELL_DRAW_SECONDS) <= .26, "Drawing lasts the authored rope time")
	check(Smart.prop_for("errand", stage) == "water" and Smart.prop_for("errand", {}) == "basket", "Filled pitcher replaces the basket")
	check(Smart.water_stage("flavia", "errand", at, Vector3(-7, 0, 6), stage, .1).stage == "carry", "A carried pitcher is never taken back")
	var stuck := {"stage":"approach", "clock":Smart.WELL_APPROACH_TIMEOUT - .05}
	check(Smart.water_stage("flavia", "errand", at, far, stuck, .1).stage == "skip", "Unreachable station falls back to the ordinary errand")


func _barks() -> void:
	check(not Barks.data().is_empty(), "Village bark texts load")
	for group: String in ["greet.warm", "greet.day", "greet.wary", "well.draw", "well.carry", "work.default", "space", "alarm", "call.textiles"]:
		check(not Barks.line(group, "flavia", 3).is_empty(), "Bark group %s has text" % group)
	check(Barks.line("greet.day", "flavia", 7) == Barks.line("greet.day", "flavia", 7), "Bark choice is deterministic")
	var intent := {"activity":"work", "mood":"calm", "interest":"craft"}
	check(Barks.group_for("gaius", intent, "", 9.0) == "work.craft", "Workers answer about their trade")
	check(Barks.group_for("sabina", intent, "", 9.0) == "call.textiles", "Market vendor calls her goods")
	check(Barks.group_for("flavia", {"activity":"errand", "mood":"calm"}, "draw", 15.0) == "well.draw", "Well users talk about the rope")
	check(Barks.group_for("x", {"activity":"socialize", "mood":"content"}, "", 12.0) == "", "Residents in a conversation stay silent")
	check(Barks.group_for("x", {"activity":"rest", "mood":"wary"}, "", 12.0) == "greet.wary", "Distrust is audible")
	check(Barks.group_for("x", {"activity":"flee", "mood":"tense"}, "", 12.0) == "alarm", "Danger outranks greetings")
	check(Barks.group_for("x", {"activity":"rest", "mood":"calm"}, "", 8.0) == "greet.morning", "Morning greeting")
	check(Barks.group_for("x", {"activity":"rest", "mood":"calm"}, "", 19.0) == "greet.evening", "Evening greeting")
	check(Barks.hour_of({"calendar":{"clock":{"second":15 * 3600}}}) == 15.0, "Hour comes from the authoritative calendar")
	# Presenter: approach, hysteresis, cooldown, fade.
	var root := Node3D.new()
	get_root().add_child(root)
	var barks := Barks.new()
	root.add_child(barks)
	var actor := Node3D.new()
	actor.name = "gaius"
	root.add_child(actor)
	actor.global_position = Vector3(0, 0, 0)
	var actors := {"gaius":actor}
	var intents := {"gaius":intent}
	check(barks.update(actors, Vector3(6, 0, 0), 100.0, intents, {}, 9.0, true, "") == "", "No bark from afar")
	check(barks.update(actors, Vector3(2, 0, 0), 101.0, intents, {}, 9.0, true, "") == "gaius", "Bark when the player walks up")
	var label := actor.get_node_or_null("Bark") as Label3D
	check(label != null and label.visible and not label.text.is_empty(), "Bark is visible above the resident")
	check(barks.update(actors, Vector3(1.5, 0, 0), 102.0, intents, {}, 9.0, true, "") == "", "Standing near does not repeat")
	barks.update(actors, Vector3(2, 0, 0), 101.0 + Barks.SHOW_SECONDS + .1, intents, {}, 9.0, true, "")
	check(not label.visible, "Bark fades out")
	barks.update(actors, Vector3(9, 0, 0), 110.0, intents, {}, 9.0, true, "")
	check(barks.update(actors, Vector3(2, 0, 0), 112.0, intents, {}, 9.0, true, "") == "", "Per-person cooldown after leaving and returning")
	barks.update(actors, Vector3(9, 0, 0), 150.0, intents, {}, 9.0, true, "")
	check(barks.update(actors, Vector3(2, 0, 0), 152.0, intents, {}, 9.0, true, "") == "gaius", "Speaks again after the cooldown")
	check(barks.update(actors, Vector3(9, 0, 0), 153.0, intents, {}, 9.0, false, "") == "" and not label.visible, "Disabled barks hide at once")
	barks.update(actors, Vector3(9, 0, 0), 300.0, intents, {}, 9.0, true, "")
	check(barks.update(actors, Vector3(2, 0, 0), 302.0, intents, {}, 9.0, true, "gaius") == "", "A focused dialogue partner does not bark")
	# Market vendor calls across the street, rate-limited.
	var vendor := Node3D.new()
	vendor.name = "sabina"
	root.add_child(vendor)
	vendor.global_position = Vector3(40, 0, 0)
	var market := {"sabina":vendor}
	var vending := {"sabina":{"activity":"work", "mood":"calm", "interest":"trade"}}
	check(barks.update(market, Vector3(46, 0, 0), 400.0, vending, {}, 10.0, true, "") == "sabina", "Vendor calls her goods within earshot")
	check(Barks.data().lines["call.textiles"].has((vendor.get_node("Bark") as Label3D).text), "Vendor call uses the stall's goods")
	check(barks.update(market, Vector3(46, 0, 0), 406.0, vending, {}, 10.0, true, "") == "", "Vendor calls are rate-limited")
	check(barks.update(market, Vector3(46, 0, 0), 400.0 + Smart.MARKET_CALL_SECONDS + .1, vending, {}, 10.0, true, "") == "sabina", "Vendor calls again later")
	check(barks.update(market, Vector3(60, 0, 0), 500.0, vending, {}, 10.0, true, "") == "", "No call out of earshot")
	root.queue_free()


func _splash() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var splash := Splash.new()
	root.add_child(splash)
	check(splash.droplets.amount <= 16 and splash.droplets.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Splash stays within the mobile particle budget")
	splash.flow_at(Vector3(1, .5, 2), .8)
	check(splash.droplets.emitting and splash.ring.visible and splash.global_position.is_equal_approx(Vector3(1, .5, 2)), "Pour splash appears where the stream lands")
	splash.flow_at(Vector3(1, .5, 2), 0.0)
	check(not splash.droplets.emitting, "No splash without flow")
	splash.burst_at(Vector3(0, .5, 0))
	check(splash.droplets.emitting, "Resident bucket splash bursts once")
	await create_timer(.9).timeout
	check(not splash.ring.visible, "Ripple ends after its short lifetime")
	splash.flow_at(Vector3.INF, 1.0)
	check(not splash.droplets.emitting, "Invalid points never emit")
	root.queue_free()
