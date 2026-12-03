extends SceneTree
## CPU-skin the original surface vertices at each hoof and compare them to the
## same triangulated heightfield the production woodland uses.
const Doe := preload("res://scripts/world/western_doe.gd")
const Life := preload("res://scripts/domain/western_wildlife.gd")
const Ground := preload("res://scripts/world/regional_terrain.gd")
var feet: Array = [[],[],[],[]]
var skeleton: Skeleton3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var doe := Doe.new()
	root.add_child(doe)
	var state := {"village":{"enabled":true},"world_state":{"west_roe":Life.fresh()}}
	var near := Vector3(-405,0,45)
	doe.follow(state,near,Vector3.ZERO,false,0)
	if not is_instance_valid(doe.actor):
		print("ROE_HOOF_FAIL missing original rig")
		quit(1)
		return
	skeleton = doe.actor.find_children("*","Skeleton3D",true,false)[0]
	var mesh: MeshInstance3D = doe.actor.find_children("*","MeshInstance3D",true,false)[0]
	var arrays := mesh.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := int(joints.size()/positions.size())
	for i in positions.size():
		var vertex := positions[i]
		if vertex.y>.045:
			continue
		var influences := []
		for slot in per:
			var idx := i*per+slot
			if weights[idx] <= .00001: continue
			var bind := joints[idx]
			var name := mesh.skin.get_bind_name(bind)
			var joint := skeleton.find_bone(name) if not name.is_empty() else mesh.skin.get_bind_bone(bind)
			influences.append([joint,mesh.skin.get_bind_pose(bind)*vertex,weights[idx]])
		if not influences.is_empty():
			feet[(0 if vertex.x>0 else 1)+(0 if vertex.z>0 else 2)].append(influences)
	var failures := 0
	for foot: Array in feet:
		if foot.size()<20: failures+=1
	var path_length := Life.trail().get_baked_length()
	for scenario: Vector2 in [Vector2(Life.fresh().offset,1),Vector2(path_length*.32,-1),Vector2(path_length*.72,1)]:
		failures += _check_contact(doe,state,scenario.x,int(scenario.y))
	print("ROE_HOOF_RESULT failures=",failures)
	doe.free()
	quit(1 if failures else 0)


func _check_contact(doe: Node3D, state: Dictionary, offset: float, direction: int) -> int:
	var failures := 0
	for mode: String in ["rest","browse","flee"]:
		var r := Life.fresh()
		r.offset = offset
		r.direction = direction
		r.mode = mode
		state.world_state.west_roe = r
		var clip := Life.animation(mode)
		var frames := roundi(float(doe.contact_data[clip].duration)*60)
		var longest := PackedInt32Array([0,0,0,0])
		var duration := PackedInt32Array([0,0,0,0])
		var flight := 0
		var anchors: Array = [null,null,null,null]
		var drift := 0.0
		var peak_penetration := 0.0
		var contacts := 0
		for i in range(frames*2+1):
			r.phase = fmod(float(i)/60,doe.contact_data[clip].duration)
			if i>0:
				Life.advance(r,float(doe.contact_data[clip].travel[(i-1)%frames])/60)
			var xy := Life.position(r)
			doe.follow(state,Vector3(xy.x,0,xy.y),Vector3.ZERO,false,0)
			skeleton.force_update_all_bone_transforms()
			var bones: Array[Transform3D] = []
			for joint in skeleton.get_bone_count():
				bones.append(skeleton.global_transform*skeleton.get_bone_global_pose(joint))
			var planted := 0
			for h in 4:
				var minimum := INF
				var center := Vector3.ZERO
				for influences: Array in feet[h]:
					var world_point := Vector3.ZERO
					for inf: Array in influences:
						world_point += (bones[inf[0]]*Vector3(inf[1]))*float(inf[2])
					minimum = minf(minimum,world_point.y-Ground.surface_height(Vector2(world_point.x,world_point.z)))
					center += world_point
				center /= feet[h].size()
				peak_penetration = maxf(peak_penetration,-minimum)
				var flat := Vector2(center.x,center.z)
				if OS.get_cmdline_user_args().has("--trace"):
					var local_p: Vector3 = doe.actor.to_local(center)
					print("HCOORD ",clip,",",i,",",h,",",local_p.x,",",local_p.y,",",local_p.z,",",minimum,",",doe.actor.position.x,",",doe.actor.position.z)
				if minimum <= .012:
					contacts += 1
					planted += 1
					duration[h] += 1
					longest[h] = maxi(longest[h],duration[h])
					if anchors[h]==null:
						anchors[h]=flat
					else:
						drift=maxf(drift,flat.distance_to(anchors[h]))
				else:
					anchors[h]=null
					duration[h]=0
			if planted==0: flight+=1
		print("ROE_HOOF ",clip," offset=",offset," direction=",direction," longest=",longest," flight=",flight," contact_frames=",contacts," penetration_mm=",peak_penetration*1000," drift_mm=",drift*1000)
		if contacts==0 or peak_penetration>.02 or drift>.02 or Array(longest).min()<4: failures+=1
		if (clip=="Walk" and flight>0) or (clip=="Run" and flight==0): failures+=1
	return failures
