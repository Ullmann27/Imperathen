extends RefCounted
## Read native graph wraps without seeking, retiming or mutating the runtime.
## Four actual final poses bracket each wrap. Two one-sided 60-Hz secants
## estimate the boundary discontinuity independently of ordinary frame travel.
var metrics := {"max_loop_seam_m":0.0,"max_loop_seam_deg":0.0}
var observations: Array[Dictionary] = []
var errors: Array[String] = []
var _streams := {}
var _properties := {}
var _checked_properties := false
var _frame := 0
var _active_streams: Array[String] = []
var _upper_current_state: StringName = &""
var _upper_activation: int = 0
var _upper_stream_ids: Dictionary = {}


func _encode(pose: Array[Transform3D]) -> Array:
	var result: Array = []
	for transform: Transform3D in pose:
		var q := transform.basis.orthonormalized().get_rotation_quaternion()
		result.append({"position":[transform.origin.x,transform.origin.y,transform.origin.z],
			"rotation":[q.x,q.y,q.z,q.w]})
	return result


func _complete(key: String, edge: Dictionary, after: Dictionary) -> void:
	var a: Dictionary = edge.before_previous
	var b: Dictionary = edge.before
	var c: Dictionary = edge.after
	var d: Dictionary = after
	var alpha: float = edge.alpha
	var seam_m := 0.0
	var seam_deg := 0.0
	var raw_step_m := 0.0
	var raw_step_deg := 0.0
	if a.pose.size()!=b.pose.size() or b.pose.size()!=c.pose.size() or c.pose.size()!=d.pose.size():
		errors.append("Native loop changed the observed skeleton size: " + key)
		return
	for bone in b.pose.size():
		var pa: Transform3D = a.pose[bone]
		var pb: Transform3D = b.pose[bone]
		var pc: Transform3D = c.pose[bone]
		var pd: Transform3D = d.pose[bone]
		var qa := pa.basis.orthonormalized().get_rotation_quaternion()
		var qb := pb.basis.orthonormalized().get_rotation_quaternion()
		var qc := pc.basis.orthonormalized().get_rotation_quaternion()
		var qd := pd.basis.orthonormalized().get_rotation_quaternion()
		var left := pb.origin+(pb.origin-pa.origin)*alpha
		var right := pc.origin+(pd.origin-pc.origin)*(alpha-1.0)
		seam_m = maxf(seam_m,left.distance_to(right))
		seam_deg = maxf(seam_deg,rad_to_deg(qa.slerp(qb,1.0+alpha).angle_to(qc.slerp(qd,alpha-1.0))))
		raw_step_m = maxf(raw_step_m,pb.origin.distance_to(pc.origin))
		raw_step_deg = maxf(raw_step_deg,rad_to_deg(qb.angle_to(qc)))
	metrics.max_loop_seam_m = maxf(metrics.max_loop_seam_m,seam_m)
	metrics.max_loop_seam_deg = maxf(metrics.max_loop_seam_deg,seam_deg)
	observations.append({"stream":key,"wrap_between_frames":[b.frame,c.frame],"boundary_fraction":alpha,
		"length_s":b.length,"positions_s":[a.position,b.position,c.position,d.position],
		"max_loop_seam_m":seam_m,"max_loop_seam_deg":seam_deg,
		"raw_adjacent_step_m":raw_step_m,"raw_adjacent_step_deg":raw_step_deg,
		"source_contributing":[a.contributing,b.contributing,c.contributing,d.contributing],
		"actual_rig_poses":[_encode(a.pose),_encode(b.pose),_encode(c.pose),_encode(d.pose)]})


func _sample_stream(key: String, position: float, length: float, pose: Array[Transform3D], contributing: bool = true) -> void:
	if not contributing and not _streams.has(key):
		return
	if not is_finite(position) or not is_finite(length) or length <= 0.0:
		errors.append("Native graph exposes no finite loop timeline: " + key)
		return
	if not _streams.has(key):
		_streams[key] = {"history":[],"pending":{},"wraps":0}
	if contributing:
		_active_streams.append(key)
	var state: Dictionary = _streams[key]
	var point := {"position":position,"length":length,"pose":pose,"frame":_frame,"contributing":contributing}
	if not state.pending.is_empty():
		if absf(float(state.pending.after.length)-length)<.000001:
			_complete(key,state.pending,point)
			state.wraps += 1
		state.pending = {}
	var history: Array = state.history
	# A fading stream may cease contributing immediately after a real wrap.
	# Its fourth final rig pose is still observable. Keep that real sample,
	# disclose the ended contribution, then discard its stale clock history.
	if not contributing:
		history.clear()
		return
	if history.size() == 2:
		var before: Dictionary = history[1]
		# A BlendSpace selecting a different clip length is an actual blend,
		# not a loop wrap. Its first-frame transition is recorded separately.
		if absf(float(history[0].length)-length)<.000001 and absf(float(before.length)-length)<.000001 and float(before.position)>length*.5 and position<length*.5:
			var advance := length-float(before.position)+position
			if advance > .000001 and advance < .05:
				state.pending = {"before_previous":history[0],"before":before,"after":point,
					"alpha":clampf((length-float(before.position))/advance,0.0,1.0)}
		history.pop_front()
	history.append(point)


func _sample_upper_machine(tree: AnimationTree, machine: AnimationNodeStateMachine, pose: Array[Transform3D]) -> void:
	var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/UpperClip/playback") as AnimationNodeStateMachinePlayback
	if playback == null:
		errors.append("Existing core has no native upper-body state playback")
		return
	var current: StringName = playback.get_current_node()
	var fading: StringName = playback.get_fading_from_node()
	if current != _upper_current_state:
		_upper_activation += 1
		_upper_stream_ids[current] = "upper:%s:%d" % [current,_upper_activation]
		_upper_current_state = current
	var weighted: bool = float(tree.get("parameters/UpperBody/blend_amount"))>.00001
	for state: StringName in machine.get_node_list():
		var node: AnimationNodeAnimation = machine.get_node(state) as AnimationNodeAnimation
		if node == null or node.loop_mode == Animation.LOOP_NONE:
			continue
		var contributing: bool = weighted and (state == current or state == fading)
		if not contributing and not _upper_stream_ids.has(state):
			continue
		if not _upper_stream_ids.has(state):
			_upper_activation += 1
			_upper_stream_ids[state] = "upper:%s:%d" % [state,_upper_activation]
		var parameter: String = "parameters/UpperClip/%s/" % state
		if not _properties.has(parameter+"current_position") or not _properties.has(parameter+"current_length"):
			errors.append("Native upper-body state has no observed timeline: "+String(state))
			continue
		_sample_stream(String(_upper_stream_ids[state])+":"+String(node.animation),
			float(tree.get(parameter+"current_position")),float(tree.get(parameter+"current_length")),pose,contributing)


func sample(actor: CharacterCore, pose: Array[Transform3D]) -> void:
	_active_streams.clear()
	var tree := actor.get_animation_tree()
	var playback := tree.get("parameters/Base/playback") as AnimationNodeStateMachinePlayback
	if playback == null:
		errors.append("Existing core has no native state playback")
		return
	var length := playback.get_current_length()
	_sample_stream("base:"+String(playback.get_current_node())+":%.6f" % length,playback.get_current_play_position(),length,pose)
	if not _checked_properties:
		for property: Dictionary in tree.get_property_list():
			_properties[String(property.name)] = true
		_checked_properties = true
	var graph := tree.tree_root as AnimationNodeBlendTree
	var upper_machine: AnimationNodeStateMachine = graph.get_node("UpperClip") as AnimationNodeStateMachine if graph != null else null
	if upper_machine != null:
		_sample_upper_machine(tree,upper_machine,pose)
	var upper := graph.get_node("UpperClip") as AnimationNodeAnimation if graph != null else null
	if upper != null and upper.loop_mode != Animation.LOOP_NONE and float(tree.get("parameters/UpperBody/blend_amount"))>.00001:
		if not _properties.has("parameters/UpperClip/current_position") or not _properties.has("parameters/UpperClip/current_length"):
			errors.append("Active native upper-body loop has no observed timeline")
		else:
			_sample_stream("upper:"+String(upper.animation),float(tree.get("parameters/UpperClip/current_position")),
				float(tree.get("parameters/UpperClip/current_length")),pose)
	_frame += 1


func complete() -> bool:
	if _active_streams.is_empty():
		return false
	for key: String in _active_streams:
		if int(_streams[key].wraps)<1:
			return false
	for state: Dictionary in _streams.values():
		if not state.pending.is_empty():
			return false
	return true


func result() -> Dictionary:
	for key: String in _streams:
		if (key in _active_streams and int(_streams[key].wraps)<1) or not _streams[key].pending.is_empty():
			errors.append("Native loop has no complete four-frame wrap observation: " + key)
	if _streams.is_empty():
		errors.append("No real native graph loop was observed")
	var coverage := {}
	for key: String in _streams:
		coverage[key] = {"observed_wraps":int(_streams[key].wraps),"active_at_end":key in _active_streams}
	return {"metrics":metrics,"observations":observations,"errors":errors,"coverage":coverage,
		"method":"Two-sided 60-Hz secant estimate at actual native graph wraps; four evaluated rig poses retained; physical root travel excluded; no synthetic engine samples or raw-clip substitution"}
