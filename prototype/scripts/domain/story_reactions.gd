extends RefCounted
## How a person takes a blow from someone they know: a friend of years turns
## out to have lied all along. The same news does not hit everyone alike, and
## the same person does not take it alike from everyone. What decides is what
## stood between the two before (actor_relations.gd), that is, how the game
## went up to this scene.
##
## * Close (much trust, little grievance): the blow goes deep. Whoever is truly
##   disappointed cannot speak. Seconds without any expression, then turning
##   away and looking into a corner; only after that the next feeling comes.
## * Strained (little trust or an old grievance, "waiting for a reason"): the
##   answer comes at once and loud.
## * In between: shaken. A short pause, then the question why.
## * A stranger: nothing was at stake. A shrug, a wary look.
##
## Pure rules without chance: the same history gives the same reaction. The
## result is a list of timed beats a scene plays (scripts/visuals/story_actor.gd)
## with moves of the motion library. Nothing here changes a feeling; the scene
## records the consequence itself through actor_relations.apply().
const Relations = preload("res://scripts/domain/actor_relations.gd")

const TEMPERS := ["stunned", "shaken", "outburst", "distant"]
## From this warmth on a blow stuns, as long as no old grievance stands against it.
const CLOSE_WARMTH := 0.45
const CLOSE_STRAIN := 0.35
## From this strain on a person was only waiting for a reason.
const STRAINED := 0.5
## Seconds a deeply hit person stands without expression and without a word.
const NUMB_SECONDS := [2.5, 6.0]
## A friendship counts in full after this many years.
const FULL_YEARS := 5.0
## Where a beat turns the body: to whoever spoke, away from them, to a corner
## of the room, or to the fire. "keep" leaves the body as it stands.
const FACES := ["keep", "speaker", "away", "corner", "hearth"]
const VOICES := ["silent", "low", "normal", "loud"]

## What people do at table and by the fire while they talk. The motion library
## has drinking, seated talk and seated gestures; it has no eating motion, so
## none is claimed here.
const TABLE := {
	"drink": {"move": "sit_and_drink", "face": "keep", "voice": "silent"},
	"drink_standing": {"move": "stand_and_drink", "face": "keep", "voice": "silent"},
	"speak": {"move": "sitting_answering_questions", "face": "speaker", "voice": "normal"},
	"refuse": {"move": "sit_finger_wag_no", "face": "speaker", "voice": "normal"},
	"lean_back": {"move": "sit_hands_on_head_lean_back", "face": "keep", "voice": "silent"},
	"agree": {"move": "sit_thumbs_up_right", "face": "speaker", "voice": "normal"},
	"applaud": {"move": "sitting_clap", "face": "speaker", "voice": "normal"},
	"sit_down": {"move": "stand_to_sit_transition_male", "face": "keep", "voice": "silent"},
	"rise": {"move": "sit_to_stand_transition_male", "face": "keep", "voice": "silent"},
	# Standing, half turned to the fire, still talking.
	"to_hearth": {"move": "talk_with_left_hand_on_hip", "face": "hearth", "voice": "low"},
	"listen": {"move": "listening_gesture", "face": "speaker", "voice": "silent"},
	"speak_standing": {"move": "talk_with_hands_open", "face": "speaker", "voice": "normal"},
}


## What stands between the two, from the observer's side:
## warmth -1..1 (trust, loyalty, respect), strain 0..1 (grievance, envy).
static func bond(graph: Dictionary, observer: String, subject: String, years_known: float = FULL_YEARS) -> Dictionary:
	if not Relations.knows(graph, observer, subject):
		return {"known": false, "warmth": 0.0, "strain": 0.0}
	var trust := Relations.value(graph, observer, subject, "trust")
	var loyalty := Relations.value(graph, observer, subject, "loyalty")
	var respect := Relations.value(graph, observer, subject, "respect")
	var warmth := clampf((trust + 0.5 * loyalty + 0.25 * respect) / 125.0, -1.0, 1.0)
	# A long friendship carries more than a new one.
	if warmth > 0.0:
		warmth *= 0.6 + 0.4 * clampf(years_known / FULL_YEARS, 0.0, 1.0)
	var strain := clampf((Relations.value(graph, observer, subject, "grievance") + 0.5 * Relations.value(graph, observer, subject, "envy")) / 100.0, 0.0, 1.0)
	return {"known": true, "warmth": snappedf(warmth, 0.001), "strain": snappedf(strain, 0.001)}


static func temper(graph: Dictionary, observer: String, subject: String, years_known: float = FULL_YEARS) -> String:
	var between := bond(graph, observer, subject, years_known)
	if not bool(between.known):
		return "distant"
	if float(between.strain) >= STRAINED or float(between.warmth) <= 0.0:
		return "outburst"
	if float(between.warmth) >= CLOSE_WARMTH and float(between.strain) < CLOSE_STRAIN:
		return "stunned"
	return "shaken"


## The observer learns that the subject deceived them. `severity` 0..1 is how
## grave the deceit is. Returns the temper, the seconds without a word, and the
## beats in order: {at, seconds, move, face, voice, feeling}.
static func betrayal(graph: Dictionary, observer: String, subject: String, severity: float = 1.0, years_known: float = FULL_YEARS) -> Dictionary:
	severity = clampf(severity, 0.0, 1.0)
	var between := bond(graph, observer, subject, years_known)
	var kind := temper(graph, observer, subject, years_known)
	var beats: Array = []
	var speechless := 0.0
	match kind:
		"stunned":
			# The deeper the trust, the longer nothing comes.
			var depth := clampf(float(between.warmth) * severity, 0.0, 1.0)
			speechless = lerpf(float(NUMB_SECONDS[0]), float(NUMB_SECONDS[1]), depth)
			_add(beats, speechless, "", "keep", "silent", "numb")
			_add(beats, 1.6, "", "away", "silent", "numb")
			_add(beats, 3.0 + 2.0 * depth, "", "corner", "silent", "withdrawn")
			speechless += 1.6 + 3.0 + 2.0 * depth
			# Only now the next feeling: grief where loyalty or a debt binds,
			# otherwise a cold, quiet anger.
			var bound := maxf(Relations.value(graph, observer, subject, "loyalty"), Relations.value(graph, observer, subject, "obligation")) >= 40.0
			if bound:
				_add(beats, 3.7, "talk_with_right_hand_open", "corner", "low", "grief")
			else:
				_add(beats, 5.0, "hand_on_hip_gesture", "speaker", "low", "cold_anger")
		"outburst":
			var heat := clampf(maxf(float(between.strain), -float(between.warmth)) * (0.5 + 0.5 * severity), 0.0, 1.0)
			_add(beats, 0.25, "", "speaker", "silent", "flare")
			if heat >= 0.6:
				_add(beats, 1.4, "angry_ground_stomp", "speaker", "loud", "rage")
				_add(beats, 7.2, "shouting_angrily", "speaker", "loud", "rage")
			else:
				_add(beats, 5.0, "finger_wag_no", "speaker", "loud", "anger")
				_add(beats, 6.0, "stand_talking_angry", "speaker", "loud", "anger")
			_add(beats, 2.0, "", "away", "normal", "contempt")
			speechless = 0.25
		"shaken":
			speechless = 1.0 + 0.8 * severity
			_add(beats, speechless, "", "keep", "silent", "disbelief")
			_add(beats, 3.0, "look_around_dumbfounded", "speaker", "silent", "disbelief")
			_add(beats, 4.0, "talk_with_hands_open", "speaker", "normal", "hurt")
			speechless += 3.0
		_:
			_add(beats, 2.0, "shrug", "speaker", "normal", "indifferent")
			_add(beats, 4.0, "listening_gesture", "speaker", "silent", "wary")
	return {"temper": kind, "warmth": between.warmth, "strain": between.strain, "speechless_seconds": snappedf(speechless, 0.01), "seconds": _length(beats), "beats": beats}


## Beats of a talk at table or by the fire from a list of acts (keys of TABLE).
## Unknown acts are left out and named in "unknown".
static func table_scene(acts: Array) -> Dictionary:
	var beats: Array = []
	var unknown: Array = []
	for act: Variant in acts:
		var name := str(act)
		if not TABLE.has(name):
			unknown.append(name)
			continue
		var entry: Dictionary = TABLE[name]
		_add(beats, 0.0, str(entry.move), str(entry.face), str(entry.voice), name)
	return {"beats": beats, "unknown": unknown}


## Every move the rules can ask for (for checks against the motion library).
static func moves() -> Array:
	var found := {}
	for entry: Dictionary in TABLE.values():
		found[str(entry.move)] = true
	for move: String in ["talk_with_right_hand_open", "hand_on_hip_gesture", "angry_ground_stomp", "shouting_angrily", "finger_wag_no", "stand_talking_angry", "look_around_dumbfounded", "talk_with_hands_open", "shrug", "listening_gesture"]:
		found[move] = true
	var names: Array = found.keys()
	names.sort()
	return names


## A beat of `seconds`; 0 seconds means "as long as the move takes".
static func _add(beats: Array, seconds: float, move: String, face: String, voice: String, feeling: String) -> void:
	beats.append({"at": snappedf(_length(beats), 0.01), "seconds": snappedf(seconds, 0.01), "move": move, "face": face, "voice": voice, "feeling": feeling})


static func _length(beats: Array) -> float:
	if beats.is_empty():
		return 0.0
	var last: Dictionary = beats[-1]
	return float(last.at) + float(last.seconds)
