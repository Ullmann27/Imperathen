extends SceneTree

const Roles := preload("res://scripts/visuals/combat_motion_roles.gd")
const Soldier := preload("res://scripts/visuals/soldier_visual.gd")
const Combat := preload("res://scripts/domain/combat_actions.gd")
const PlayerWorld := preload("res://scripts/world/player_action_world.gd")
var errors: Array[String] = []
var checks := 0

class FigureProbe extends Node3D:
	var clip := "idle"
	var last_technique := ""
	func set_service_gear(_available: bool) -> void:
		pass
	func sample_combat(technique: String, _position: float) -> void:
		last_technique = technique
	func cancel_action() -> void:
		last_technique = ""

class PlayerWorldProbe extends Node3D:
	var _active := true
	var _figure := FigureProbe.new()
	var _training_label := Label3D.new()
	func _ready() -> void:
		add_child(_figure)
		add_child(_training_label)


func _initialize() -> void:
	call_deferred("_run")

func require(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)

func _run() -> void:
	var civ: Dictionary = {}
	Combat.start({"village": civ})
	var view: Dictionary = civ.unarmed
	var copy_before := view.duplicate(true)
	var timing: Dictionary = Combat.measured("jab_left")
	require(not timing.is_empty(), "Existing Marcus track was not found")
	require(Roles.player_phase(view, {}, 10.0) == "ready", "Marcus initial state")
	require(view == copy_before, "Presentation changed the save state")
	view.technique = "jab_left"
	var a := float(timing.start_s)
	var b := float(timing.end_s)
	view.elapsed = a * 0.5
	require(Roles.player_phase(view, timing, 10.0) == "prepare", "Marcus anticipation")
	view.elapsed = (a + b) * 0.5
	require(Roles.player_phase(view, timing, 10.0) == "active", "Marcus active")
	view.elapsed = b + 0.05
	require(Roles.player_phase(view, timing, 10.0) == "recover", "Marcus recovery")
	view.technique = ""
	view.stamina = 4.0
	require(Roles.player_phase(view, {}, 10.0) == "winded", "Marcus fatigue")
	view.guard_remaining = 0.4
	require(Roles.player_phase(view, {}, 10.0) == "guard", "Marcus shield/guard UI")
	view.guard_remaining = 0.0
	view.dodge_remaining = 0.4
	require(Roles.player_phase(view, {}, 10.0) == "dodge", "Marcus movement UI")
	var fake_world := PlayerWorldProbe.new()
	root.add_child(fake_world)
	var adapter := PlayerWorld.new(fake_world)
	Combat.start({"village": civ})
	view = civ.unarmed
	adapter.sync({"village": civ})
	require(fake_world._training_label.text.contains("Bereit · Ausdauer 100/100"), "Training label readiness")
	view.technique = "jab_left"
	view.elapsed = a * 0.5
	adapter.sync({"village": civ})
	require(fake_world._training_label.text.contains("Ansatz"), "Training label phase")
	require(fake_world._figure.last_technique == "jab_left", "Existing animation dispatch was lost")
	view.elapsed = b + 0.05
	adapter.sync({"village": civ})
	require(fake_world._training_label.text.contains("Fängt die Bewegung ab"), "Training label recovery")
	fake_world.free()
	require(Roles.troop_profile("archer", "archer", "aux_funditor_balearicus") == "slinger", "Slinger profile lost to shared archer mesh")
	require(Roles.troop_profile("archer", "archer", "archer_trial") == "archer", "Archer role")
	require(Roles.troop_profile("infantry", "officer", "") == "officer", "Officer role")
	require(Roles.troop_profile("skirmisher", "spear", "") == "auxiliary", "Auxiliary role")
	require(Roles.troop_profile("spear", "spear", "") == "spearman", "Spearman role")
	require(Roles.troop_profile("infantry", "heavy", "germanic_retainer") == "swordsman", "Sword profile must not collapse into heavy infantry")
	require(Roles.troop_profile("cavalry", "spear", "") == "cavalry", "Mounted role")
	require(Roles.troop_profile("crossbow", "archer", "") != "crossbow_optional", "Optional crossbow profile was enabled")
	require(Roles.formation_cue("testudo") == "FORMATION_02" and Roles.formation_cue("column") == "FORMATION_01", "Formation cues")
	require(Roles.formation_cue("invalid") == "", "Unknown formation defaulted incorrectly")
	for role: String in ["heavy", "archer", "spear", "officer"]:
		var figure := Soldier.new()
		figure.role = role
		root.add_child(figure)
		require(figure.player != null, "Missing imported " + role + " animator")
		if figure.player == null:
			figure.free()
			continue
		var resolved := Roles.troop_profile("spear", "spear", "") if role == "spear" else role
		figure.set_motion_profile(resolved)
		figure.present("march", 0.42, 0.016)
		require(figure.state == "march", "Original march missing " + role)
		figure.present("idle", 0.0, 0.016)
		require(figure.state == "idle", "Idle fallback missing " + role)
		var blend := Roles.settling_blend(resolved, "march", "idle", true)
		require(is_equal_approx(figure._blend_left, blend), "Unexpected blend " + role)
		figure.free()
	require(Roles.settling_blend("heavy", "attack", "idle", true) == 0.12, "Unchanged combat transition")
	require(Roles.settling_blend("heavy", "march", "idle", true) > Roles.settling_blend("archer", "march", "idle", true), "Heavy and light are visually identical")
	for err in errors:
		printerr(err)
	print(JSON.stringify({"checks": checks, "errors": errors, "scope":"player phase, role routing and imported soldier clips"}))
	quit(0 if errors.is_empty() else 1)
