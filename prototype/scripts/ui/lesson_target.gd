extends Control
## The target of a running lesson: its rings and the wandering mark. It draws
## the rule of scripts/domain/move_unlocks.gd for the world clock it is handed;
## where an attempt lands is decided there, never here.
const Unlocks = preload("res://scripts/domain/move_unlocks.gd")

var lesson: Dictionary = {}
var seconds := 0.0


func set_lesson(active: Dictionary, world_seconds: float) -> void:
	lesson = active
	seconds = world_seconds
	queue_redraw()


## Where the mark stands now, in target radii from the centre.
func mark() -> Vector2:
	if lesson.is_empty():
		return Vector2.ZERO
	return Unlocks.aim(str(lesson.set_id), int(lesson.lesson), int(lesson.attempt), int(lesson.gear), int(lesson.skill), seconds - float(lesson.since))


func _draw() -> void:
	var centre := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 12.0
	var straw := Color(0.86, 0.78, 0.56)
	var band := Color(0.55, 0.16, 0.12)
	for ring in 5:
		draw_circle(centre, radius * (1.0 - 0.2 * float(ring)), band if ring % 2 == 1 else straw)
	draw_circle(centre, radius * 0.1, Color(0.95, 0.80, 0.25))
	draw_arc(centre, radius, 0.0, TAU, 48, Color(0.20, 0.13, 0.08), 2.0, true)
	if lesson.is_empty():
		return
	var point := mark()
	if point.length() > 1.25:
		point = point.normalized() * 1.25
	var at := centre + point * radius
	var ready := seconds - float(lesson.since) >= Unlocks.READY_SECONDS
	var ink := Color(0.08, 0.06, 0.05) if ready else Color(0.08, 0.06, 0.05, 0.35)
	draw_arc(at, 9.0, 0.0, TAU, 24, ink, 2.5, true)
	draw_line(at - Vector2(15, 0), at + Vector2(15, 0), ink, 2.0, true)
	draw_line(at - Vector2(0, 15), at + Vector2(0, 15), ink, 2.0, true)
