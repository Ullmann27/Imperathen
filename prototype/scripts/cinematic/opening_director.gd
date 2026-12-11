extends Node3D
## Five authored shots in the production village. This camera owns no game state.
## The original camera, labels, transforms and selected quality survive skip/finish.

signal shot_started(shot_id: String)
signal shot_finished(shot_id: String)

const SafeVegetation := preload("res://scripts/vegetation/vegetation_safe.gd")
const HistoricalStage = preload("res://scripts/cinematic/i00_stage.gd")
const RegionalTerrain := preload("res://scripts/world/regional_terrain.gd")
const I01Props = preload("res://scripts/world/village/i01_props.gd")
const I01 = preload("res://scripts/story/i01_three_cups.gd")
const LineMoods = preload("res://scripts/story/line_moods.gd")
## Figures whose faces may keep a line's feeling during a film.
const MOOD_CAST := ["player", "julia", "silvanus", "marcus"]
const I01Wake = preload("res://scripts/world/village/i01_wake.gd")
const GazeMark = preload("res://scripts/cinematic/gaze_mark.gd")
const ImperialIntro = preload("res://scripts/ui/imperial_intro.gd")
## Authored framings assume 16:9. On a narrower screen (Fold7 inner display
## 1968x2184) a fixed vertical field left half the width: Silvanus filled the
## I-04 close-up (09.12.2026). Widen the vertical field by the square root of
## the lost width, so a close-up keeps air beside the head without shrinking
## the face to a long shot.
const AUTHORED_ASPECT := 16.0 / 9.0
const MAX_ASPECT_FOV := 65.0
const I00_SHOTS := ["legions_halt", "aquileia_detail", "legions_rain", "caesar_orders", "labienus_orders", "legions_depart"]
const SHOT_IDS := ["legions_halt", "aquileia_detail", "legions_rain", "caesar_orders", "labienus_orders", "legions_depart", "valley", "market", "well", "plot", "player", "mission_dialogue", "mission_reaction", "i01_table_detail", "i01_shelf_cups", "i01_bed", "i01_choice", "i01_table_wide", "i01_topic_choice", "i01_cups_insert", "i01_close_speaker", "i01_react_boy", "i01_two_shot", "i01_react_julia", "i01_room_door", "i01_door_ots", "i01_julia_door", "duo_wide", "duo_close", "duo_react", "duo_ots", "duo_hands", "prop_insert"]
## I-01 shots inside the real family home (HB S. 13): table, cups and hands,
## the shelf, the boy's bed, the breakfast table and the table-talk choice.
const I01_SHOTS := ["i01_table_detail", "i01_shelf_cups", "i01_bed", "i01_choice", "i01_table_wide", "i01_topic_choice", "i01_cups_insert", "i01_close_speaker", "i01_react_boy", "i01_two_shot", "i01_react_julia", "i01_room_door", "i01_door_ots", "i01_julia_door"]
## VID-A v4 (docs/16_opening/I01_BECHER_EINSTIEG_REGIE_20261210.md): Silvanus
## works at the door post with his back to the room and is never turned to the
## family; Julia keeps her eyes on the bread until a gaze cue lifts them.
const I01_DOOR_BEATS := ["i01_a_room", "i01_a_wake", "i01_a_joke", "i01_a_wait", "i01_a_clink", "i01_a_hush", "i01_a_call", "i01_a_bed"]
## Shot sizes of the table talk (VID-B): insert (cups), close (speaker),
## reaction close (boy, Julia), medium two-shot, wide (i01_table_wide).
## Interior film light: daylight through the north window (shadowed key),
## the hearth side as warm second source and a weak camera fill. The rig is
## presentation only, lives under the director and fades out with the handoff.
const INTERIOR_RIG_RADIUS := 6.5
## Dialogue grammar for any two people in the open world, derived from the
## live figures: wide two-shot, close on the speaker, reaction close on the
## boy, over-the-shoulder, insert on the speaker's hands and an insert on a
## named prop anchor (focus_key).
const DUO_SHOTS := ["duo_wide", "duo_close", "duo_react", "duo_ots", "duo_hands", "prop_insert"]
## Narrowest lens a pulled-back close-up may use (authored lenses stay 30-65).
const MIN_PULLED_FOV := 30.0
const DEFAULT_ANCHORS := {
	"road": Vector3(0, 0, 18),
	"market": Vector3(-14, 0, 4),
	"companion": Vector3(-3, 0, 4),
	"plot": Vector3(14.5, 0, 4.5),
	"player": Vector3(0, 1, 8),
	"training": Vector3(0, 0, -7),
}

## The historical entry keeps its original silent timing, now on the real
## camp and centre standard. It no longer replays a generic title formation.
const INTRO_BRIDGE_SHOT := "legions_halt"
const INTRO_BRIDGE_HOLD := 0.6
const INTRO_BRIDGE_DISSOLVE := 0.8
const INTRO_BRIDGE_SECONDS := 4.6
## Under the opening overlay (35), above the 3D picture.
const INTRO_BRIDGE_LAYER := 34

var camera: Camera3D
var active := false
var paused := false
var reduced_motion := false
var shot_id := ""
var elapsed := 0.0
var duration := 1.0
var _world: Node3D
var _game_camera: Camera3D
var _labels: Array[Dictionary] = []
var _original_camera_current := false
var _completed := false
var _speaker: Node3D
var mission_actor_id := ""
var _speaker_actor := ""
var _mission_rotations: Array[Dictionary] = []
var _family_rotations: Dictionary = {}
var _breakfast_table_yaw := INF
var _cinematic_cast: Array[Node3D] = []
var _sun: DirectionalLight3D
var _environment: Environment
var _film_environment: Environment
var _i00_environment: Environment
var _original_camera_environment: Environment
var _vegetation_hidden := false
var _vegetation_was_visible := true
var _lighting: Dictionary = {}
var _i00_stage: Node3D
var _intro_bridge: CanvasLayer
var intro_bridge_from_title := false
var _i00_beat_origin := 0.0
var _rig: Node3D
var _forge_glow: OmniLight3D
## Anchor key of the prop framed by "prop_insert" (set by the film owner).
var focus_key := ""
## False during silent pause and reaction beats (set by the film owner).
var speaking := true
var _speaker_posed := false
var _acting_listener: Node3D
var _performance_cue := ""
var _line_duration := 0.0
# Main owns the absolute beat clock and the identity of the spoken line.
# Standalone playback/review retains its original shot-clock contract.
var _beat_owned := false
var _line_actor_id := ""
var _line_beat_id := ""
var _acting_seconds := 0.0
var _interior_film := false
# VID-A v4 gaze cues of the current beat ([{at, who, to}]) and the standing
# gazes left by earlier beats; sampled on the beat clock every frame.
var _film_cues: Array = []
var _standing_gaze: Dictionary = {}
var _gaze_applied: Dictionary = {}
var _gaze_marks: Dictionary = {}


func setup(world: Node3D) -> bool:
	finish()
	_world = world
	if not is_instance_valid(world):
		_game_camera = null
		return false
	_game_camera = world.get_node_or_null("WorldCamera") as Camera3D
	if _game_camera == null:
		return false
	if camera == null:
		camera = Camera3D.new()
		camera.name = "OpeningCamera"
		camera.near = 0.12
		camera.far = _game_camera.far
		camera.current = false
		add_child(camera)
	set_process(false)
	return true


func play(next_shot: String, seconds: float, reduce_motion := false, beat_seconds: float = -1.0, shot_fraction: float = 0.0) -> bool:
	if next_shot not in SHOT_IDS or not is_finite(seconds) or not is_finite(beat_seconds) or not is_finite(shot_fraction) or not is_instance_valid(_world) or not is_instance_valid(_game_camera):
		return false
	_begin()
	_change_speaker(next_shot)
	shot_id = next_shot
	duration = maxf(0.1, seconds)
	elapsed = clampf(shot_fraction, 0.0, 1.0) * duration
	reduced_motion = reduce_motion
	paused = false
	_completed = false
	_acting_seconds = beat_seconds if beat_seconds >= 0.0 else elapsed
	if not _beat_owned:
		_i00_beat_origin = 0.0
	_apply_sample(elapsed / duration)
	# Main drives beat-owned shots explicitly, including the first frame
	# of a reaction cut. Standalone playback still owns its own process.
	set_process(beat_seconds < 0.0)
	shot_started.emit(shot_id)
	return true


## Establish the line identity separately from the actor framed by the camera.
## The following cuts can change framing without resetting the same speaker.
## Gaze cues of the next beat and the gazes earlier beats left standing.
func set_film_cues(cues: Array, standing_gaze: Dictionary) -> void:
	_film_cues.clear()
	for cue: Variant in cues:
		if cue is Dictionary and str(cue.get("kind", "")) == "gaze":
			_film_cues.append(cue.duplicate())
	_standing_gaze = standing_gaze.duplicate()
	_gaze_applied.clear()


func begin_beat(actor_id: String, beat_id := "", line_duration := 0.0, line_id := "") -> void:
	_stop_listening()
	_line_duration = line_duration
	_performance_cue = beat_id if line_id.is_empty() else line_id.to_lower()
	_i00_beat_origin = float(_i00_stage.get("_legion_clock")) if active and is_instance_valid(_i00_stage) else 0.0
	_beat_owned = true
	_line_actor_id = actor_id
	_line_beat_id = beat_id
	speaking = not actor_id.is_empty()
	# A spoken line sets the speaker's feeling and how the boy takes it; both
	# stay on the faces through the silent reaction after it (owner request
	# 11.12.2026, scripts/story/line_moods.gd).
	if not line_id.is_empty() and not actor_id.is_empty():
		_set_face_mood(actor_id, LineMoods.of(_performance_cue, true))
		if actor_id != "player":
			_set_face_mood("player", LineMoods.of(_performance_cue, false))


func _set_face_mood(actor_id: String, mood: String) -> void:
	var figure := _mission_figure(actor_id)
	if is_instance_valid(figure) and figure.has_method("set_face_mood"):
		figure.set_face_mood(mood)


## Keep the silent camera beat and its timing, not the rejected title cast.
func begin_intro_bridge(reduce_motion: bool, _quality := "balanced") -> bool:
	end_intro_bridge()
	ImperialIntro.consume_halt_seen()
	begin_beat("")
	if not play(INTRO_BRIDGE_SHOT, INTRO_BRIDGE_SECONDS, reduce_motion, 0.0):
		_beat_owned = false
		return false
	_intro_bridge = CanvasLayer.new()
	_intro_bridge.name = "IntroBridge"
	_intro_bridge.layer = INTRO_BRIDGE_LAYER
	add_child(_intro_bridge)
	sample_intro_bridge(0.0)
	return true


## Opacity of the 2D halt frame at bridge time: hold, then dissolve; reduced
## motion replaces the dissolve by one hard cut at the same mark.
static func intro_bridge_mix(seconds: float, reduce_motion: bool) -> float:
	if seconds < INTRO_BRIDGE_HOLD:
		return 1.0
	if reduce_motion:
		return 0.0
	return 1.0 - smoothstep(INTRO_BRIDGE_HOLD, INTRO_BRIDGE_HOLD + INTRO_BRIDGE_DISSOLVE, seconds)


func sample_intro_bridge(seconds: float) -> float:
	sample(INTRO_BRIDGE_SHOT, clampf(seconds / INTRO_BRIDGE_SECONDS, 0.0, 1.0), maxf(0.0, seconds))
	return 0.0


func intro_bridge_active() -> bool:
	return is_instance_valid(_intro_bridge)


func end_intro_bridge() -> void:
	if is_instance_valid(_intro_bridge):
		_intro_bridge.queue_free()
		remove_child(_intro_bridge)
	_intro_bridge = null
	intro_bridge_from_title = false


func set_paused(value: bool) -> void:
	paused = value
	if is_instance_valid(_i00_stage):
		_i00_stage.call("set_presentation_paused",value)


func sample(next_shot: String, normalized_time: float, beat_seconds: float = -1.0) -> Dictionary:
	# Deterministic sampling uses the same shot code as playback, for render review.
	if next_shot not in SHOT_IDS or not is_finite(normalized_time) or not is_finite(beat_seconds) or not is_instance_valid(_game_camera):
		return {}
	_begin()
	_change_speaker(next_shot)
	shot_id = next_shot
	elapsed = clampf(normalized_time, 0.0, 1.0) * duration
	_acting_seconds = beat_seconds if beat_seconds >= 0.0 else elapsed
	_apply_sample(clampf(normalized_time, 0.0, 1.0))
	return snapshot()


func snapshot() -> Dictionary:
	if camera == null:
		return {}
	return {"shot_id": shot_id, "time": elapsed, "duration": duration,
		"position": camera.global_position, "transform": camera.global_transform,
		"fov": camera.fov, "active": active, "paused": paused,
		"reduced_motion": reduced_motion, "acting_seconds": _acting_seconds}


func finish() -> void:
	set_process(false)
	end_intro_bridge()
	if not active:
		return
	active = false
	for actor_id: String in MOOD_CAST:
		_set_face_mood(actor_id, "neutral")
	_release_speaker()
	_release_family()
	_beat_owned = false
	_line_actor_id = ""
	_line_beat_id = ""
	_acting_seconds = 0.0
	_release_cinematic_cast()
	_interior_film = false
	_apply_grade(0.0)
	_lighting.clear()
	_restore_film_vegetation()
	if is_instance_valid(camera):
		camera.environment = _original_camera_environment
	_film_environment = null
	_i00_environment = null
	_original_camera_environment = null
	_i00_beat_origin = 0.0
	if is_instance_valid(_i00_stage):
		_i00_stage.visible = false
	paused = false
	_completed = false
	for item: Dictionary in _labels:
		if is_instance_valid(item.node):
			item.node.visible = item.visible
	_labels.clear()
	if is_instance_valid(camera):
		camera.current = false
	if is_instance_valid(_game_camera) and _original_camera_current:
		_game_camera.make_current()


func _exit_tree() -> void:
	finish()


func _begin() -> void:
	if active:
		return
	active = true
	_original_camera_current = _game_camera.current
	_original_camera_environment = camera.environment
	_i00_beat_origin = 0.0
	_sun = _world.get_node_or_null("AfternoonSun") as DirectionalLight3D
	var environments := _world.find_children("*", "WorldEnvironment", true, false)
	_environment = (environments[0] as WorldEnvironment).environment if not environments.is_empty() else null
	if _sun:
		_lighting["sun_color"] = _sun.light_color
		_lighting["sun_energy"] = _sun.light_energy
		_lighting["sun_shadow_opacity"] = _sun.shadow_opacity
		_lighting["sun_sky_mode"] = _sun.sky_mode
	if _environment:
		_lighting["ambient_energy"] = _environment.ambient_light_energy
	_labels.clear()
	for node: Node in _world.find_children("*", "Label3D", true, false):
		_labels.append({"node": node, "visible": node.visible})
		node.hide()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.make_current()


func _process(delta: float) -> void:
	if not active or paused or _completed:
		return
	elapsed = minf(duration, elapsed + maxf(0.0, delta))
	_acting_seconds = elapsed
	_apply_sample(elapsed / duration)
	if elapsed >= duration:
		_completed = true
		shot_finished.emit(shot_id)


func _ensure_i00_stage() -> Node3D:
	if not is_instance_valid(_i00_stage):
		_i00_stage = HistoricalStage.new()
		_i00_stage.name = "I00AquileiaStage"
		add_child(_i00_stage)
		_i00_stage.call("ensure_built")
		_i00_stage.set_process(false)
	_i00_stage.visible = true
	_i00_stage.call("set_presentation_paused",paused)
	return _i00_stage


## The menu can hide the entire gameplay world when its cast is missing.
## Share the streamer's ground meshes with the film, never its actors or props.
func prepare_preview_ground(terrain: RegionalTerrain, quality: String) -> void:
	var stage := _ensure_i00_stage()
	var patch := Node3D.new()
	patch.name = "PreviewGround"
	stage.add_child(patch)
	var focus := stage.global_position
	var center := RegionalTerrain.Plan.sector_for_position(focus)
	var waiting := []
	for z in range(-1,2):
		for x in range(-1,2):
			waiting.append(RegionalTerrain.Plan.sector_id(center+Vector2i(x,z)))
	for frame in range(120):
		if not active or not stage.visible or waiting.is_empty(): return
		terrain.follow(focus,quality)
		for id: String in waiting.duplicate():
			if not terrain.sectors.has(id): continue
			var source := terrain.sectors[id].get_node("Ground") as MeshInstance3D
			if not source.is_visible_in_tree():
				var visible_ground := MeshInstance3D.new()
				visible_ground.name = "Ground_"+id.replace(":","_")
				visible_ground.mesh = source.mesh
				visible_ground.material_override = source.material_override
				patch.add_child(visible_ground)
				visible_ground.global_transform = source.global_transform
			waiting.erase(id)
		if not waiting.is_empty(): await get_tree().process_frame
	if not waiting.is_empty(): push_error("Nicht geladene Geländesektoren der Prologvorschau: "+str(waiting))


func _anchor(key: String) -> Vector3:
	if key.begins_with("i00_"):
		var historical_anchor: Variant = _ensure_i00_stage().call("anchor", key)
		return historical_anchor if historical_anchor is Vector3 else Vector3.ZERO
	if is_instance_valid(_world) and _world.has_method("get_cinematic_anchor"):
		var value: Variant = _world.call("get_cinematic_anchor", key)
		if value is Vector3 and (value as Vector3).is_finite():
			return value
	if key == "player":
		var actor := _world.get_node_or_null("Player") as Node3D
		if actor:
			return actor.global_position
	if key == "companion":
		var actor := _world.get_node_or_null("Marcus") as Node3D
		if actor:
			return actor.global_position - Vector3.UP * 0.9
	if key.begins_with("i01_"):
		return _world.to_global(I01Props.anchor(key))
	return _world.to_global(DEFAULT_ANCHORS[key])


func _apply_sample(normalized_time: float) -> void:
	if is_finite(_breakfast_table_yaw) and _line_beat_id in I01_DOOR_BEATS:
		_turn_to_son_before_breakfast()
	if _line_beat_id in I01_DOOR_BEATS:
		_sample_door_morning()
	var t := clampf(normalized_time, 0.0, 1.0)
	# A calm, fixed composition replaces all camera travel in reduced-motion mode.
	if reduced_motion:
		t = 1.0 if shot_id == "player" else 0.5
	var eased := t * t * (3.0 - 2.0 * t)
	# Hand framing must observe this exact beat pose, rather than the
	# previous sample's wrist transform. Other shots retain their order.
	if shot_id in ["duo_hands", "well"]:
		_sample_speaker_pose()
	var start: Vector3
	var end: Vector3
	var target_start: Vector3
	var target_end: Vector3
	var fov_start := 49.0
	var fov_end := 46.0
	# Distance of the chosen lens relative to the authored one. A pulled-back
	# alternate narrows the lens by the same ratio so the face keeps its size.
	var lens_reach := 1.0
	match shot_id:
		"legions_halt":
			# A fixed tableau of the real centre field sign and camp. The
			# bridge never substitutes a procedural or generic adult rank.
			var anchor := _anchor("i00_centre_standard")
			start = anchor + Vector3(1.0, 2.45, 10.1)
			end = start
			target_start = anchor + Vector3(0.0, 2.12, -0.5)
			target_end = target_start
			fov_start = 56.0
			fov_end = 56.0
		"aquileia_detail":
			var anchor := _anchor("i00_standard")
			# Compose around the real fabric, then reveal the camp.
			start = anchor+Vector3(.32,2.53,1.50)
			end = anchor+Vector3(1.25,2.26,3.60)
			target_start = anchor+Vector3(0,2.48,.13)
			target_end = anchor+Vector3(0,2.05,-2.0)
			fov_start = 41.0
			fov_end = 49.0
		"legions_rain":
			var anchor := _anchor("i00_legions")
			# Reveal the actual campsite and its standards in the storm.
			start = anchor+Vector3(10.0,7.8,29.0)
			end = anchor+Vector3(4.0,5.7,25.0)
			target_start = anchor+Vector3(0,1.3,-.25)
			target_end = anchor+Vector3(0,1.2,-.25)
			fov_start = 57.0
			fov_end = 55.0
			# The licensed, exact cast candidate is mounted only by the
			# isolated I-00 review; normal intro stays on the campsite.
			var review := _i00_stage.get_node_or_null("MeshyMailSoldierReview") as Node3D
			if is_instance_valid(review):
				var mark := review.global_position
				start = mark + Vector3(.32,1.53,2.52)
				end = mark + Vector3(.24,1.48,2.44)
				target_start = mark + Vector3(0,1.0,0)
				target_end = target_start
				fov_start = 46.0
				fov_end = 46.0
		"caesar_orders":
			# The legacy shot ID still resolves when loading an old checkpoint.
			# Hold the central field sign and tent line, not an actor mark.
			var anchor := _anchor("i00_centre_standard")
			start = anchor + Vector3(3.9, 2.85, 8.1)
			end = anchor + Vector3(3.1, 2.48, 6.7)
			target_start = anchor + Vector3(-0.15, 1.82, -0.75)
			target_end = anchor + Vector3(-0.3, 1.78, -0.55)
			fov_start = 50.0
			fov_end = 47.0
		"labienus_orders":
			# A separate look from the left over the actual outer field sign.
			var anchor := _anchor("i00_standard")
			start = anchor + Vector3(-3.3, 2.43, 7.5)
			end = anchor + Vector3(-2.2, 2.10, 6.3)
			target_start = anchor + Vector3(0.1, 1.85, -0.68)
			target_end = anchor + Vector3(0.05, 1.77, -0.48)
			fov_start = 46.0
			fov_end = 43.0
		"legions_depart":
			# Retain the camp in the foreground and look along the road.
			var anchor := _anchor("i00_legions")
			start = anchor + Vector3(-10.0, 9.0, 29.0)
			end = anchor + Vector3(-4.0, 7.0, 26.0)
			target_start = anchor + Vector3(0.0, 1.3, -1.5)
			target_end = anchor + Vector3(0.0, 1.2, -1.2)
			fov_start = 58.0
			fov_end = 56.0
		"valley":
			var anchor := _anchor("road")
			start = anchor + Vector3(12.5, 10.2, 17.5)
			end = anchor + Vector3(8.0, 7.1, 10.5)
			target_start = anchor + Vector3(-1.5, 1.1, -22.0)
			target_end = anchor + Vector3(-2.0, 1.3, -17.0)
			fov_start = 56.0
			fov_end = 52.0
		"market":
			# Livia speaks from outside the frame until her authored resident asset
			# exists in the integrated world. This shot does not substitute a man.
			var anchor := _anchor("market")
			start = anchor + Vector3(6.0, 2.15, 2.8)
			end = anchor + Vector3(4.7, 1.85, 2.3)
			target_start = anchor + Vector3(-1.0, 1.20, -1.6)
			target_end = anchor + Vector3(-0.7, 1.15, -1.1)
			fov_start = 53.0
			fov_end = 49.0
		"well":
			var anchor := _anchor("companion")
			var figure := _well_figure()
			start = anchor + Vector3(3.4, 1.85, -3.4)
			end = anchor + Vector3(2.5, 1.55, -2.9)
			target_start = anchor + Vector3(-0.5, 0.86, 0.0)
			target_end = anchor + Vector3(-0.25, 0.90, 0.0)
			if is_instance_valid(figure):
				# The well speaker uses the same live rig contract as dialogue.
				# Preserve the authored travel; frame the actual child's eye line.
				var face := _face_anchor(figure, figure.global_position + Vector3.UP * 0.42)
				target_start = face - Vector3.UP * 0.25
				target_end = face - Vector3.UP * 0.18
			fov_start = 49.0
			fov_end = 45.0
		"plot":
			var anchor := _anchor("plot")
			start = anchor + Vector3(-11.0, 2.8, 8.0)
			end = anchor + Vector3(-8.5, 2.2, 6.4)
			target_start = anchor + Vector3(0.0, 0.15, 0.0)
			target_end = anchor + Vector3(0.8, 0.35, -1.4)
			fov_start = 54.0
			fov_end = 52.0
		"mission_dialogue", "mission_reaction":
			var focus_id := mission_actor_id if shot_id == "mission_dialogue" else "player"
			var figure := _mission_figure(focus_id)
			var partner := _mission_figure("player" if shot_id == "mission_dialogue" else mission_actor_id)
			if not is_instance_valid(figure):
				figure = _mission_figure("player")
			var anchor := figure.global_position if is_instance_valid(figure) else _anchor("player")
			var forward := -figure.global_basis.z if is_instance_valid(figure) else Vector3.FORWARD
			forward.y = 0.0
			if is_instance_valid(partner) and partner != figure:
				var between := partner.global_position-anchor
				between.y = 0.0
				if between.length() > 0.2 and between.length() < 5.5:
					forward = between.normalized()
			if forward.length_squared() < 0.001:
				forward = Vector3.FORWARD
			forward = forward.normalized()
			var lateral := Vector3.UP.cross(forward).normalized()
			var face := _face_anchor(figure, anchor + Vector3.UP * 0.39)
			start = face + forward * 2.35 + lateral * 0.9 + Vector3.UP * 0.16
			end = face + forward * 1.80 + lateral * 0.52 + Vector3.UP * 0.10
			target_start = face
			target_end = face + Vector3.UP * 0.02
			fov_start = 43.0
			fov_end = 38.0
		"i01_table_detail", "i01_shelf_cups", "i01_bed", "i01_choice", "i01_table_wide", "i01_topic_choice", "i01_cups_insert", "i01_close_speaker", "i01_react_boy", "i01_two_shot", "i01_react_julia", "i01_room_door", "i01_door_ots", "i01_julia_door":
			var framing := _i01_framing(shot_id)
			start = framing[0]
			end = framing[1]
			target_start = framing[2]
			target_end = framing[3]
			fov_start = framing[4]
			fov_end = framing[5]
		"duo_wide", "duo_close", "duo_react", "duo_ots", "duo_hands", "prop_insert":
			var duo := _duo_framing(shot_id)
			start = duo[0]
			end = duo[1]
			target_start = duo[2]
			target_end = duo[3]
			fov_start = duo[4]
			fov_end = duo[5]
		"player":
			var ground := _anchor("player") - Vector3.UP * 0.9
			start = ground + Vector3(-1.5, 1.55, -2.4)
			end = _game_camera.global_position
			target_start = ground + Vector3(0.0, 1.10, 0.0)
			target_end = _game_camera.global_position - _game_camera.global_basis.z * 4.0
			fov_start = 40.0
			fov_end = _game_camera.fov
		_:
			return
	camera.global_position = start.lerp(end, eased)
	if shot_id == "player":
		var ground := _anchor("player") - Vector3.UP * 0.9
		# The return passes beside the player; a straight interpolation would
		# cross the actor while moving from their face to the shoulder camera.
		var handle_a := ground + Vector3(-3.0, 1.7, -1.6)
		var handle_b := ground + Vector3(-3.0, 1.9, 3.3)
		camera.global_position = start.bezier_interpolate(handle_a, handle_b, end, eased)
	var target := target_start.lerp(target_end, eased)
	if shot_id in ["mission_dialogue","mission_reaction","well"] or shot_id in I01_SHOTS or shot_id in DUO_SHOTS:
		# First protect the authored placement against scenery. Close shots
		# additionally need actor clearance: the scenery mask does not include
		# the live dialogue cast and the old point ray could place a lens inside
		# the listener at normal conversation distance.
		var desired := camera.global_position
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(target,desired,1)
		var collision := space.intersect_ray(query)
		if not collision.is_empty():
			var hit: Vector3 = collision.position
			var direction := (desired-target).normalized()
			var shortened := hit-direction*0.16
			if shortened.distance_to(target)>0.26:
				camera.global_position = shortened
		if shot_id in ["mission_dialogue","mission_reaction","duo_close","duo_react","duo_hands","i01_close_speaker","i01_react_julia","i01_react_boy","well"]:
			var subject_id := mission_actor_id
			if shot_id == "well":
				subject_id = "marcus"
			elif shot_id in ["mission_reaction","duo_react","i01_react_boy"]:
				subject_id = "player"
			elif shot_id == "i01_react_julia":
				subject_id = "julia"
			elif shot_id == "i01_close_speaker" and subject_id not in ["julia","silvanus"]:
				subject_id = "silvanus"
			var subject := _well_figure() if shot_id == "well" else _mission_figure(subject_id)
			var partner := _mission_figure("player" if subject_id != "player" else mission_actor_id)
			if shot_id == "i01_react_boy" and mission_actor_id not in ["julia","silvanus"]:
				partner = _mission_figure("silvanus")
			var cast: Array[Node3D] = _cinematic_cast.duplicate()
			for figure: Node3D in [subject,partner]:
				if is_instance_valid(figure) and not cast.has(figure):
					cast.append(figure)
			var offset := desired-target
			var axis := Vector3.ZERO
			if is_instance_valid(partner):
				axis = partner.global_position-target
				axis.y = 0.0
			var side := Vector3.UP.cross(axis.normalized())
			var authored_side := offset.dot(side)
			# Preserve the established screen direction. An alternate angle
			# is a camera-only change; never teleport or rotate the actors.
			var lens := SphereShape3D.new()
			lens.radius = 0.20
			var clearance := PhysicsShapeQueryParameters3D.new()
			clearance.shape = lens
			clearance.collision_mask = 1
			clearance.margin = 0.015
			clearance.collide_with_areas = false
			var candidates: Array[Vector3] = [camera.global_position]
			var reaches: Array[float] = [1.0]
			for angle: float in [0.0,20.0,-20.0,40.0,-40.0,60.0,-60.0,80.0,-80.0]:
				var alternate := offset.rotated(Vector3.UP,deg_to_rad(angle))
				if absf(authored_side)>0.001 and alternate.dot(side)*authored_side<0.0:
					continue
				candidates.append(target+alternate)
				reaches.append(1.0)
				if angle != 0.0:
					candidates.append(target+alternate*0.80+Vector3.UP*0.08)
					reaches.append(1.0)
			if is_instance_valid(partner) and is_instance_valid(subject):
				# At an arm's length the rotations above only clear the listener
				# 40-60 degrees off the eye line, so the speaker looks past the
				# viewer (I-03, Fold7). Further back, finer angles clear him
				# nearer the eye line; the lens narrows to keep the face size.
				for pull: float in [1.5, 2.0]:
					for angle: float in [10.0,-10.0,15.0,-15.0,20.0,-20.0,25.0,-25.0,30.0,-30.0,35.0,-35.0]:
						var alternate := offset.rotated(Vector3.UP,deg_to_rad(angle))*pull
						if absf(authored_side)>0.001 and alternate.dot(side)*authored_side<0.0:
							continue
						candidates.append(target+alternate)
						reaches.append(pull)
			var order: Array = range(candidates.size())
			if is_instance_valid(partner) and is_instance_valid(subject) and candidates.size() > 1:
				# The authored lens stays first. Among the alternates the one
				# nearest the subject's eye line to the partner wins; a pulled-back
				# lens pays a small penalty so a near one is kept when equal.
				var face_2d := Vector2(target.x,target.z)
				var look := Vector2(partner.global_position.x,partner.global_position.z)-face_2d
				var scores: Array[float] = []
				for index: int in candidates.size():
					var lens_dir := Vector2(candidates[index].x,candidates[index].z)-face_2d
					var off_line := rad_to_deg(absf(look.angle_to(lens_dir))) if look.length()>0.01 and lens_dir.length()>0.01 else 180.0
					scores.append(-1.0 if index == 0 else off_line+(reaches[index]-1.0)*6.0)
				order.sort_custom(func(a: int, b: int) -> bool: return scores[a] < scores[b] or (scores[a] == scores[b] and a < b))
			for index: int in order:
				var candidate: Vector3 = candidates[index]
				if not candidate.is_finite() or candidate.distance_to(target)<0.70:
					continue
				var start_2d := Vector2(target.x,target.z)
				var end_2d := Vector2(candidate.x,candidate.z)
				var cast_clear := true
				for figure: Node3D in cast:
					if not is_instance_valid(figure):
						continue
					var centre := Vector2(figure.global_position.x,figure.global_position.z)
					if centre.distance_to(end_2d)<0.56:
						cast_clear = false
						break
					if figure != subject and start_2d.distance_to(end_2d)>0.01:
						if Geometry2D.get_closest_point_to_segment(centre,start_2d,end_2d).distance_to(centre)<0.36:
							cast_clear = false
							break
				if not cast_clear:
					continue
				query = PhysicsRayQueryParameters3D.create(target,candidate,1)
				query.hit_from_inside = true
				if not space.intersect_ray(query).is_empty():
					continue
				if shot_id == "well" and is_instance_valid(subject):
					# A clear torso ray alone can leave a low canopy over the face.
					var eyes := _face_anchor(subject, target)
					var eye_query := PhysicsRayQueryParameters3D.create(eyes, candidate, 1)
					eye_query.hit_from_inside = true
					if not space.intersect_ray(eye_query).is_empty():
						continue
				clearance.transform = Transform3D(Basis.IDENTITY,candidate)
				if not space.intersect_shape(clearance,1).is_empty():
					continue
				camera.global_position = candidate
				lens_reach = reaches[index]
				break
	# Keep the speaking mouth and the listening eyes above the touch subtitle panel.
	# Offset the aim after obstruction selection so the ray to the face stays intact.
	if shot_id in ["i01_close_speaker", "i01_react_julia", "i01_react_boy"]:
		var half_height := tan(deg_to_rad(_aspect_fov(lerpf(fov_start, fov_end, eased))) * 0.5) * camera.global_position.distance_to(target)
		target.y -= half_height * 0.35
	if camera.global_position.distance_squared_to(target) > 0.001:
		camera.look_at(target, Vector3.UP)
	var vertical_fov := lerpf(fov_start, fov_end, eased)
	if lens_reach > 1.0:
		# Same face size from further back, but never a telephoto flattening.
		vertical_fov = maxf(rad_to_deg(2.0 * atan(tan(deg_to_rad(vertical_fov) * 0.5) / lens_reach)), MIN_PULLED_FOV)
	camera.fov = _aspect_fov(vertical_fov) if shot_id != "player" else vertical_fov
	_apply_grade(1.0 - eased if shot_id == "player" else 1.0)
	if shot_id in I00_SHOTS and is_instance_valid(_i00_stage):
		_i00_stage.call("sample_presentation", _i00_beat_origin + _acting_seconds)
	if shot_id not in ["duo_hands", "well"]:
		_sample_speaker_pose()
	if shot_id == "player" and t >= 1.0:
		# Exact handoff, including any aspect-dependent camera basis. No jump.
		camera.global_transform = _game_camera.global_transform
		camera.fov = _game_camera.fov


func _aspect_fov(vertical_fov: float) -> float:
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16.0, 9.0)
	var aspect := size.x / maxf(size.y, 1.0)
	if aspect >= AUTHORED_ASPECT or aspect <= 0.0:
		return vertical_fov
	var widen := sqrt(AUTHORED_ASPECT / aspect)
	var widened := rad_to_deg(2.0 * atan(tan(deg_to_rad(vertical_fov) * 0.5) * widen))
	# Past the authored lens range faces bulge in close-ups; a square screen
	# keeps 65 degrees instead of the 70 the formula asks for at 56.
	return minf(widened, maxf(vertical_fov, MAX_ASPECT_FOV))


func _sample_speaker_pose() -> void:
	var historical := shot_id in I00_SHOTS
	if historical and (paused or not is_visible_in_tree()):
		return
	if is_instance_valid(_speaker):
		if speaking:
			var gestures := _beat_owned and _line_duration>0 and _speaker.has_method("sample_dialogue_performance") and shot_id in ["i01_close_speaker","i01_react_boy","i01_bed","duo_close","duo_react","duo_ots","mission_dialogue","mission_reaction"] and _line_beat_id!="i01_b_table"
			if gestures:
				_speaker.sample_dialogue_performance(true, _performance_cue, _acting_seconds, _line_duration)
				var listener := _mission_figure("player")
				if listener != _speaker and is_instance_valid(listener) and listener.has_method("sample_dialogue_performance"):
					if listener.sample_dialogue_performance(false, _performance_cue, _acting_seconds, _line_duration):
						_acting_listener = listener
			else:
				_stop_listening()
				# The figure's own Meshy talk clip at its recorded speed.
				if _speaker.has_method("sample_dialogue_body"):
					_speaker.sample_dialogue_body(true, _acting_seconds)
				else:
					_speaker.sample_pose("talk", fposmod(_acting_seconds / 1.7, 1.0))
			_speaker_posed = true
		elif _speaker_posed:
			# A silent pause or reaction: nobody mouths a line.
			_speaker.reset_motion()
			_speaker_posed = false


## Over-the-shoulder and table framings derived from the live figures, with
## the authored anchors as fallback. Returns start, end, targets and lenses.
func _i01_framing(id: String) -> Array:
	var table := _anchor("i01_table")
	match id:
		"i01_table_detail":
			# Over the bread toward Julia's hands and upper body at the far side.
			return [table + Vector3(0.80, 0.62, 1.05), table + Vector3(0.35, 0.55, 0.95),
				table + Vector3(0.0, 0.05, -0.15), table + Vector3(-0.05, 0.28, -0.85), 44.0, 38.0]
		"i01_shelf_cups":
			var shelf := _anchor("i01_shelf")
			return [shelf + Vector3(1.45, 0.25, -0.55), shelf + Vector3(1.0, 0.12, -0.30),
				shelf + Vector3(0.0, 0.05, 0.0), shelf + Vector3(0.0, 0.02, 0.02), 44.0, 36.0]
		"i01_table_wide":
			if _line_beat_id == "i01_a_room":
				# From the bedside the father's silhouette hides Julia behind the table.
				# See the family across the table while she turns away from the cups.
				var family := table + Vector3(0.55, 0.18, -0.12)
				return [table + Vector3(3.30, 0.98, -0.50), table + Vector3(3.05, 0.90, -0.42),
					family, family, 60.0, 57.0]
			return [table + Vector3(2.85, 1.10, 2.55), table + Vector3(2.55, 0.95, 2.30),
				table + Vector3(0.0, -0.10, 0.0), table + Vector3(-0.15, -0.05, 0.0), 58.0, 54.0]
		"i01_cups_insert":
			# The first breakfast beat uses the live pouring endpoints. The
			# later silent insert and reduced-motion mode keep the authored still.
			var props := _world.get_node_or_null("I01FamilyProps")
			if not reduced_motion and is_instance_valid(props) and props.has_method("cinematic_pour_focus"):
				var focus: Vector3 = props.call("cinematic_pour_focus")
				if focus.is_finite():
					# The child serves from the south edge. The tabletop side
					# sees the pitcher and both hands in front of his chest.
					return [focus + Vector3(-0.58, 0.44, -0.82), focus + Vector3(-0.53, 0.40, -0.75),
						focus, focus, 33.0, 30.5]
			return [table + Vector3(-0.62, 0.30, 0.86), table + Vector3(-0.50, 0.26, 0.74),
				table + Vector3(0.32, 0.07, 0.30), table + Vector3(0.30, 0.07, 0.34), 33.0, 30.5]
		"i01_close_speaker", "i01_react_julia":
			# Close on the speaking (or listening) adult from the boy's side.
			var subject_id := "julia" if id == "i01_react_julia" else (mission_actor_id if mission_actor_id in ["julia", "silvanus"] else "silvanus")
			var subject := _mission_figure(subject_id)
			var listener := _mission_figure("player")
			var face := _face_anchor(subject, (subject.global_position if is_instance_valid(subject) else _anchor("i01_" + subject_id) + Vector3.UP * 0.9) + Vector3.UP * 0.42)
			var toward := (listener.global_position if is_instance_valid(listener) else _anchor("i01_player_table") + Vector3.UP * 0.9) - face
			toward.y = 0.0
			toward = toward.normalized() if toward.length() > 0.1 else Vector3.BACK
			var side := Vector3.UP.cross(toward).normalized() * (0.34 if subject_id == "silvanus" else -0.34)
			# Hold a medium shot through Julia's two-handed phrase. The camera
			# moves closer only once her hands settle and the child answers.
			if id == "i01_close_speaker" and _line_beat_id == "i01_a_react":
				var chest := face - Vector3.UP * .20
				return [face + toward * 1.90 + side, face + toward * 1.62 + side * .92,
					chest, chest + Vector3.UP * .10, 46.0, 38.0]
			if id == "i01_react_julia" and _line_beat_id == "i01_a_joke":
				# VID-A E4 „Brot / Julia hält den Kopf unten und arbeitet
				# weiter“: from above and wider than the close shot, her eyes
				# going down to the bread. Her Meshy face smiles even at rest
				# (owner decision pending); the close frame showed that smile
				# larger (judged on the render, 11.12.2026).
				var work := face.lerp(_anchor("i01_bread"), 0.12)
				return [face + toward * 1.34 + side * 0.9 + Vector3.UP * 0.36, face + toward * 1.20 + side * 0.85 + Vector3.UP * 0.33,
					work, work + Vector3.UP * 0.01, 38.0, 36.0]
			return [face + toward * 1.42 + side + Vector3.UP * 0.03, face + toward * 1.20 + side * 0.85 + Vector3.UP * 0.02,
				face, face + Vector3.UP * 0.015, 35.0 if id == "i01_close_speaker" else 33.0, 31.5 if id == "i01_close_speaker" else 31.0]
		"i01_react_boy":
			# Reaction close on the listening boy from the adult's side.
			var listening := _mission_figure("player")
			var adult_id := mission_actor_id if mission_actor_id in ["julia", "silvanus"] else "silvanus"
			var adult := _mission_figure(adult_id)
			var boy_face := _face_anchor(listening, (listening.global_position if is_instance_valid(listening) else _anchor("i01_player_table") + Vector3.UP * 0.9) + Vector3.UP * 0.36)
			var away := (adult.global_position if is_instance_valid(adult) else _anchor("i01_silvanus") + Vector3.UP * 0.9) - boy_face
			away.y = 0.0
			away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
			# Preserve the adult close-up's side of the boy/adult axis.
			var off := Vector3.UP.cross(away).normalized() * (0.30 if adult_id == "julia" else -0.30)
			return [boy_face + away * 1.10 + off + Vector3.UP * 0.06, boy_face + away * 1.00 + off * 0.9 + Vector3.UP * 0.05,
				boy_face, boy_face + Vector3.UP * 0.01, 36.0, 34.0]
		"i01_two_shot":
			# Medium two-shot of both parents past the boy's shoulder.
			var child := _mission_figure("player")
			var mother := _mission_figure("julia")
			var father := _mission_figure("silvanus")
			var from := child.global_position if is_instance_valid(child) else _anchor("i01_player_table") + Vector3.UP * 0.9
			var a := mother.global_position if is_instance_valid(mother) else _anchor("i01_julia") + Vector3.UP * 0.9
			var b := father.global_position if is_instance_valid(father) else _anchor("i01_silvanus") + Vector3.UP * 0.9
			var middle := (a + b) * 0.5 + Vector3.UP * 0.30
			var ahead := middle - from
			ahead.y = 0.0
			ahead = ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD
			var beside := Vector3.UP.cross(ahead).normalized()
			return [from - ahead * 1.05 - beside * 0.55 + Vector3.UP * 0.52, from - ahead * 0.90 - beside * 0.50 + Vector3.UP * 0.50,
				middle, middle, 50.0, 47.0]
		"i01_topic_choice":
			# The choice can stay open indefinitely. Keep Silvanus readable
			# instead of holding a near, magnified view of the boy's head.
			var boy := _mission_figure("player")
			var father := _mission_figure("silvanus")
			var from := boy.global_position if is_instance_valid(boy) else _anchor("i01_player_table") + Vector3.UP * 0.9
			var to := father.global_position if is_instance_valid(father) else _anchor("i01_silvanus") + Vector3.UP * 0.9
			var toward := to - from
			toward.y = 0.0
			var separation := toward.length()
			toward = toward / separation if separation > 0.1 else Vector3.FORWARD
			var side := Vector3.UP.cross(toward).normalized()
			var eyes := _face_anchor(father, to + Vector3.UP * 0.42)
			var spread := clampf(separation * .63, .82, 1.26)
			var aim := eyes - Vector3.UP * .19
			return [eyes - toward * spread + side * .54 + Vector3.UP * .02,
				eyes - toward * (spread * .92) + side * .50 + Vector3.UP * .02,
				aim, aim, 49.0, 46.0]
		"i01_room_door", "i01_julia_door":
			# VID-A v4: the open south door is the axis of the morning. From the
			# wet threshold Silvanus stands at the hinge post in the grey light,
			# deep inside Julia works at the warm table: one frame holds the
			# father waiting and the mother not answering. Fixed lens, no pan.
			var door := _anchor("i01_door")
			var mother := _mission_figure("julia")
			var seat := mother.global_position if is_instance_valid(mother) else _anchor("i01_julia") + Vector3.UP * 0.9
			var face := _face_anchor(mother, seat + Vector3.UP * 0.42)
			if id == "i01_room_door":
				# On the threshold, right of the axis: from 2.6 m out Silvanus
				# stood exactly in the line to Julia and hid her; further right
				# the jamb and the outer wall filled a third of the frame.
				var aim := face.lerp(door, 0.40) - Vector3.UP * 0.08
				return [door + Vector3(0.58, 0.62, 1.08), door + Vector3(0.55, 0.60, 1.00), aim, aim, 48.0, 45.0]
			var deep := face - Vector3.UP * 0.12
			return [door + Vector3(0.55, 0.60, 1.00), door + Vector3(0.53, 0.59, 0.95), deep, deep, 41.0, 40.0]
		"i01_door_ots":
			# Over the boy's shoulder to his father at the door; Silvanus speaks
			# over his shoulder, the grey yard behind him.
			var boy := _mission_figure("player")
			var father := _mission_figure("silvanus")
			var origin := boy.global_position if is_instance_valid(boy) else _anchor("i01_bed") + Vector3.UP * 0.9
			var at := father.global_position if is_instance_valid(father) else Vector3(I01.POINTS.silvanus_door.x, I01Props.FLOOR + 0.9, I01.POINTS.silvanus_door.y)
			var direction := at - origin
			direction.y = 0.0
			direction = direction.normalized() if direction.length() > 0.1 else Vector3.BACK
			var lateral := Vector3.UP.cross(direction).normalized()
			var shoulder := origin + Vector3.UP * 0.32
			var face := _face_anchor(father, at + Vector3.UP * 0.42) - Vector3.UP * 0.10
			return [shoulder - direction * 0.95 + lateral * 0.40 + Vector3.UP * 0.08, shoulder - direction * 0.90 + lateral * 0.37 + Vector3.UP * 0.08,
				face, face, 42.0, 41.0]
		"i01_bed", "i01_choice":
			var boy := _mission_figure("player")
			var place: Node3D = I01Wake.nearest_place(get_tree(), boy.global_position, 3.0) if id == "i01_bed" and is_instance_valid(boy) and str(boy.get("clip")) in I01Wake.CLIPS else null
			if place != null:
				# E2 „Junge am Lager“: close on his face from the room side of
				# the pallet, a little toward his feet; the head end is the
				# place's +X, the room its +Z (wall props face the room).
				# Since the body lies I01Wake.ROOM_SHIFT further into the room,
				# the table edge stands 0.24 m beside his eyes: the old lens
				# 0.78 m out looked at the planks of the table top (10.12.2026).
				# Within that edge the line to his eyes stays clear.
				var head := _face_anchor(boy, boy.global_position)
				var along := place.global_basis.x.normalized()
				var room := place.global_basis.z.normalized()
				var eye := head - along * 0.10 - Vector3.UP * 0.02
				return [head + room * 0.22 - along * 0.40 + Vector3.UP * 0.40, head + room * 0.21 - along * 0.38 + Vector3.UP * 0.38,
					eye, eye, 40.0, 37.0]
			var origin := boy.global_position if is_instance_valid(boy) else _anchor("i01_bed") + Vector3.UP * 0.9
			var partner := _mission_figure("julia")
			var facing := partner.global_position if is_instance_valid(partner) else _anchor("i01_julia") + Vector3.UP * 0.9
			var direction := facing - origin
			direction.y = 0.0
			direction = direction.normalized() if direction.length() > 0.1 else Vector3.FORWARD
			var lateral := Vector3.UP.cross(direction).normalized()
			var shoulder := origin + Vector3.UP * 0.32
			var near := 0.70 if id == "i01_choice" else 0.85
			var rise := 0.0 if id != "i01_bed" else -0.12
			return [shoulder - direction * (near + 0.15) + lateral * 0.42 + Vector3.UP * (0.10 + rise),
				shoulder - direction * near + lateral * 0.36 + Vector3.UP * 0.10,
				facing + Vector3.UP * 0.42, facing + Vector3.UP * 0.45, 46.0, 42.0]
	return [table, table + Vector3.UP, table, table, 45.0, 45.0]


## Framings for two people standing anywhere in the world. The speaker is
## mission_actor_id, the other person is the boy.
func _duo_framing(id: String) -> Array:
	var speaker := _mission_figure(mission_actor_id)
	var boy := _mission_figure("player")
	var boy_at := boy.global_position if is_instance_valid(boy) else _anchor("player")
	var speaker_at := speaker.global_position if is_instance_valid(speaker) and speaker != boy else boy_at + Vector3(0.0, 0.0, -1.6)
	var axis := speaker_at - boy_at
	axis.y = 0.0
	var gap := clampf(axis.length(), 0.8, 5.0)
	axis = axis.normalized() if axis.length() > 0.1 else Vector3.FORWARD
	var side := Vector3.UP.cross(axis).normalized()
	var speaker_face := _face_anchor(speaker, speaker_at + Vector3.UP * 0.42)
	var boy_face := _face_anchor(boy, boy_at + Vector3.UP * 0.36)
	match id:
		"duo_wide":
			var middle := (speaker_at + boy_at) * 0.5 + Vector3.UP * 0.12
			var back := maxf(3.1, gap * 1.7)
			return [middle + side * back - axis * 0.5 + Vector3.UP * 0.50, middle + side * (back - 0.35) - axis * 0.4 + Vector3.UP * 0.46,
				middle, middle, 52.0, 49.0]
		"duo_close":
			# The lens stays in front of the listener: at an arm's length
			# apart, 1.4 m back would put his shoulder into the picture.
			var close_back := clampf(gap - 0.55, 0.85, 1.40)
			# Near the eye line: the speaker looks just past the lens at the
			# listener. At 0.36 m beside the axis Marcus visibly talked to
			# someone off to the side (I-03, Fold7, 09.12.2026).
			return [speaker_face - axis * close_back + side * 0.22 + Vector3.UP * 0.03, speaker_face - axis * (close_back - 0.20) + side * 0.18 + Vector3.UP * 0.02,
				speaker_face, speaker_face + Vector3.UP * 0.015, 35.0, 32.0]
		"duo_react":
			# Shot/reverse-shot: stay on the same side of the dialogue axis
			# as duo_close, duo_wide and duo_ots to preserve screen direction.
			var react_back := clampf(gap - 0.55, 0.80, 1.12)
			return [boy_face + axis * react_back + side * 0.20 + Vector3.UP * 0.06, boy_face + axis * (react_back - 0.10) + side * 0.17 + Vector3.UP * 0.05,
				boy_face, boy_face + Vector3.UP * 0.01, 36.0, 34.0]
		"duo_ots":
			var shoulder := boy_at + Vector3.UP * 0.32
			# Over the shoulder: the boy's shoulder stands at the edge of the
			# picture and the speaker is free. Closer to his back axis, his
			# own back covered the person he was talking to.
			return [shoulder - axis * 0.78 + side * 0.76 + Vector3.UP * 0.10, shoulder - axis * 0.70 + side * 0.70 + Vector3.UP * 0.10,
				speaker_face, speaker_face + Vector3.UP * 0.03, 46.0, 42.0]
		"duo_hands":
			var hands := _hand_anchor(speaker, speaker_at - axis * 0.22 - Vector3.UP * 0.10)
			# The lane insert is specifically the actual two coins, not the
			# mean position of two separated hands. Only accept a live anchor.
			if focus_key == "i03_hand_coins" and mission_actor_id == "marcus" and is_instance_valid(_world) and _world.has_method("get_cinematic_anchor"):
				var actual: Variant = _world.call("get_cinematic_anchor", focus_key)
				if actual is Vector3 and (actual as Vector3).is_finite():
					hands = actual as Vector3
			# Keep the lens beside the conversation axis, not inside the listener.
			return [hands - axis * 0.35 + side * 0.95 + Vector3.UP * 0.35, hands - axis * 0.30 + side * 0.85 + Vector3.UP * 0.29,
				hands, hands, 36.0, 32.5]
		"prop_insert":
			var prop := _anchor(focus_key) if not focus_key.is_empty() else speaker_at
			var from := boy_at - prop
			from.y = 0.0
			from = from.normalized() if from.length() > 0.1 else Vector3.BACK
			var beside := Vector3.UP.cross(from).normalized()
			return [prop + from * 0.66 + beside * 0.24 + Vector3.UP * 0.30, prop + from * 0.54 + beside * 0.19 + Vector3.UP * 0.26,
				prop, prop, 35.0, 31.5]
	return [boy_at, boy_at + Vector3.UP, boy_at, boy_at, 45.0, 45.0]


## Use the live rig's eye line instead of an assumed offset from its root.
## Unloaded and legacy actors retain the finite authored fallback. This does
## not move actors or certify that the view is free of foreground geometry.
func _face_anchor(figure: Node3D, fallback: Vector3) -> Vector3:
	if is_instance_valid(figure) and figure.has_method("gaze_anchor"):
		var point: Variant = figure.call("gaze_anchor")
		if point is Vector3 and (point as Vector3).is_finite():
			return point as Vector3
	return fallback


## Derive insert framing from the displayed hand bones, without moving or
## retargeting the actor. Legacy or unloaded figures keep the finite fallback.
func _hand_anchor(figure: Node3D, fallback: Vector3) -> Vector3:
	if not is_instance_valid(figure):
		return fallback
	var model := figure.get_node_or_null("Model")
	if not is_instance_valid(model):
		return fallback
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1:
		return fallback
	var rig := rigs[0] as Skeleton3D
	var total := Vector3.ZERO
	var count := 0
	for bone_name: String in ["Hand_L", "Hand_R"]:
		var index := rig.find_bone(bone_name)
		if index < 0:
			continue
		var point := rig.global_transform * rig.get_bone_global_pose(index).origin
		if point.is_finite():
			total += point
			count += 1
	return total / float(count) if count > 0 else fallback


func _mission_figure(actor_id: String) -> Node3D:
	if not actor_id.is_empty() and is_instance_valid(_world) and _world.has_method("get_cinematic_figure"):
		return _world.call("get_cinematic_figure",actor_id) as Node3D
	return null


func _well_figure() -> Node3D:
	var figure := _mission_figure("marcus")
	# Legacy review worlds predate the public cast lookup. Never override an
	# authoritative absence with an independently created or hidden stand-in.
	if is_instance_valid(_world) and not _world.has_method("get_cinematic_figure"):
		figure = _world.get_node_or_null("Marcus/Figure") as Node3D
	return figure if is_instance_valid(figure) and figure.is_visible_in_tree() else null


func _face_mission_pair(actor_id: String) -> void:
	var npc := _mission_figure(actor_id)
	var player := _mission_figure("player")
	if not is_instance_valid(npc) or not is_instance_valid(player) or npc == player:
		return
	var direction := npc.global_position-player.global_position
	direction.y=0.0
	if direction.length()<0.25 or direction.length()>5.5:
		return
	if player.has_method("set_gaze_target") and npc.has_method("set_gaze_target"):
		player.set_gaze_target(npc)
		npc.set_gaze_target(player)
	for pair: Array in [[player,direction],[npc,-direction]]:
		var figure: Node3D = pair[0]
		var look: Vector3 = pair[1]
		_mission_rotations.append({"node":figure,"rotation":figure.global_rotation})
		var angle := figure.global_rotation
		angle.y=atan2(-look.x,-look.z)
		figure.global_rotation=angle


## Stage the three people for the whole breakfast. A camera cut or answer
## prompt may change who listens without resetting anyone to their spawn yaw.
func _face_family(adult_id: String) -> void:
	var boy := _mission_figure("player")
	var mother := _mission_figure("julia")
	var father := _mission_figure("silvanus")
	var adult := father if adult_id == "silvanus" else mother
	var door_morning := _line_beat_id in I01_DOOR_BEATS
	for figure: Node3D in [boy, mother, father]:
		if not is_instance_valid(figure) or not figure.has_method("set_gaze_target"):
			continue
		if door_morning and figure == father:
			# He stays at the hinge post; _sample_door_morning keeps his
			# eyes on the work.
			continue
		var partner := adult if figure != adult else boy
		if not is_instance_valid(partner) or partner == figure:
			continue
		if not _family_rotations.has(figure):
			var heading := Vector3.ZERO
			for other: Node3D in [boy, mother, father]:
				if other == figure or not is_instance_valid(other):
					continue
				var offset := other.global_position - figure.global_position
				offset.y = 0.0
				if offset.length() >= 0.25 and offset.length() <= 5.5:
					heading += offset.normalized()
			if heading.length_squared() < 0.01:
				continue
			_family_rotations[figure] = figure.rotation
			var angle := figure.global_rotation
			angle.y = atan2(-heading.x, -heading.z)
			if figure == mother and door_morning:
				var table := _anchor("i01_table") - mother.global_position
				_breakfast_table_yaw = atan2(-table.x, -table.z)
				angle.y = _breakfast_table_yaw
			figure.global_rotation = angle
		if door_morning and figure == mother:
			continue
		figure.set_gaze_target(partner)


## The opening room beat is silent. Julia turns from the cups to the live
## boy on that clock. Skipping the establishing shot lands on its settled pose.
func _turn_to_son_before_breakfast() -> void:
	var mother := _mission_figure("julia")
	var boy := _mission_figure("player")
	if not is_instance_valid(mother) or not is_instance_valid(boy):
		return
	var to_boy := (boy.global_position - mother.global_position).slide(Vector3.UP)
	if to_boy.length() < 0.25 or to_boy.length() > 5.5:
		return
	# VID-A v4: she works at the table through the hush and turns to the boy
	# only with her question (i01_a_bed).
	var progress := smoothstep(0.0, 0.9, _acting_seconds) if _line_beat_id == "i01_a_bed" else 0.0
	var angle := mother.global_rotation
	angle.y = lerp_angle(_breakfast_table_yaw, atan2(-to_boy.x, -to_boy.z), progress)
	mother.global_rotation = angle


## VID-A v4 on the beat clock: Silvanus' eyes on the hinge post, Julia's on the
## bread unless a gaze cue (or one left standing by an earlier beat) sends them
## to someone; the boy follows his cues. Gaze targets change only on a cue.
func _sample_door_morning() -> void:
	var father := _mission_figure("silvanus")
	if is_instance_valid(father) and father.has_method("set_work_gaze"):
		father.set_work_gaze(_world.to_global(I01.DOOR_POST))
	var wanted := _standing_gaze.duplicate()
	if not wanted.has("julia"):
		wanted["julia"] = "work"
	for cue: Dictionary in _film_cues:
		if float(cue.get("at", 0.0)) <= _acting_seconds + 0.0001:
			wanted[str(cue.who)] = str(cue.to)
	for who: String in wanted:
		var figure := _mission_figure(who)
		if not is_instance_valid(figure) or not figure.has_method("set_gaze_target"):
			continue
		var to := str(wanted[who])
		if to == "work":
			if who == "julia" and figure.has_method("set_work_gaze"):
				figure.set_work_gaze(_anchor("i01_bread"))
			if _gaze_applied.get(who, "") != to:
				figure.clear_gaze_target()
		elif _gaze_applied.get(who, "") != to:
			var target: Node3D = _gaze_mark(to) if to in ["shelf", "door"] else _mission_figure(to)
			if is_instance_valid(target) and target != figure:
				figure.set_gaze_target(target)
		_gaze_applied[who] = to


func _gaze_mark(key: String) -> Node3D:
	var mark: Node3D = _gaze_marks.get(key)
	if not is_instance_valid(mark):
		mark = GazeMark.new()
		mark.name = "GazeMark_" + key
		add_child(mark)
		_gaze_marks[key] = mark
	mark.global_position = _anchor("i01_shelf") if key == "shelf" else _world.to_global(I01.DOOR_POST)
	return mark


func _release_family() -> void:
	_breakfast_table_yaw = INF
	_gaze_applied.clear()
	for figure: Variant in _family_rotations:
		if is_instance_valid(figure):
			figure.clear_gaze_target()
			figure.rotation = _family_rotations[figure]
	_family_rotations.clear()


## Keep the actual live rig stable throughout the film, including reaction
## cuts. Replacing a LOD after FaceDriver.bind() invalidates its mesh targets.
func prepare_cinematic_cast(next_shot: String, actor_id: String) -> void:
	var ids: Array[String] = []
	if next_shot in I01_SHOTS or (_interior_film and next_shot in ["mission_dialogue", "mission_reaction"]):
		ids = ["player", "julia", "silvanus"]
	elif next_shot in DUO_SHOTS or next_shot in ["mission_dialogue", "mission_reaction"]:
		ids = ["player", actor_id]
	elif next_shot == "well":
		ids = ["marcus"]
	for id: String in ids:
		var figure := _well_figure() if next_shot == "well" else _mission_figure(id)
		if is_instance_valid(figure) and figure.has_method("set_cinematic_detail") and not _cinematic_cast.has(figure):
			figure.set_cinematic_detail(true)
			_cinematic_cast.append(figure)


func _release_cinematic_cast() -> void:
	for figure: Node3D in _cinematic_cast:
		if is_instance_valid(figure):
			figure.set_cinematic_detail(false)
	_cinematic_cast.clear()


func _change_speaker(next_shot: String) -> void:
	prepare_cinematic_cast(next_shot, mission_actor_id)
	if _beat_owned and (next_shot in I01_SHOTS or next_shot in DUO_SHOTS or next_shot in ["mission_dialogue", "mission_reaction"]):
		# Camera actor and actual speaker can be different (Cassia's line
		# with a cut to Marcus). Keep the line actor's real rig and gaze.
		var pair_actor := _line_actor_id if not _line_actor_id.is_empty() else mission_actor_id
		prepare_cinematic_cast(next_shot, pair_actor)
		var family_scene := next_shot in I01_SHOTS or (_interior_film and next_shot in ["mission_dialogue", "mission_reaction"])
		if family_scene and pair_actor not in ["julia", "silvanus"]:
			pair_actor = "silvanus" if next_shot == "i01_topic_choice" else "julia"
		var line_figure := _mission_figure(_line_actor_id)
		if is_instance_valid(line_figure) and (not line_figure.has_method("sample_pose") or not line_figure.has_method("reset_motion")):
			line_figure = null
		if _speaker == line_figure and _speaker_actor == pair_actor:
			return
		_release_speaker()
		_speaker_actor = pair_actor
		if family_scene:
			_face_family(pair_actor)
		else:
			_release_family()
			_face_mission_pair(pair_actor)
		_speaker = line_figure
		return
	_release_family()
	if next_shot in I00_SHOTS:
		# Both historical lines play offscreen. A prior cut's actor, if
		# any, may not survive this boundary as an apparent speaker.
		_release_speaker()
		return
	if next_shot == shot_id and _speaker_actor == mission_actor_id and (is_instance_valid(_speaker) or next_shot in ["mission_dialogue","mission_reaction"]) and (next_shot != "well" or _speaker == _well_figure()):
		return
	_release_speaker()
	_speaker_actor = mission_actor_id
	if next_shot in I01_SHOTS or next_shot in DUO_SHOTS:
		# The named speaker of an I-01 shot uses the existing talk pose and
		# turns toward the boy (restored when the film releases the figures).
		_face_mission_pair(mission_actor_id)
		var speaking := _mission_figure(mission_actor_id)
		if is_instance_valid(speaking) and speaking.has_method("sample_pose") and speaking.has_method("reset_motion"):
			_speaker = speaking
	elif next_shot in ["mission_dialogue","mission_reaction"]:
		_face_mission_pair(mission_actor_id)
		if next_shot == "mission_dialogue":
			var figure := _mission_figure(mission_actor_id)
			if is_instance_valid(figure) and figure.has_method("sample_pose") and figure.has_method("reset_motion"):
				_speaker = figure
	elif next_shot == "well":
		var figure := _well_figure()
		if figure and figure.has_method("sample_pose") and figure.has_method("reset_motion"):
			_speaker = figure


func _stop_listening() -> void:
	if is_instance_valid(_acting_listener):
		_acting_listener.reset_motion()
	_acting_listener=null


func _release_speaker() -> void:
	_stop_listening()
	if is_instance_valid(_speaker):
		_speaker.reset_motion()
	_speaker = null
	_speaker_posed = false
	_speaker_actor = ""
	for entry: Dictionary in _mission_rotations:
		if is_instance_valid(entry.node):
			if entry.node.has_method("clear_gaze_target"):
				entry.node.clear_gaze_target()
			entry.node.global_rotation = entry.rotation
	_mission_rotations.clear()


func _apply_grade(amount: float) -> void:
	# Exterior shots reuse the existing sun and ambient fill. Interior I-01
	# shots add the film rig below; no quality-profile override is introduced.
	var weight := clampf(amount, 0.0, 1.0)
	var historical := shot_id in I00_SHOTS
	var interior := _interior_weight()
	# The historical camp is a separate authored stage, not the Valdora
	# ecology. Do not draw village plants across the cinematic platform.
	if active and historical and weight > 0.001:
		var plants := _world.get("vegetation") as Node3D
		if is_instance_valid(plants) and not _vegetation_hidden:
			_vegetation_was_visible = plants.visible
			plants.hide()
			_vegetation_hidden = true
	else:
		_restore_film_vegetation()
	if is_instance_valid(_i00_stage) and not historical:
		_i00_stage.hide()
	if is_instance_valid(_sun) and _lighting.has("sun_color"):
		var grade := Color(0.70, 0.76, 0.83) if historical else Color(1.0, 0.89, 0.75)
		var strength := 0.42 if historical else 0.26
		_sun.light_color = (_lighting.sun_color as Color).lerp(grade, strength * weight)
		var rain_weight := weight if historical and active else 0.0
		_sun.light_energy = float(_lighting.sun_energy) * lerpf(1.0, 0.42, rain_weight)
		_sun.shadow_opacity = float(_lighting.sun_shadow_opacity) * lerpf(1.0, 0.35, rain_weight)
		_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY if rain_weight > 0.001 else int(_lighting.sun_sky_mode)
	if _environment and _lighting.has("ambient_energy"):
		var floor_level := 0.72 if historical else lerpf(0.90, INTERIOR_AMBIENT, interior)
		_environment.ambient_light_energy = float(_lighting.ambient_energy) * lerpf(1.0, floor_level, weight)
	_apply_safe_camera_grade(weight,historical,interior)
	_apply_interior_rig(weight * interior)
	_apply_forge_glow(weight)


func _restore_film_vegetation() -> void:
	if not _vegetation_hidden:
		return
	if is_instance_valid(_world):
		var plants := _world.get("vegetation") as Node3D
		if is_instance_valid(plants):
			plants.visible = _vegetation_was_visible
	_vegetation_hidden = false


func _apply_safe_camera_grade(weight: float,historical: bool,interior: float) -> void:
	if not is_instance_valid(camera):
		return
	if historical and active and weight > 0.001:
		camera.environment = _historical_environment()
		return
	if not SafeVegetation.active() or not active or weight <= .001 or (not historical and interior < .5) or _environment == null:
		camera.environment = _original_camera_environment
		return
	if _film_environment == null:
		_film_environment = _environment.duplicate() as Environment
	# Camera-local exposure and ambient source: do not stack the village's
	# dynamic eye adaptation, a cinematic light rig and an HDR bloom pass.
	_film_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_film_environment.ambient_light_color = Color(.70,.78,.90) if historical else Color(.86,.78,.67)
	_film_environment.ambient_light_sky_contribution = 0.0
	_film_environment.ambient_light_energy = .78 if historical else .48
	_film_environment.tonemap_exposure = .98 if historical else .82
	_film_environment.glow_enabled = false
	_film_environment.ssao_enabled = false
	_film_environment.adjustment_enabled = false
	_film_environment.fog_enabled = historical and _environment.fog_enabled
	camera.environment = _film_environment


func _historical_environment() -> Environment:
	if _i00_environment == null:
		_i00_environment = _environment.duplicate() as Environment if _environment != null else Environment.new()
		# This camera owns the storm sky. Never recolour the shared village sky
		# resource or leave a sunny directional disc in the rain composition.
		var sky := Sky.new()
		var clouds := ProceduralSkyMaterial.new()
		clouds.sky_top_color = Color("56616d")
		clouds.sky_horizon_color = Color("8b969f")
		clouds.ground_bottom_color = Color("333b42")
		clouds.ground_horizon_color = Color("8b969f")
		sky.sky_material = clouds
		sky.radiance_size = Sky.RADIANCE_SIZE_64
		_i00_environment.background_mode = Environment.BG_SKY
		_i00_environment.sky = sky
		_i00_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_i00_environment.ambient_light_color = Color("aab8c7")
		_i00_environment.ambient_light_sky_contribution = 0.0
		_i00_environment.ambient_light_energy = 0.62
		_i00_environment.tonemap_exposure = 0.94
		_i00_environment.fog_enabled = true
		_i00_environment.fog_density = 0.006
		_i00_environment.fog_light_color = Color("788893")
		_i00_environment.glow_enabled = false
		_i00_environment.ssao_enabled = false
		_i00_environment.adjustment_enabled = false
	return _i00_environment


const INTERIOR_AMBIENT := 0.50
const FORGE_GLOW_RADIUS := 9.0


## 1 while the film camera is inside the family home during an I-01 film,
## including the handoff shot that leaves from there; 0 everywhere else.
func _interior_weight() -> float:
	if not is_instance_valid(camera) or not is_instance_valid(_world):
		return 0.0
	if shot_id in I01_SHOTS:
		_interior_film = true
	elif shot_id not in ["mission_dialogue", "mission_reaction", "player"]:
		_interior_film = false
	if not _interior_film:
		return 0.0
	var table := _world.to_global(I01Props.anchor("i01_table"))
	return 1.0 if camera.global_position.distance_to(table) <= INTERIOR_RIG_RADIUS else 0.0


## Firelight of Sextus' forge for film shots near the hearth (HB S. 15):
## one warm, slowly breathing light at the embers. It exists only while a
## film camera is within reach of the forge and fades with the handoff.
func _apply_forge_glow(weight: float) -> void:
	var hearth := Vector3.INF
	if weight > 0.001 and (shot_id in DUO_SHOTS or shot_id in ["mission_dialogue", "mission_reaction", "player"]) and is_instance_valid(_world) and _world.has_method("get_cinematic_anchor") and is_instance_valid(camera):
		var value: Variant = _world.call("get_cinematic_anchor", "i04_hearth")
		# Unknown keys fall back to the player position; only a real hearth counts.
		if value is Vector3 and (value as Vector3).is_finite() and _world.get("i04_props") != null and camera.global_position.distance_to(value) <= FORGE_GLOW_RADIUS:
			hearth = value
	if not hearth.is_finite():
		if is_instance_valid(_forge_glow):
			_forge_glow.visible = false
		return
	if not is_instance_valid(_forge_glow):
		_forge_glow = OmniLight3D.new()
		_forge_glow.name = "ForgeGlow"
		_forge_glow.light_color = Color(1.0, 0.56, 0.26)
		_forge_glow.omni_range = 6.5
		_forge_glow.omni_attenuation = 1.4
		_forge_glow.shadow_enabled = true
		add_child(_forge_glow)
	_forge_glow.visible = true
	_forge_glow.global_position = hearth + Vector3(-0.35, 0.30, 0.25)
	var breathe := 1.0 if reduced_motion else 1.0 + 0.07 * sin(elapsed * 2.6) + 0.04 * sin(elapsed * 6.3 + 0.7)
	_forge_glow.light_energy = 2.4 * weight * breathe


func _apply_interior_rig(weight: float) -> void:
	if weight <= 0.001:
		if is_instance_valid(_rig):
			_rig.visible = false
		return
	if not is_instance_valid(_rig):
		_rig = Node3D.new()
		_rig.name = "I01FilmLights"
		add_child(_rig)
		var window := SpotLight3D.new()
		window.name = "WindowKey"
		window.light_color = Color(1.0, 0.95, 0.86)
		window.spot_range = 8.0
		# Narrow and soft-edged: a 46° cone painted a clipped arc on the west
		# wall behind the table (VID-A stills 10.12.2026).
		window.spot_angle = 32.0
		window.spot_angle_attenuation = 1.8
		window.spot_attenuation = 0.9
		window.shadow_enabled = true
		window.shadow_bias = 0.06
		_rig.add_child(window)
		var hearth := OmniLight3D.new()
		hearth.name = "HearthWarm"
		hearth.light_color = Color(1.0, 0.63, 0.34)
		hearth.omni_range = 5.5
		hearth.omni_attenuation = 1.3
		_rig.add_child(hearth)
		var fill := OmniLight3D.new()
		fill.name = "CameraFill"
		fill.light_color = Color(0.78, 0.84, 0.95)
		fill.omni_range = 4.5
		fill.omni_attenuation = 1.1
		fill.light_specular = 0.0
		_rig.add_child(fill)
	_rig.visible = true
	var table := _world.to_global(I01Props.anchor("i01_table"))
	var key := _rig.get_node("WindowKey") as SpotLight3D
	key.global_position = table + Vector3(1.15, 1.45, -1.75)
	# Onto the table top towards the room: aimed further west, the beam axis
	# ended on the cup shelf and the west wall (washed-out VID-A stills).
	key.look_at(table + Vector3(0.35, 0.0, 0.30), Vector3.UP)
	key.shadow_enabled = not SafeVegetation.active()
	key.light_energy = (0.85 if SafeVegetation.active() else 2.2) * weight
	var hearth_light := _rig.get_node("HearthWarm") as OmniLight3D
	# At the real hearth (SE corner). The former offset from the table put the
	# glow on the west wall at the cup shelf and burnt it out white.
	hearth_light.global_position = _world.to_global(I01Props.anchor("i01_hearth"))
	# A slow, shallow breathing of the fire; no flicker in reduced motion.
	var breathe := 1.0 if reduced_motion else 1.0 + 0.05 * sin(elapsed * 2.3) + 0.03 * sin(elapsed * 5.1 + 1.0)
	hearth_light.light_energy = (0.45 if SafeVegetation.active() else 1.25) * weight * breathe
	var fill_light := _rig.get_node("CameraFill") as OmniLight3D
	fill_light.global_position = camera.global_position + Vector3.UP * 0.25
	fill_light.light_energy = (0.18 if SafeVegetation.active() else 0.30) * weight
