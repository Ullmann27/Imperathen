extends SceneTree
# Temporary: close-ups of a bare character model in the real renderer.
var _shots: Array = []
var _index := -1
var _wait := 0
var _camera: Camera3D
var _out := ""
var _skeleton: Skeleton3D
func _init() -> void:
	var path := "res://assets/characters/hero_meshy_italia_civil_0.glb"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--model="): path = argument.trim_prefix("--model=")
		if argument.begins_with("--out="): _out = argument.trim_prefix("--out=")
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	for player: AnimationPlayer in scene.find_children("*","AnimationPlayer",true,false): player.stop()
	_skeleton = scene.find_children("*","Skeleton3D",true,false)[0]
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(.45,.55,.7)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(.8,.8,.8)
	environment.environment.ambient_light_energy = .7
	root.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40,35,0)
	root.add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = 30
	root.add_child(_camera)
	_camera.current = true
	# [name, look-at, camera offset, pose]
	_shots = [
		["rest_front",Vector3(0,.95,0),Vector3(0,.1,3.2),"rest"],
		["rest_back",Vector3(0,.95,0),Vector3(0,.1,-3.2),"rest"],
		["armR_out",Vector3(-.22,.95,.03),Vector3(-1.1,.1,.5),"rest"],
		["armR_front",Vector3(-.22,.95,.03),Vector3(-.1,.1,1.2),"rest"],
		["armR_back",Vector3(-.22,.95,.03),Vector3(-.3,.1,-1.2),"rest"],
		["armL_out",Vector3(.22,.95,.03),Vector3(1.1,.1,.5),"rest"],
		["armL_front",Vector3(.22,.95,.03),Vector3(.1,.1,1.2),"rest"],
		["handR_out",Vector3(-.25,.70,.04),Vector3(-.5,.05,.15),"rest"],
		["handR_in",Vector3(-.25,.70,.04),Vector3(.5,.05,.15),"rest"],
		["handR_front",Vector3(-.25,.70,.04),Vector3(0,.05,.5),"rest"],
		["handL_out",Vector3(.25,.70,.04),Vector3(.5,.05,.15),"rest"],
		["handL_in",Vector3(.25,.70,.04),Vector3(-.5,.05,.15),"rest"],
		["bent_front",Vector3(0,1.0,.15),Vector3(0,.15,2.0),"bent"],
		["bent_R",Vector3(-.2,1.0,.2),Vector3(-1.2,.2,.6),"bent"],
		["bent_L",Vector3(.2,1.0,.2),Vector3(1.2,.2,.6),"bent"],
		["bent_Rup",Vector3(-.2,1.0,.2),Vector3(-.5,.9,.9),"bent"],
		["legs_front",Vector3(0,.3,0),Vector3(0,.1,1.6),"rest"],
		["legs_side",Vector3(0,.3,0),Vector3(1.6,.1,.2),"rest"],
	]
	process_frame.connect(_step)
func _pose(kind: String) -> void:
	_skeleton.reset_bone_poses()
	if kind != "bent": return
	for side: String in ["L","R"]:
		var sign := 1.0 if side == "L" else -1.0
		var arm := _skeleton.find_bone("Arm_"+side)
		var fore := _skeleton.find_bone("Forearm_"+side)
		var hand := _skeleton.find_bone("Hand_"+side)
		_turn(arm,Vector3.RIGHT,-55.0)
		_turn(fore,Vector3.RIGHT,-70.0)
		_turn(hand,Vector3.UP,60.0*sign)
func _turn(bone: int, axis: Vector3, degrees: float) -> void:
	# rotate about a model-space axis
	var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone)).basis
	var world := _skeleton.get_bone_global_pose(bone).basis
	var turned := Basis(axis,deg_to_rad(degrees))*world
	_skeleton.set_bone_pose_rotation(bone,(parent.inverse()*turned).get_rotation_quaternion())
func _step() -> void:
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			root.get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [_out,_index,_shots[_index][0]])
		return
	_index += 1
	if _index >= _shots.size():
		quit(0)
		return
	var shot: Array = _shots[_index]
	_pose(shot[3])
	_camera.position = shot[1]+shot[2]
	_camera.look_at(shot[1])
	_wait = 3
