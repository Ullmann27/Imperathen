extends RefCounted
## Drives authored glTF face shapes on individual instances. This is expressive
## motion for the existing silent dialogue clips, not audio-derived lip sync.

const SHAPES := ["Blink_L", "Blink_R", "JawOpen", "Smile", "BrowDown"]
var _targets: Array[Dictionary] = []
var _values := PackedFloat32Array([0, 0, 0, 0, 0])
var _random := RandomNumberGenerator.new()
var _identity := ""
var _clock := 0.0
var _elapsed := 0.0
var _blink_at := -1.0
var _blink_duration := 0.18
var _next_blink := 2.0
var _distant := false
# The recorded dialogue clock owns JawOpen while a voice is bound. Other
# expressions (including both eyelids) continue to use this actor's motion.
var _audio_jaw_owned: bool = false
## The figure's own face (PERSONAS), or empty: then nothing below changes.
var _persona_id := ""
var _persona: Dictionary = {}
## Running clock of a posed (film) face; frame of the last dialogue sample.
var _pose_clock := 0.0
var _dialogue_frame := -10
## The feeling the last line left on this face (MOOD_FACES) and how long it
## has shown; it stays through silent reactions until the next line or
## set_mood("neutral").
var _mood := "neutral"
var _mood_age := 0.0
## Last posed clip and its normalized time (closed lids in sleep and waking).
var _pose_action := ""
var _pose_normalized := 0.0

## Owner exception of 10.12.2026, for these three Meshy figures only: a resting
## expression of the figure's own five shapes, its own blink rhythm (in film
## poses too) and how far its voice opens its mouth. Only face shapes move;
## no body motion, clip or model changes.
## smile/brow/lid: at rest; talk_*/listen_*: in a dialogue line; pleased: the
## smile at a joke or help (times the gesture weight); jaw_cap: the largest
## JawOpen this face shows. Only the boy's own JawOpen (added from his render,
## tools/characters/add_face_shapes.py) drops the lower lip 10 mm and at full
## weight stretches the closed lips into stripes (there is no mouth behind
## them), so his is capped. Julia's and Silvanus' Meshy JawOpen turns the jaw
## only 6 degrees and needs the full range to be seen at all
## (tests/live_npc_voice_test.gd): 1.0, no cap. blink/talk_blink: seconds
## between blinks; double: share of blinks followed by a second one.
const PERSONAS := {
	# The boy: open and curious, quick to smile, lively blink when he speaks.
	"story_player_youth": {"smile": .05, "brow": 0.0, "lid": 0.0, "talk_smile": .10, "talk_brow": 0.0,
		"listen_smile": .03, "listen_brow": .05, "pleased": .30, "jaw_cap": .35,
		"blink": [2.2, 4.8], "talk_blink": [1.8, 3.6], "double": .10},
	# Julia hides how little money is left: a held brow, lids a little low, no
	# laugh at the joke (I01 Figurenblatt: lacht nicht, zu normaler Ton).
	"story_julia": {"smile": 0.0, "brow": .16, "lid": .08, "talk_smile": .03, "talk_brow": .10,
		"listen_smile": 0.0, "listen_brow": .24, "pleased": .06, "jaw_cap": 1.0,
		"blink": [2.8, 5.4], "talk_blink": [2.2, 4.2], "double": .05},
	# Silvanus jokes where everyone is silent: a ready half smile, open brow,
	# a broader smile when he talks.
	"story_silvanus": {"smile": .16, "brow": 0.0, "lid": .03, "talk_smile": .22, "talk_brow": 0.0,
		"listen_smile": .12, "listen_brow": 0.0, "pleased": .42, "jaw_cap": 1.0,
		"blink": [2.0, 4.4], "talk_blink": [1.6, 3.2], "double": .14},
}
## A line's feeling (scripts/story/line_moods.gd) on the same five shapes,
## owner request of 11.12.2026. smile/brow/lid replace the figure's own rest
## and talk values while the line lasts; a key that is missing keeps them.
## There is no shape for lowered mouth corners or raised inner brows, so
## sadness and disappointment show through heavy lids, a drawn brow and a
## smile that is gone; anger through the lowered brow; joy through the smile.
const MOOD_FACES := {
	"neutral": {},
	"warm": {"smile": .28},
	"happy": {"smile": .62, "brow": 0.0, "lid": 0.0},
	"amused": {"smile": .48, "brow": 0.0},
	"worried": {"smile": 0.0, "brow": .34, "lid": .10},
	"disappointed": {"smile": 0.0, "brow": .30, "lid": .30},
	"sad": {"smile": 0.0, "brow": .14, "lid": .40},
	"angry": {"smile": 0.0, "brow": .85, "lid": .16},
}
## Seconds a feeling takes to show on the face after the line begins.
const MOOD_RISE := .6
## Length of one blink schedule before it repeats (s).
const BLINK_CYCLE := 120.0
## How far the right lid trails the left in an own-face blink (s). 11 ms (the
## shared face) showed one eye at 0.60 and the other at 0.32 in a still of
## Julia's bed line, which reads as a wink; 4 ms keeps them within 0.10.
const LID_LAG := .004


func _set_audio_jaw_owner(owned: bool) -> void:
	if owned == _audio_jaw_owned:
		return
	# Clear the old expressive jaw before transfer, and reset it on release.
	_audio_jaw_owned = false
	_values[2] = 0.0
	_apply()
	_audio_jaw_owned = owned


func bind(model: Node3D, actor_identity: String) -> void:
	_targets.clear()
	if _identity != actor_identity:
		_identity = actor_identity
		_random.seed = actor_identity.hash()
		_clock = 0.0
		_blink_at = -1.0
		_next_blink = _random.randf_range(1.2, 3.8)
		_values.fill(0.0)
		_distant = false
	_elapsed = 0.0
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.push_front(model)
	for mesh: MeshInstance3D in meshes:
		if not mesh.mesh:
			continue
		var slots := PackedInt32Array()
		var available := false
		for shape: String in SHAPES:
			var slot := mesh.find_blend_shape_by_name(shape)
			slots.append(slot)
			available = available or slot >= 0
		if available:
			_targets.append({"mesh": mesh, "slots": slots})
	_apply()


## Selects the figure's own face; "" or an unknown id keeps the shared face.
func set_persona(asset_id: String) -> void:
	_persona_id = asset_id if PERSONAS.has(asset_id) else ""
	_persona = PERSONAS.get(_persona_id, {})


func has_persona() -> bool:
	return not _persona.is_empty()


## The feeling this face keeps after a line (scripts/story/line_moods.gd).
## An unknown name counts as neutral; the same feeling again keeps its age.
func set_mood(mood: String) -> void:
	var next := mood if MOOD_FACES.has(mood) else "neutral"
	if next != _mood:
		_mood = next
		_mood_age = 0.0


func current_mood() -> String:
	return _mood


## The largest JawOpen of this face (1.0 when it has no own face).
func jaw_cap() -> float:
	return float(_persona.get("jaw_cap", 1.0))


func advance(delta: float, action: String, detail: int) -> void:
	if _targets.is_empty() or not is_finite(delta) or delta < 0.0:
		return
	_clock += delta
	_mood_age += delta
	if _clock >= _next_blink:
		_blink_at = _clock
		_blink_duration = _random.randf_range(0.16, 0.21)
		_next_blink = _clock + _random.randf_range(2.4, 5.6)
	# Clear exactly once on entry, including distance changes without a rebind.
	# Do not accumulate near-face interpolation time while distant.
	if detail >= 2:
		if not _distant:
			_values.fill(0.0)
			_apply()
		_distant = true
		_elapsed = 0.0
		return
	_distant = false
	_elapsed += delta
	var interval := 1.0 / (30.0 if detail == 0 else 15.0)
	if _elapsed < interval:
		return
	var desired := _expression(action, _clock)
	desired[0] = _blink(0.0)
	desired[1] = _blink(0.012)
	desired = _with_rest(desired, action)
	if action == "death":
		desired[0] = 1.0
		desired[1] = 1.0
	var follow := 1.0 - exp(-14.0 * _elapsed)
	for i in SHAPES.size():
		_values[i] = desired[i] if i < 2 else lerpf(_values[i], desired[i], follow)
	_elapsed = 0.0
	_apply()


func pose(action: String, normalized: float, detail: int) -> void:
	# A posed review frame is reproducible and keeps the eyes open unless dead;
	# a figure with its own face blinks on its pose clock (still at 0 for a
	# single sampled frame, so that frame stays reproducible).
	_values = _expression(action, clampf(normalized, 0.0, 1.0) * 1.35)
	_pose_action = action
	_pose_normalized = clampf(normalized, 0.0, 1.0)
	_values = _with_rest(_values, action, _pose_normalized)
	if not _persona.is_empty() and action != "death":
		var lids := _posed_lids()
		_values[0] = maxf(_values[0], lids.x)
		_values[1] = maxf(_values[1], lids.y)
	if action == "death":
		_values[0] = 1.0
		_values[1] = 1.0
	_distant = detail >= 2
	if _distant:
		_values.fill(0.0)
		_elapsed = 0.0
	_apply()


## A posed (film) face of a figure with its own face keeps blinking on its own
## clock; a dialogue sample of this or the last frame owns the lids instead.
func tick_posed(delta: float, detail: int) -> void:
	if _persona.is_empty() or _targets.is_empty() or not is_finite(delta) or delta < 0.0:
		return
	_pose_clock += delta
	_mood_age += delta
	if detail >= 2 or _distant or _pose_action == "death" or Engine.get_process_frames() - _dialogue_frame <= 1:
		return
	var lids := _posed_lids()
	_values[0] = lids.x
	_values[1] = lids.y
	_apply()


## Lids of a posed face on its own clock: closed in sleep, opening as the boy
## wakes, otherwise its resting lid with its own blinks. pose() and the frame
## tick read the same clock, so their order within a frame does not matter.
func _posed_lids() -> Vector2:
	var closed := _closed_lids(_pose_action, _pose_normalized)
	if closed >= 1.0:
		return Vector2.ONE
	var since := _since_blink(_persona_id + ":pose", _pose_clock, _persona.blink, float(_persona.double))
	var heavy := float(MOOD_FACES.get(_mood, {}).get("lid", 0.0)) * smoothstep(0.0, MOOD_RISE, _mood_age)
	var lid := maxf(maxf(float(_persona.lid), heavy), closed)
	return Vector2(maxf(_lid_curve(since), lid), maxf(_lid_curve(since - LID_LAG), lid))


## Lids a clip itself closes: Meshy's sleep_normally lies with closed eyes and
## wake_up_and_look_up opens them as the head lifts (I01Wake, VID-A E1-E2).
static func _closed_lids(action: String, normalized: float) -> float:
	if action.begins_with("sleep"):
		return 1.0
	if action == "wake_up_and_look_up":
		return 1.0 - smoothstep(.04, .16, normalized)
	return 0.0


## Resting expression and mouth range of the figure's own face.
func _with_rest(given: PackedFloat32Array, action: String, normalized := 0.0) -> PackedFloat32Array:
	var values := given.duplicate()
	if _persona.is_empty() or action == "death":
		return values
	var talking := action == "talk"
	var lid := maxf(float(_persona.lid), _closed_lids(action, normalized))
	values[0] = maxf(values[0], lid)
	values[1] = maxf(values[1], lid)
	values[3] = maxf(values[3], float(_persona.talk_smile if talking else _persona.smile))
	values[4] = maxf(values[4], float(_persona.talk_brow if talking else _persona.brow))
	var feeling: Dictionary = MOOD_FACES.get(_mood, {})
	if not feeling.is_empty():
		var rise := smoothstep(0.0, MOOD_RISE, _mood_age)
		values[3] = lerpf(values[3], float(feeling.get("smile", values[3])), rise)
		values[4] = lerpf(values[4], float(feeling.get("brow", values[4])), rise)
		var heavy := lerpf(lid, maxf(lid, float(feeling.get("lid", lid))), rise)
		values[0] = maxf(values[0], heavy)
		values[1] = maxf(values[1], heavy)
	values[2] = soft_jaw(values[2], jaw_cap())
	return values


## A jaw weight brought under the face's cap: linear while small, easing into
## the cap instead of clipping, so loud syllables still differ from soft ones.
static func soft_jaw(weight: float, cap: float) -> float:
	if cap >= 1.0 or weight <= 0.0:
		return weight
	return cap * (1.0 - exp(-weight / cap))


## Seconds since the last blink began on a fixed, seeded schedule: the same
## clock gives the same face (pausing, cutting, a second run), and each figure
## and line has its own irregular rhythm.
static func _since_blink(seed_text: String, seconds: float, interval: Array, double_chance := 0.0) -> float:
	var at := fposmod(maxf(seconds, 0.0), BLINK_CYCLE)
	var random := RandomNumberGenerator.new()
	random.seed = seed_text.hash()
	var start := random.randf_range(.3, float(interval[0]))
	var last := -10.0
	while start <= at:
		last = start
		if random.randf() < double_chance:
			var again := start + random.randf_range(.26, .34)
			if again <= at:
				last = again
			start = again
		start += random.randf_range(float(interval[0]), float(interval[1]))
	return at - last


## Lid weight t seconds into a blink: closed in 58 ms, open again by 170 ms.
static func _lid_curve(t: float) -> float:
	return smoothstep(0, .058, t) * (1.0 - smoothstep(.065, .17, t))


func _blink(offset: float) -> float:
	if _blink_at < 0.0:
		return 0.0
	var progress := (_clock - _blink_at - offset) / _blink_duration
	if progress <= 0.0 or progress >= 1.0:
		return 0.0
	if progress < 0.34:
		return smoothstep(0.0, 0.34, progress)
	return 1.0 - smoothstep(0.34, 1.0, progress)


func _expression(action: String, at_time: float) -> PackedFloat32Array:
	var result := PackedFloat32Array([0, 0, 0, 0, 0])
	match action:
		"talk":
			var syllable := maxf(0.0, sin(at_time * TAU * 3.7))
			result[2] = 0.06 + 0.25 * syllable * syllable
			result[3] = 0.08
		"attack", "train", "block":
			result[2] = 0.08
			result[4] = 0.30
		"hit":
			result[2] = 0.28
			result[4] = 0.65
		"work", "gather":
			result[4] = 0.12
		"run":
			result[2] = 0.08
			result[4] = 0.08
		"death":
			result[2] = 0.10
	return result


func sample_dialogue_expression(seconds: float, speaking: bool, pleased: bool, weight: float, smile: float = 0.0, line: String = "", mood: String = "") -> void:
	if _distant:
		return
	_dialogue_frame = Engine.get_process_frames()
	var feeling: Dictionary = MOOD_FACES.get(mood, {})
	var rise := smoothstep(0.0, MOOD_RISE, seconds)
	if not _persona.is_empty():
		# Own rhythm per figure, per line and per side of the conversation.
		var since := _since_blink("%s:%s:%s" % [_persona_id, "talk" if speaking else "listen", line], seconds,
			_persona.talk_blink if speaking else _persona.blink, float(_persona.double))
		var lid := lerpf(float(_persona.lid), float(feeling.get("lid", _persona.lid)), rise)
		_values[0] = maxf(_lid_curve(since), lid)
		_values[1] = maxf(_lid_curve(since - LID_LAG), lid)
		_values[3] = maxf(float(_persona.talk_smile if speaking else _persona.listen_smile), smile)
		if pleased:
			_values[3] = maxf(_values[3], float(_persona.pleased) * weight)
		_values[4] = float(_persona.talk_brow if speaking else _persona.listen_brow)
		_values[3] = lerpf(_values[3], float(feeling.get("smile", _values[3])), rise)
		_values[4] = lerpf(_values[4], float(feeling.get("brow", _values[4])), rise)
		_apply()
		return
	# The two actors blink at different times. Use the same clock as the
	# recording so pausing, resuming or cutting does not change the face.
	var time := fposmod(seconds + (1.28 if speaking else .54), 3.83)
	for side in 2:
		var t := time - side * .011
		_values[side] = smoothstep(0, .058, t) * (1.0 - smoothstep(.065, .17, t))
	if pleased:
		_values[3] = maxf(_values[3], .22 * weight)
	_values[3] = maxf(_values[3], smile)
	if not feeling.is_empty():
		# The shared face has no brow at rest: the feeling starts from zero, so
		# no earlier line's brow is carried into this one.
		_values[3] = lerpf(_values[3], float(feeling.get("smile", _values[3])), rise)
		_values[4] = float(feeling.get("brow", 0.0)) * rise
	_apply()


func _apply() -> void:
	for target: Dictionary in _targets:
		var mesh := target.mesh as MeshInstance3D
		if not is_instance_valid(mesh):
			continue
		var slots: PackedInt32Array = target.slots
		for i in SHAPES.size():
			if slots[i] >= 0 and not (i == 2 and _audio_jaw_owned):
				mesh.set_blend_shape_value(slots[i], clampf(_values[i], 0.0, 1.0))
