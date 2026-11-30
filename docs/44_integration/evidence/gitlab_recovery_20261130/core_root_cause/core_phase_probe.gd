extends SceneTree
const Sources = preload("res://tests/motion_core_sources.gd")
var rows: Array = []
var actor: CharacterCore
var rig: Skeleton3D
func _initialize() -> void:
	_run.call_deferred()
func _step() -> void:
	await physics_frame
	if not actor.advance_external_tick(1.0/60.0):
		quit(2)
		return
	await rig.skeleton_updated
func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	Sources.add_floor(stage)
	actor = Sources.instantiate("assets/meshy/characters/unit_legacy_mail_soldier_0.glb")
	if actor == null:
		quit(2)
		return
	actor.position.y=.05
	stage.add_child(actor)
	actor.set_physics_process(false)
	rig=actor.get_character_skeleton()
	var tree := actor.get_animation_tree()
	var properties: Array[String] = []
	for prop: Dictionary in tree.get_property_list():
		if String(prop.name).ends_with("current_position") or String(prop.name).ends_with("current_length"):
			properties.append(String(prop.name))
	for frame in 90:
		await _step()
	var playback := tree.get("parameters/Base/playback") as AnimationNodeStateMachinePlayback
	for action: String in ["idle","march","run","talk"]:
		if not Sources.command(actor,action):
			quit(2)
			return
		for frame in 180:
			await _step()
			var row := {"action":action,"frame":frame,"base_position":playback.get_current_play_position(),"base_length":playback.get_current_length()}
			for key: String in ["parameters/UpperClip/current_position","parameters/UpperClip/current_length"]:
				if key in properties: row[key]=tree.get(key)
			rows.append(row)
	await process_frame
	stage.free()
	var out := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"properties":properties,"rows":rows},"  "))
	out.close()
	print("CORE_PHASE_PROBE_RECORDED ",rows.size())
	quit(0)
