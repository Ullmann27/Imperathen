extends SceneTree
## Decision by Heinz, 11.12.2026: "Bei benannten Figuren kein falsches Gesicht
## einsetzen; fehlende Figuren ausdrücklich melden."
## Every named Valdora adult without a figure is reported once, by name and
## reason; nobody with a figure is reported. Terentia, the potter's helper of
## Valdora, never wears the port figure of Terentia Prima of Aquileia.
## Runs with whatever figures are installed: it checks the report against the
## bodies actually shown, not a fixed count.

const World = preload("res://scripts/world/game_world.gd")
const Model = preload("res://scripts/domain/world_model.gd")
const Layout = preload("res://scripts/world/village/village_layout.gd")
const Characters = preload("res://scripts/visuals/meshy_character_registry.gd")
const Cast = preload("res://scripts/visuals/adult_cast.gd")
const Report = preload("res://scripts/visuals/adult_cast_report.gd")
const Person = preload("res://scripts/visuals/village_person.gd")
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)


func _reported(scope: String) -> Dictionary:
	var result := {}
	for row: Dictionary in Report.named_rows():
		if str(row.scope) == scope:
			_check(not result.has(str(row.id)), "%s is reported once in %s" % [row.id, scope])
			result[str(row.id)] = row
	return result


func _run() -> void:
	# The port figure is Terentia Prima's alone (HAFEN_UND_SCHULFIGUREN_20261203.md).
	for id: String in Characters.PORT_CAST:
		_check(Characters.story_asset(id, "italia", 44, str(Characters.OWNER_APPEARANCE.get(id, "civilian_man"))).is_empty(),
			"No village roster entry receives the journey figure of %s" % id)
		_check(not Cast.complete_in_village(id), "%s never counts as cast in Valdora" % id)
	_check(Report.reason_for("terentia", "village_frontier") == Report.OTHER_PERSON,
		"The Valdora Terentia is reported as having no figure of her own")
	_check(Cast.complete_in_village("julia") == Cast.complete("julia"), "A Valdora resident keeps her own cast state")
	var helper := Person.new()
	root.add_child(helper)
	helper.configure_resident("italia", 44, "civilian_woman", 3, null, "vil:terentia")
	_check(not helper.shown() and not helper.active_model_path.contains("story_terentia_r2"),
		"The potter's helper Terentia shows nobody instead of Terentia Prima")
	helper.free()

	Report.reset()
	root.size = Vector2i(1280, 720)
	var model := Model.new()
	model.new_game("italia", true, true, false, true)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_physics_process(false)
	await process_frame

	var frontier := _reported("village_frontier")
	var adults := 0
	var missing := 0
	for item: Dictionary in Layout.RESIDENTS:
		var id := str(item.id)
		var actor: Node = world.population.actors.get(id)
		if actor == null or int(item.age) < 18:
			continue
		adults += 1
		var shown: bool = actor.get_node("Figure").shown()
		_check(frontier.has(id) != shown, "%s is %s" % [id, "shown and not reported" if shown else "absent and reported"])
		if not shown:
			missing += 1
			_check(str(frontier[id].name) == str(item.name), "%s is reported by name" % id)
			_check(str(frontier[id].reason) == Report.reason_for(id, "village_frontier"), "%s is reported with the reason" % id)
	_check(frontier.size() == missing, "Only absent adults are reported (%d of %d)" % [frontier.size(), missing])
	for id: String in ["licinia", "terentia"]:
		if world.population.actors.has(id) and not world.population.actors[id].get_node("Figure").shown():
			_check(frontier.has(id), "%s is reported by her own name although she has no resident identity" % id)

	var story := _reported("village_story")
	var story_missing := 0
	for id: String in world.village_life_world.actors:
		var shown: bool = (world.village_life_world.actors[id] as Node).get_node("Figure").shown()
		_check(story.has(id) != shown, "Story actor %s is %s" % [id, "shown and not reported" if shown else "absent and reported"])
		story_missing += int(not shown)
	_check(story.size() == story_missing, "Only absent story actors are reported (%d)" % story.size())

	print("ADULT_CAST_REPORT_RESULT " + JSON.stringify({"checks": checks, "failures": failures.size(), "village_adults": adults,
		"village_missing": missing, "story_missing": story_missing, "named": Report.named_rows()}))
	print("ADULT_CAST_REPORT_PASS" if failures.is_empty() else "ADULT_CAST_REPORT_FAIL")
	world.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
