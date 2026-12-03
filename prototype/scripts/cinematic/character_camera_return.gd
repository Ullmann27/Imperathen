extends RefCounted
## The world and its player keep running. Only the lens moves from the last
## live story frame round the actor into the actual collision-tested play view.
const Obstruction := preload("res://scripts/world/camera_obstruction.gd")
const SECONDS := .86
var _normal: Transform3D
var _normal_fov: float
var _displayed: Vector3
var _target: Camera3D
var _player: CharacterBody3D
var _initial: Transform3D
var _initial_fov := 54.0
var _time := 0.0
var _offset := Vector3.ZERO
var _obstruction := Obstruction.new()

func start(target: Camera3D, player: CharacterBody3D, pose: Transform3D, angle: float) -> void:
	_target = target
	_player = player
	_initial = pose
	_initial_fov = angle
	_normal = target.global_transform
	_normal_fov = target.fov
	_target.global_transform = pose
	_target.fov = angle
	_displayed = pose.origin
	_offset = pose.origin-player.global_position

func restore_target() -> void:
	_target.global_transform = _normal
	_target.fov = _normal_fov

func sample(delta: float) -> bool:
	_normal = _target.global_transform
	_normal_fov = _target.fov
	if not _target.current or not is_instance_valid(_player):
		return true
	_time = minf(SECONDS,_time+delta)
	if _time >= SECONDS:
		return true
	var t := smoothstep(0.0,SECONDS,_time)
	var end_offset := _target.global_position-_player.global_position
	var a := Vector2(_offset.x,_offset.z)
	var b := Vector2(end_offset.x,end_offset.z)
	var angle := lerp_angle(a.angle(),b.angle(),t)
	var radius := lerpf(a.length(),b.length(),t)
	var xz := Vector2.from_angle(angle)*radius
	var wanted := _player.global_position+Vector3(xz.x,lerpf(_offset.y,end_offset.y,t),xz.y)
	var safe := _obstruction.place(_target.get_world_3d().direct_space_state,_displayed,wanted,_displayed,1.0,[_player.get_rid()])
	if safe.is_finite():
		_displayed = safe
	_target.global_position = _displayed
	var eye := _player.global_position+Vector3.UP*minf(1.3,maxf(.85,_offset.y-.13))
	var target_q := _target.global_basis.get_rotation_quaternion()
	var desired_q := _initial.basis.get_rotation_quaternion().slerp(target_q,t)
	if eye.distance_to(_displayed)>.2:
		var tracking_q := Basis.looking_at(eye-_displayed,Vector3.UP).get_rotation_quaternion()
		desired_q = desired_q.slerp(tracking_q,sin(t*PI)*.82)
	_target.global_basis = Basis(desired_q)
	_target.fov = lerpf(_initial_fov,_normal_fov,t)
	return false
