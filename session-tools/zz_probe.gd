extends SceneTree
const Person = preload("res://scripts/visuals/village_person.gd")
const Library = preload("res://scripts/visuals/meshy_motion_library.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var t := Person.new(); root.add_child(t)
	t.configure_named_adult("titus", 45)
	print("can ", t.can_play("ladder_climb_loop"), " cat ", Library.catalog().get("ladder_climb_loop"))
	print("ensure ", Library.ensure(t.animator, t._motion.skeleton, "story_titus", "ladder_climb_loop"))
	t.cue("ladder_climb_loop"); print("clip ", t.clip, " has ", t.animator.has_animation("ladder_climb_loop"))
	quit(0)
