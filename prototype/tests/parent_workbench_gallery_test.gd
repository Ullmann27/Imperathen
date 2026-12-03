extends SceneTree
## Run with a disposable XDG_DATA_HOME. The optional fixture is the real private pair.
const BUTTON := "Eltern-Werkstatt"
var checks := 0
var failures := 0
var game: Node
var gallery: Control

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ",label)

func _frames() -> void:
	for frame in 3:
		await process_frame

func _button(container: Node, title: String) -> Button:
	for candidate: Button in container.find_children("*", "Button", true, false):
		if candidate.text == title and candidate.is_visible_in_tree() and not candidate.disabled:
			return candidate
	return null

func _press(container: Node, title: String) -> bool:
	var button := _button(container,title)
	_check(button != null,"reachable button " + title)
	if button == null:
		return false
	button.pressed.emit()
	return true

func _run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(960,600)
	var scene := load("res://main.tscn") as PackedScene
	game = scene.instantiate()
	root.add_child(game)
	await _frames()
	var ui: Node = game.get("ui")
	ui.call("handle_back")
	await _frames()
	var before: Dictionary = game.get("model").data.duplicate(true)
	if not _press(ui,"Extras"):
		_finish()
		return
	await _frames()
	if not _press(ui,"Figuren"):
		_finish()
		return
	await _frames()
	gallery = ui.find_child("FigureGallery",true,false) as Control
	_check(gallery != null and ui.get("_view_state") == "gallery","normal main menu opens original figure gallery")
	if gallery == null:
		_finish()
		return
	var installed := "--installed" in OS.get_cmdline_user_args()
	var launcher := _button(gallery,BUTTON)
	_check((launcher != null) == installed,"optional workbench entry requires both exact source hashes")
	if installed and launcher != null:
		var existing: String = gallery.get("current_id")
		launcher.pressed.emit()
		await _frames()
		var panel := gallery.find_child("ParentModelWorkbench",true,false) as Control
		_check(panel != null and panel.is_visible_in_tree(),"separate panel opens over the original gallery")
		if panel != null:
			_check(panel.get("model_id") == "Julia", "Julia's authentic source is shown first")
			var model: Node3D = panel.get("model")
			_check(model != null and model.find_children("*", "MeshInstance3D",true,false).size() == 1 and model.find_children("*", "Skeleton3D",true,false).is_empty() and model.find_children("*", "AnimationPlayer",true,false).is_empty(),"one unanimated original Julia mesh")
			var original_id: int = model.get_instance_id() if is_instance_valid(model) else 0
			var cam: Camera3D = panel.find_child("WorkbenchOrbitCamera",true,false) as Camera3D
			_check(cam != null and cam.current,"isolated workshop perspective")
			if cam != null:
				var start := cam.position
				var aim := -cam.global_basis.z
				_press(panel,"Nach rechts drehen")
				_check(start.distance_to(cam.position) > 0.1 and aim.angle_to(-cam.global_basis.z) > 0.10,"rotation controls move the real camera, not an image")
				_press(panel,"Nach links drehen")
				_check(cam.position.distance_to(start) < 0.0001,"reverse rotation restores camera")
			_press(panel,"Silvanus")
			await _frames()
			_check(panel.get("model_id") == "Silvanus", "model selection loads Silvanus's separate authentic source")
			var other: Node3D = panel.get("model")
			_check(other != null and other.get_instance_id() != original_id and other.find_children("*", "MeshInstance3D",true,false).size() == 1 and other.find_children("*", "Skeleton3D",true,false).is_empty(),"one unrelated unanimated original Silvanus mesh")
			root.size = Vector2i(470,810)
			await _frames()
			_check(panel.size.y > 240 and panel.get("model_id") == "Silvanus", "portrait layout keeps the model and controls")
			_press(gallery,"Zurück zu Figuren")
			await _frames()
			_check(ui.get("_view_state") == "gallery" and gallery.find_child("ParentModelWorkbench",true,false) == null and gallery.get("current_id") == existing,"workbench back releases model and preserves gallery selection")
	_press(gallery,"Zurück")
	await _frames()
	_press(ui,"Zum Hauptmenü")
	await _frames()
	_check(ui.get("_view_state") == "menu" and game.get("model").data == before and not game.get("session_started"),"normal return to menu does not start or touch campaign")
	_finish()

func _finish() -> void:
	if is_instance_valid(game):
		game.free()
	print("PARENT_WORKBENCH_GALLERY ",checks," checks / ",failures," failures")
	quit(0 if failures == 0 else 1)
