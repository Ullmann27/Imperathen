extends SceneTree
# Temporary: reference views of the civil youth for a new Meshy generation (private output).
var _shots: Array = []
var _index := -1
var _wait := 0
var _camera: Camera3D
var _out := ""
var _skeleton: Skeleton3D
var _yaws: Array = [0.0]
var _sturdy := 1.0
var _spread := 0.0
var _views := ["front"]
func _init() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="): _out = argument.trim_prefix("--out=")
		if argument.begins_with("--yaws="):
			_yaws = []
			for value: String in argument.trim_prefix("--yaws=").split(","): _yaws.append(float(value))
		if argument.begins_with("--sturdy="): _sturdy = float(argument.trim_prefix("--sturdy="))
		if argument.begins_with("--spread="): _spread = float(argument.trim_prefix("--spread="))
		if argument.begins_with("--views="): _views = Array(argument.trim_prefix("--views=").split(","))
	var scene: Node3D = (load("res://assets/characters/hero_meshy_italia_civil_0.glb") as PackedScene).instantiate()
	root.add_child(scene)
	for player: AnimationPlayer in scene.find_children("*","AnimationPlayer",true,false): player.stop()
	_skeleton = scene.find_children("*","Skeleton3D",true,false)[0]
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(.86,.86,.86)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(1,1,1)
	environment.environment.ambient_light_energy = 1.0
	environment.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	root.add_child(environment)
	for turn: Vector3 in [Vector3(-25,30,0), Vector3(-25,-150,0)]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = turn
		sun.light_energy = .45
		root.add_child(sun)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 1.72
	root.add_child(_camera)
	_camera.current = true
	var offsets := {"front":Vector3(0,0,4),"back":Vector3(0,0,-4),"left":Vector3(4,0,0),"right":Vector3(-4,0,0),"face":Vector3(0,0,4)}
	for yaw: float in _yaws:
		for view: String in _views:
			_shots.append([view, yaw, offsets[view]])
	process_frame.connect(_step)
func _turn(bone: int, axis: Vector3, degrees: float) -> void:
	var parent := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone)).basis.orthonormalized()
	var world := _skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	var turned := Basis(axis,deg_to_rad(degrees))*world
	_skeleton.set_bone_pose_rotation(bone,(parent.inverse()*turned).get_rotation_quaternion())
func _pose(yaw: float) -> void:
	_skeleton.reset_bone_poses()
	if _sturdy != 1.0:
		var wide := Vector3(_sturdy,1.0,_sturdy)
		for name: String in ["Chest"]:
			_skeleton.set_bone_pose_scale(_skeleton.find_bone(name), wide)
		_skeleton.set_bone_pose_scale(_skeleton.find_bone("Neck"), Vector3(1.0/_sturdy,1.0,1.0/_sturdy))
	if _spread != 0.0:
		_turn(_skeleton.find_bone("Arm_L"),Vector3.BACK,_spread)
		_turn(_skeleton.find_bone("Arm_R"),Vector3.BACK,-_spread)
	if yaw != 0.0:
		_turn(_skeleton.find_bone("Neck"),Vector3.UP,yaw*0.4)
		_turn(_skeleton.find_bone("Head"),Vector3.UP,yaw*0.6)
func _step() -> void:
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			root.get_viewport().get_texture().get_image().save_png("%s/%s_yaw%+03d.png" % [_out,_shots[_index][0],int(_shots[_index][1])])
		return
	_index += 1
	if _index >= _shots.size():
		quit(0)
		return
	var shot: Array = _shots[_index]
	_pose(shot[1])
	var at := Vector3(0,.78,0)
	_camera.size = 1.72
	if shot[0] == "face":
		at = Vector3(0.02,1.40,0)
		_camera.size = .42
	_camera.position = at+shot[2]
	_camera.look_at(at)
	_wait = 3
