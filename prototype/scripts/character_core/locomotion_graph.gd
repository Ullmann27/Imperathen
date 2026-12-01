extends RefCounted
## Per-instance AnimationTree graph over the original imported animation library.
## X = signed turn, Y = actual ground speed (m/s). No gameplay state in the graph.
var _tree: AnimationTree
var _player: AnimationPlayer
var _playback: AnimationNodeStateMachinePlayback
const UPPER_STATES: Array[StringName] = [&"ClipA",&"ClipB"]
const UPPER_FADE_SECONDS: float = 0.14
const CALIBRATED_MILITARY_FAMILIES: Array[String] = ["unit_legacy_gladiator",
	"unit_legacy_mail_soldier","unit_legacy_roman_legionary_segmentata"]
var _upper_nodes: Array[AnimationNodeAnimation] = []
var _upper_playback: AnimationNodeStateMachinePlayback
var _upper_active_clip: StringName = &"idle"
var _upper_requested_clip: StringName = &""
var _upper_pending_clip: StringName = &""
var _upper_restart_pending: bool = false
var _filter: AnimationNodeBlend2
var _upper_tracks: Array[NodePath] = []
var _upper_weight: float = 0.0
var _last_state: StringName = &"Locomotion"
var _sprint_speed: float = 5.4
var blend_position: Vector2 = Vector2.ZERO

## Start/stop, braking and turn-in-place are presentation phases observed from
## the completed body motion. They never feed velocity, position or root motion
## back to the single CharacterBody solver; they only shape the existing
## authored blend space and a bounded additive spine lean/twist.
enum Phase { IDLE, START, MOVE, BRAKE, TURN_IN_PLACE, AIRBORNE }
const PHASE_NAMES: Array[String] = ["idle","start","move","brake","turn_in_place","airborne"]
## Same 0.10 m/s rest split as CharacterCore's IDLE/WALK classification.
const MOVING_SPEED: float = 0.10
## Normalised turn (yaw rate / turn speed); 0.22 rad/s at the default 5 rad/s.
const DEFAULT_TURN_THRESHOLD: float = 0.044
## Smoothed ground acceleration (m/s^2) hysteresis for Anlauf and Bremsen.
const START_ENTER: float = 0.8
const START_EXIT: float = 0.3
const BRAKE_ENTER: float = 1.0
const BRAKE_EXIT: float = 0.4
const ACCEL_SMOOTHING: float = 10.0
const LEAN_PER_ACCEL: float = 0.0125
const MAX_START_LEAN: float = deg_to_rad(5.0)
const MAX_BRAKE_LEAN: float = deg_to_rad(7.0)
const MAX_TURN_TWIST: float = deg_to_rad(8.0)
## Blend responses: transitional phases follow the measured travel more
## closely so the authored cycle cadence matches the body at step-off/stop.
const SPEED_RESPONSE: Dictionary = {Phase.IDLE:12.0,Phase.START:20.0,Phase.MOVE:12.0,
	Phase.BRAKE:20.0,Phase.TURN_IN_PLACE:12.0,Phase.AIRBORNE:12.0}
var phase: int = Phase.IDLE
var ground_acceleration: float = 0.0
var body_lean_rad: float = 0.0
var body_twist_rad: float = 0.0
var _previous_speed: float = 0.0
var _has_previous_speed: bool = false

func configure(tree: AnimationTree, player: AnimationPlayer, skeleton: Skeleton3D,
		spine: int, walk: float, run: float, sprint: float) -> bool:
	if not is_instance_valid(tree) or not is_instance_valid(player) or not is_instance_valid(skeleton):
		return false
	for clip: StringName in [&"idle",&"march",&"run"]:
		if not player.has_animation(clip):
			return false
	if not (walk > 0.0 and run > walk and sprint > run):
		return false
	_tree = tree
	_player = player
	_sprint_speed = sprint
	var anim_root: Node = player.get_node_or_null(player.root_node)
	if anim_root == null:
		return false
	player.stop()
	tree.active = false
	tree.anim_player = tree.get_path_to(player)
	tree.root_node = tree.get_path_to(anim_root)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var space: AnimationNodeBlendSpace2D = AnimationNodeBlendSpace2D.new()
	space.min_space = Vector2(-1.0,0.0)
	space.max_space = Vector2(1.0,sprint)
	space.x_label = "Turn"
	space.y_label = "Ground speed m/s"
	var march_rate: float = 1.0
	var run_rate: float = 1.0
	if _has_authored_gait_profile(player):
		space.sync_mode = AnimationNodeBlendSpace2D.SYNC_MODE_CYCLIC_MUTABLE
		# These original sources share the documented .56/.40 stance windows.
		# Read their actual imported curves once; never change the player's
		# clock, bone poses, body speeds or the contact classifier to calibrate.
		var march_speed: float = _authored_stance_speed(skeleton,&"march",0.56)
		var running_speed: float = _authored_stance_speed(skeleton,&"run",0.40)
		if march_speed <= 0.0 or running_speed <= 0.0:
			push_warning("CharacterCore: original military gait calibration failed")
			return false
		march_rate = walk/march_speed
		run_rate = run/running_speed
	# Stationary left/right use the real idle pose plus alternating procedural
	# IK steps. Moving curves blend the same authored march/run family.
	# Sprint is the original run retimed, not a purported new mocap take.
	for turn: float in [-1.0,0.0,1.0]:
		space.add_blend_point(_clip(&"idle",1.0,true),Vector2(turn,0.0))
		space.add_blend_point(_clip(&"march",march_rate,true),Vector2(turn,walk))
		space.add_blend_point(_clip(&"run",run_rate,true),Vector2(turn,run))
		space.add_blend_point(_clip(&"run",run_rate*sprint/run,true),Vector2(turn,sprint))
	var machine: AnimationNodeStateMachine = AnimationNodeStateMachine.new()
	machine.add_node(&"Locomotion",space,Vector2(120,100))
	machine.add_node(&"Airborne",_clip(&"idle",1.0,true),Vector2(350,100))
	var leave: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
	leave.xfade_time = 0.12
	var land: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
	land.xfade_time = 0.16
	machine.add_transition(&"Locomotion",&"Airborne",leave)
	machine.add_transition(&"Airborne",&"Locomotion",land)
	var graph: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	var upper: AnimationNodeStateMachine = AnimationNodeStateMachine.new()
	_upper_nodes.clear()
	for index: int in range(UPPER_STATES.size()):
		var node: AnimationNodeAnimation = _clip(&"idle",1.0,true)
		_upper_nodes.append(node)
		upper.add_node(UPPER_STATES[index],node,Vector2(100+220*index,100))
	for index: int in range(UPPER_STATES.size()):
		var transition: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
		transition.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
		transition.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_ENABLED
		transition.reset = true
		transition.xfade_time = UPPER_FADE_SECONDS
		upper.add_transition(UPPER_STATES[index],UPPER_STATES[1-index],transition)
	_upper_active_clip = &"idle"
	_upper_requested_clip = &""
	_upper_pending_clip = &""
	_upper_restart_pending = false
	_upper_weight = 0.0
	_filter = AnimationNodeBlend2.new()
	_filter.filter_enabled = true
	_upper_tracks.clear()
	# Derive masks from actual track paths, not guessed Skeleton3D names.
	for name: StringName in player.get_animation_list():
		var anim: Animation = player.get_animation(name)
		for index: int in range(anim.get_track_count()):
			var path: NodePath = anim.track_get_path(index)
			if path.get_subname_count() != 1:
				continue
			var track_node: Node = anim_root.get_node_or_null(NodePath(String(path.get_concatenated_names())))
			if track_node != skeleton:
				continue
			var bone: int = skeleton.find_bone(String(path.get_subname(0)))
			if bone < 0:
				continue
			var cursor: int = bone
			while cursor >= 0 and cursor != spine:
				cursor = skeleton.get_bone_parent(cursor)
			if cursor == spine and not _upper_tracks.has(path):
				_upper_tracks.append(path)
				_filter.set_filter_path(path,true)
	if _upper_tracks.is_empty():
		return false
	graph.add_node(&"Base",machine,Vector2(20,80))
	graph.add_node(&"UpperClip",upper,Vector2(20,240))
	graph.add_node(&"UpperBody",_filter,Vector2(300,100))
	graph.connect_node(&"UpperBody",0,&"Base")
	graph.connect_node(&"UpperBody",1,&"UpperClip")
	graph.connect_node(&"output",0,&"UpperBody")
	tree.tree_root = graph
	tree.set("parameters/UpperBody/blend_amount",0.0)
	tree.set("parameters/Base/Locomotion/blend_position",Vector2.ZERO)
	tree.active = true
	_playback = tree.get("parameters/Base/playback") as AnimationNodeStateMachinePlayback
	_upper_playback = tree.get("parameters/UpperClip/playback") as AnimationNodeStateMachinePlayback
	if _playback == null or _upper_playback == null:
		tree.active = false
		return false
	_playback.start(&"Locomotion")
	_upper_playback.start(UPPER_STATES[0],true)
	tree.advance(0.0)
	return true

func _has_authored_gait_profile(player: AnimationPlayer) -> bool:
	var cursor: Node = player
	while cursor != null:
		for family: String in CALIBRATED_MILITARY_FAMILIES:
			for level: int in range(4):
				if cursor.scene_file_path == "res://assets/meshy/characters/%s_%d.glb" % [family,level]:
					return true
		cursor = cursor.get_parent()
	return false

func _source_ankle(skeleton: Skeleton3D, animation: Animation, foot: int,
		time: float, tracks: Array[Dictionary]) -> Vector3:
	var poses: Array[Transform3D] = []
	for bone: int in range(skeleton.get_bone_count()):
		var rest: Transform3D = skeleton.get_bone_rest(bone)
		var position: Vector3 = rest.origin
		var rotation: Quaternion = rest.basis.get_rotation_quaternion()
		var scale: Vector3 = rest.basis.get_scale()
		var binding: Dictionary = tracks[bone]
		if binding.has(Animation.TYPE_POSITION_3D):
			position = animation.position_track_interpolate(int(binding[Animation.TYPE_POSITION_3D]),time)
		if binding.has(Animation.TYPE_ROTATION_3D):
			rotation = animation.rotation_track_interpolate(int(binding[Animation.TYPE_ROTATION_3D]),time)
		if binding.has(Animation.TYPE_SCALE_3D):
			scale = animation.scale_track_interpolate(int(binding[Animation.TYPE_SCALE_3D]),time)
		if not position.is_finite() or not rotation.is_finite() or not scale.is_finite():
			return Vector3.INF
		var pose: Transform3D = Transform3D(Basis(rotation)*Basis.from_scale(scale),position)
		var parent: int = skeleton.get_bone_parent(bone)
		if parent >= bone:
			return Vector3.INF
		poses.append(poses[parent]*pose if parent >= 0 else pose)
	return skeleton.global_basis*poses[foot].origin

func _authored_stance_speed(skeleton: Skeleton3D, clip: StringName, stance: float) -> float:
	var animation: Animation = _player.get_animation(clip)
	if animation == null or not is_finite(animation.length) or animation.length <= 0.0:
		return 0.0
	var anim_root: Node = _player.get_node_or_null(_player.root_node)
	var tracks: Array[Dictionary] = []
	for bone: int in range(skeleton.get_bone_count()):
		tracks.append({})
	for track: int in range(animation.get_track_count()):
		var path: NodePath = animation.track_get_path(track)
		if path.get_subname_count() != 1 or anim_root.get_node_or_null(NodePath(String(path.get_concatenated_names()))) != skeleton:
			continue
		var bone: int = skeleton.find_bone(String(path.get_subname(0)))
		if bone >= 0:
			tracks[bone][animation.track_get_type(track)] = track
	var velocities: Array[Vector3] = []
	for side: String in ["R","L"]:
		var foot: int = skeleton.find_bone("Foot_"+side)
		if foot < 0:
			return 0.0
		var times: Array[float] = []
		var points: Array[Vector3] = []
		var mean_time: float = 0.0
		var mean_point: Vector3 = Vector3.ZERO
		for sample: int in range(5):
			var phase: float = lerpf(0.08,stance-0.08,float(sample)/4.0)+(0.5 if side=="L" else 0.0)
			var time: float = phase*animation.length
			var point: Vector3 = _source_ankle(skeleton,animation,foot,time,tracks)
			if not point.is_finite():
				return 0.0
			times.append(time)
			points.append(point)
			mean_time += time/5.0
			mean_point += point/5.0
		var slope: Vector3 = Vector3.ZERO
		var variance: float = 0.0
		for sample: int in range(5):
			var time: float = times[sample]-mean_time
			slope += (points[sample]-mean_point)*time
			variance += time*time
		if variance <= 0.0:
			return 0.0
		slope /= variance
		for sample: int in range(5):
			if points[sample].distance_to(mean_point+slope*(times[sample]-mean_time)) > 0.005:
				return 0.0
		slope.y = 0.0
		if not slope.is_finite() or slope.length() < 0.25:
			return 0.0
		velocities.append(slope)
	# An incompatible curve is rejected, never assigned a guessed global rate.
	if velocities[0].normalized().dot(velocities[1].normalized()) < 0.99 or absf(velocities[0].length()-velocities[1].length()) > 0.02*velocities[0].length():
		return 0.0
	return (velocities[0].length()+velocities[1].length())*0.5

func _clip(name: StringName, rate: float, looped: bool) -> AnimationNodeAnimation:
	var node: AnimationNodeAnimation = AnimationNodeAnimation.new()
	node.animation = name
	node.use_custom_timeline = true
	node.timeline_length = maxf(0.01,_player.get_animation(name).length/maxf(0.01,rate))
	node.stretch_time_scale = true
	node.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	return node

func set_upper_body_clip(clip: StringName, weight: float) -> bool:
	if not is_instance_valid(_player) or _upper_playback == null or not _player.has_animation(clip) or not is_finite(weight):
		return false
	if weight <= 0.0:
		clear_upper_body()
		return true
	var was_active: bool = _upper_weight > 0.0
	_upper_weight = clampf(weight,0.0,1.0)
	# Repeated hold intents must not restart a one-shot on every physics tick.
	if was_active and clip == _upper_requested_clip:
		return true
	_upper_requested_clip = clip
	# An explicit clear followed by the same clip is a new action, even when
	# the outer layer has not yet faded out. Retain that intent until applied.
	_upper_restart_pending = _upper_restart_pending or not was_active
	_upper_pending_clip = clip if _upper_restart_pending or clip != _upper_active_clip else &""
	return true

func clear_upper_body() -> void:
	_upper_weight = 0.0
	_upper_requested_clip = &""
	_upper_pending_clip = &""
	_upper_restart_pending = false

func _apply_upper_request() -> void:
	if _upper_pending_clip.is_empty() or not _upper_playback.get_fading_from_node().is_empty():
		return
	# The two native states preserve the outgoing pose and clock during the
	# whole crossfade. Coalesce newer intents while both states contribute;
	# never overwrite either contributing AnimationNodeAnimation.
	var current: StringName = _upper_playback.get_current_node()
	var next_index: int = 1 if current == UPPER_STATES[0] else 0
	var node: AnimationNodeAnimation = _upper_nodes[next_index]
	var animation: Animation = _player.get_animation(_upper_pending_clip)
	node.animation = _upper_pending_clip
	node.timeline_length = maxf(0.01,animation.length)
	node.loop_mode = animation.loop_mode
	if current in UPPER_STATES:
		_upper_playback.travel(UPPER_STATES[next_index])
	else:
		_upper_playback.start(UPPER_STATES[next_index],true)
	_upper_active_clip = _upper_pending_clip
	_upper_pending_clip = &""
	_upper_restart_pending = false

## Pure, allocation-free phase transition. Inputs are observed values only.
static func next_phase(previous: int, speed: float, acceleration: float,
		signed_turn: float, grounded: bool, turn_threshold: float = DEFAULT_TURN_THRESHOLD) -> int:
	if not grounded:
		return Phase.AIRBORNE
	if not is_finite(speed) or speed < MOVING_SPEED:
		return Phase.TURN_IN_PLACE if is_finite(signed_turn) and absf(signed_turn) > turn_threshold else Phase.IDLE
	if not is_finite(acceleration):
		return Phase.MOVE
	if previous == Phase.BRAKE and acceleration < -BRAKE_EXIT:
		return Phase.BRAKE
	if acceleration < -BRAKE_ENTER:
		return Phase.BRAKE
	# Anlauf exists only when leaving rest; speeding up from walk to run is
	# ordinary blend-space travel, not a second start.
	if previous == Phase.START and acceleration > START_EXIT:
		return Phase.START
	if (previous == Phase.IDLE or previous == Phase.TURN_IN_PLACE or previous == Phase.AIRBORNE) and acceleration > START_ENTER:
		return Phase.START
	return Phase.MOVE

static func phase_name(value: int) -> String:
	return PHASE_NAMES[value] if value >= 0 and value < PHASE_NAMES.size() else "unknown"

## Bounded additive spine targets for a phase (radians). Positive lean is
## forward (accelerating), negative backward (braking); twist leads the turn.
static func lean_target(value: int, acceleration: float) -> float:
	if not is_finite(acceleration):
		return 0.0
	match value:
		Phase.START: return clampf(acceleration*LEAN_PER_ACCEL,0.0,MAX_START_LEAN)
		Phase.BRAKE: return clampf(acceleration*LEAN_PER_ACCEL,-MAX_BRAKE_LEAN,0.0)
	return 0.0

static func twist_target(value: int, signed_turn: float) -> float:
	if value != Phase.TURN_IN_PLACE or not is_finite(signed_turn):
		return 0.0
	return clampf(signed_turn,-1.0,1.0)*MAX_TURN_TWIST

func reset_phase() -> void:
	phase = Phase.IDLE
	ground_acceleration = 0.0
	body_lean_rad = 0.0
	body_twist_rad = 0.0
	_previous_speed = 0.0
	_has_previous_speed = false

## Shared, pure acceleration filter for next_phase(). Other presentation
## owners (VillagePerson) call this instead of keeping their own copy.
static func smooth_acceleration(previous_acceleration: float, previous_speed: float,
		speed: float, delta: float, grounded: bool, has_previous: bool = true) -> float:
	if not is_finite(delta) or delta <= 0.0:
		return previous_acceleration
	var measured: float = (speed-previous_speed)/delta if has_previous and is_finite(speed) and is_finite(previous_speed) else 0.0
	if not grounded:
		# Airborne travel is gravity/collision, not a gait acceleration.
		measured = 0.0
	var base: float = previous_acceleration if is_finite(previous_acceleration) else 0.0
	return lerpf(base,measured,1.0-exp(-ACCEL_SMOOTHING*delta))

func _update_phase(delta: float, speed: float, signed_turn: float, grounded: bool, turn_threshold: float) -> void:
	ground_acceleration = smooth_acceleration(ground_acceleration,_previous_speed,speed,delta,grounded,_has_previous_speed)
	_previous_speed = speed
	_has_previous_speed = true
	phase = next_phase(phase,speed,ground_acceleration,signed_turn,grounded,turn_threshold)
	body_lean_rad = lerpf(body_lean_rad,lean_target(phase,ground_acceleration),1.0-exp(-10.0*delta))
	body_twist_rad = lerpf(body_twist_rad,twist_target(phase,signed_turn),1.0-exp(-8.0*delta))

func advance(delta: float, speed: float, signed_turn: float, grounded: bool,
		turn_threshold: float = DEFAULT_TURN_THRESHOLD) -> void:
	if not is_instance_valid(_tree) or _playback == null:
		return
	var state: StringName = &"Locomotion" if grounded else &"Airborne"
	if state != _last_state:
		_playback.travel(state)
		_last_state = state
	_update_phase(delta,speed,signed_turn,grounded,turn_threshold)
	var desired: Vector2 = Vector2(clampf(signed_turn,-1.0,1.0),clampf(speed,0.0,_sprint_speed))
	if phase == Phase.TURN_IN_PLACE:
		# Turning on the spot keeps the authored idle row; the alternating
		# turn steps come from FootPlacement, never from a march cycle leak.
		desired.y = 0.0
	var response: float = float(SPEED_RESPONSE.get(phase,12.0))
	var weight_y: float = 1.0-exp(-response*delta)
	var weight_x: float = 1.0-exp(-12.0*delta)
	blend_position = Vector2(lerpf(blend_position.x,desired.x,weight_x),lerpf(blend_position.y,desired.y,weight_y))
	_tree.set("parameters/Base/Locomotion/blend_position",blend_position)
	var weight: float = float(_tree.get("parameters/UpperBody/blend_amount"))
	_tree.set("parameters/UpperBody/blend_amount",lerpf(weight,_upper_weight,1.0-exp(-12.0*delta)))
	_apply_upper_request()
	_tree.advance(delta)

func get_upper_filter_paths() -> Array[NodePath]:
	return _upper_tracks.duplicate()
