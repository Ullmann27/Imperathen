extends SceneTree
## Opt-in Godot view of the reference assets, not an installed campaign or device run.
const CoreScene := preload("res://scenes/character_core/imperathen_character.tscn")
const Core := preload("res://scripts/character_core/character_core.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Village := preload("res://scripts/world/village_life_world.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const ValdoraHouse := preload("res://scripts/world/village/architecture/valdora_house_family.gd")
const Workshop := preload("res://scripts/story/i04_workshop.gd")
const Face := preload("res://scripts/audio/face_driver.gd")
const SOURCE := "res://tests/republic_reference_assets/"
const Recording := preload("res://tests/republic_reference_voice.gd")
var stage: Node3D
var camera: Camera3D
var output: String
var still_only: bool
var review_time: float = -1.0
var title: Label
var detail: Label
var subtitle: Label
var outputs: Array[String] = []
var errors: Array[String] = []

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or args.is_empty():
		printerr("A graphical isolated viewport and evidence directory are required.")
		quit(2)
		return
	output = args[0]
	still_only = args.has("--stills")
	_run.call_deferred()

func _paint(rgb: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = rgb
	mat.roughness = 0.9
	return mat

func _plate(bounds: Vector3, local: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = bounds
	mesh.mesh = box
	mesh.position = local
	mesh.material_override = mat
	return mesh

func _setup() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	root.msaa_3d = Viewport.MSAA_4X
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("282e30")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("cbd5db")
	environment.environment.ambient_light_energy = 0.51
	stage.add_child(environment)
	var solar := DirectionalLight3D.new()
	solar.rotation_degrees = Vector3(-41.0, 153.0, 0.0)
	solar.light_color = Color("fff1dc")
	solar.light_energy = 0.56
	solar.shadow_enabled = true
	stage.add_child(solar)
	var bounce := OmniLight3D.new()
	bounce.position = Vector3(1.7, 2.8, -2.0)
	bounce.omni_range = 11.0
	bounce.light_energy = 0.46
	stage.add_child(bounce)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(55.0, 0.2, 55.0)
	shape.shape = box
	floor.position.y = -0.1
	floor.add_child(shape)
	floor.add_child(_plate(box.size, Vector3.ZERO, _paint(Color("303637"))))
	stage.add_child(floor)
	camera = Camera3D.new()
	camera.current = true
	camera.far = 150.0
	stage.add_child(camera)
	var ui := CanvasLayer.new()
	root.add_child(ui)
	var plaque := PanelContainer.new()
	plaque.position = Vector2(26.0, 24.0)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.055, 0.076, 0.083, 0.91)
	panel.border_color = Color("b8a47a")
	panel.border_width_left = 3
	panel.content_margin_left = 17.0
	panel.content_margin_right = 21.0
	panel.content_margin_top = 9.0
	panel.content_margin_bottom = 10.0
	plaque.add_theme_stylebox_override("panel", panel)
	ui.add_child(plaque)
	var words := VBoxContainer.new()
	plaque.add_child(words)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 26)
	words.add_child(title)
	detail = Label.new()
	detail.add_theme_font_size_override("font_size", 17)
	detail.modulate = Color("decaa2")
	words.add_child(detail)
	var strip := PanelContainer.new()
	ui.add_child(strip)
	strip.hide()
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_KEEP_SIZE)
	strip.offset_left = 136.0
	strip.offset_right = -136.0
	strip.offset_top = -76.0
	strip.offset_bottom = -18.0
	strip.add_theme_stylebox_override("panel", panel)
	subtitle = Label.new()
	subtitle.add_theme_font_size_override("font_size", 19)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	strip.add_child(subtitle)

func _new_core(identity: String, initial: Vector3) -> Core:
	var actor: Core = CoreScene.instantiate() as Core
	var socket: Node3D = actor.get_node("RigRoot") as Node3D
	socket.get_node("OriginalRig").free()
	var source: PackedScene = load(SOURCE + identity + ".glb") as PackedScene
	var rig: Node3D = source.instantiate() as Node3D
	rig.rotation.y = PI
	rig.name = "OriginalRig"
	socket.add_child(rig)
	actor.position = initial
	stage.add_child(actor)
	if not actor.is_character_ready():
		errors.append(identity + " could not bind CharacterCore")
	return actor

func _caption(heading: String, subline: String) -> void:
	title.text = heading
	detail.text = subline

func _words(text: String) -> void:
	subtitle.text = text
	(subtitle.get_parent() as PanelContainer).visible = not text.is_empty()

func _frame(look_from: Vector3, look_to: Vector3, fov: float) -> void:
	camera.position = look_from
	camera.fov = fov
	camera.look_at(look_to, Vector3.UP)

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(output.path_join(name)) != OK:
		errors.append("No captured framebuffer for " + name)
	else:
		outputs.append(name)

func _ticks(count: int) -> void:
	for frame: int in range(count):
		await process_frame

func _run() -> void:
	var proof := Recording.verified()
	var mesh_hashes := {}
	for identity: String in ["RP58_Legionary", "RP58_Caesar"]:
		var path: String = SOURCE + identity + ".glb"
		if ResourceLoader.exists(path, "PackedScene") and FileAccess.file_exists(path):
			mesh_hashes[identity] = FileAccess.get_sha256(path)
	if proof.is_empty() or mesh_hashes.size() != 2 or "" in mesh_hashes.values():
		printerr("Exact Caesar recording and two imported figure files required for this review")
		quit(2)
		return
	_setup()
	var soldier: Core = _new_core("RP58_Legionary", Vector3.ZERO)
	_caption("01  Legionär · 58 v. Chr.", "Figurenprobe  /  Kettenhemd, ovaler Schild, am Handskelett geführtes Requisit")
	_frame(Vector3(-2.02, 1.27, -3.35), Vector3(0.0, .93, 0), 35.0)
	await _ticks(12)
	await _shot("01-legionaer.png")
	if not still_only:
		soldier.request_motion(Vector3.FORWARD, 1.0)
		for idx: int in range(49):
			var loc := soldier.position
			_frame(loc + Vector3(-2.20, 1.33, -3.62), loc + Vector3(0.0, .93, 0.0), 34.0)
			await process_frame
		soldier.stop_motion()
		await _ticks(17)
		soldier.request_facing(Vector3.LEFT)
		await _ticks(23)
		soldier.request_facing(Vector3.FORWARD)
		await _ticks(21)
	var hand: Vector3 = soldier.get_bone_world_transform(&"Hand_R").origin
	_frame(hand + Vector3(-.84, .17, -.96), hand + Vector3(0,.15,0), 32.0)
	await _ticks(5)
	await _shot("02-griff.png")
	if not still_only:
		await _ticks(24)
	soldier.free()
	var caesar: Core = _new_core("RP58_Caesar", Vector3.ZERO)
	_caption("02  Gaius Julius Caesar", "Eigenständige Interpretation  /  vorhandene Stimme und Gesichtsansteuerung")
	_frame(Vector3(.44, 1.33, -2.95), Vector3(0.0, .89, 0), 37.0)
	await _ticks(9)
	await _shot("03-caesar-ganz.png")
	if not still_only:
		await _ticks(20)
	_frame(Vector3(-.34, 1.56, -1.16), Vector3(0, 1.49, 0), 31.0)
	await _ticks(5)
	await _shot("04-caesar-portraet.png")
	var face := Face.new()
	stage.add_child(face)
	var facial_outputs: Dictionary = face.bind(caesar)
	if not bool(facial_outputs.get("mouth_output_bound", false)):
		errors.append("Caesar jaw not bound to the existing FaceDriver")
	if not still_only:
		_words("Caesar: " + str(proof.line.text))
		var line: AudioStream = proof.stream as AudioStream
		face.set_track(proof.track as Dictionary, func() -> float: return review_time)
		var speaker := AudioStreamPlayer.new()
		speaker.stream = line
		stage.add_child(speaker)
		speaker.play()
		for idx: int in range(ceili(line.get_length()*24.0) + 10):
			review_time = float(idx) / 24.0
			await process_frame
		speaker.free()
	face.free()
	caesar.free()
	_words("")
	await _village_shot()
	var receipt := {"renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(), "engine": Engine.get_version_info().string,
		"resolution": [root.size.x,root.size.y], "outputs": outputs, "errors": errors,
		"stage": "isolated_character_reference", "caesar_facial_outputs": facial_outputs,
		"asset_sha256": mesh_hashes, "caesar_recording": {"line_id": proof.line.line_id,
		"speaker_id": proof.line.speaker_id, "sha256": proof.sha256, "visemes_sha256": proof.visemes_sha256,
		"used_in_film": not still_only}, "android_device_test": false}
	var dest := FileAccess.open(output.path_join("framebuffer-receipt.json"), FileAccess.WRITE)
	if dest == null:
		errors.append("Missing capture receipt")
	else:
		dest.store_string(JSON.stringify(receipt, "  ") + "\n")
		dest.close()
	print("REPUBLIC_FRAMEBUFFER ", JSON.stringify(receipt))
	quit(0 if errors.is_empty() else 1)

func _village_shot() -> void:
	var model := Model.new()
	model.new_game("italia", true, true, false, true)
	var village := Village.new()
	stage.add_child(village)
	village.set_physics_process(false)
	village.sync_state(model.data, "balanced")
	var smith: Node3D = village.get_node("Resident_sextus") as Node3D
	var farmer: Node3D = village.get_node("Resident_vibius") as Node3D
	var smith_figure: Person = smith.get_node("Figure") as Person
	var farmer_figure: Person = farmer.get_node("Figure") as Person
	for actor: Node3D in village.actors.values():
		actor.visible = actor == smith or actor == farmer
	# The two genuine story actors keep their IDs and models. Only this review's local staging changes.
	smith.position = Vector3(-.65,0,0)
	farmer.position = Vector3(.65,0,.02)
	smith.rotation.y = -.53
	farmer.rotation.y = .55
	for candidate: Node in village.get_children():
		if candidate is Node3D and candidate != smith and candidate != farmer:
			(candidate as Node3D).hide()
	for actor: Node3D in [smith,farmer]:
		for leaf: Node in actor.get_children():
			if leaf is Label3D:
				(leaf as Label3D).hide()
	var backdrop: Node3D = ValdoraHouse.instantiate_forge_shell("high")
	if not is_instance_valid(backdrop):
		errors.append("Authored forge shell could not be instantiated")
		return
	backdrop.position = Vector3(0.2,0.0,3.8)
	backdrop.rotation.y = PI
	stage.add_child(backdrop)
	stage.add_child(_plate(Vector3(7.5,.015,8.0),Vector3(0,.012,1),_paint(Color("644f3d"))))
	_caption("03  Valdora · Sextus und Vibius", "Echte Dorfmodelle, inszenierte Begegnungsprobe  /  Dialogpose ohne Ersatzstimmen")
	_frame(Vector3(-.25, 1.31, -3.73),Vector3(0,.92,0),37.0)
	await _ticks(10)
	village.focus("sextus", farmer.global_position)
	_words("Sextus · Textprobe I-04: " + str(Workshop.line("I04_C_LESSON_CRAFT").get("text", "")))
	smith_figure.sample_pose("talk", .30)
	farmer_figure.sample_pose("idle", .35)
	await _shot("05-valdora-dialog.png")
	if not still_only:
		for idx: int in range(62):
			smith_figure.sample_pose("talk", float(idx) / 62.0)
			farmer_figure.sample_pose("idle", float(idx) / 52.0)
			await process_frame
	village.clear_focus()
	_words("")
	_frame(Vector3(-1.75,1.35,-2.36), Vector3(-.56,1.02,.16),38.0)
	smith_figure.sample_pose("work", .30)
	_caption("04  Sextus · Arbeitsbewegung", "Vorhandener Arbeitsclip  /  Hammer-Amboss-Kontakt noch nicht abgenommen")
	await _shot("06-sextus-arbeit.png")
	if not still_only:
		for idx: int in range(39):
			smith_figure.sample_pose("work", float(idx) / 43.0)
			await process_frame
