extends Node3D
## Compact static architecture batches. Only near yards publish physics shapes.
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const MeshyBuildings := preload("res://scripts/visuals/meshy_world_buildings.gd")
## Meshy buildings (closed shells, private derivatives; see building()).
const MESHY := {"m_house":"bld_village_house", "m_farmhouse":"bld_farmhouse", "m_hut":"bld_wattle_hut",
	"m_barn":"bld_stone_barn", "m_granary":"bld_granary", "m_insula":"bld_insula", "m_domus":"bld_domus",
	"m_bakery":"bld_bakery", "m_caupona":"bld_caupona", "m_temple":"bld_temple_tetrastyle",
	"m_taberna":"bld_taberna", "m_curia":"bld_curia", "m_kiln":"bld_charcoal_kiln", "m_shelter":"bld_hunter_shelter",
	"m_rampart":"bld_camp_rampart", "m_camp_gate":"bld_camp_gate", "m_watchtower":"bld_watchtower",
	"m_praetorium":"bld_praetorium_tent", "m_tent":"bld_contubernium_tent"}
## Earthworks, timber posts, tents, a kiln mound and the small stands stand on
## the ground itself: on a slope they settle to the lowest corner of their
## outline instead of getting a stone plinth. Far away they have no roof.
const GROUNDED := ["m_kiln", "m_shelter", "m_rampart", "m_camp_gate", "m_watchtower", "m_praetorium", "m_tent",
	"food_stall", "benches", "ore"]
## A cart rests on its wheels and follows the slope (length x, width z in m).
const TILTED := {"cart":Vector2(3.1,1.48)}
## Loose stock (log piles, sacks, stone) lies on the ground by its own lowest
## vertex: on a slope at the lowest point under its measured outline, never at
## the centre height with the downhill side in the air. grain_load.glb is
## authored with its base 0.753 m above its origin (a cart load).
const PILES := ["woodpile", "sacks", "limestone"]
static var _bounds := {}
const MODELS := {
	"villa":"architecture/atrium_house", "inn":"world/waystation/road_inn",
	"store":"world/waystation/storehouse", "barn":"village/storehouse",
	"workshop":"village/workshop", "stall":"world/waystation/stall", "well":"architecture/village_well",
	"table":"world/waystation/freight_table", "sacks":"world/waystation/grain_load",
	"cart":"meshy/props/world_cart_farm_1",
	"trough":"world/waystation/trough", "quarry":"world/road_landmarks/old_quarry",
	"longhouse":"landscape/wood_longhouse", "pales":"village/palisade_bay",
	"olive":"landscape/olive_mid","amphora":"legio/transport_amphora","basket":"legio/neighbour_basket",
	"shrine":"meshy/props/world_shrine_roadside_1", "wall":"meshy/props/world_drystone_wall_1",
	"limestone":"meshy/props/resource_limestone_1", "woodpile":"meshy/props/resource_firewood_1",
	"pitcher":"legio/water_pitcher",
	"domus":"roman_quarter/workshop/roman_narrow_domus", "fabrica":"roman_quarter/workshop/roman_workshop",
	"insula":"world_expansion/architecture/insula_lod%d",
	"taberna":"world_expansion/architecture/taberna_lod%d",
	"basilica":"world_expansion/architecture/basilica_lod%d",
	"m_house":"meshy/buildings/bld_village_house_%d", "m_farmhouse":"meshy/buildings/bld_farmhouse_%d",
	"m_hut":"meshy/buildings/bld_wattle_hut_%d", "m_barn":"meshy/buildings/bld_stone_barn_%d",
	"m_granary":"meshy/buildings/bld_granary_%d", "m_insula":"meshy/buildings/bld_insula_%d",
	"m_domus":"meshy/buildings/bld_domus_%d", "m_bakery":"meshy/buildings/bld_bakery_%d",
	"m_caupona":"meshy/buildings/bld_caupona_%d", "m_temple":"meshy/buildings/bld_temple_tetrastyle_%d",
	"m_taberna":"meshy/buildings/bld_taberna_%d", "m_curia":"meshy/buildings/bld_curia_%d",
	"m_kiln":"meshy/buildings/bld_charcoal_kiln_%d", "m_shelter":"meshy/buildings/bld_hunter_shelter_%d",
	"m_rampart":"meshy/buildings/bld_camp_rampart_%d", "m_camp_gate":"meshy/buildings/bld_camp_gate_%d",
	"m_watchtower":"meshy/buildings/bld_watchtower_%d", "m_praetorium":"meshy/buildings/bld_praetorium_tent_%d",
	"m_tent":"meshy/buildings/bld_contubernium_tent_%d",
	# Near detail only, like the shrine (prepared Meshy props).
	"food_stall":"meshy/props/world_stall_food_1", "benches":"meshy/props/world_table_benches_1",
	"ore":"meshy/props/resource_iron_ore_1"}
const ROAD := preload("res://assets/village/track_color.png")
const STONE := preload("res://assets/world_expansion/architecture/basalt_road_lod1_limestone_basecolor.png")
const WOOD := preload("res://assets/roman_material_lab/oak_worked_basecolor.png")
static var _models := {}
static var _shapes := {}
static var _materials := {}
static var _roof := PrismMesh.new()
const OUTLINES := {"villa":Vector3(11,4,10), "inn":Vector3(7,4,5), "store":Vector3(5,4,5),
	"barn":Vector3(4.5,3.4,3.4), "workshop":Vector3(5.5,3.8,4), "longhouse":Vector3(12,4.4,5.8),
	"insula":Vector3(10,10.5,9), "taberna":Vector3(7.5,5,8), "basilica":Vector3(13,10,17),
	# Meshy derivatives, metric (docs/20_meshy_assets/world-building-build.json).
	"m_house":Vector3(6.2,5,5.7), "m_farmhouse":Vector3(9.1,4.8,8.2), "m_hut":Vector3(4.8,4.3,4.8),
	"m_barn":Vector3(7.5,6.2,6.5), "m_granary":Vector3(3.2,3.5,6.5), "m_insula":Vector3(11.1,13.5,8.7),
	"m_domus":Vector3(13,7.1,12.5), "m_bakery":Vector3(7,4.6,6.4), "m_caupona":Vector3(6.7,4.6,6.8),
	"m_temple":Vector3(9.8,14,13.1), "m_taberna":Vector3(4.7,4.3,4.6), "m_curia":Vector3(12.5,20,17),
	"m_kiln":Vector3(6,3.6,6), "m_shelter":Vector3(3.4,2.7,3.4), "m_rampart":Vector3(12,3.6,5.9),
	"m_camp_gate":Vector3(7.1,8.5,4.3), "m_watchtower":Vector3(2.9,8.5,3.3), "m_praetorium":Vector3(8,4.3,8.7),
	"m_tent":Vector3(3.3,2.1,3.4),
	# Near detail only, so never drawn as an outline; they size the footing.
	"food_stall":Vector3(2.2,2.45,1.35), "benches":Vector3(2.1,1.32,2.05), "ore":Vector3(2.2,1.05,1.32)}
var center: Vector2
var lod: int
var buildings := {}
var cuts := {}
## What this yard placed, in yard space, for placement checks:
## [kind, pose] per model and [a, b, width, material] per path strip.
var placed: Array = []
var lanes: Array = []
var _local_ground: Callable
var _batches := {}
var _surfaces := {}
var _body := StaticBody3D.new()

func setup(at: Vector2, level: int, ground_cuts: Dictionary = {}, local_ground := Callable()) -> void:
	center = at
	lod = level
	cuts = ground_cuts
	_local_ground = local_ground
	position = Vector3(at.x,float(local_ground.call(at)) if local_ground.is_valid() else Terrain.surface_height(at),at.y)
	add_child(_body)
	_body.collision_mask = 0

func height(p: Vector2) -> float:
	if _local_ground.is_valid(): return float(_local_ground.call(center+p))-position.y
	return Terrain.cut_surface(center+p,cuts)-position.y

static func _parts(kind: String, level: int, collision := false) -> Array:
	var asset: String = MODELS[kind]
	if collision: asset += "_collision"
	if asset.contains("%d"):
		asset = asset % level
	if not _models.has(asset):
		var scene := load("res://assets/%s.glb" % asset) as PackedScene
		assert(scene != null, asset)
		var model := scene.instantiate() as Node3D
		var parts := []
		var meshes := model.find_children("*","MeshInstance3D",true,false)
		if model is MeshInstance3D:
			meshes.append(model)
		for mesh: MeshInstance3D in meshes:
			var pose := mesh.transform
			var ancestor := mesh.get_parent() as Node3D
			while ancestor != null:
				pose = ancestor.transform * pose
				ancestor = ancestor.get_parent() as Node3D
			parts.append([mesh.mesh, pose])
		model.free()
		_models[asset] = parts
	return _models[asset]

## Measured box of a model's drawn parts in its own, unscaled space.
static func bounds(kind: String, level: int) -> AABB:
	var key := "%s:%d" % [kind,level]
	if not _bounds.has(key):
		var box := AABB()
		var first := true
		for part: Array in _parts(kind,level):
			var mesh: Mesh = part[0]
			if mesh == null:
				continue
			var part_box: AABB = (part[1] as Transform3D) * mesh.get_aabb()
			box = part_box if first else box.merge(part_box)
			first = false
		_bounds[key] = box
	return _bounds[key]

## A Meshy building where its private levels are installed. Otherwise the
## yard keeps what stood there before: `fallback` at the same place, or at
## `before` (x, z, yaw) where the shell had to move; nothing when `fallback`
## is empty. Nothing else stands in for it.
func building(kind: String, x: float, z: float, yaw: float, fallback := "", before := Vector3.INF) -> void:
	if MeshyBuildings.installed(MESHY[kind]):
		model(kind,x,z,yaw)
	elif not fallback.is_empty():
		var at := Vector3(x,z,yaw) if before == Vector3.INF else before
		model(fallback,at.x,at.y,at.z)

func model(kind: String, x: float, z: float, yaw := 0.0, size := Vector3.ONE, lift := 0.0, charred := false) -> void:
	if MESHY.has(kind) and not MeshyBuildings.installed(MESHY[kind]):
		return
	var p := Vector2(x,z)
	var ground := height(p)
	var basis := Basis(Vector3.UP,deg_to_rad(yaw))
	if kind in GROUNDED:
		var corners := Vector2(OUTLINES[kind].x*size.x,OUTLINES[kind].z*size.z)*.5
		for corner: Vector2 in [corners,-corners,Vector2(corners.x,-corners.y),Vector2(-corners.x,corners.y)]:
			ground = minf(ground,height(p+corner.rotated(-deg_to_rad(yaw))))
	elif TILTED.has(kind):
		var half: Vector2 = TILTED[kind]*Vector2(size.x,size.z)*.5
		var along := Vector2(half.x,0).rotated(-deg_to_rad(yaw))
		var across := Vector2(0,half.y).rotated(-deg_to_rad(yaw))
		var front := height(p+along)
		var back := height(p-along)
		var right := height(p+across)
		var left := height(p-across)
		ground = (front+back+right+left)*.25
		basis = basis*Basis(Vector3.BACK,atan2(front-back,half.x*2))*Basis(Vector3.RIGHT,-atan2(right-left,half.y*2))
	elif kind in PILES:
		var box := bounds(kind,lod)
		for corner: Vector2 in [Vector2(box.position.x,box.position.z),Vector2(box.end.x,box.position.z),
				Vector2(box.position.x,box.end.z),Vector2(box.end.x,box.end.z)]:
			ground = minf(ground,height(p+(corner*Vector2(size.x,size.z)).rotated(-deg_to_rad(yaw))))
		ground -= box.position.y*size.y
	var pose := Transform3D(basis.scaled_local(size),Vector3(x,ground+lift,z))
	placed.append([kind,pose])
	var frontage := kind in ["domus","fabrica"]
	# Quarter GLBs are authored around their front door, not their centre.
	if frontage and lod > 0:
		var dims := Vector3(5,6.7,9) if kind=="domus" else Vector3(6.4,4.7,9.6)
		var middle := pose.translated_local(Vector3(dims.x*.5,0,0))
		_batch(_block,middle.translated_local(Vector3.UP*dims.y*.35).scaled_local(dims*Vector3(1,.70,1)),paint("daub"))
		_batch(_roof,middle.translated_local(Vector3.UP*dims.y*.85).scaled_local(dims*Vector3(1,.30,1)),paint("clay"))
		return
	if lod == 2:
		if OUTLINES.has(kind) and kind in GROUNDED:
			# Earth banks, timber and tents: a low unroofed block in earth colour.
			var bank: Vector3 = OUTLINES[kind] * Vector3(1,.70,1)
			_batch(_block,pose.translated_local(Vector3.UP * bank.y*.5).scaled_local(bank),paint("soil"))
		elif OUTLINES.has(kind):
			var dims: Vector3 = OUTLINES[kind]
			var walls := dims * Vector3(1,.70,1)
			var wall_pose := pose.translated_local(Vector3.UP * walls.y*.5)
			_batch(_block,wall_pose.scaled_local(walls),paint("charred" if charred else "daub"))
			var roof_pose := pose.translated_local(Vector3.UP * dims.y*.85)
			_batch(_roof,roof_pose.scaled_local(Vector3(dims.x,dims.y*.30,dims.z)),paint("thatch" if kind == "longhouse" else "clay"))
		return
	if (OUTLINES.has(kind) or frontage) and kind not in ["inn","store"] and kind not in GROUNDED:
		var bounds: Vector3 = OUTLINES.get(kind,Vector3(5,6.7,9) if kind=="domus" else Vector3(6.4,4.7,9.6))
		var half := Vector2(bounds.x*size.x,bounds.z*size.z)*(.495 if frontage else .44)
		var base := p+Vector2(half.x,0).rotated(-deg_to_rad(yaw)) if frontage else p
		var bottom := pose.origin.y
		for corner: Vector2 in [half,-half,Vector2(half.x,-half.y),Vector2(-half.x,half.y)]:
			bottom = minf(bottom,height(base+corner.rotated(-deg_to_rad(yaw))))
		if pose.origin.y-bottom > .07:
			var axis := Vector2.RIGHT.rotated(-deg_to_rad(yaw))*half.x
			var middle := Vector3(base.x,(bottom+pose.origin.y)*.5-.06,base.y)
			var edge := Vector3(axis.x,0,axis.y)
			beam(middle-edge,middle+edge,half.y*2,pose.origin.y-bottom+.12,"stone")
	for part: Array in _parts(kind,lod):
		var mesh: Mesh = part[0]
		var transform: Transform3D = pose * part[1]
		_batch(mesh, transform, paint("charred") if charred else null)
	if lod == 0 and MESHY.has(kind):
		_walls(kind,pose)
	elif lod == 0:
		for part: Array in _parts(kind,lod,frontage):
			var mesh: Mesh = part[0]
			var transform: Transform3D = pose * part[1]
			var scale3 := transform.basis.get_scale()
			var key := [mesh,scale3]
			if not _shapes.has(key):
				var shape := ConcavePolygonShape3D.new()
				shape.backface_collision = true
				shape.set_faces(Transform3D(Basis.from_scale(scale3),Vector3.ZERO) * mesh.get_faces())
				_shapes[key] = shape
			_collision(_shapes[key],Transform3D(transform.basis.orthonormalized(),transform.origin))

## A closed Meshy shell gets one box over its walls at body height instead of
## a trimesh of its 11-14k visual triangles.
func _walls(kind: String, pose: Transform3D) -> void:
	var foot := MeshyBuildings.footprint(MESHY[kind],_parts(kind,0))
	if foot.size.x < .2 or foot.size.z < .2:
		return
	var scale3 := pose.basis.get_scale()
	var key := [kind,scale3]
	if not _shapes.has(key):
		var shape := BoxShape3D.new()
		shape.size = foot.size*scale3
		_shapes[key] = shape
	_collision(_shapes[key],Transform3D(pose.basis.orthonormalized(),pose*foot.get_center()))

func _collision(shape: Shape3D, pose: Transform3D) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = pose
	_body.add_child(collider)

static func paint(kind: String) -> StandardMaterial3D:
	if not _materials.has(kind):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = STONE if kind == "stone" else (WOOD if kind in ["wood","charred"] else ROAD)
		if kind == "thatch": mat.albedo_texture = preload("res://assets/interiors/textures/straw_albedo.png")
		if kind == "daub": mat.albedo_texture = preload("res://assets/roman_material_lab/lime_plaster_basecolor.png")
		if kind == "clay": mat.albedo_texture = preload("res://assets/interiors/textures/hearth_clay_albedo.png")
		if kind in ["wood","charred","thatch","daub","clay"]:
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE*.62
		mat.albedo_color = {"soil":Color("745335"),"road":Color("aa9471"),"stone":Color("958b79"),
			"wood":Color("ac8965"),"charred":Color("4c4039"),"thatch":Color("aa9366"),
			"daub":Color("c8b188"),"clay":Color("ad7554")}[kind]
		mat.roughness = .96
		_materials[kind] = mat
	return _materials[kind]

static var _block := BoxMesh.new()

func beam(a: Vector3, b: Vector3, width: float, depth: float, material: String, solid := true) -> void:
	var along := a.direction_to(b)
	var cross_axis := Vector3.UP.cross(along).normalized() if absf(along.y) < .99 else Vector3.RIGHT
	var frame := Basis(cross_axis,along.cross(cross_axis),along).scaled_local(Vector3(width,depth,a.distance_to(b)))
	var pose := Transform3D(frame,(a+b)*.5)
	_batch(_block,pose,paint(material))
	if solid and lod == 0:
		var shape := BoxShape3D.new()
		shape.size = frame.get_scale()
		_collision(shape,Transform3D(frame.orthonormalized(),pose.origin))

func _batch(mesh: Mesh, pose: Transform3D, material: Material) -> void:
	# Material overrides must not leak from one damaged house to all its peers.
	var key := [mesh,material]
	if not _batches.has(key):
		_batches[key] = [mesh,material,[]]
	_batches[key][2].append(pose)

func piece(mesh: Mesh, pose: Transform3D, material: String, solid: bool) -> void:
	_batch(mesh,pose,paint(material))
	if solid and lod == 0:
		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		_collision(shape,pose)

func path(a: Vector2, b: Vector2, width: float, material := "road") -> void:
	lanes.append([a,b,width,material])
	var side := a.direction_to(b).orthogonal() * width * .5
	var steps := maxi(1,ceili(a.distance_to(b)/2.0))
	if not _surfaces.has(material):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[material] = surface
	var surface: SurfaceTool = _surfaces[material]
	for i in steps:
		var start := a.lerp(b,float(i)/steps)
		var end := a.lerp(b,float(i+1)/steps)
		for strip in 3:
			var offsets := [-1.0,-.8,.8,1.0]
			var left: float = offsets[strip]
			var right: float = offsets[strip+1]
			for uv: Vector2 in [Vector2(0,left),Vector2(0,right),Vector2(1,left),Vector2(1,left),Vector2(0,right),Vector2(1,right)]:
				var p := start.lerp(end,uv.x)+side*uv.y
				surface.set_normal(Vector3.UP)
				surface.set_color(Color(1,1,1,.0 if absf(uv.y)==1.0 else .92))
				surface.set_uv(p*.45)
				surface.add_vertex(Vector3(p.x,height(p)+.045,p.y))

func field(p: Vector2, length: float, rows: int) -> void:
	for i in rows:
		var a := p + Vector2(i*.87,0)
		path(a,a+Vector2(1.4,length),.68,"soil")

func finish() -> void:
	for item: Array in _batches.values():
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = item[0]
		batch.instance_count = item[2].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,item[2][i])
		var visual := MultiMeshInstance3D.new()
		visual.multimesh = batch
		visual.material_override = item[1]
		add_child(visual)
	for id: String in _surfaces:
		var visual := MeshInstance3D.new()
		visual.mesh = _surfaces[id].commit()
		var mat := paint(id).duplicate() as StandardMaterial3D
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		visual.material_override = mat
		add_child(visual)
	_batches.clear()
	_surfaces.clear()
	if not _body.get_child_count():
		_body.free()
