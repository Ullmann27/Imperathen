extends SceneTree
## Production scene, real CharacterBody motion, physics obstruction and saves.

const Entry = preload("res://main.tscn")
const Art = preload("res://scripts/world/village_art.gd")
const Combat = preload("res://scripts/domain/combat_actions.gd")
const Tracks = preload("res://scripts/domain/melee/melee_tracks.gd")
const MeshyCharacters = preload("res://scripts/visuals/meshy_character_registry.gd")
const YouthOutfit = preload("res://scripts/visuals/youth_outfit.gd")
var game
var checks := 0
var failures: Array[String] = []
## Root causes that wait for an owner decision. While one is open, every later
## failure of the same attempt is kept and marked as its consequence.
var blocked: Array[String] = []
var _blocked_by := ""
var metrics := {}
var attack_phases: Array[Dictionary] = []
var _physics_ticks := 0
var _attack_commands := 0


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("An isolated XDG data directory is required for the real save path.")
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	game = Entry.instantiate()
	root.add_child(game)
	game.world.action_requested.connect(_observe_attack_command)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.world.set_physics_process(false)
	game.ui._finish_intro()
	game.ui.action_requested.emit("new_game", {})
	_check(game.screen == "opening" and game.opening_sequence.id == "i00_aquileia", "Production New Life reaches the I-00 Aquileia cold open")
	game._opening_skip()
	game._opening_next()
	_check(game.screen == "opening" and game.opening_sequence.id == "childhood_home", "I-00 hands the same saved life to the family opening")
	# I-01 VID-A v4 hands over to play by itself; the morning choice stays open.
	game._opening_skip()
	_check(game.screen == "playing" and game.model.data.player.age == 12 and Combat.enabled(game.model.data), "The actual new child receives movement and combat controls after both authored openings")
	await _frames(3)

	# Clear existing terrain allows a measured straight-line pace comparison.
	_place(Vector3(63, 0.92, 40))
	game.world._camera_yaw = 0.0
	game.world._figure.rotation.y = 0.0
	game.ui.action_requested.emit("move_axis", {"x":0.0, "y":-1.0})
	await _frames(120)
	var walk_speed: float = Vector2(game.world._player.get_real_velocity().x, game.world._player.get_real_velocity().z).length()
	var walk_distance := 40.0 - float(game.world._player.position.z)
	_check(absf(walk_speed - 1.45) < 0.04 and walk_distance > 2.4 and walk_distance < 3.0, "Full walking input produces a controlled 1.45 m/s pace")
	game.ui.action_requested.emit("movement_pace", {"running":true})
	await _frames(90)
	var run_speed: float = Vector2(game.world._player.get_real_velocity().x, game.world._player.get_real_velocity().z).length()
	_check(absf(run_speed - 3.8) < 0.04 and run_speed > walk_speed * 2.0, "Run is a separate child pace at 3.8 m/s")
	game.ui.action_requested.emit("move_axis", {"x":0.0, "y":0.0})
	await _frames(45)
	_check(Vector2(game.world._player.get_real_velocity().x, game.world._player.get_real_velocity().z).length() < 0.01, "Releasing the stick brakes to a real stationary body")
	metrics.walk_speed_m_s = walk_speed
	metrics.run_speed_m_s = run_speed
	metrics.walk_distance_in_2_seconds_m = walk_distance

	# A deliberate wall fixture catches the old requested-velocity skating bug.
	Art.box_collider(game.world, Vector3(4, 2.2, 0.2), Vector3(63, 1.1, 35))
	_place(Vector3(63, 0.92, 37))
	game.world.set_running(false)
	game.world.set_touch_move(Vector2(0, -1))
	await _frames(180)
	_check(game.world._player.position.z > 35.35, "The player cannot walk through the wall")
	_check(game.world._figure.speed < 0.03, "A blocked player stops the locomotion pose instead of walking on the spot")
	_check(not game.world.combat_sight_clear(Vector2(63, 36), Vector2(63, 34)), "A real wall blocks the combat ray")
	var stopped: Vector2 = game.world.combat_safe_motion(Vector2(63, 35.6), Vector2(63, 34.6))
	_check(stopped.y > 35.35, "The actual swept capsule prevents a moving raider from crossing a wall")

	# Walk through the existing atrium entrance, not a fabricated door asset.
	_place(Vector3(14, 0.92, -23.0))
	game.world.set_touch_move(Vector2(0, -1))
	await _frames(250)
	_check(game.world._player.position.z < -27.0 and absf(game.world._player.position.x - 14.0) < 0.15, "The real atrium doorway admits the player capsule into the courtyard")
	metrics.atrium_end_position = _xyz(game.world._player.position)

	# Since 1b90d2ae3 a named resident without a Meshy figure of her own is
	# absent: not drawn, no collision. Aelia has no figure of her own.
	var absent: Node3D = game.world.village_life_world.actors.get("aelia")
	var absent_body := absent as CollisionObject3D
	var absent_figure = null if absent == null else absent.get_node_or_null("Figure")
	_check(absent_body != null and absent_figure != null and not MeshyCharacters.OWNER_STORY.has("aelia") and not absent_figure.shown()
		and not absent_body.visible and absent_body.collision_layer == 0, "A named resident without her own Meshy figure (Aelia) is absent: invisible and without collision")
	# Named residents with their own Meshy figure keep collision, including
	# work assignments. Cassia (story_cassia) is approached from +Z, where no
	# other collider stands between the start point and her body.
	var resident: Node3D = game.world.village_life_world.actors.get("cassia")
	var personal_space := resident as CollisionObject3D
	var resident_figure = null if resident == null else resident.get_node_or_null("Figure")
	_check(personal_space != null and resident_figure != null and MeshyCharacters.OWNER_STORY.has("cassia") and resident_figure.shown() and personal_space.visible
		and personal_space.collision_layer == 8 and resident.get_node_or_null("PersonalSpace") is CollisionShape3D, "A living named resident with her own Meshy figure (Cassia) retains her civilian body and shape")
	var resident_at: Vector3 = Vector3.ZERO if resident == null else resident.global_position
	_place(Vector3(resident_at.x, 0.92, resident_at.z + 1.7))
	game.world.set_touch_move(Vector2(0, -1))
	await _frames(120)
	var resident_distance := Vector2(game.world._player.position.x - resident_at.x, game.world._player.position.z - resident_at.z).length()
	var resident_now: Vector3 = resident_at if resident == null else resident.global_position
	metrics.resident_contact = {"id":"cassia", "resident":_xyz(resident_at), "resident_after":_xyz(resident_now), "player_after":_xyz(game.world._player.position), "distance_m":resident_distance}
	# The merge check must measure her body: she still stands where the approach
	# aimed, and the player walked up to her instead of stopping short.
	_check(resident != null and Vector2(resident_now.x - resident_at.x, resident_now.z - resident_at.z).length() < 0.05
		and game.world._player.position.z < resident_at.z + 0.75, "The approach reaches the resident's own body (she holds her place, the player walks up to her)")
	_check(resident != null and resident_distance > 0.53, "Walking toward the resident cannot merge the two bodies")

	# All twelve techniques are earned by actual contacts with the real practice
	# post. 0.5 m centre distance (6 cm between the 0.28 m player capsule and
	# the 0.16 m post). The placement stays as it is. Since 11.12.2026 the
	# domain books the Meshy boy's contacts from his own clips at their own
	# tempo (youth_meshy, combat_actions.gd strike_kit); uppercut_right now
	# reaches this post in its measured window. Two of his clips do not: in
	# their measured windows the right hook's fist is 0.86-0.91 m and the side
	# kick's foot 1.03-1.08 m ahead of the body, beyond the post, and the shown
	# limb crosses the post before the window (side kick frames 8-14, window
	# 22-28). Moving the post would hide that disagreement; it is an owner
	# decision.
	_place(Vector3(0, 0.92, -6.5))
	await _frames(2)
	var practice_count := int(game.model.data.village.unarmed.practice_hits)
	var contact_frame := _contact_frame("jab_left", Vector2(0, -6.5), Combat.PRACTICE_POINT)
	_check(contact_frame > 0, "The displayed jab reaches the post from 0.5 m (clip frame %d)" % contact_frame)
	await _start_attack("jab_left")
	_check(game.model.data.village.unarmed.practice_hits == practice_count, "The real attack button grants no immediate contact")
	await _frames(maxi(0, contact_frame - 1))
	_check(game.model.data.village.unarmed.practice_hits == practice_count, "No credit before the frame the displayed fist reaches the post")
	await _frames(1)
	_check(game.model.data.village.unarmed.practice_hits == practice_count + 1, "One later contact with the actual post grants one practice hit")
	_record_attack_phase("measured_first_contact", "jab_left")
	await _finish_attack("jab_left")
	for index in 13:
		var technique := "jab_left" if index % 2 == 0 else "jab_right"
		var previous_hits := int(game.model.data.village.unarmed.practice_hits)
		await _start_attack(technique)
		await _finish_attack(technique)
		_check(int(game.model.data.village.unarmed.practice_hits) == previous_hits + 1, "Each admitted catalogue-learning attack earns exactly one contact: %d" % index)
	_check(int(game.model.data.village.unarmed.practice_hits) == practice_count + 14, "Controlled repeated contacts earn the full technique catalogue")
	for id: String in Combat.TECHNIQUES:
		await _frames(100)
		var before := int(game.model.data.village.unarmed.practice_hits)
		if Combat.is_armed(id):
			game.ui.action_requested.emit("attack", {"technique":id})
			_check(not Combat.available(game.model.data,id) and not Combat.busy(game.model.data), "Child touch command cannot start a locked weapon or substitute a fist: " + id)
			_check(int(game.model.data.village.unarmed.practice_hits)==before, "Rejected weapon command leaves practice unchanged: " + id)
			continue
		# An earned technique the childhood player cannot show with a Meshy clip
		# is a loss the owner has not released (41fee4d10 withdrew the headbutt
		# from the Meshy boy). The full start-to-contact path still runs; its
		# failures stay counted and are marked as consequences of that cause.
		var shown := YouthOutfit.shows_technique(game.model.data, id)
		_check(shown, "%s_BLOCKED the childhood Meshy boy has no Meshy clip for the earned technique %s (youth_outfit.gd MESHY_WITHOUT_CLIP); owner decision: obtain a Meshy clip or release the loss" % [id.to_upper(), id])
		if not shown:
			_blocked_by = id.to_upper() + "_BLOCKED"
			blocked.append(_blocked_by)
		await _start_attack(id)
		_check(game.model.data.village.unarmed.technique == id, "UI selects and starts the requested technique: " + id)
		await _finish_attack(id)
		_check(int(game.model.data.village.unarmed.practice_hits) == before + 1, "Exactly one world contact for " + id)
		_blocked_by = ""
	_check(game.model.data.player.age == 12 and game.model.data.progress.training_hits == 0, "Childhood practice neither ages the child nor awards adult certification")

	# A real inserted wall between body and post rejects practice as well as
	# damage. From 0.7 m only the front kick (0.81 m + post) still reaches, so
	# the same kick without the wall is the control that keeps this check real.
	_place(Vector3(0, 0.92, -6.3))
	var blocker := Art.box_collider(game.world, Vector3(1.8, 1.8, 0.12), Vector3(0, 0.9, -6.65))
	await _frames(2)
	var before_wall := int(game.model.data.village.unarmed.practice_hits)
	await _start_attack("front_kick")
	await _finish_attack("front_kick")
	_check(game.model.data.village.unarmed.practice_hits == before_wall, "The real post grants no credit through an intervening wall")
	blocker.queue_free()
	await _frames(2)
	await _start_attack("front_kick")
	await _finish_attack("front_kick")
	_check(game.model.data.village.unarmed.practice_hits == before_wall + 1, "Without the wall the same kick from 0.7 m reaches the post")

	# Pause first cancels the real visual preparation before any domain command.
	await _frames(60)
	var preparation_stamina := float(game.model.data.village.unarmed.stamina)
	var preparation_hits := int(game.model.data.village.unarmed.practice_hits)
	var preparation_commands := _attack_commands
	game.ui.action_requested.emit("attack", {"technique":"jab_left"})
	_check(game.world._pending_attack == "jab_left" and not Combat.busy(game.model.data), "Actual UI input enters preparation before background cancellation")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await _frames(90)
	_check(game.world._pending_attack.is_empty() and game.world._figure._combat_preparing.is_empty() and _attack_commands == preparation_commands, "Background discards preparation without emitting an attack command")
	_check(float(game.model.data.village.unarmed.stamina) == preparation_stamina and int(game.model.data.village.unarmed.practice_hits) == preparation_hits, "Backgrounded preparation spends no stamina and awards no contact")
	_record_attack_phase("paused_preparation", "jab_left")
	game._resume()
	await _frames(2)
	# The original admitted-hit contract is retained separately from preparation.
	await _start_attack("jab_left")
	game.ui.action_requested.emit("move_axis", {"x":1.0, "y":0.0})
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var paused_count := int(game.model.data.village.unarmed.practice_hits)
	await _frames(90)
	_check(game.screen == "paused" and not Combat.busy(game.model.data) and game.world._touch_move == Vector2.ZERO, "Application background cancels accepted attack, movement and gesture state")
	_check(game.model.data.village.unarmed.practice_hits == paused_count, "A paused pending attack cannot turn into a hit")
	_check(game.world._pending_attack.is_empty() and game.world._figure._combat_preparing.is_empty(), "Background also leaves no second queued entry behind the interrupted accepted attack")
	_record_attack_phase("paused_admitted_attack", "jab_left")
	var saved: Dictionary = game._save(false)
	_check(saved.ok, "The completed combined section writes a validated real campaign")
	game.queue_free()
	await process_frame
	await process_frame
	game = Entry.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.world.set_physics_process(false)
	game.ui._finish_intro()
	game.ui.action_requested.emit("continue", {})
	_check(game.screen == "playing" and game.model.data.village.unarmed.practice_hits == paused_count, "A recreated production session resumes the actual saved practice state")
	_check(not Combat.busy(game.model.data) and game.world._touch_move == Vector2.ZERO, "Restart does not revive an interrupted hit or held finger")
	metrics.practice_hits_after_restart = paused_count
	metrics.engine = Engine.get_version_info().string
	metrics.android_device_test = false
	metrics.physics_step_hz = 60
	metrics.attack_phases = attack_phases
	metrics.attack_commands = _attack_commands
	metrics.test_scenario = "Actual main scene; controlled placements isolate terrain, atrium, residents and practice. No claim of a continuous manual walk between fixtures."
	var report_path := OS.get_environment("IMPERATHEN_ACTION_REPORT")
	if not report_path.is_empty():
		metrics.checks = checks
		metrics.failures = failures
		metrics.blocked = blocked
		var report := FileAccess.open(report_path, FileAccess.WRITE)
		if report != null:
			report.store_string(JSON.stringify(metrics, "  ") + "\n")
	game.queue_free()
	await process_frame
	for failure: String in failures:
		printerr("FAIL: " + failure)
	for cause: String in blocked:
		print("ACTION_WORLD_BLOCKED " + cause)
	print("ACTION_WORLD_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("ACTION_WORLD_PASS" if failures.is_empty() else "ACTION_WORLD_FAIL")
	quit(0 if failures.is_empty() else 1)


func _place(at: Vector3) -> void:
	game.model.interrupt_combat()
	game.world._player.position = at
	game.world._player.velocity = Vector3.ZERO
	game.world._figure.rotation.y = 0.0
	game.world._camera_yaw = 0.0
	game.world.set_touch_move(Vector2.ZERO)
	game.model.set_player_position(at)
	game.world.sync_state(game.model.data)


## First live clip frame at which the displayed technique touches the
## training post from `player` (facing -Z), from the measured track.
func _contact_frame(technique: String, player: Vector2, post: Vector2) -> int:
	var timing := Combat.measured(technique, game.model.data)
	var kit := Combat.strike_kit(technique, game.model.data)
	var scale := Combat.strike_scale(game.model.data, technique)
	for frame in range(maxi(1, int(timing.start)), int(timing.end) + 1):
		var hit := Tracks.sweep_body(kit, technique, scale, Vector3(player.x, 0, player.y), 0.0, frame, Vector3(post.x, 0, post.y), Combat.PRACTICE_RADIUS, Combat.PRACTICE_HEIGHT)
		if not hit.is_empty():
			return frame
	return -1


func _observe_attack_command(action: String, payload: Dictionary) -> void:
	if action == "village_unarmed_attack":
		_attack_commands += 1
		_record_attack_phase("domain_command", str(payload.get("technique", "")))


func _record_attack_phase(phase: String, requested: String) -> void:
	var combat: Dictionary = game.model.data.village.unarmed
	var row := {"phase":phase, "requested":requested, "physics_tick":_physics_ticks,
		"pending":game.world._pending_attack, "preparing":game.world._figure._combat_preparing,
		"technique":str(combat.technique), "elapsed":float(combat.elapsed), "stamina":float(combat.stamina),
		"practice_hits":int(combat.practice_hits), "resolved_hits":int(combat.resolved_hits),
		"commands":_attack_commands, "contact_kit":Combat.strike_kit(requested, game.model.data),
		"contact_scale":Combat.strike_scale(game.model.data, requested)}
	attack_phases.append(row)
	print("ACTION_WORLD_PHASE " + JSON.stringify(row))


func _start_attack(technique: String) -> bool:
	# A placement can still be settling onto the actual floor. This bounded
	# wait runs the existing Main/World clocks; it never edits combat state.
	for tick in 30:
		if game.world._player.is_on_floor() and Vector2(game.world._player.velocity.x, game.world._player.velocity.z).length() <= 0.01:
			break
		await _frames(1)
	var ready: bool = game.world._player.is_on_floor() and Vector2(game.world._player.velocity.x, game.world._player.velocity.z).length() <= 0.01 and not Combat.busy(game.model.data) and game.world._pending_attack.is_empty()
	_check(ready, "Attack starts from the actual grounded idle boundary: " + technique)
	_check(Combat.available(game.model.data, technique), "Requested technique is earned before input: " + technique)
	if not ready or not Combat.available(game.model.data, technique):
		return false
	var before: Dictionary = game.model.data.village.unarmed.duplicate(true)
	var commands_before := _attack_commands
	var prior_stamina := float(before.stamina)
	game.ui.action_requested.emit("attack", {"technique":technique})
	_record_attack_phase("ui_preparation", technique)
	_check(game.world._pending_attack == technique and game.world._figure._combat_preparing == technique and not Combat.busy(game.model.data), "UI prepares the requested original pose before domain admission: " + technique)
	var entry_ticks := 0
	var entry_budget := ceili(float(game.world._figure.COMBAT_ENTRY_SECONDS) * 60.0) + 2
	while str(game.model.data.village.unarmed.technique) != technique and entry_ticks < entry_budget:
		var waiting: Dictionary = game.model.data.village.unarmed
		_check(_attack_commands == commands_before and float(waiting.elapsed) == 0.0 and str(waiting.technique).is_empty()
			and float(waiting.stamina) + 0.000001 >= prior_stamina and int(waiting.practice_hits) == int(before.practice_hits)
			and int(waiting.resolved_hits) == int(before.resolved_hits), "Preparation has no command, action clock, stamina charge or contact: " + technique)
		prior_stamina = float(waiting.stamina)
		if game.world._pending_attack != technique:
			break
		await _frames(1)
		entry_ticks += 1
	var active: Dictionary = game.model.data.village.unarmed
	var admitted: bool = str(active.technique) == technique and float(active.elapsed) == 0.0 and _attack_commands == commands_before + 1
	_check(admitted and entry_ticks >= ceili(float(game.world._figure.COMBAT_ENTRY_SECONDS) * 60.0) - 1
		and game.world._pending_attack.is_empty() and game.world._figure._combat_preparing.is_empty(), "Exactly one command follows the full bounded entry and starts at domain time zero: " + technique)
	_check(int(active.practice_hits) == int(before.practice_hits) and int(active.resolved_hits) == int(before.resolved_hits), "Admission itself never awards an early contact: " + technique)
	_record_attack_phase("admitted" if admitted else "admission_failed", technique)
	attack_phases.back()["entry_ticks"] = entry_ticks
	return admitted


func _finish_attack(technique: String) -> void:
	var commands_before := _attack_commands
	_check(str(game.model.data.village.unarmed.technique) == technique, "Recovery observes the admitted technique: " + technique)
	var ticks := 0
	var limit := ceili(Combat.duration(technique, game.model.data) * 60.0) + 2
	while (Combat.busy(game.model.data) or not game.world._pending_attack.is_empty()) and ticks < limit:
		await _frames(1)
		ticks += 1
	_check(not Combat.busy(game.model.data) and game.world._pending_attack.is_empty() and game.world._figure._combat_preparing.is_empty(), "The authoritative action reaches idle within its unchanged duration: " + technique)
	_check(_attack_commands == commands_before, "One admitted input cannot replay during recovery: " + technique)
	_record_attack_phase("idle", technique)
	attack_phases.back()["recovery_ticks"] = ticks


func _frames(number: int) -> void:
	for frame in number:
		await physics_frame
		_physics_ticks += 1
		game._physics_process(1.0 / 60.0)
		game.world._physics_process(1.0 / 60.0)
		game._process(1.0 / 60.0)


func _xyz(value: Vector3) -> Array:
	return [value.x, value.y, value.z]


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message if _blocked_by.is_empty() or message.begins_with(_blocked_by) else message + " [consequence of " + _blocked_by + "]")
