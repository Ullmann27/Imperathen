extends "res://tests/campaign_forge_continuity_test.gd"
## Continuous production Main from I-00 through the forge days, Cassia's price,
## the watchman's days and the last ordinary evening (I-09). Inherits the I-03
## and forge assertions. Travel and the waiting time at a work station are
## fixture placement and fixture time; interactions, film choices and
## save/continue are actual Main commands. Every adult who speaks must be an
## installed, approved figure, or Main holds the scene and this fails.
const SCREENPLAY := {"i02_basket":"basket_check", "i02_correct":"basket_correct", "i07_water_fetch":"i07_water_fetch",
	"i07_water_bring":"i07_water_bring", "i08_tracks":"i08_inspect", "i08_report":"i08_report"}
var visited: Array[String] = []


func _carried() -> Array:
	return game.model.data.village.childhood.carried


## One objective of the campaign, whatever kind it is, through Main.
func _advance_stage() -> bool:
	if game.screen == "opening":
		await _finish_film()
	var stage := _stage()
	if not check(game.screen == "playing", "Main keeps the walkable world at %s (screen %s)" % [stage, game.screen]):
		return false
	var view: Dictionary = Childhood.view(game.model.data)
	_place(view.point)
	var npc := str(view.get("target_npc", ""))
	if not npc.is_empty() and not bool(Childhood.relationship(game.model.data, npc).get("met", false)):
		var met: Dictionary = game._command("village_talk", {"npc_id":npc, "choice":"meet"})
		if not check(bool(met.get("ok", false)), "Meet actual actor %s: %s" % [npc, str(met.get("message", ""))]):
			return false
	# With a real display: one picture of every objective before it is done.
	await capture("stage-%02d-%s" % [visited.size() + 1, stage])
	var action := stage
	if SCREENPLAY.has(stage):
		action = str(SCREENPLAY[stage])
	elif stage.begins_with("i0") or stage.begins_with("i1"):
		action = str(view.actions[0].payload.action_id)
	else:
		var step: Dictionary = Childhood.STEPS[int(view.completed_steps)]
		if step.has("seconds"):
			var begun: Dictionary = game._command("village_childhood_action", {"action_id":"begin_" + stage})
			if not check(bool(begun.get("ok", false)), "Begin station work %s: %s" % [stage, str(begun.get("message", ""))]):
				return false
			game.model.advance(float(step.seconds))
		if stage == "market_trade":
			action = "market_fair"
	var result: Dictionary = game._command("village_childhood_action", {"action_id":action})
	await frames(4)
	if not check(bool(result.get("ok", false)), "Actual command %s at %s: %s" % [action, stage, str(result.get("message", ""))]):
		return false
	visited.append(stage)
	if game.screen == "opening":
		await _finish_film()
	return failures.is_empty()


func _advance_until(stage: String, limit := 40) -> bool:
	for index in limit:
		if _stage() == stage and game.screen == "playing":
			return true
		if not await _advance_stage():
			return false
	return check(_stage() == stage, "The campaign reaches %s (stopped at %s)" % [stage, _stage()])


func _test_farewell() -> void:
	await super._test_farewell()
	if not failures.is_empty():
		return
	var world_id := str(game.model.data.world_id)
	if not await _advance_until("deliver_hinge"):
		return
	check(_carried().has("checked_hinge"), "The forge days end with the checked hinge in hand")
	if not await _advance_stage():
		return
	check(not _carried().has("checked_hinge"), "Cassia has the hinge; it is not carried twice")
	if not check(_stage() == "market_trade", "Cassia's price is the next decision (%s)" % _stage()):
		return
	var before_price := int(game.model.data.resources.denarii)
	if not await _advance_stage():
		return
	print("WATCH_CONTINUITY_PRICE denarii %d -> %d" % [before_price, int(game.model.data.resources.denarii)])
	if not await _advance_until("deliver_medicine"):
		return
	if not check(_carried().has("medicine_parcel"), "Aurelia's parcel for the watchman is carried"):
		return
	# Leave and come back with the parcel in hand.
	check(game._save(false).ok, "Save with the parcel in hand through Main")
	game._show_menu()
	game._continue_game()
	await frames(6)
	if not check(game.screen == "playing" and _stage() == "deliver_medicine" and _carried().has("medicine_parcel") and str(game.model.data.world_id) == world_id, "Continue returns to the same errand with the parcel"):
		return
	if not await _advance_stage():
		return
	check(not _carried().has("medicine_parcel"), "The watchman has the parcel")
	if not await _advance_until("watch_message"):
		return
	check(_carried().has("gate_message"), "The day at the gate leaves a real message to carry")
	var before_wage := int(game.model.data.resources.denarii)
	if not await _advance_until("family_evening"):
		return
	check(not _carried().has("gate_message"), "Cassia has the message")
	print("WATCH_CONTINUITY_WAGE denarii %d -> %d" % [before_wage, int(game.model.data.resources.denarii)])
	if not await _advance_stage():
		return
	if not await _advance_stage():
		return
	check(int(game.model.data.player.age) == 12 and Childhood.validate(game.model.data).is_empty() and str(game.model.data.world_id) == world_id, "Still twelve, same valid campaign after the last ordinary evening")
	print("WATCH_CONTINUITY_END stage=%s screen=%s visited=%s" % [_stage(), game.screen, str(visited)])
	if failures.is_empty():
		print("CAMPAIGN_WATCH_CONTINUITY_PASS")
