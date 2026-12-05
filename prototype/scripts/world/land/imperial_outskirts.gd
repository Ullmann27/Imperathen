extends Node3D
## Fictional hinterland for the separately dated city, not a reconstruction of Rome's environs.
const Roman := preload("res://scripts/world/land/roman_yards.gd")
const Yard := preload("res://scripts/world/land/settlement_yard.gd")
const Surface := preload("res://scripts/world/land/land_surface.gd")
const Woods := preload("res://scripts/world/land/regional_woods.gd")
const FARM := Vector2(-579,87)
const QUARRY := Vector2(606,34)
# Main_Streets terminates at x=±417.5 on the decumanus (z=65).
const WEST: Array[Vector2] = [Vector2(-417,65),Vector2(-453,65),Vector2(-501,81),Vector2(-539,117),Vector2(-580,141),FARM+Vector2(-1,43)]
const EAST: Array[Vector2] = [Vector2(417,65),Vector2(455,65),Vector2(502,49),Vector2(540,45),QUARRY+Vector2(-44,2)]
const STEP := 25
const EXTENT := 1800
var yards := {}

static func _height_sample(p: Vector2) -> float:
	var outside := maxf(absf(p.x)-461,absf(p.y)-371)
	var rural := 11.0+9.0*sin(p.x*.006)*cos(p.y*.004)+4.0*sin((p.x+p.y)*.009)
	var hills := 25.0+28.0*sin(p.x*.002)*sin(p.y*.003)
	return -.025+smoothstep(0,175,outside)*rural+smoothstep(290,870,outside)*hills

static func floor_height(p: Vector2) -> float:
	var cell := (p/STEP).floor()*STEP
	var f := (p-cell)/STEP
	return Yard.Terrain.Earth.triangle(_height_sample(cell),_height_sample(cell+Vector2.RIGHT*STEP),
		_height_sample(cell+Vector2.DOWN*STEP),_height_sample(cell+Vector2.ONE*STEP),f)

func _ready() -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var stride := 2*EXTENT/STEP+1
	for z in stride:
		for x in stride:
			var p := Vector2(x*STEP-EXTENT,z*STEP-EXTENT)
			points.append(Vector3(p.x,_height_sample(p),p.y))
			normals.append(Vector3(_height_sample(p-Vector2.RIGHT)-_height_sample(p+Vector2.RIGHT),2,_height_sample(p-Vector2.DOWN)-_height_sample(p+Vector2.DOWN)).normalized())
			colors.append(Color(0,0,0,1))
			if x<stride-1 and z<stride-1:
				var i := x+z*stride
				indices.append_array(PackedInt32Array([i,i+1,i+stride,i+1,i+stride+1,i+stride]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = indices
	var ground := MeshInstance3D.new()
	ground.name = "Umlandboden"
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	ground.mesh = mesh
	ground.material_override = Surface.make_terrain()
	add_child(ground)
	ground.create_trimesh_collision()
	var road := Yard.new()
	road.name = "Landstrasse"
	road.setup(Vector2.ZERO,0,{},floor_height)
	for line: Array in [WEST,EAST]:
		for i in range(1,line.size()): road.path(line[i-1],line[i],5.4)
	# Original Main_Streets_collision has an 11 cm vertical end face on both sides.
	for side: int in [-1,1]:
		road.beam(Vector3(416.5*side,.117-.08,65),Vector3(424.0*side,-.08,65),5.4,.16,"stone")
	road.finish()
	add_child(road)
	_copses()

func _copses() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000601
	var batch := {}
	var stems: Array[Transform3D] = []
	# Two short wooded bends; leave courts, field plots and the city sightline open.
	for patch: Vector3 in [Vector3(-503,107,30),Vector3(-634,178,38),Vector3(507,19,32),Vector3(669,-31,39)]:
		for i in 48:
			var p := Vector2(patch.x,patch.y)+Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*patch.z
			var road: Array[Vector2] = WEST if p.x<0 else EAST
			var clear := true
			for j in range(1,road.size()):
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p,road[j-1],road[j]))<6.5:
					clear = false
					break
			if not clear or p.distance_to(FARM)<60 or p.distance_to(QUARRY)<60: continue
			var shrub := i%4==0
			var species := "corylus_avellana" if shrub else ("quercus_cerris" if i%3==0 else "acer_campestre")
			Woods.Grove.add_plant(batch,stems,Vector3.ZERO,p,floor_height,species,rng.randf_range(.66,1.08),2,rng.randf()*TAU,not shrub)
	Woods.install_grove(self,batch,stems)
	Woods.collision(self,true)

func follow(point: Vector2) -> void:
	for id: String in ["western_farm","eastern_quarries"]:
		var center := FARM if id=="western_farm" else QUARRY
		var meters := point.distance_to(center)
		var level := 0 if meters<155 else (1 if meters<360 else 2)
		if yards.has(id):
			if yards[id].lod==level: continue
			yards[id].free()
		var y := Yard.new()
		y.name = id
		y.setup(center,level,{},floor_height)
		Roman.build(y,id,false)
		Roman.activity(y,id,"market")
		y.finish()
		add_child(y)
		yards[id] = y
