extends SceneTree
## Optional visual evidence for the spoken-line reveal: renders the real
## dialogue stage over a neutral backdrop and saves frames mid-reveal and
## complete. Requires a display (e.g. xvfb-run); prints DIALOGUE_REVEAL_CAPTURE.
const Stage = preload("res://scripts/ui/roman_hud/dialogue_stage.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := OS.get_environment("IMPERATHEN_CAPTURE_DIR")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Set IMPERATHEN_CAPTURE_DIR and run with a display.")
		quit(2)
		return
	root.size = Vector2i(1280, 720)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.32, 0.36, 0.30)
	backdrop.size = Vector2(1280, 720)
	root.add_child(backdrop)
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	root.add_child(screen)
	var built: Dictionary = Stage.build(screen, {"name": "FrontierConversation", "kicker": "MENSCHEN DEINES DORFES",
		"speaker": "Julia", "role": "Deine Mutter",
		"text": "Marcus wartet schon am Brunnen. Nimm den Krug, bevor die Sonne über den Hof steigt – und trödle nicht!",
		"choices": [{"caption": "Ich gehe sofort"}, {"caption": "Erst frühstücken"}],
		"close": {"caption": "Gespräch beenden"}, "area": Vector2(1280, 720), "reduce_motion": false})
	var shots := {24: "reveal_0400ms", 60: "reveal_1000ms", 270: "reveal_complete"}
	for frame in range(271):
		await process_frame
		if shots.has(frame):
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.save_png(out.path_join(shots[frame] + ".png"))
			print("DIALOGUE_REVEAL_CAPTURE %s visible=%d/%d" % [shots[frame], (built.line as Label).visible_characters, (built.line as Label).text.length()])
	quit(0)
