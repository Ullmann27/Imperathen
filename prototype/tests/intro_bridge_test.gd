extends SceneTree
## The original silent bridge now holds real camp scenery; a seen or
## skipped title must not be replayed as a generic historical cast.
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


## case: "seen" (title to halt), "skipped" (title tapped away), "none" (menu/savegame start).
func _bridge(reduce_motion: bool, case: String) -> void:
	var mode := case + (" + reduced motion" if reduce_motion else "")
	# Simulate the cached title status without creating any title actors.
	Intro.halt_seen = case == "seen"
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
	_check(stage != null and stage.visible and stage._standards.size() == 3, "The bridge shows the existing camp field signs (" + mode + ")")
	_check(preload("res://scripts/cinematic/i00_legion.gd").stage_cast_admitted(stage) and not stage.has_node("LegionBlocks"), "Only the admitted Meshy legion, no shown or hidden replacement ranks (" + mode + ")")
	_check(not director.intro_bridge_from_title and director.find_child("TitleHaltFrame", true, false) == null, "A cached title cannot replay a generic cast (" + mode + ")")
	var first := director.camera.global_transform
	var first_fov := director.camera.fov
	var field_sign: Node3D = stage._standards[1]
	_check(director.camera.is_position_in_frustum(field_sign.to_global(Vector3(0, 2.0, 0))), "Centre field sign actually lies in the camera frustum (" + mode + ")")
	for tick: float in [0.0, Director.INTRO_BRIDGE_HOLD, Director.INTRO_BRIDGE_HOLD + Director.INTRO_BRIDGE_DISSOLVE]:
		_check(is_zero_approx(director.sample_intro_bridge(tick)), "No generic title overlay enters the picture (" + mode + ")")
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
	_check(director.begin_intro_bridge(reduce_motion) and not director.intro_bridge_from_title and director.find_child("TitleHaltFrame", true, false) == null, "The title state is used once per bridge (" + mode + ")")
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


func _run() -> void:
	_stand_cell()
	await process_frame
	for reduce_motion: bool in [false, true]:
		for case: String in ["seen", "skipped", "none"]:
			_bridge(reduce_motion, case)
			await process_frame
	var report := {"checks": checks, "failures": failures}
	print("INTRO_BRIDGE_RESULT ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
