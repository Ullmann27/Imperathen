extends SkeletonModifier3D
## Runs before both native leg solvers. Offsets are additive to this frame's
## authored animation, never cumulative and never a gameplay body translation.
var pelvis_bone: int = -1
var spine_bone: int = -1
var pelvis_offset_m: float = 0.0
var bank_angle_rad: float = 0.0
## Start/stop presentation from the locomotion graph: positive leans the
## spine forward (Anlauf), negative backward (Bremsen). Zero = authored pose.
var lean_angle_rad: float = 0.0
## Turn-in-place: shoulders lead the observed body turn about world up.
var twist_angle_rad: float = 0.0
var forward_world: Vector3 = Vector3.FORWARD

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null or pelvis_bone < 0 or spine_bone < 0:
		return
	var pelvis: Transform3D = skeleton.get_bone_global_pose(pelvis_bone)
	pelvis.origin += skeleton.global_basis.inverse()*Vector3.UP*pelvis_offset_m
	skeleton.set_bone_global_pose(pelvis_bone,pelvis)
	var spine: Transform3D = skeleton.get_bone_global_pose(spine_bone)
	var inverse: Basis = skeleton.global_basis.inverse()
	var axis: Vector3 = (inverse*forward_world).normalized()
	if axis.length_squared() > 0.5:
		var rotation: Basis = Basis(axis,bank_angle_rad)
		if not is_zero_approx(lean_angle_rad) or not is_zero_approx(twist_angle_rad):
			# Left = up x forward; a positive rotation about it pitches the
			# spine toward the travel direction. Up is the turn axis.
			var left: Vector3 = (inverse*Vector3.UP.cross(forward_world)).normalized()
			var up: Vector3 = (inverse*Vector3.UP).normalized()
			if left.length_squared() > 0.5 and up.length_squared() > 0.5:
				rotation = Basis(up,twist_angle_rad)*Basis(left,lean_angle_rad)*rotation
		spine.basis = rotation*spine.basis
		skeleton.set_bone_global_pose(spine_bone,spine)
