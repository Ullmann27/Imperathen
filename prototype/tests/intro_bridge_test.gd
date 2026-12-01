extends SceneTree
## Title-to-I-00 bridge (Regie A, 01.12.2026): the 2D legion of the title halts,
## its frame is held, then dissolves (reduced motion: one hard cut) into the
## standing 3D formation of the real I-00 stage, frontal and static. Covers the
## title halt itself, both motion modes and the handoff to the I-00 film clock.

const Director = preload("res://scripts/cinematic/opening_director.gd")
const Intro = preload("res://scripts/ui/imperial_intro.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: " + label)


func _intro_halt() -> void:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	var intro := Intro.new()
	holder.add_child(intro)
	intro.size = Vector2(1280, 720)
	intro.set_process(false)
	intro.play(true, false)
	intro.advance(Intro.HALT_START - 1.0)
	var marching := intro._near.clock
	intro.advance(0.5)
	_check(intro._near.clock > marching + 0.4, "Before the halt the title legion marches on the scene clock")
	_check(not intro.legion_halted(), "The legion is not yet halted mid-title")
	intro.advance(Intro.HALT_END - intro.elapsed + 0.05)
	var halted := intro._near.clock
	_check(intro.legion_halted() and not intro.is_done(), "The full title ends on a halted legion before its fade")
	intro.advance(0.4)
	_check(is_equal_approx(intro._near.clock, halted), "After the halt the ranks stand still")
	_check(is_equal_approx(intro.march_clock(Intro.HALT_START), Intro.HALT_START) and absf(intro.march_clock(Intro.HALT_END - 0.001) - intro.march_clock(Intro.HALT_END)) < 0.01, "The halt decelerates without a jump at either mark")
	intro.queue_free()
	var calm := Intro.new()
	holder.add_child(calm)
	calm.size = Vector2(1280, 720)
	calm.set_process(false)
	calm.play(true, true)
	var start := calm._near.clock
	calm.advance(1.5)
	_check(not calm.full and is_equal_approx(calm._near.clock, start), "Reduced motion: the short title card shows a standing legion")
	calm.queue_free()
	var frame := Intro.new()
	holder.add_child(frame)
	frame.size = Vector2(1280, 720)
	frame.show_halt_frame(false)
	_check(frame.is_done() and not frame.is_processing() and frame.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The halt frame has no own clock and takes no input")
	_check(not frame._title_clip.visible and not frame._motto.visible and not frame._eagle.visible and frame._near.visible, "The halt frame shows the legion without title, motto or eagle")
	_check(frame.legion_halted() and is_zero_approx(frame._near_standards.clear_to), "The halt frame is the halted legion with its centre standards")
	frame.set_bridge_mix(0.0)
	_check(not frame.visible and is_zero_approx(frame.modulate.a), "Mix zero removes the 2D frame")
	holder.queue_free()


func _bridge(reduce_motion: bool) -> void:
	var mode := "reduced motion" if reduce_motion else "normal"
	var world := Node3D.new()
	root.add_child(world)
	var gameplay := Camera3D.new()
	gameplay.name = "WorldCamera"
	gameplay.position = Vector3(2.0, 3.0, 11.0)
	world.add_child(gameplay)
	gameplay.make_current()
	var director := Director.new()
	world.add_child(director)
	_check(director.setup(world), "Director binds the gameplay camera (" + mode + ")")
	_check(director.begin_intro_bridge(reduce_motion), "The bridge starts on the I-00 stage (" + mode + ")")
	_check(director.intro_bridge_active() and director.shot_id == Director.INTRO_BRIDGE_SHOT and not director.is_processing(), "The bridge is driven by the film owner's clock (" + mode + ")")
	var stage := director._i00_stage as Node3D
	_check(stage != null and stage.visible and stage._formation.size() == 54, "The bridge shows the existing 54-rig formation, no new rigs (" + mode + ")")
	var frame := director._intro_frame as Control
	_check(frame != null and frame.visible and is_equal_approx(frame.modulate.a, 1.0) and director._intro_bridge.layer < 35, "The halted 2D legion opens the bridge under the subtitle overlay (" + mode + ")")
	var first := director.camera.global_transform
	var first_fov := director.camera.fov
	# Frontal: the camera looks down -Z of the stage onto ranks that face +Z (rotation PI).
	var forward := -first.basis.z
	_check(forward.z < -0.95 and absf(forward.x) < 0.05, "The 3D shot looks frontally at the formation like the title frieze (" + mode + ")")
	var front_rank: Node3D = stage._foreground[4]  # centre block, centre file
	var to_camera := (first.origin - front_rank.global_position)
	# Godot forward is -Z; rotation PI turns the ranks towards +Z (commanders, lens).
	var facing := -front_rank.global_transform.basis.z
	_check(facing.normalized().dot(Vector3(to_camera.x, 0.0, to_camera.z).normalized()) > 0.95, "The standing ranks face the bridge camera (" + mode + ")")
	var hold := Director.INTRO_BRIDGE_HOLD
	var mid := hold + Director.INTRO_BRIDGE_DISSOLVE * 0.5
	_check(is_equal_approx(director.sample_intro_bridge(hold * 0.5), 1.0), "The 2D halt is held first (" + mode + ")")
	var mix_mid := director.sample_intro_bridge(mid)
	if reduce_motion:
		_check(is_zero_approx(mix_mid) and is_zero_approx(Director.intro_bridge_mix(hold + 0.001, true)), "Reduced motion: one hard cut, no dissolve")
	else:
		_check(mix_mid > 0.2 and mix_mid < 0.8, "Normal: the 2D frame dissolves into the 3D formation")
	_check(is_zero_approx(director.sample_intro_bridge(hold + Director.INTRO_BRIDGE_DISSOLVE + 0.01)), "After the dissolve only the 3D formation remains (" + mode + ")")
	var late := director.sample_intro_bridge(Director.INTRO_BRIDGE_SECONDS - 0.01)
	_check(is_zero_approx(late) and director.camera.global_transform.is_equal_approx(first) and is_equal_approx(director.camera.fov, first_fov), "No camera travel during the bridge (" + mode + ")")
	_check(Director.INTRO_BRIDGE_SECONDS - Director.INTRO_BRIDGE_HOLD >= 3.999 and Director.INTRO_BRIDGE_SECONDS - Director.INTRO_BRIDGE_HOLD <= 7.0, "The 3D spatial entry lasts 4-7 s without dialogue (Band 1 I-00 SHOT 01)")
	_check(is_equal_approx(float(stage._legion_clock), Director.INTRO_BRIDGE_SECONDS - 0.01), "The stage breathes and rains on the bridge clock (" + mode + ")")
	director.end_intro_bridge()
	_check(not director.intro_bridge_active(), "The bridge layer is released (" + mode + ")")
	director.begin_beat("")
	_check(is_equal_approx(director._i00_beat_origin, Director.INTRO_BRIDGE_SECONDS - 0.01), "The first I-00 beat continues the stage clock from the bridge (" + mode + ")")
	_check(director.play("aquileia_detail", 7.0, reduce_motion, 0.0), "I-00 starts its first shot after the bridge (" + mode + ")")
	director.begin_intro_bridge(reduce_motion)
	director.finish()
	_check(not director.intro_bridge_active() and gameplay.current, "Finish removes an open bridge and returns the gameplay camera (" + mode + ")")
	world.queue_free()


func _run() -> void:
	_intro_halt()
	await process_frame
	_bridge(false)
	await process_frame
	_bridge(true)
	await process_frame
	var report := {"checks": checks, "failures": failures}
	print("INTRO_BRIDGE_RESULT ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
