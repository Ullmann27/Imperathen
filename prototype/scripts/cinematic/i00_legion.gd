extends Node3D
## The legion of the I-00 cold open "Drei Legionen im Regen" (06.12.2026).
##
## Only the owner's own Meshy fighters stand here, each with its own skeleton
## and its own Meshy clips at their recorded speed (1.0x): legionaries,
## spearmen, officers and archers (MeshyCharacters.COMBAT_CAST). The owner
## admitted them for this scene on 05.12.2026: "die Legion sind also auch
## schon die echten Charaktere, die Legionäre, und sind ja auch schon
## vervielfacht und unterschiedlich." Gameplay formations stay locked
## (soldier_visual.gd ADMITTED_FORMATION_CAST); this is a scene cast only.
##
## Layout follows docs/44_integration/handover_20261205/prologue_design.json:
## three blocks facing the commanders' anchors, auxiliary archers on the left
## flank, officers at the flanks and a column on the road that sets off north
## in the departure beat. Nobody stands on the Caesar or Labienus anchors and
## no figure carries a standard; the standards stay the existing props.
##
## Motion: every man plays his own idle from his own offset, glances round
## (his own "look"), murmurs to his neighbour (his own "talk"). The officer
## in front of Block R walks up and down the front like in a film (owner,
## 06.12.2026: "dass sich der Anführer auch bewegt, hin und her geht"): his
## own Meshy march at its measured stride, a stop at each end, a turn to the
## men and his own talk and signal to them, then back along the line. Nothing is posed by hand and no clip is
## stretched. The idle life runs on the real clock, so the camp never freezes
## into statues while the player reads a held beat; only the column's march
## follows the film clock (it stands at ease while the film clock holds).

const Characters := preload("res://scripts/visuals/meshy_character_registry.gd")
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
const CampScenery := preload("res://scripts/cinematic/i00_camp_scenery.gd")
const MeshyRigRepair := preload("res://scripts/visuals/meshy_rig_repair.gd")

## The film second the column sets off (i00_departure, legions_depart cut).
const COLUMN_DEPARTS := 38.49
const ROLES := ["legionary", "spearman", "officer", "archer"]
## No man within this distance of the commanders' anchors (they stay offscreen).
const ANCHOR_CLEAR := 2.0
const CAESAR := Vector2(-2.4, 2.2)
const LABIENUS := Vector2(2.4, 2.0)
## The officer's beat along the front of Block R (which spans x 6.5..11.5 at
## z -5): his old mark at the right end, the left end 4.8 m along the line.
const PACE_ENDS := [Vector2(11.2, -2.4), Vector2(6.4, -2.4)]
const PACE_BLOCK := Vector2(9.0, -6.5)
const PACE_SPEAK := Vector2(4.5, 7.0)
const PACE_TURN_RATE := 2.4

var actors: Array[Dictionary] = []
var _column: Array[Dictionary] = []
var _film_clock := -1.0
var _column_marching := false
var _idle_clock := 0.0
var _scenes := {}


## Whether every figure of this scene is installed with all four tiers.
static func cast_complete() -> bool:
	for role: String in ROLES:
		if not AdultCast.combat_complete(role):
			return false
	return true


static func _hash(text: String) -> int:
	return absi(hash(text))


static func _jitter(id: String, salt: String, amount: float) -> float:
	return (float(_hash(id + salt) % 2001) / 1000.0 - 1.0) * amount


func build(profile: String) -> int:
	if not actors.is_empty() or not cast_complete():
		return actors.size()
	name = "I00Legion"
	# Rank composition per profile (design section 2): front to back.
	var ranks: Array = ["legionary", "legionary", "spearman"]
	var archer_ranks := 2
	var archer_files := 3
	var column_ranks := 3
	if profile == "low":
		ranks = ["legionary", "spearman"]
		archer_files = 2
		column_ranks = 2
	elif profile in ["high", "very_high", "ultra"]:
		ranks = ["legionary", "legionary", "legionary", "spearman"]
		archer_ranks = 3
		column_ranks = 4
	var blocks := {"L": [-9.0, -5.0], "C": [0.0, -5.2], "R": [9.0, -5.0]}
	for block: String in blocks:
		var cx: float = blocks[block][0]
		var front: float = blocks[block][1]
		for rank in ranks.size():
			var rank_shift := _jitter(block + str(rank), "shift", 0.2)
			for file in 6:
				var id := "%s_r%df%d" % [block, rank + 1, file + 1]
				var role: String = ranks[rank]
				# Front ranks of L and C mix spearmen in (L S L L S L) so no
				# row of identical men stands in front of the camera.
				if rank == 0 and block in ["L", "C"] and file in [1, 4]:
					role = "spearman"
				elif role == "spearman" and block in ["L", "C"] and file in [1, 4]:
					role = "legionary"
				var x := cx - 2.5 + float(file) + rank_shift + _jitter(id, "x", 0.12)
				var z := front - 1.5 * float(rank) + _jitter(id, "z", 0.15)
				var yaw := deg_to_rad(_jitter(id, "yaw", 6.0))
				if block == "R":
					yaw += deg_to_rad(-14.0)
				# Tier by the closest camera of the shot list (design section 3):
				# only the front rank stands near a lens.
				var tier := 2 if rank == 0 else 3
				if block == "L" and rank == 0 and profile != "low":
					tier = 1
				_add(id, role, Vector2(x, z), yaw, tier, "rank")
	# Auxiliary archers on the left flank.
	for rank in archer_ranks:
		for file in archer_files:
			var id := "A_r%df%d" % [rank + 1, file + 1]
			_add(id, "archer", Vector2(-15.0 + float(file) + _jitter(id, "x", 0.1), -5.4 - 1.5 * float(rank) + _jitter(id, "z", 0.12)), deg_to_rad(8.0 + _jitter(id, "yaw", 5.0)), 2 if rank == 0 else 3, "rank")
	# Officers: O_R addresses Block R, O_C and O_L on the flanks.
	_add("O_R", "officer", PACE_ENDS[0], atan2(-2.2, -4.85), 2, "pacer")
	_add("O_C", "officer", Vector2(-3.6, -4.1), deg_to_rad(-10.0), 2, "rank")
	_add("O_L", "officer", Vector2(-5.4, -4.0), deg_to_rad(12.0), 2, "rank")
	# The sentry next to the left standard.
	_add("S_L", "legionary", Vector2(-9.85, -3.35), deg_to_rad(25.0), 2 if profile == "low" else 1, "rank")
	# The column on the road, facing north (-z); it sets off at the departure.
	var rear := -14.0
	for rank in column_ranks:
		for file in 4:
			var id := "K_r%df%d" % [rank + 1, file + 1]
			var z := rear - 1.5 * float(column_ranks - 1 - rank)
			_add(id, "legionary" if file in [0, 3] or rank % 2 == 1 else "spearman", Vector2(-1.5 + float(file) + _jitter(id, "x", 0.08), z), PI, 3, "column")
	_add("K_lead", "officer", Vector2(0.0, rear - 1.5 * float(column_ranks - 1) - 1.8), PI, 3, "column")
	return actors.size()


func _scene(role: String, tier: int) -> PackedScene:
	var path := Characters.tier_path(AdultCast.combat_asset(role), tier)
	if not _scenes.has(path):
		_scenes[path] = load(path) as PackedScene
	return _scenes[path]


func _add(id: String, role: String, at: Vector2, yaw: float, tier: int, kind: String) -> void:
	if at.distance_to(CAESAR) < ANCHOR_CLEAR or at.distance_to(LABIENUS) < ANCHOR_CLEAR:
		return
	var scene := _scene(role, tier)
	if scene == null:
		return
	var body := scene.instantiate() as Node3D
	if body == null:
		return
	# The archers' rig ties arm and shoe skin to helper bones no clip moves.
	MeshyRigRepair.repair(body)
	body.name = id
	var ground := CampScenery._ground_point(at.x, at.y)
	body.position = Vector3(at.x, ground.y, at.y)
	body.rotation.y = yaw
	var scale_jitter := 1.0 + (_jitter(id, "scale", 0.025) if kind != "column" else 0.0)
	body.scale = Vector3.ONE * scale_jitter
	add_child(body)
	var players := body.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		body.queue_free()
		return
	var animator := players[0] as AnimationPlayer
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tier >= 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var entry := {"id": id, "role": role, "kind": kind, "body": body, "animator": animator, "tier": tier,
		"start": Vector3(body.position), "next_cue": 2.0 + float(_hash(id + "cue") % 1400) / 100.0, "clip": "idle"}
	_loop(animator, "idle")
	_loop(animator, "march")
	_loop(animator, "spear_walk")
	animator.play("idle")
	var idle_length := animator.current_animation_length
	if idle_length > 0.05:
		animator.seek(float(_hash(id + "phase") % 1000) / 1000.0 * idle_length, true)
	animator.speed_scale = 1.0
	actors.append(entry)
	if kind == "column":
		_column.append(entry)


func _loop(animator: AnimationPlayer, clip: String) -> void:
	if animator.has_animation(clip):
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR


## A clip of the man's own set, crossfaded, then back to his idle.
func _cue(entry: Dictionary, clip: String) -> void:
	var animator: AnimationPlayer = entry.animator
	if not animator.has_animation(clip):
		return
	animator.play(clip, 0.4)
	animator.queue("idle")
	entry.clip = clip


func _process(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or not is_visible_in_tree():
		return
	_idle_clock += delta
	for entry: Dictionary in actors:
		if entry.kind == "column" and _column_marching:
			continue
		if entry.kind == "pacer":
			_pace(entry, delta)
			continue
		if _idle_clock < float(entry.next_cue):
			continue
		var animator: AnimationPlayer = entry.animator
		var period := 7.0 + float(_hash(str(entry.id) + str(int(_idle_clock))) % 900) / 100.0
		entry.next_cue = _idle_clock + period
		if animator.current_animation != "idle":
			continue
		var pick := _hash(str(entry.id) + str(int(_idle_clock * 10.0))) % 10
		if entry.kind == "speaker":
			_cue(entry, "signal" if pick < 3 else "talk")
			entry.next_cue = _idle_clock + 1.5 + float(pick) * 0.2
		elif pick < 6:
			_cue(entry, "look")
		elif pick < 8:
			_cue(entry, "talk")
		else:
			_cue(entry, "ready" if entry.role != "officer" else "look")


## The officer's beat: speak to the men, turn along the line, walk to the
## other end at the clip's own ground speed, turn to the men, speak again.
func _pace(entry: Dictionary, delta: float) -> void:
	var body: Node3D = entry.body
	var animator: AnimationPlayer = entry.animator
	var here := Vector2(body.position.x, body.position.z)
	var phase := str(entry.get("pace", "speak"))
	var goal: Vector2 = PACE_ENDS[int(entry.get("pace_end", 1))]
	match phase:
		"speak":
			if not entry.has("pace_until"):
				entry.pace_until = _idle_clock + lerpf(PACE_SPEAK.x, PACE_SPEAK.y, float(_hash(str(entry.id) + str(int(_idle_clock))) % 100) / 100.0)
				entry.next_cue = _idle_clock
			if _idle_clock >= float(entry.next_cue) and animator.current_animation == "idle":
				_cue(entry, "signal" if _hash(str(entry.id) + str(int(_idle_clock * 10.0))) % 3 == 0 else "talk")
				entry.next_cue = _idle_clock + 2.2
			if _idle_clock >= float(entry.pace_until) and animator.current_animation == "idle":
				entry.erase("pace_until")
				entry.pace = "turn_out"
		"turn_out", "turn_in":
			var target := goal - here if phase == "turn_out" else PACE_BLOCK - here
			var yaw := atan2(target.x, target.y)
			body.rotation.y = rotate_toward(body.rotation.y, yaw, PACE_TURN_RATE * delta)
			if absf(angle_difference(body.rotation.y, yaw)) < 0.02:
				entry.pace = "walk" if phase == "turn_out" else "speak"
				if phase == "turn_out":
					animator.play("march", 0.3)
		"walk":
			var stride := float((Characters.OWNER_STRIDES.get(AdultCast.combat_asset("officer"), {}) as Dictionary).get("march", 1.3))
			var length := animator.get_animation("march").length if animator.has_animation("march") else 1.0
			var step := (goal - here).limit_length(stride / maxf(length, 0.1) * delta)
			here += step
			if step.length() > 0.0001:
				body.rotation.y = rotate_toward(body.rotation.y, atan2(step.x, step.y), PACE_TURN_RATE * delta)
			body.position = Vector3(here.x, CampScenery._ground_point(here.x, here.y).y, here.y)
			if here.distance_to(goal) < 0.01:
				animator.play("idle", 0.35)
				entry.pace_end = 1 - int(entry.get("pace_end", 1))
				entry.pace = "turn_in"


## The film clock of the director (i00_stage.sample_presentation): the column
## marches north from the departure cut at its own measured stride.
func sample_film(seconds: float) -> void:
	if not is_finite(seconds):
		return
	var advancing := seconds > _film_clock + 0.0001
	var rewound := seconds < _film_clock - 0.0001
	_film_clock = seconds
	var marching := seconds >= COLUMN_DEPARTS and advancing
	if rewound and seconds < COLUMN_DEPARTS:
		for entry: Dictionary in _column:
			(entry.body as Node3D).position = entry.start
	for entry: Dictionary in _column:
		var body: Node3D = entry.body
		var animator: AnimationPlayer = entry.animator
		var walk := "spear_walk" if entry.role == "spearman" and animator.has_animation("spear_walk") else "march"
		if seconds >= COLUMN_DEPARTS:
			var stride := float((Characters.OWNER_STRIDES.get(AdultCast.combat_asset(entry.role), {}) as Dictionary).get("march", 1.3))
			# The clip's own ground speed: cycle stride over cycle length.
			var length := animator.get_animation(walk).length if animator.has_animation(walk) else 1.0
			var speed := stride / maxf(length, 0.1)
			var start: Vector3 = entry.start
			var travelled := speed * (seconds - COLUMN_DEPARTS)
			var target := Vector3(start.x, 0.0, start.z - travelled)
			target.y = CampScenery._ground_point(target.x, target.z).y
			body.position = target
		if marching and animator.current_animation != walk:
			animator.play(walk, 0.35)
			# March in step: the whole column shares the phase.
			animator.seek(fposmod(seconds - COLUMN_DEPARTS, maxf(animator.current_animation_length, 0.1)), false)
		elif not marching and animator.current_animation == walk:
			animator.play("idle", 0.35)
	_column_marching = marching


## Every rig on the I-00 stage belongs to this legion and is one exact tier
## of an admitted combat figure (AdultCast.accepts_combat), and no man stands
## on the commanders' anchors. Without the cast files the stage holds no rig.
static func stage_cast_admitted(stage: Node) -> bool:
	for rig: Node in stage.find_children("*", "Skeleton3D", true, false):
		var body: Node = rig
		while body != null and not (body.get_parent() != null and body.get_parent().name == "I00Legion"):
			body = body.get_parent()
		if body == null or not (body is Node3D):
			return false
		var admitted := false
		for role: String in ROLES:
			if AdultCast.accepts_combat(role, body.scene_file_path):
				admitted = true
		var at := Vector2((body as Node3D).position.x, (body as Node3D).position.z)
		if not admitted or at.distance_to(CAESAR) < ANCHOR_CLEAR or at.distance_to(LABIENUS) < ANCHOR_CLEAR:
			return false
	return true
