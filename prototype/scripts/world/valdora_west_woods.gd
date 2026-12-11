extends RefCounted
## Registered inside normal streamed terrain cells. All plants are sampled in
## global coordinates, and solely nearby terrain cells own solid trunks.
const Trail := preload("res://scripts/world/valdora_west_trail.gd")
const Library := preload("res://scripts/vegetation/vegetation_library.gd")
const Safe := preload("res://scripts/vegetation/vegetation_safe.gd")
const WOOD := Rect2(-704,-184,405,360)
const EDGE_OAKS: Array[Vector2] = [Vector2(-318.0,-3.0), Vector2(-327.0,13.0)]
const BOULDERS: Array[Vector3] = [Vector3(-399,0,66), Vector3(-446,0,54), Vector3(-580,0,-30), Vector3(-584,0,-24)]
const TRACK_REACH := 2.0
const TRACK_WIDTH := 1.65
const TREE_TILE := 12.0
const SHRUB_TILE := 16.0
const CROWN_CAP := 123
const SHRUB_CAP := 44
const OUTLOOK_CLEARANCE := 13.0
const LIGHTING := Color(0.7,0.0,0.70,1.0)

static var _trail_material: ShaderMaterial
static var _stone_material: StandardMaterial3D
static var _trunk_shape: CylinderShape3D


static func ground_tint(point: Vector2) -> Color:
	if not WOOD.has_point(point):
		return Color(0,0,0,1)
	var distance := minf(minf(point.x-WOOD.position.x,WOOD.end.x-point.x),minf(point.y-WOOD.position.y,WOOD.end.y-point.y))
	return Color(0,0,0,1).lerp(LIGHTING, smoothstep(0.0, 29.0, distance) * smoothstep(14.0,42.0,point.distance_to(Trail.GLADE)))


static func add_cell(sector: Node3D, size: float, surface_height: Callable) -> void:
	var region := Rect2(Vector2(sector.position.x, sector.position.z), Vector2.ONE*size)
	if not region.grow(2.0).intersects(WOOD):
		return
	_add_track(sector, region, surface_height)
	var grove := Node3D.new()
	grove.name = "WestWoods"
	sector.add_child(grove)
	var batch: Dictionary = {}
	var stems: Array[Transform3D] = []
	for tree: Vector2 in EDGE_OAKS:
		if region.has_point(tree):
			add_plant(batch,stems,sector.position,tree,surface_height,"quercus_robur",1.04,2,tree.x*.6,true)
	_sample_plants(batch,stems,sector.position,region,surface_height,true)
	_sample_plants(batch,stems,sector.position,region,surface_height,false)
	var count_triangles := draw_batches(grove,batch)
	var stone_count := _add_stones(grove, region, sector.position, surface_height)
	if stems.is_empty() and count_triangles == 0 and stone_count == 0:
		grove.free()
		return
	grove.set_meta("west_visible_triangles",count_triangles)
	grove.set_meta("west_stem_count",stems.size())
	grove.set_meta("west_stem_transforms",stems)

static func draw_batches(grove: Node3D,batch: Dictionary) -> int:
	var count_triangles := 0
	for key: String in batch:
		var plants: Dictionary = batch[key]
		var mesh: Mesh = plants.mesh
		var positions: Array[Transform3D] = plants.points
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = not Safe.active()
		mm.mesh = mesh
		mm.instance_count = positions.size()
		var bounds := AABB()
		for idx: int in positions.size():
			mm.set_instance_transform(idx,positions[idx])
			if mm.use_custom_data:
				var p := positions[idx].origin
				mm.set_instance_custom_data(idx, Color(fposmod(p.x*.331+p.z*.122,1.0),1.0,fposmod(p.z*.211,1.0),0.0))
			var box := positions[idx] * mesh.get_aabb()
			bounds = box if idx == 0 else bounds.merge(box)
		mm.custom_aabb = bounds.grow(.75)
		var node := MultiMeshInstance3D.new()
		node.name = key
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if int(plants.lod) == 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		grove.add_child(node)
		count_triangles += int(plants.triangles)*positions.size()
	return count_triangles


static func _add_track(sector: Node3D, region: Rect2, surface_height: Callable) -> void:
	var points := Trail.extension_points()
	var samples := PackedVector2Array()
	for i: int in points.size()-1:
		var divisions := ceili(points[i].distance_to(points[i+1]) / 1.7)
		for j: int in divisions:
			samples.append(points[i].lerp(points[i+1],float(j)/divisions))
	samples.append(points[-1])
	var part := SurfaceTool.new()
	part.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	var strips := [-1.0,-.74,-.45,.42,.71,1.0]
	for i: int in samples.size()-1:
		var start := samples[i]
		var finish := samples[i+1]
		if not region.has_point((start+finish)*.5):
			continue
		# In the XZ plane Godot's clockwise front face needs -orthogonal.
		var p_side := -samples[maxi(i-1,0)].direction_to(finish).orthogonal()
		var q_side := -start.direction_to(samples[mini(i+2,samples.size()-1)]).orthogonal()
		var p_width := TRACK_WIDTH * (.87 + .13 * sin(float(i) * .81))
		var q_width := TRACK_WIDTH * (.87 + .13 * sin(float(i+1) * .81))
		if i <= 5:
			p_width *= lerpf(.38,1.0,float(i)/6.0)
			q_width *= lerpf(.38,1.0,float(i+1)/6.0)
		if samples.size()-i < 9:
			p_width *= lerpf(.30,1.0,float(samples.size()-i)/9.0)
			q_width *= lerpf(.30,1.0,float(samples.size()-i-1)/9.0)
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for u: float in strips:
			var p := start + p_side*u*p_width
			var q := finish + q_side*u*q_width
			a.append(Vector3(p.x,float(surface_height.call(p))+.035,p.y)-sector.position)
			b.append(Vector3(q.x,float(surface_height.call(q))+.035,q.y)-sector.position)
		var p_phase := float(i) / float(samples.size()-1)
		var q_phase := float(i+1) / float(samples.size()-1)
		for j: int in strips.size()-1:
			for entry: Array in [[a[j],j,p_phase],[b[j],j,q_phase],[b[j+1],j+1,q_phase],[a[j],j,p_phase],[b[j+1],j+1,q_phase],[a[j+1],j+1,p_phase]]:
				var pt: Vector3 = entry[0]
				part.set_normal(Vector3.UP)
				part.set_uv(Vector2(pt.x + sector.position.x, pt.z + sector.position.z) * .34)
				part.set_uv2(Vector2(strips[int(entry[1])],float(entry[2])))
				part.add_vertex(pt)
		count += 1
	if count == 0:
		return
	if _trail_material == null:
		_trail_material = ShaderMaterial.new()
		_trail_material.shader = preload("res://scripts/world/land/valdora_west_track.gdshader")
		_trail_material.set_shader_parameter("trampled_earth",preload("res://assets/village/track_color.png"))
	var node := MeshInstance3D.new()
	node.name = "WestWoodTrack"
	node.mesh = part.commit()
	node.material_override = _trail_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sector.add_child(node)


static func _sample_plants(batch: Dictionary, stems: Array[Transform3D], origin: Vector3, region: Rect2, height: Callable, canopy: bool) -> void:
	var step := TREE_TILE if canopy else SHRUB_TILE
	var rows := region.intersection(WOOD)
	if not rows.has_area():
		return
	var rng := RandomNumberGenerator.new()
	var seed_offset := 87681 if canopy else 99241
	var count := 0
	for zi: int in range(floori(rows.position.y/step),ceili(rows.end.y/step)):
		for xi: int in range(floori(rows.position.x/step),ceili(rows.end.x/step)):
			if count >= (CROWN_CAP if canopy else SHRUB_CAP):
				return
			rng.seed = hash(Vector3i(xi,zi,seed_offset))
			var p := Vector2((xi+rng.randf_range(.15,.85))*step,(zi+rng.randf_range(.15,.85))*step)
			if not rows.has_point(p) or Trail.is_near_route(p,4.0 if canopy else 2.6):
				continue
			if not _accept_wood_point(p, canopy):
				continue
			var cover := .64 + .19 * sin(p.x*.036) * cos(p.y*.025) + .13 * sin(p.y*.063+p.x*.03)
			if rng.randf() > (cover if canopy else cover*.8):
				continue
			var select := rng.randf()
			var species := "corylus_avellana" if select < .67 else "crataegus_monogyna"
			if canopy:
				var c := select + .15 * sin(p.y*.023+p.x*.044)
				species = "quercus_robur" if c < .40 else ("carpinus_betulus" if c < .84 else "acer_campestre")
			var variant := rng.randf_range(.74, 1.12) if canopy else rng.randf_range(.43,.88)
			var lod := 2 if Trail.is_near_route(p,18.0) else 3
			if add_plant(batch,stems,origin,p,height,species,variant,lod,rng.randf_range(-PI,PI),canopy):
				count += 1


static func _accept_wood_point(p: Vector2, canopy: bool) -> bool:
	if p.distance_to(Trail.GLADE) < (23.0 if canopy else 16.0):
		return false
	for oak: Vector2 in EDGE_OAKS:
		if p.distance_to(oak) < (10.0 if canopy else 4.0):
			return false
	for stone: Vector3 in BOULDERS:
		if p.distance_to(Vector2(stone.x,stone.z)) < 4.0:
			return false
	# East-facing opening from the crest, continuing towards the village.
	var ray := Geometry2D.get_closest_point_to_segment(p,Trail.OUTLOOK,Vector2(-466,-17))
	return ray.distance_to(p) >= (OUTLOOK_CLEARANCE if canopy else 6.0)


static func add_plant(batch: Dictionary, stems: Array[Transform3D], origin: Vector3, point: Vector2, height: Callable, species: String, factor: float, lod: int, yaw: float, solid: bool) -> bool:
	var key := species + "_" + str(lod)
	if not batch.has(key):
		var asset: Dictionary = Library.asset(species)
		if lod >= asset.lods.size():
			return false
		var list: Array[Transform3D] = []
		batch[key] = {"mesh":asset.lods[lod],"triangles":asset.triangles[lod],"points":list,"lod":lod}
	var at := Vector3(point.x,float(height.call(point))-.025,point.y)-origin
	batch[key].points.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*factor),at))
	if solid:
		stems.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*factor),at+Vector3.UP*1.35*factor))
	return true


static func _add_stones(grove: Node3D, region: Rect2, origin: Vector3, height: Callable) -> int:
	var qty := 0
	for index: int in BOULDERS.size():
		var mark := BOULDERS[index]
		var p := Vector2(mark.x,mark.z)
		if not region.has_point(p):
			continue
		var patch := MeshInstance3D.new()
		patch.name = "OutlookStone" + str(index)
		var rock := _rock_mesh(index)
		patch.mesh = rock
		patch.position = Vector3(p.x,float(height.call(p))-.20,p.y)-origin
		patch.rotation.y = float(index)*.83
		grove.add_child(patch)
		qty += 1
	return qty


static func _rock_mesh(index: int) -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 13183 + index
	var scale := .75 + index*.21
	for layer: int in 3:
		var ring := PackedVector3Array()
		for point: int in 7:
			var theta := TAU*point/7.0 + layer*.35
			var r := (1.0 if layer == 0 else (1.17 if layer == 1 else .66))*rng.randf_range(.83,1.12)*scale
			ring.append(Vector3(cos(theta)*r*1.8, (float(layer)*.70+rng.randf_range(-.19,.25))*scale, sin(theta)*r*1.20))
		rings.append(ring)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer: int in 2:
		for i: int in 7:
			var j := (i+1)%7
			for v: Vector3 in [rings[layer][i],rings[layer][j],rings[layer+1][i],rings[layer][j],rings[layer+1][j],rings[layer+1][i]]:
				tool.set_uv(Vector2(v.x+v.y,v.z+v.y)*.55)
				tool.add_vertex(v)
	var peak := Vector3(.12,1.65*scale,.10)
	for i: int in 7:
		for v: Vector3 in [rings[-1][i],rings[-1][(i+1)%7],peak]:
			tool.set_uv(Vector2(v.x+v.y,v.z+v.y)*.55)
			tool.add_vertex(v)
	tool.generate_normals()
	if _stone_material == null:
		_stone_material = StandardMaterial3D.new()
		_stone_material.albedo_texture = preload("res://assets/landscape/scree_color.png")
		_stone_material.albedo_color = Color("b9b29b")
		_stone_material.roughness = 1.0
	tool.set_material(_stone_material)
	return tool.commit()


static func add_collision(sector: Node3D) -> void:
	var grove := sector.get_node_or_null("WestWoods") as Node3D
	if grove == null or grove.has_node("ForestTrunks"):
		return
	var stems: Array[Transform3D] = grove.get_meta("west_stem_transforms")
	var body := StaticBody3D.new()
	body.name = "ForestTrunks"
	body.collision_mask = 0
	if _trunk_shape == null:
		_trunk_shape = CylinderShape3D.new()
		_trunk_shape.radius = .31
		_trunk_shape.height = 2.70
	for pose: Transform3D in stems:
		var shape := CollisionShape3D.new()
		shape.shape = _trunk_shape
		shape.transform = pose
		body.add_child(shape)
	for child: Node in grove.get_children():
		var rock := child as MeshInstance3D
		if rock == null or not String(rock.name).begins_with("OutlookStone"):
			continue
		var shape := CollisionShape3D.new()
		shape.shape = rock.mesh.create_convex_shape(true)
		shape.transform = rock.transform
		body.add_child(shape)
	if body.get_child_count() == 0:
		body.free()
		return
	grove.add_child(body)


static func remove_collision(sector: Node3D) -> void:
	var body := sector.get_node_or_null("WestWoods/ForestTrunks")
	if body != null:
		body.free()
