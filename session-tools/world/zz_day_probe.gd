extends SceneTree
const Entry = preload("res://main.tscn")
const Behavior = preload("res://scripts/domain/npc_behavior.gd")
const Barks = preload("res://scripts/world/village/village_barks.gd")
var game: Variant
func _initialize() -> void:
	_run.call_deferred()
func frames(count := 4) -> void:
	for i in count:
		await process_frame
func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = Entry.instantiate()
	root.add_child(game)
	await frames(3)
	game.ui._finish_intro()
	game.ui.action_requested.emit("new_game", {})
	game._opening_skip()
	game._opening_next()
	game._opening_skip()
	game.opening_overlay.choice_requested.emit("i01_yard")
	game._opening_skip()
	game._opening_next()
	await frames(6)
	var px := float(OS.get_environment("DAY_PX")) if OS.has_environment("DAY_PX") else 4.0
	var pz := float(OS.get_environment("DAY_PZ")) if OS.has_environment("DAY_PZ") else 6.0
	game.world.get_node("Player").position = Vector3(px, 1.35, pz)
	game.model.set_player_position(game.world.get_player_position())
	game.world.sync_state(game.model.data)
	var phases := {}
	var mutual_min := 999.0
	var mutual_samples := 0
	var start := {}
	var walked := {}
	var last := {}
	var acts := {}
	var props := {}
	var pairs := {}
	var offers := 0
	var figures: Dictionary = game.world.village_figures()
	for id: String in figures:
		start[id] = (figures[id] as Node3D).global_position
		last[id] = start[id]
		walked[id] = 0.0
		acts[id] = {}
		props[id] = {}
	var ids: Array = figures.keys()
	ids.sort()
	for id: String in ids:
		var p: Vector3 = start[id]
		var near: Array = []
		for other: String in ids:
			if other != id and Vector2(p.x - start[other].x, p.z - start[other].z).length() < 14.0:
				near.append("%s %.1f" % [other, Vector2(p.x - start[other].x, p.z - start[other].z).length()])
		print("DAY_POST %s at=(%.1f, %.1f, %.1f) parent=%s near=%s" % [id, p.x, p.y, p.z, (figures[id] as Node).get_parent().name, near])
	var total := int(OS.get_environment("DAY_FRAMES")) if OS.has_environment("DAY_FRAMES") else 18000
	for frame in total:
		await process_frame
		if frame % 30 != 0:
			continue
		for id: String in figures:
			var actor: Node3D = figures[id]
			var at: Vector3 = actor.global_position
			walked[id] += Vector2(at.x - last[id].x, at.z - last[id].z).length()
			last[id] = at
			var view: Dictionary = Behavior.view(game.model.data, id)
			var key := str(view.get("activity", "?")) + ("+" + str(view.get("partner", "")) if not str(view.get("partner", "")).is_empty() else "")
			acts[id][key] = int(acts[id].get(key, 0)) + 1
			var figure: Variant = actor.get_node_or_null("Figure")
			if figure != null and not str(figure.get("_resident_prop_kind")).is_empty() and str(figure.get("_resident_prop_kind")) != "<null>":
				props[id][str(figure.get("_resident_prop_kind"))] = true
		var vf: Dictionary = Behavior.view(game.model.data, "felix")
		var vc: Dictionary = Behavior.view(game.model.data, "cassia")
		if str(vf.get("partner", "")) == "cassia" and str(vc.get("partner", "")) == "felix" and figures.has("felix") and figures.has("cassia"):
			mutual_samples += 1
			var gap: Vector3 = (figures["felix"] as Node3D).global_position - (figures["cassia"] as Node3D).global_position
			mutual_min = minf(mutual_min, Vector2(gap.x, gap.z).length())
		if is_instance_valid(game.world.village_talks):
			for key: Variant in game.world.village_talks.active_pairs():
				pairs[str(key)] = true
		if not game.world.talk_offer().is_empty():
			offers += 1
		for id: String in figures:
			var ph := str(game.world.village_life_world.rounds.phase(id))
			if ph != "home":
				phases[id + ":" + ph] = int(phases.get(id + ":" + ph, 0)) + 1
		if frame % 3600 == 0:
			print("DAY t=", frame / 60, "s hour=", snappedf(Barks.hour_of(game.model.data), 0.01), " screen=", game.screen)
	for id: String in figures:
		print("DAY %s walked=%.1f m, from start %.1f m, activities=%s props=%s" % [id, walked[id], (last[id] as Vector3).distance_to(start[id]), acts[id], props[id].keys()])
	print("DAY pairs=", pairs.keys(), " offer_samples=", offers)
	print("DAY mutual felix-cassia samples=%d closest=%.2f m" % [mutual_samples, mutual_min])
	print("DAY phases=", phases)
	print("DAY_DONE")
	quit(0)
