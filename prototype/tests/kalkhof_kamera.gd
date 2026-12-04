extends SceneTree
## Vergleichsaufnahme derselben Spielkamera. Die Wegprüfung läuft separat ohne Positionssetzen.

const Szene := preload("res://scenes/east_road/kalkhof.tscn")
const Vorschau := preload("res://scripts/world/east_road/kalkhof.gd")
var ort: Vorschau

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() != 1 or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Grafikdisplay und ein vorhandener Ausgabeordner erforderlich.")
		quit(2)
		return
	ort = Szene.instantiate() as Vorschau
	root.add_child(ort)
	ort.set_physics_process(false)
	var standort := ort.ABZWEIG + Vector2(4, 25)
	var blick := Vector3(standort.x, ort.Terrain.surface_height(standort) + 0.02, standort.y)
	for i: int in 24:
		ort.terrain.follow(blick, "low")
	var ok := true
	for phase: String in ["morgen", "abend"]:
		if phase == "abend":
			ort.gast.position = ort.haus.global_position + Vector3.UP * 0.25
			ort.rasten()
		ort.gast.position = blick
		ort.gast.look_at(Vector3(ort.haus.global_position.x - 1.0, blick.y, ort.haus.global_position.z))
		ort._hinweis()
		for i: int in 3:
			await RenderingServer.frame_post_draw
		var bild := root.get_texture().get_image()
		var pfad := args[0].path_join(phase + ".jpg")
		if root.get_camera_3d() != ort.augen or bild == null or bild.is_empty() or bild.save_jpg(pfad, 0.88) != OK:
			push_error("Spielkamera nicht lesbar: " + pfad)
			ok = false
		else:
			print("KALKHOF_CAMERA ", JSON.stringify({"datei": phase + ".jpg", "groesse": str(bild.get_size()),
				"weltsekunde": ort.modell.data.calendar.clock.second, "augen": str(ort.augen.global_position),
				"render_objekte": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
				"render_primitiven": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
				"draw_calls": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)}))
	ort.free()
	OS.delay_msec(180)
	for i: int in 3:
		await process_frame
	quit(0 if ok else 1)
