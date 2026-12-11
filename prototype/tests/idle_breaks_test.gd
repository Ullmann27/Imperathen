extends SceneTree
## A standing figure with nothing to do takes Meshy's idle breaks in turn: a
## scratch at the head, a stretch, breathing and looking about. No pose is
## made up here: every clip shown is a bought Meshy action from the motion
## library. A step, a load or a sword ends the breaks. Headless measurement on
## the player's civil youth and on a story figure; no device evidence.
const Person := preload("res://scripts/visuals/village_person.gd")
const MeshyMotions := preload("res://scripts/visuals/meshy_motion_library.gd")
const STEP := 1.0 / 30.0

var checks := 0
var failures: Array[String] = []
var _started := false


func _initialize() -> void:
	process_frame.connect(_run)


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _quiet(person: Person) -> void:
	person.set_process(false)
	person.set_physics_process(false)
	person._check_lod = 10000.0


## Seconds of standing; returns the clips of the file that played, in order.
func _stand(person: Person, seconds: float) -> Array:
	var shown: Array = []
	for frame in int(seconds / STEP):
		person._process(STEP)
		var playing := str(person.animator.current_animation)
		# A single break holds its last frame until the next stance takes over.
		if playing.is_empty():
			_check(not person.animator.assigned_animation.is_empty(), "a finished break keeps its last pose (%s)" % person.animator.assigned_animation)
			continue
		if shown.is_empty() or shown[-1] != playing:
			shown.append(playing)
	return shown


func _run() -> void:
	if _started:
		return
	_started = true
	_check(not ResourceLoader.exists("res://scripts/visuals/idle_fidgets.gd"), "no self-made idle gestures are left in the game")
	for name: String in Person.IDLE_BREAKS + Person.YOUTH_IDLE_BREAKS:
		if name not in ["idle", "idle2"]:
			_check(MeshyMotions.has_clip(name), "%s is a clip of the Meshy motion library" % name)
	_check("confused_scratch" in Person.YOUTH_IDLE_BREAKS and "confused_scratch" in Person.IDLE_BREAKS, "a scratch at the head is among the breaks")
	_check("idle_2" in Person.YOUTH_IDLE_BREAKS and "idle_2" in Person.IDLE_BREAKS, "a stretch is among the breaks")

	# The player's youth.
	var youth := Person.new()
	root.add_child(youth)
	youth.configure("player", "italia", 12)
	youth.configure_meshy_youth(true, "civil")
	_quiet(youth)
	_check(youth.active_model_path.begins_with(Person.CIVIL_YOUTH_FILES), "the civil youth is the figure under test (%s)" % youth.active_model_path)
	youth.drive(0.0)
	var shown := _stand(youth, 75.0)
	print("YOUTH_SHOWN ", shown)
	var own_breaks := youth.animator.has_animation("confused_scratch")
	if own_breaks:
		_check(shown.size() >= 4, "standing 75 s the youth goes through several stances (%d)" % shown.size())
		_check("confused_scratch" in shown, "standing the youth scratches his head (Meshy Confused Scratch)")
		for name: String in shown:
			_check(name in Person.YOUTH_IDLE_BREAKS, "standing the youth shows only Meshy clips of his own file (%s)" % name)
	else:
		# Until his own Meshy rig carries them: no library clip through the
		# bridge, which turns his feet sideways.
		_check(shown == ["idle"], "without his own Meshy idle clips the youth keeps his file's stance (%s)" % [shown])
		print("YOUTH_OWN_MESHY_IDLES_MISSING")
	# A step ends the break at once.
	youth.drive(1.4)
	for frame in 8:
		youth._process(STEP)
	_check(youth.clip in ["march", "run"], "a step ends the break (%s)" % youth.clip)
	youth.drive(0.0)
	for frame in 30:
		youth._process(STEP)
	_check(youth.clip == "idle", "the youth stands again (%s)" % youth.clip)
	# Carrying the pitcher: no break; the stance is the one the grip is made for.
	youth.set_jug_carry(true)
	var carried := _stand(youth, 40.0)
	_check(not ("confused_scratch" in carried) and not ("idle_2" in carried), "no scratch or stretch while the pitcher is carried (%s)" % [carried])
	youth.set_jug_carry(false)

	# A story figure on Meshy's own rig.
	var severus := Person.new()
	root.add_child(severus)
	_check(severus.configure_named_adult("severus", 55), "Severus stands as his own Meshy figure")
	_quiet(severus)
	severus.drive(0.0)
	var story := _stand(severus, 90.0)
	print("SEVERUS_SHOWN ", story)
	_check("confused_scratch" in story, "standing Severus scratches his head")
	_check("short_breathe_and_look_around" in story, "standing Severus breathes and looks about")
	var listed := true
	for name: String in story:
		if name not in Person.IDLE_BREAKS:
			listed = false
	_check(listed, "Severus shows only his own Meshy stances and the listed Meshy breaks")
	_check(not ("idle_2" in story), "Severus leaves out the stretch: his mantle would open like a wing")
	print("IDLE_BREAKS_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("IDLE_BREAKS_PASS" if failures.is_empty() else "IDLE_BREAKS_FAIL")
	quit(0 if failures.is_empty() else 1)
