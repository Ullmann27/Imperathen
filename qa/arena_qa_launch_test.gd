extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var launcher = load("res://arena_qa.tscn").instantiate()
	root.add_child(launcher)
	await process_frame
	if not is_instance_valid(launcher.start_button) or launcher.start_button.disabled:
		_fail("No enabled QA start button with original arena inputs")
		return
	launcher.start_button.pressed.emit()
	for frame in 20:
		await physics_frame
	var arena = launcher.arena
	if not is_instance_valid(arena) or not is_instance_valid(arena.figure) or not is_instance_valid(arena.camera) or not is_instance_valid(arena.player) or not arena.camera.is_current() or not arena.player.is_on_floor() or launcher.background.visible:
		_fail("QA menu did not enter the real arena with collision and controlled camera")
		return
	arena.leave_requested.emit()
	await process_frame
	if is_instance_valid(launcher.arena) or not launcher.menu.is_visible_in_tree() or FileAccess.file_exists("user://imperathen_campaign.json"):
		_fail("QA return failed or wrote an unrelated campaign save")
		return
	print("ARENA_QA_LAUNCH_PASS")
	quit()

func _fail(message: String) -> void:
	printerr("ARENA_QA_LAUNCH_FAIL ", message)
	quit(1)
