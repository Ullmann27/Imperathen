extends Node
## Plays the beats of a story scene on a figure the way an actor does: stand
## without a word, turn away, look into a corner, flare up, drink, talk half
## turned to the fire. The beats come from scripts/domain/story_reactions.gd,
## the moves from the motion library. Display only: nothing here changes the
## game state.
signal beat_started(index: int, beat: Dictionary)
signal finished

## How fast the body turns to where a beat faces (radians per second).
const TURN_SPEED := 2.4
## A corner is looked at low: this far in front and this far below the eyes.
const CORNER_REACH := 2.2

var figure: Node3D
## The node that is turned: the figure's walking body if it has one, else the figure.
var body: Node3D
var beats: Array = []
var marks := {}
var index := -1
var _left := 0.0
var _heading := 0.0
var _turning := false
var _was_held := false


## Gives a figure the part. Null when the figure cannot play library moves.
static func attach(person: Node3D) -> Node:
	if person == null or not person.has_method("can_play"):
		return null
	var existing := person.get_node_or_null("StoryActor")
	if existing != null:
		return existing
	var actor: Node = new()
	actor.name = "StoryActor"
	actor.figure = person
	actor.body = person.get_parent() as Node3D if person.get_parent() is CharacterBody3D else person
	person.add_child(actor)
	return actor


## Starts a list of beats. `places` are world points the beats may face:
## "speaker", "hearth", "corner" (Vector3 or Node3D). A missing "corner" is
## taken behind and beside the figure, away from the speaker.
func perform(list: Array, places: Dictionary = {}) -> void:
	beats = list.duplicate(true)
	marks = places.duplicate()
	index = -1
	var performer := figure.get_node_or_null("RolePerformer")
	if performer != null:
		_was_held = bool(performer.get("held"))
		performer.set("held", true)
	_next()


func playing() -> bool:
	return index >= 0 and index < beats.size()


## Whether the figure may speak right now: a stunned person cannot.
func speechless() -> bool:
	return playing() and str(beats[index].get("voice", "normal")) == "silent"


func feeling() -> String:
	return str(beats[index].get("feeling", "")) if playing() else ""


func stop() -> void:
	index = beats.size()
	_release()


func _point(name: String) -> Variant:
	var mark: Variant = marks.get(name)
	if mark is Node3D and is_instance_valid(mark):
		return (mark as Node3D).global_position
	if mark is Vector3:
		return mark
	return null


## World heading (turn about the upright axis) a beat faces, or null to keep.
func heading_for(face: String) -> Variant:
	var here := body.global_position
	var speaker: Variant = _point("speaker")
	match face:
		"speaker", "hearth":
			var to: Variant = _point(face)
			return null if to == null else _heading_to((to as Vector3) - here)
		"away":
			return null if speaker == null else _heading_to(here - (speaker as Vector3))
		"corner":
			var corner: Variant = _point("corner")
			if corner != null:
				return _heading_to((corner as Vector3) - here)
			if speaker == null:
				return null
			# Away from the speaker and a good way to one side.
			return wrapf(_heading_to(here - (speaker as Vector3)) + 0.7, -PI, PI)
	return null


static func _heading_to(offset: Vector3) -> float:
	return atan2(offset.x, offset.z)


func _next() -> void:
	index += 1
	if index >= beats.size():
		_release()
		finished.emit()
		return
	var beat: Dictionary = beats[index]
	var move := str(beat.get("move", ""))
	var seconds := float(beat.get("seconds", 0.0))
	if not move.is_empty() and bool(figure.call("can_play", move)):
		figure.call("cue", move)
		if seconds <= 0.0:
			var animator: AnimationPlayer = figure.get("animator")
			seconds = animator.get_animation(move).length if animator != null and animator.has_animation(move) else 2.0
	elif move.is_empty():
		# Standing still: the figure's own quiet stand.
		figure.call("cue", "idle")
	_left = maxf(seconds, 0.05)
	var face := str(beat.get("face", "keep"))
	var wanted: Variant = heading_for(face)
	_turning = wanted != null
	if _turning:
		_heading = float(wanted)
	# The eyes go with the body; into a corner they go low.
	if figure.has_method("set_work_gaze") and figure.has_method("clear_gaze_target"):
		if face == "corner" and _turning:
			var ahead := Vector3(sin(_heading), 0.0, cos(_heading)) * CORNER_REACH
			figure.call("set_work_gaze", body.global_position + ahead + Vector3(0.0, 0.25, 0.0))
		elif face in ["speaker", "hearth"] and _point(face) != null:
			figure.call("set_work_gaze", (_point(face) as Vector3) + Vector3(0.0, 1.4 if face == "speaker" else 0.6, 0.0))
		elif face == "away":
			figure.call("clear_gaze_target")
	beat_started.emit(index, beat)


func _release() -> void:
	var performer := figure.get_node_or_null("RolePerformer") if is_instance_valid(figure) else null
	if performer != null:
		performer.set("held", _was_held)


func _process(delta: float) -> void:
	if not playing() or not is_instance_valid(figure):
		return
	if _turning:
		var now := body.global_rotation.y
		var step := clampf(wrapf(_heading - now, -PI, PI), -TURN_SPEED * delta, TURN_SPEED * delta)
		body.global_rotation.y = now + step
	_left -= delta
	if _left <= 0.0:
		_next()
