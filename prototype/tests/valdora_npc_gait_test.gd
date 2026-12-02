extends SceneTree
## Inspect the real campaign roster. Only autonomous resident intent and the
## presentation LOD are controlled. Nobody is teleported, posed or manually driven.

const World := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const Economy := preload("res://scripts/domain/village_economy.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const SoleObserver := preload("res://tests/valdora_gait_sole_observer.gd")
const WALKERS := ["flavia", "marcellus", "nerva", "lucius"]
const REPRESENTATIVES := ["flavia", "marcellus", "nerva", "lucius", "aulus",
	"julia", "silvanus", "severus", "sextus", "vibius"]
const OWNERS := {"sextus": "unit_legacy_blacksmith", "vibius": "unit_legacy_tunic_villager", "severus": "unit_roman_signifer"}
const DT := 1.0 / 60.0

# NPCs swept with move_and_collide need not set CharacterBody.is_on_floor().
# Track the SAME skin point as long as it stays within the ground band.
# During a swing this only describes near-ground motion, not load or a planted foot.
class Contact extends SoleObserver:
	var anchors: Dictionary = {}
	var geometric: Dictionary = {}

	func reset_measurement() -> void:
		begin()
		anchors.clear()
		geometric = {"near_ground_frames": 0, "stationary_frames": 0, "stationary_both_soles": 0,
			"barely_moving": [], "moving": [], "stationary_signed_gap": [], "moving_signed_gap": [],
			"root_march_frames": 0, "phase_cycles": 0.0}

	func measure(actor: CharacterBody3D, figure: Person, previous_position: Vector3, previous_phase: float, previous_clip: String) -> void:
		observe(actor, figure, (actor.rotation.y + figure.rotation.y))
		var delta_position: Vector3 = actor.global_position - previous_position
		var stopped := Vector2(delta_position.x, delta_position.z).length() < 0.0007
		if stopped:
			geometric.stationary_frames += 1
		elif figure.clip == "march" and previous_clip == "march":
			geometric.root_march_frames += 1
			geometric.phase_cycles += fposmod(figure.phase - previous_phase, 1.0)
		var contacts := 0
		for i: int in 2:
			var side: String = "L" if i == 0 else "R"
			var row: Dictionary = trace.feet.get(side, {})
			if row.has("sole_gap_m"):
				var signed_gap: Array = geometric.stationary_signed_gap if stopped else geometric.moving_signed_gap
				signed_gap.append(float(row.sole_gap_m))
			if not row.has("sole_gap_m") or absf(float(row.sole_gap_m)) > CONTACT_BAND_M:
				anchors.erase(side)
				continue
			contacts += 1
			geometric.near_ground_frames += 1
			var low: Array = row.lowest_sole
			var lowest := Vector3(low[0], low[1], low[2])
			var anchor: Dictionary = anchors.get(side, {})
			# End a patch when the tracked vertex is lifted above the new lowest
			# sole point, or when the root or clip switches state.
			var point: Vector3 = _skinned(anchor.vertex) if not anchor.is_empty() else Vector3.INF
			if anchor.is_empty() or point.y - lowest.y > 0.010 or anchor.stopped != stopped or anchor.clip != figure.clip:
				var chosen: Dictionary = {}
				var distance := INF
				for vertex: Dictionary in _feet[i]:
					var separation: float = _skinned(vertex).distance_squared_to(lowest)
					if separation < distance:
						distance = separation
						chosen = vertex
				anchors[side] = {"vertex": chosen, "point": lowest, "frames": 1, "stopped": stopped, "clip": figure.clip}
				continue
			anchor.frames += 1
			if anchor.frames >= 3:
				var drift: float = _planar(point, anchor.point)
				if stopped:
					geometric.barely_moving.append(drift)
				else:
					geometric.moving.append(drift)
		if stopped and contacts == 2:
			geometric.stationary_both_soles += 1

	func _skinned(vertex: Dictionary) -> Vector3:
		var local := Vector3.ZERO
		for slot: int in vertex.bones.size():
			local += (_rig.get_bone_global_pose(vertex.bones[slot]) * Vector3(vertex.local[slot])) * float(vertex.weights[slot])
		return _rig.global_transform * local

	func finish_measurement() -> Dictionary:
		var row := result()
		for key: String in ["barely_moving", "moving", "stationary_signed_gap", "moving_signed_gap"]:
			var values: Array = geometric[key]
			values.sort()
			geometric[key] = {"samples": values.size(), "p95_m": values[ceili(0.95 * values.size()) - 1] if not values.is_empty() else null,
				"min_m": values.front() if not values.is_empty() else null, "median_m": values[values.size() / 2] if not values.is_empty() else null,
				"max_m": values.back() if not values.is_empty() else null}
		row["observed_skin"] = geometric
		return row


var output := ""
var errors: Array[String] = []
var findings: Array[String] = []
var evidence := {"roster": {}, "measured": {}, "segments": {}}
var world: World
var model := Model.new()
var clock := 0.0
var people: Dictionary[String, CharacterBody3D] = {}
var observers: Dictionary[String, Contact] = {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or output.is_empty() or FileAccess.file_exists(output):
		printerr("Use IMPERATHEN_ISOLATED_TEST=1 and -- --output=/fresh/file.json")
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	Engine.physics_ticks_per_second = 60
	model.new_game("italia", true, true, false, true)
	world = World.new()
	root.add_child(world)
	world.set_physics_process(false)
	world.setup(model.data)
	world.set_active(true)
	model.npc_observations = world.npc_observations
	await physics_frame
	_register("population", world.population.actors, Layout.RESIDENTS)
	_register("story", world.village_life_world.actors, Economy.PEOPLE)
	for id: String in REPRESENTATIVES:
		if not people.has(id):
			errors.append("Missing resident from live Valdora: " + id)
	for id: String in people:
		if id not in REPRESENTATIVES:
			continue
		var figure := people[id].get_node("Figure") as Person
		figure._reload(0)
		figure._check_lod = 1000000.0
		figure.set_process(false)
		var observer := Contact.new()
		if not people[id].is_visible_in_tree() or not observer.bind(figure.body):
			errors.append("Cannot observe both original visible skinned soles for " + id + " at " + figure.active_model_path)
			continue
		observers[id] = observer
		var data := observer.contract()
		data.merge(_identity(figure), true)
		data["model_sha256"] = FileAccess.get_sha256(figure.active_model_path)
		evidence.measured[id] = data
		if data.sampled_sole_vertices != [24, 24] or data.model_sha256.length() != 64:
			errors.append("Incomplete sole sampling or missing model source for " + id)
		if OWNERS.has(id) and (figure.meshy_asset_id != OWNERS[id] or figure.active_model_path.get_file() != str(OWNERS[id]) + "_0.glb"):
			errors.append("Expected original fitted " + str(OWNERS[id]) + " for " + id)
	# Keep authored jobs and placements. For the four route owners only, ask
	# their existing behavior controller to explore and rest in this test game.
	await _phase("authored", 36)
	for intent: String in ["explore", "rest"]:
		for id: String in WALKERS:
			model.data.village.behavior.people[id].activity = intent
		world.population.sync_behavior(model.data)
		await _phase(intent, 144 if intent == "explore" else 60)
	var marched := 0
	for id: String in WALKERS:
		if evidence.segments.explore.has(id) and evidence.segments.explore[id].observed_skin.root_march_frames >= 20:
			marched += 1
	if marched < 2:
		errors.append("Fewer than two actual autonomous residents walked for at least 20 sampled ticks")
	evidence["engine"] = Engine.get_version_info().string
	evidence["sample_hz"] = 60
	evidence["scope"] = "Live story and frontier residents, near LOD for measured subjects. Authored, explore and rest intents. No forced clip, floor or placement."
	evidence["contact_policy"] = "Runtime support drift and measured near-ground skin motion are separate. Missing values are unobserved, not zero motion. Near-ground includes passing feet."
	evidence["failures"] = errors
	evidence["quality_findings"] = findings
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		printerr("Could not write " + output)
		quit(2)
		return
	file.store_string(JSON.stringify(evidence, "\t") + "\n")
	file.close()
	print("VALDORA_NPC_GAIT roster=%d measured=%d moving=%d failures=%d quality_findings=%d report=%s" %
		[evidence.roster.size(), observers.size(), marched, errors.size(), findings.size(), output])
	world.queue_free()
	await process_frame
	quit(1 if not errors.is_empty() or not findings.is_empty() else 0)


func _register(source: String, residents: Dictionary, expected: Array) -> void:
	for entry: Dictionary in expected:
		if not residents.has(entry.id):
			errors.append("Missing live %s resident %s" % [source, entry.id])
	for id: String in residents:
		var actor := residents[id] as CharacterBody3D
		if actor == null or people.has(id):
			errors.append("Missing or duplicate collision owner " + id)
			continue
		people[id] = actor
		var figure := actor.get_node("Figure") as Person
		var record := _identity(figure)
		if id in ["julia", "silvanus"]:
			record["dedicated_parent_loaded"] = figure.active_model_path.begins_with("res://assets/characters/frontier_parent_")
		record["source"] = source
		record["active"] = actor.is_visible_in_tree()
		evidence.roster[id] = record


func _identity(figure: Person) -> Dictionary:
	return {"resident": figure.resident_id, "appearance": figure.appearance_id, "identity": figure.identity,
		"model": figure.active_model_path, "LOD": figure.detail, "presentation": "fitted_owner" if figure._uses_owner_civilian() else ("shared_civilian" if figure._motion.civilian else "imported"),
		"walk_stride_m_at_initial_speed": figure.locomotion_stride("march"), "idle_tempo": figure._resident_tempo}


func _phase(label: String, frames: int) -> void:
	for observer: Contact in observers.values():
		observer.reset_measurement()
	for tick: int in frames:
		await physics_frame
		var previous: Dictionary = {}
		for id: String in observers:
			var figure := people[id].get_node("Figure") as Person
			previous[id] = [people[id].global_position, figure.phase, figure.clip]
		clock += DT
		world.set_frontier_time(clock)
		for id: String in observers:
			var figure := people[id].get_node("Figure") as Person
			figure._process(DT)
			var before: Array = previous[id]
			observers[id].measure(people[id], figure, before[0], before[1], before[2])
	evidence.segments[label] = {}
	for id: String in observers:
		var stat := observers[id].finish_measurement()
		evidence.segments[label][id] = stat
		if not stat.finite or stat.samples != frames or stat.foot_floor_samples == 0:
			errors.append("%s/%s missing finite pose or matching floor" % [label, id])
		if stat.below_floor_025m_samples >= 3:
			findings.append("%s/%s repeated sole penetration over 2.5 cm" % [label, id])
		if stat.observed_skin.stationary_frames >= 24 and stat.observed_skin.stationary_both_soles == 0:
			findings.append("%s/%s no double ground contact during observed stillness" % [label, id])
