extends Node
## A figure that masters its craft goes through it by itself: a trainer or a
## soldier at the post strikes and parries, an archer shoots, a guard watches,
## an officer's aide waits and listens. The moves come from the motion library
## (assets/meshy/motions/move_sets.json, "roles"). Display only: nothing here
## scores, hits or changes the game state.
const SETS_PATH := "res://assets/meshy/motions/move_sets.json"

static var _roles: Dictionary = {}

var figure: Node3D
var role_id := ""
## While set the performer leaves the figure to whoever directs it.
var held := false
var _craft: Array = []
var _rest: Array = []
var _address: Array = []
var _pause := [1.0, 2.0]
var _wait := 0.0
var _turn := 0
var _seed := 0
var _shown := ""


static func roles() -> Dictionary:
	if _roles.is_empty() and FileAccess.file_exists(SETS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETS_PATH))
		if parsed is Dictionary:
			_roles = (parsed as Dictionary).get("roles", {})
	return _roles


## Gives a figure its role. Null when the role is unknown or the figure cannot
## play library moves; the figure then stays as it is.
static func attach(person: Node3D, role: String, seed_value: int = 0) -> Node:
	if person == null or not roles().has(role) or not person.has_method("can_play"):
		return null
	var performer: Node = new()
	performer.name = "RolePerformer"
	performer.figure = person
	performer.role_id = role
	var entry: Dictionary = roles()[role]
	performer._craft = (entry.craft as Array).duplicate()
	performer._rest = (entry.rest as Array).duplicate()
	performer._address = (entry.address as Array).duplicate()
	performer._pause = entry.get("pause", [1.0, 2.0])
	performer._seed = seed_value
	performer._turn = seed_value
	performer._wait = 0.4 + 0.37 * float(seed_value % 5)
	person.add_child(performer)
	return performer


## The move the figure does next by itself: mostly its craft, now and then a rest.
func next_move() -> String:
	var resting := not _rest.is_empty() and _turn % 4 == 3
	var list: Array = _rest if resting else _craft
	return "" if list.is_empty() else str(list[(_turn / (4 if resting else 1) + _seed) % list.size()])


## Shows one move now, as a master shows it to a pupil. False when the figure
## cannot play it.
func show(move: String) -> bool:
	if not is_instance_valid(figure) or not bool(figure.call("can_play", move)):
		return false
	figure.call("cue", move)
	_shown = move
	_wait = float(_pause[1])
	return true


## Turns to someone and speaks to them.
func address() -> bool:
	return not _address.is_empty() and show(str(_address[_turn % _address.size()]))


func shown() -> String:
	return _shown


func _process(delta: float) -> void:
	if held or not is_instance_valid(figure) or not figure.is_visible_in_tree():
		return
	if str(figure.get("clip")) != "idle":
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var move := next_move()
	_turn += 1
	_wait = lerpf(float(_pause[0]), float(_pause[1]), fposmod(float(_turn + _seed) * 0.618, 1.0))
	if not move.is_empty() and bool(figure.call("can_play", move)):
		figure.call("cue", move)
		_shown = move
