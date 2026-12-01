extends SceneTree
## Title-to-I-00 bridge (Regie A, 01.12.2026): the 2D legion of the title halts,
## its frame is held, then dissolves (reduced motion: one hard cut) into the
## standing 3D formation of the real I-00 stage, frontal and static. Covers the
## title halt itself, both motion modes and the handoff to the I-00 film clock.

const Director = preload("res://scripts/cinematic/opening_director.gd")
const Intro = preload("res://scripts/ui/imperial_intro.gd")
const Fx = preload("res://scripts/ui/imperial_fx.gd")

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
	Intro.consume_halt_seen()
	frame.show_halt_frame(false)
	_check(Intro.halt_seen, "show_halt_frame marks the halt as seen for the session")
	Intro.consume_halt_seen()
	_check(frame.is_done() and not frame.is_processing() and frame.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The halt frame has no own clock and takes no input")
	_check(not frame._title_clip.visible and not frame._motto.visible and not frame._eagle.visible and frame._near.visible, "The halt frame shows the legion without title, motto or eagle")
	_check(frame.legion_halted() and is_zero_approx(frame._near_standards.clear_to), "The halt frame is the halted legion with its centre standards")
	frame.set_bridge_mix(0.0)
	_check(not frame.visible and is_zero_approx(frame.modulate.a), "Mix zero removes the 2D frame")
	holder.queue_free()


## Plays a real title until its halt (seen) or taps it away before (skipped).
func _title(reduce_motion: bool, to_halt: bool) -> void:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	var intro := Intro.new()
	holder.add_child(intro)
	intro.set_process(false)
	Intro.consume_halt_seen()
	intro.play(true, reduce_motion)
	if to_halt:
		intro.advance(intro.halt_mark() + 0.05)
		_check(Intro.halt_seen and not intro.is_done(), "Title reaching its halt marks the session (" + ("reduced" if reduce_motion else "normal") + ")")
	else:
		intro.advance(0.3)
		intro.skip()
		_check(not Intro.halt_seen, "A title skipped before the halt leaves the session unmarked (" + ("reduced" if reduce_motion else "normal") + ")")
	holder.free()


## case: "seen" (title to halt), "skipped" (title tapped away), "none" (menu/savegame start).
func _bridge(reduce_motion: bool, case: String) -> void:
	var mode := case + (" + reduced motion" if reduce_motion else "")
	if case == "seen":
		_title(reduce_motion, true)
	elif case == "skipped":
		_title(reduce_motion, false)
	else:
		Intro.consume_halt_seen()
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
	_check(not Intro.halt_seen, "Starting the bridge consumes the title state (" + mode + ")")
	_check(director.intro_bridge_active() and director.shot_id == Director.INTRO_BRIDGE_SHOT and not director.is_processing(), "The bridge holds legions_halt on the film owner's clock (" + mode + ")")
	var stage := director._i00_stage as Node3D
	_check(stage != null and stage.visible and stage._formation.size() == 54, "The bridge shows the existing 54-rig formation, no new rigs (" + mode + ")")
	var frame := director._intro_frame as Control
	var seen := case == "seen"
	_check(director.intro_bridge_from_title == seen, "Bridge form follows the title state (" + mode + ")")
	if seen:
		_check(frame != null and frame.visible and is_equal_approx(frame.modulate.a, 1.0) and director._intro_bridge.layer < 35, "Seen title: the halted 2D legion opens the bridge under the subtitle overlay (" + mode + ")")
	else:
		_check(frame == null and is_zero_approx(director.sample_intro_bridge(0.0)), "Unseen title: hard cut straight onto the 3D formation, no 2D frame (" + mode + ")")
	var first := director.camera.global_transform
	var first_fov := director.camera.fov
	var forward := -first.basis.z
	_check(forward.z < -0.95 and absf(forward.x) < 0.05, "The 3D shot looks frontally at the formation like the title frieze (" + mode + ")")
	var front_rank: Node3D = stage._foreground[4]  # centre block, centre file
	var to_camera := (first.origin - front_rank.global_position)
	# Godot forward is -Z; rotation PI turns the ranks towards +Z (commanders, lens).
	var facing := -front_rank.global_transform.basis.z
	_check(facing.normalized().dot(Vector3(to_camera.x, 0.0, to_camera.z).normalized()) > 0.95, "The standing ranks face the bridge camera (" + mode + ")")
	var hold := Director.INTRO_BRIDGE_HOLD
	var mid := hold + Director.INTRO_BRIDGE_DISSOLVE * 0.5
	if seen:
		_check(is_equal_approx(director.sample_intro_bridge(hold * 0.5), 1.0), "The 2D halt is held first (" + mode + ")")
		var mix_mid := director.sample_intro_bridge(mid)
		if reduce_motion:
			_check(is_zero_approx(mix_mid) and is_zero_approx(Director.intro_bridge_mix(hold + 0.001, true)), "Seen + reduced motion: one hard cut, no dissolve")
		else:
			_check(mix_mid > 0.2 and mix_mid < 0.8, "Seen: the 2D frame dissolves into the 3D formation")
	else:
		_check(is_zero_approx(director.sample_intro_bridge(hold * 0.5)) and is_zero_approx(director.sample_intro_bridge(mid)), "Unseen: no hold and no dissolve (" + mode + ")")
	_check(is_zero_approx(director.sample_intro_bridge(hold + Director.INTRO_BRIDGE_DISSOLVE + 0.01)), "After the dissolve mark only the 3D formation remains (" + mode + ")")
	var late := director.sample_intro_bridge(Director.INTRO_BRIDGE_SECONDS - 0.01)
	_check(is_zero_approx(late) and director.camera.global_transform.is_equal_approx(first) and is_equal_approx(director.camera.fov, first_fov), "No camera travel during the 4.6 s (" + mode + ")")
	_check(is_equal_approx(Director.INTRO_BRIDGE_SECONDS, 4.6) and Director.INTRO_BRIDGE_SECONDS - Director.INTRO_BRIDGE_HOLD >= 3.999, "Same 4.6 s bridge; the 3D spatial entry lasts 4-7 s (Band 1 I-00 SHOT 01)")
	_check(is_equal_approx(float(stage._legion_clock), Director.INTRO_BRIDGE_SECONDS - 0.01), "The stage breathes and rains on the bridge clock (" + mode + ")")
	director.end_intro_bridge()
	_check(not director.intro_bridge_active() and not director.intro_bridge_from_title, "The bridge layer is released (" + mode + ")")
	director.begin_beat("")
	_check(is_equal_approx(director._i00_beat_origin, Director.INTRO_BRIDGE_SECONDS - 0.01), "The first I-00 beat continues the stage clock from the bridge (" + mode + ")")
	_check(director.play("aquileia_detail", 7.0, reduce_motion, 0.0), "I-00 starts its first shot after the bridge (" + mode + ")")
	# A later bridge in the same session without a new title is a hard cut.
	_check(director.begin_intro_bridge(reduce_motion) and not director.intro_bridge_from_title and director._intro_frame == null, "The title state is used once per bridge (" + mode + ")")
	director.finish()
	_check(not director.intro_bridge_active() and gameplay.current, "Finish removes an open bridge and returns the gameplay camera (" + mode + ")")
	world.queue_free()


func _atlas(width: int) -> Texture2D:
	var image := Image.create(width, 864, false, Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(image)


## B's stand column: with >= 13 cells (2496 px) halted figures end on cell 12,
## otherwise they keep closed cell 3 or 10. Generated test atlases, no asset copy.
func _stand_cell() -> void:
	for width: int in [2496, 2304]:
		var label := " (atlas %d px)" % width
		var column := Fx.LegionColumn.new()
		root.add_child(column)
		column.configure(1280.0, 220.0, 24, 19)
		column.set_atlas(_atlas(width))
		var wide := width >= 2496
		_check(column.has_stand_cell() == wide and column.stand_cell() == (12 if wide else 3), "Stand cell detection" + label)
		column.set_clock(3.7)
		var marching: Array[int] = []
		for index in column.figure_count():
			marching.append(int(column.figure(index).frame))
		_check(marching.max() < Fx.ATLAS_FRAMES, "Marching uses only the 12-cell cycle" + label)
		column.set_halt(0.0)
		var run_out := true
		for index in column.figure_count():
			var frame := int(column.figure(index).frame)
			var was_closed := marching[index] in Fx.CLOSED_CELLS
			run_out = run_out and (frame == (12 if wide and was_closed else marching[index]))
		_check(run_out, "At the halt mark open strides keep their cell, closed ones stand at once" + label)
		column.set_halt(0.4)
		var monotonic := true
		for index in column.figure_count():
			var frame := int(column.figure(index).frame)
			monotonic = monotonic and (frame == (12 if wide else -1) or frame < Fx.ATLAS_FRAMES)
		_check(monotonic, "Figures run out through march cells" + label)
		column.set_halt(3.0)
		var settled := true
		for index in column.figure_count():
			var frame := int(column.figure(index).frame)
			settled = settled and (frame == 12 if wide else frame in Fx.CLOSED_CELLS)
		_check(settled, ("Every halted figure stands on cell 12" if wide else "Without the stand column every halted figure stops on cell 3 or 10") + label)
		var held := []
		for index in column.figure_count():
			held.append(int(column.figure(index).frame))
		column.set_halt(5.0)
		var still := true
		for index in column.figure_count():
			still = still and int(column.figure(index).frame) == held[index]
		_check(still, "A settled figure keeps its cell" + label)
		column.set_halt(-1.0, true)
		var standing := true
		for index in column.figure_count():
			standing = standing and int(column.figure(index).frame) == (12 if wide else 3)
		_check(standing, "Reduced motion: the legion stands on cell " + ("12" if wide else "3") + " from the start" + label)
		column.free()
	_check(is_zero_approx(Fx.LegionColumn.closed_distance(3.5 / 12.0)) and is_equal_approx(Fx.LegionColumn.closed_distance(4.0 / 12.0), 6.0 / 12.0) and is_equal_approx(Fx.LegionColumn.closed_distance(11.0 / 12.0), 4.0 / 12.0), "Run-out distance to the next closed cell 3 or 10")
	# Real title: with the current asset the halted figures end on 3/10 (or 12 once B's column is in).
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	var intro := Intro.new()
	holder.add_child(intro)
	intro.set_process(false)
	intro.play(true, false)
	intro.advance(Intro.FULL_DURATION - 0.05)
	var real_ok := true
	for index in intro._near.figure_count():
		var frame := int(intro._near.figure(index).frame)
		real_ok = real_ok and (frame == 12 if intro._near.has_stand_cell() else frame in Fx.CLOSED_CELLS)
	_check(real_ok, "The full title ends with every figure standing (stand column present: %s)" % str(intro._near.has_stand_cell()))
	intro.queue_free()
	var calm := Intro.new()
	holder.add_child(calm)
	calm.set_process(false)
	calm.play(true, true)
	calm.advance(0.1)
	var calm_ok := true
	for index in calm._near.figure_count():
		calm_ok = calm_ok and int(calm._near.figure(index).frame) == calm._near.stand_cell()
	_check(calm_ok, "Reduced-motion title card: legion stands on its stand cell from the start")
	holder.free()
	Intro.consume_halt_seen()


func _run() -> void:
	_stand_cell()
	await process_frame
	_intro_halt()
	await process_frame
	for reduce_motion: bool in [false, true]:
		for case: String in ["seen", "skipped", "none"]:
			_bridge(reduce_motion, case)
			await process_frame
	var report := {"checks": checks, "failures": failures}
	print("INTRO_BRIDGE_RESULT ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
