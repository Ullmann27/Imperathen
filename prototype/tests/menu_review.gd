extends SceneTree
## Captures real runtime screenshots of the intro and the main menu.
## Run with a display (e.g. xvfb-run) and isolated user data:
## godot --path prototype --resolution 1280x720 --script res://tests/menu_review.gd -- <out_dir> <prefix> [intro_times...]
## Intro times (seconds) capture frames of the intro before it is skipped.

var _game: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://menu_review"
	var prefix := args[1] if args.size() > 1 else "menu"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	var started := Time.get_ticks_msec()
	for index in range(2, args.size()):
		if args[index]=="--campaign-entry": continue
		var target := float(args[index])
		while (Time.get_ticks_msec() - started) / 1000.0 < target:
			await process_frame
		await RenderingServer.frame_post_draw
		if not _save("%s/%s_intro_%04.1fs.png" % [out_dir, prefix, target]): return
	_game.ui._finish_intro()
	for frame in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	if not _save("%s/%s.png" % [out_dir, prefix]): return
	if "--campaign-entry" in args:
		if OS.get_environment("IMPERATHEN_ISOLATED_TEST")!="1":
			printerr("Campaign entry capture requires an isolated test profile.")
			quit(2)
			return
		_game.ui.action_requested.emit("new_game",{})
		await create_timer(5.0).timeout
		await RenderingServer.frame_post_draw
		if not _save("%s/%s_%s.png" % [out_dir,prefix,_game.screen]): return
		print("CAMPAIGN_ENTRY screen=",_game.screen," session_started=",_game.session_started)
	print("MENU_REVIEW_DONE ", prefix, " ", root.get_visible_rect().size)
	quit()


func _save(path: String) -> bool:
	var image := root.get_texture().get_image()
	if image==null or image.is_empty() or image.save_png(path)!=OK:
		push_error("Menu framebuffer not saved: "+path)
		quit(1)
		return false
	print("MENU_REVIEW_SHOT ", path)
	return true
