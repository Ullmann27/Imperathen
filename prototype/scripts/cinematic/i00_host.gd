extends Node3D
## The host behind the legion of I-00: cohort after cohort of the owner's own
## Meshy legionaries and spearmen, to the horizon of the camp (owner, 06.12.2026:
## "dass da wirklich Tausende von Soldaten stehen mit Legionen etc. Das muss
## wirklich eindrucksvoll sein").
##
## A thousand skinned figures would stop any phone, so the men of the host are
## drawn in batches (MultiMesh). Their bodies are the Meshy figure's own far
## detail level, posed by the figure's own Meshy clips: frames of its idle and
## of its "look" are taken from the real skeleton (Godot's
## bake_mesh_from_current_skeleton_pose) and shown one after the other at the
## clip's own speed, every group of men from its own point in the clip, now
## and then a group looking round. No pose is made by hand, no clip changes.
##
## The legion's speaking and acting men (i00_legion.gd) stay real rigs in
## front; the host stands behind them and on the flanks, keeps the road for
## the marching column free and never stands in a tent.

const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
const Characters := preload("res://scripts/visuals/meshy_character_registry.gd")
const CampScenery := preload("res://scripts/cinematic/i00_camp_scenery.gd")
const MeshyRigRepair := preload("res://scripts/visuals/meshy_rig_repair.gd")

## Men per quality profile. A cohort here is 6 ranks of 10.
const MEN := {"low": 360, "balanced": 960, "medium": 960, "high": 1680, "very_high": 2640, "ultra": 2640}
const RANKS := 6
const FILES := 10
const FILE_GAP := 1.0
const RANK_GAP := 1.4
## Fronts of the cohort rows (behind the legion's blocks, which end at -9.5)
## and the centres of the cohort columns: the road |x| < 4 stays free for the
## column, the tents at x = +-18 (half width 2.45 with stakes) stay clear.
const ROW_FRONTS := [-13.0, -24.0, -35.0, -46.0, -57.0, -68.0, -79.0]
const COLUMN_CENTRES := [-9.5, 9.5, -27.0, 27.0, -40.0, 40.0, -53.0, 53.0]
const TENTS := [Vector2(-18, -18), Vector2(-18, -7), Vector2(-18, 4), Vector2(18, -18), Vector2(18, -7), Vector2(18, 4)]
const TENT_CLEAR := Vector2(3.0, 2.4)
const ROAD_HALF := 4.0
## Groups per figure: every group stands at its own point of the clip.
const GROUPS := 8
## Seconds one baked frame is shown: the clip runs at its own speed.
const FRAME_SECONDS := 0.4
## Share of clip turns in which a group looks round instead of standing.
const LOOK_SHARE := 4
const TIER := 3

var men := 0
## role -> {"idle": [ArrayMesh], "look": [ArrayMesh], "offset": Transform3D}
var _frames := {}
## [{"role", "multimesh", "clip", "frame", "turn"}]
var _groups: Array[Dictionary] = []
var _clock := 0.0
var _step := 0
var _building := false


static func _hash(text: String) -> int:
	return absi(hash(text))


static func _jitter(id: String, salt: String, amount: float) -> float:
	return (float(_hash(id + salt) % 2001) / 1000.0 - 1.0) * amount


## The places of the host's men, nearest cohorts first: [position, yaw, role].
static func layout(count: int) -> Array:
	var cohorts: Array = []
	for front: float in ROW_FRONTS:
		for centre: float in COLUMN_CENTRES:
			cohorts.append(Vector2(centre, front))
	cohorts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(Vector2(0, -8)) < b.distance_to(Vector2(0, -8)))
	var places: Array = []
	for cohort: Vector2 in cohorts:
		if places.size() >= count:
			break
		# Outer cohorts turn a little toward the commanders' place.
		var turn := clampf(-cohort.x * 0.008, -0.35, 0.35)
		for rank in RANKS:
			for file in FILES:
				var id := "%d_%d_%d_%d" % [int(cohort.x), int(cohort.y), rank, file]
				var at := Vector2(cohort.x - (FILES - 1) * FILE_GAP * 0.5 + file * FILE_GAP + _jitter(id, "x", 0.12),
					cohort.y - rank * RANK_GAP + _jitter(id, "z", 0.15))
				if not open_ground(at):
					continue
				var role := "spearman" if rank % 2 == 1 or file in [2, 7] else "legionary"
				places.append([at, turn + deg_to_rad(_jitter(id, "yaw", 6.0)), role])
	places.resize(mini(places.size(), count))
	return places


## Whether a man of the host may stand here: not on the road, not in a tent.
static func open_ground(at: Vector2) -> bool:
	if absf(at.x) < ROAD_HALF and at.y < -9.5:
		return false
	for tent: Vector2 in TENTS:
		if absf(at.x - tent.x) < TENT_CLEAR.x and absf(at.y - tent.y) < TENT_CLEAR.y:
			return false
	return true


## Builds the host for this quality profile; returns the number of men
## planned. The figure's skin binds to its skeleton only inside the scene tree
## and after a frame, so the men appear a frame later (`men` counts them).
func build(profile: String) -> int:
	name = "I00Host"
	var planned := layout(int(MEN.get(profile, MEN.balanced)))
	if _building or not _groups.is_empty():
		return planned.size()
	_building = true
	if not is_inside_tree():
		ready.connect(_assemble.bind(planned), CONNECT_ONE_SHOT)
	else:
		_assemble.call_deferred(planned)
	return planned.size()


func _assemble(places: Array) -> void:
	var by_role := {}
	for place: Array in places:
		if not by_role.has(place[2]):
			by_role[place[2]] = []
		(by_role[place[2]] as Array).append(place)
	var bodies := {}
	for role: String in by_role:
		var body := _figure(role)
		if body != null:
			bodies[role] = body
	if bodies.is_empty():
		return
	# One frame for the skeletons to register their skins. A connection, not an
	# await: a prologue skipped or chained in that frame frees the host, and a
	# freed host is simply not called (an await would resume into it).
	get_tree().process_frame.connect(_bake_all.bind(by_role, bodies), CONNECT_ONE_SHOT)


func _bake_all(by_role: Dictionary, bodies: Dictionary) -> void:
	if not is_inside_tree():
		# The stage left the scene before the bake: the skins are unbound and
		# nothing of the host would be seen.
		_building = false
		for body: Node in bodies.values():
			body.queue_free()
		return
	for role: String in bodies:
		_bake(role, bodies[role])
		(bodies[role] as Node).queue_free()
	for role: String in by_role:
		if not _frames.has(role):
			continue
		var frames: Dictionary = _frames[role]
		var offset: Transform3D = frames.offset
		var buckets: Array = []
		for group in GROUPS:
			buckets.append([])
		for place: Array in by_role[role]:
			var at: Vector2 = place[0]
			buckets[_hash("%.2f:%.2f" % [at.x, at.y]) % GROUPS].append(place)
		for group in GROUPS:
			var bucket: Array = buckets[group]
			if bucket.is_empty():
				continue
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.mesh = (frames.idle as Array)[0]
			multimesh.instance_count = bucket.size()
			for index in bucket.size():
				var place: Array = bucket[index]
				var at: Vector2 = place[0]
				var ground := CampScenery._ground_point(at.x, at.y)
				var scale_jitter := 1.0 + _jitter("%.2f%.2f" % [at.x, at.y], "scale", 0.025)
				var body := Transform3D(Basis(Vector3.UP, float(place[1])).scaled(Vector3.ONE * scale_jitter), Vector3(at.x, ground.y, at.y))
				multimesh.set_instance_transform(index, body * offset)
			var view := MultiMeshInstance3D.new()
			view.name = "%s_%d" % [role, group]
			view.multimesh = multimesh
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(view)
			var length := (frames.idle as Array).size()
			_groups.append({"role": role, "multimesh": multimesh, "clip": "idle", "frame": (group * 3) % length, "turn": 0, "group": group})
			men += bucket.size()
	_show()


## One hidden Meshy figure of this role, its rig repaired, in the tree.
func _figure(role: String) -> Node3D:
	var path := Characters.tier_path(AdultCast.combat_asset(role), TIER)
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	var body := scene.instantiate() as Node3D if scene != null else null
	if body == null:
		return null
	MeshyRigRepair.repair(body)
	body.name = "Bake_" + role
	add_child(body)
	return body


## Frames of the figure's own idle and look clips, taken from its skeleton.
func _bake(role: String, body: Node3D) -> void:
	var animator := body.find_children("*", "AnimationPlayer", true, false)
	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	if animator.is_empty() or meshes.is_empty():
		return
	var player := animator[0] as AnimationPlayer
	var shape := meshes[0] as MeshInstance3D
	var skin := shape.get_skin_reference()
	if skin == null or not skin.get_skeleton().is_valid():
		# A pose is baked from the rendering server's skeleton. Headless runs
		# (dummy renderer) have none: there is nothing to see and nothing to bake.
		return
	var offset := Transform3D.IDENTITY
	var node: Node = shape
	while node != body and node is Node3D:
		offset = (node as Node3D).transform * offset
		node = node.get_parent()
	var result := {"offset": offset}
	for clip: String in ["idle", "look"]:
		var frames: Array[ArrayMesh] = []
		if player.has_animation(clip):
			var length := player.get_animation(clip).length
			var count := clampi(int(round(length / FRAME_SECONDS)), 2, 24)
			player.play(clip)
			for frame in count:
				player.seek(length * float(frame) / float(count), true)
				var baked := shape.bake_mesh_from_current_skeleton_pose()
				if baked == null:
					continue
				for surface in baked.get_surface_count():
					baked.surface_set_material(surface, shape.get_active_material(surface))
				frames.append(baked)
		result[clip] = frames
	if (result.idle as Array).is_empty():
		return
	if (result.look as Array).is_empty():
		result.look = result.idle
	_frames[role] = result


func _process(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or not is_visible_in_tree() or _groups.is_empty():
		return
	_clock += delta
	var step := int(_clock / FRAME_SECONDS)
	if step == _step:
		return
	_step = step
	for group: Dictionary in _groups:
		var frames: Array = _frames[group.role][group.clip]
		group.frame = int(group.frame) + 1
		if int(group.frame) >= frames.size():
			# The clip's end: the group stands on or looks round for a turn.
			group.turn = int(group.turn) + 1
			group.clip = "look" if _hash("%s%d%d" % [group.role, group.group, group.turn]) % LOOK_SHARE == 0 else "idle"
			group.frame = 0
	_show()


func _show() -> void:
	for group: Dictionary in _groups:
		var frames: Array = _frames[group.role][group.clip]
		(group.multimesh as MultiMesh).mesh = frames[int(group.frame) % frames.size()]
