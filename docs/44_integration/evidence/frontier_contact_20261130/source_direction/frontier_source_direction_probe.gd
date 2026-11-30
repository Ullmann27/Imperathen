extends SceneTree
const SOURCE: String = "res://assets/characters/frontier_legionary_0.glb"
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)

func _vector(value: Vector3) -> Array[float]:
	return [value.x,value.y,value.z]

func _run() -> void:
	for angle: float in [0.0,PI]:
		var model: Node3D = (load(SOURCE) as PackedScene).instantiate() as Node3D
		model.rotation.y = angle
		root.add_child(model)
		var rigs: Array[Node] = model.find_children("*","Skeleton3D",true,false)
		var players: Array[Node] = model.find_children("*","AnimationPlayer",true,false)
		if rigs.size()!=1 or players.size()!=1:
			_check(false,"exact original rig and animator")
			model.free()
			break
		var rig: Skeleton3D = rigs[0] as Skeleton3D
		var player: AnimationPlayer = players[0] as AnimationPlayer
		for clip: StringName in [&"march",&"run"]:
			var duration: float = player.get_animation(clip).length
			var stance: float = .58 if clip==&"march" else .40
			for side: String in ["R","L"]:
				var points: Array[Vector3] = []
				var times: Array[float] = []
				var mean_time: float = 0.0
				var mean_point: Vector3 = Vector3.ZERO
				for index: int in range(5):
					var time: float = duration*(lerpf(.08,stance-.08,float(index)/4.0)+(.5 if side=="L" else 0.0))
					player.play(clip)
					player.seek(time,true)
					player.advance(0.0)
					var point: Vector3 = rig.global_transform*rig.get_bone_global_pose(rig.find_bone("Foot_"+side)).origin
					_check(point.is_finite(),"finite original "+String(clip)+side+" native point")
					points.append(point)
					times.append(time)
					mean_time += time/5.0
					mean_point += point/5.0
				var slope: Vector3 = Vector3.ZERO
				var variance: float = 0.0
				for index: int in range(5):
					var offset: float = times[index]-mean_time
					slope += (points[index]-mean_point)*offset
					variance += offset*offset
				slope /= variance
				var planar: Vector3 = Vector3(slope.x,0.0,slope.z)
				var projection: float = planar.normalized().dot(Vector3.FORWARD)
				_check(projection>.999 if angle==0.0 else projection<-.999,"measured wrong original/corrected opposite stance direction")
				var serialized: Array[Array] = []
				for point: Vector3 in points:
					serialized.append(_vector(point))
				rows.append({"rotation_y":angle,"clip":String(clip),"foot":side,"times_s":times,
					"actual_native_points_m":serialized,"fitted_velocity_m_s":_vector(slope),
					"stance_direction_dot_core_forward":projection,
					"opposes_body_travel":projection<0.0})
		model.free()
	var report: Dictionary = {"engine":Engine.get_version_info(),"source":SOURCE,"source_sha256":FileAccess.get_sha256(SOURCE),
		"scope":"Independent native original AnimationPlayer source direction, not a release gate",
		"core_forward":[0.0,0.0,-1.0],"checks":checks,"failures":failures,"rows":rows,
		"probe_sha256":FileAccess.get_sha256("res://tests/frontier_source_direction_probe.gd")}
	var out: FileAccess = FileAccess.open("/tmp/imperathen-frontier-work/source_direction.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(report,"\t"))
	out.close()
	print("FRONTIER_SOURCE_DIRECTION_RESULT checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
