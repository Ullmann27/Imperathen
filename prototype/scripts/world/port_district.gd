extends Node3D
## Original working riverfronts for the Aquileia and Ostia campaign visits.
## Everything is local to this district, including its collisions and the waterline.
## Where the private Meshy building levels are installed, the warehouses, the
## Aquileia shop and the Ostia inn are those closed shells; without them the
## quay keeps its original models on the same spots.
const Art := preload("res://scripts/world/village_art.gd")
const MeshyBuildings := preload("res://scripts/visuals/meshy_world_buildings.gd")
const Vegetation := preload("res://scripts/vegetation/vegetation_library.gd")
const Figure := preload("res://scripts/visuals/village_person.gd")
const CastReport := preload("res://scripts/visuals/adult_cast_report.gd")
const Ports := preload("res://scripts/domain/port_journeys.gd")
const WAY := "res://assets/world/waystation/"
const QUARTER := "res://assets/world_expansion/architecture/"
const TABLET := "res://assets/roman_quarter/tablet/wax_tablet.glb"
const AMPHORA := "res://assets/legio/transport_amphora.glb"
const TIMBER := preload("res://assets/interiors/textures/oak_albedo.png")
const PAVING := preload("res://assets/monuments/textures/travertine_paving_albedo.jpg")
var _figure: Figure
var _stone: StandardMaterial3D
var _wood: StandardMaterial3D
var _bank: StandardMaterial3D


func build(city_id: String) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_figure = null
	if city_id not in ["aquileia", "ostia"]:
		return
	_stone = Art.textured_surface(PAVING, Color("c0b6a4"), .74)
	_wood = Art.textured_surface(TIMBER, Color("aa9270"), 1.3)
	_bank = Art.material(Color("756b54"))
	var aquileia := city_id == "aquileia"
	var quay := Art.box(self, Vector3(24, 1.4, 32), Vector3(0, -.70, 8), _stone, true)
	quay.name = "Quay"
	_river(aquileia)
	if aquileia:
		_warehouses()
	else:
		_salt_yard()
	# The mooring edge rises as a low waist wall, including collision at the lip.
	for x: int in [-10, -6, -2, 2, 6, 10]:
		var curb := Art.box(self, Vector3(3.97, .30, .45), Vector3(x, .15, -7.8), _stone, true)
		curb.name = "QuayCurb"
	for x: int in [-12, 12]:
		Art.box(self, Vector3(.4, .95, 32), Vector3(x, .475, 8), _stone, true)
	Art.box(self, Vector3(24, .95, .4), Vector3(0, .475, 24), _stone, true)
	var actor := Figure.new()
	add_child(actor)
	var actor_id: String = Ports.CITIES[city_id].actor
	if not actor.configure_named_adult(actor_id, 39 if aquileia else 59):
		CastReport.note_named(actor, "port", actor_id, str(Ports.CITIES[city_id].get("speaker", actor_id)))
		actor.free()
		return
	actor.name = actor_id.capitalize()
	actor.position = Vector3(Ports.SPEAKER.x, -actor.body.position.y, Ports.SPEAKER.y)
	actor.rotation.y = PI
	actor.drive(0.0)
	_figure = actor


func speaker() -> Node3D:
	return _figure


func _river(aquileia: bool) -> void:
	var water := ShaderMaterial.new()
	water.shader = preload("res://scripts/world/village/water.gdshader")
	water.set_shader_parameter("detail", .32)
	water.set_shader_parameter("ripple", preload("res://assets/landscape/water_ripple.png"))
	water.set_shader_parameter("deep_color", Color("33514b") if aquileia else Color("6d6243"))
	Art.box(self, Vector3(190, .20, 39), Vector3(0, -1.60, -27.5), _bank)
	var surface := Art.box(self, Vector3(190, .04, 39), Vector3(0, -1.05, -27.5), water)
	surface.name = "RiverSurface"
	Art.box(self, Vector3(190, 1.9, 40), Vector3(0, -.65, -65.7), _bank)
	# A wooded floodplain at Aquileia; the older Tiber landing faces buildings.
	var grove := ["alnus_glutinosa", "salix_alba_pollard", "populus_nigra"]
	var sites := [-32, -20, -17, -5, 9, 24, 28]
	for i in sites.size():
		if aquileia or i in [0, 1, 5]:
			var asset := Vegetation.asset(grove[i % 3])
			var tree := MeshInstance3D.new()
			tree.mesh = asset.lods[2]
			add_child(tree)
			tree.position = Vector3(sites[i], 0, -46 - (i % 3) * 2)
			tree.rotation.y = i * 1.1
			tree.scale *= (6.8 + (i % 3) * 1.2) / float(asset.height)
		else:
			var asset := "insula_lod2" if i % 2 == 0 else "taberna_lod2"
			Art.place_model(self, QUARTER + asset + ".glb", Vector3(sites[i], 0, -50 - i % 3), .18 * i, 7.3)
	for x: int in [-9, -3, 4, 10]:
		Art.cylinder(self, .16, 2.0, Vector3(x, -.42, -8.45), _wood, .13)


## The Meshy shell (front at its local +z, metric, own wall box) where it is
## installed, else the original model at the same spot and turn.
func _building(stable_id: String, original: String, at: Vector3, yaw: float, width: float) -> void:
	var shell := MeshyBuildings.instantiate(stable_id)
	if shell == null:
		Art.place_model(self, original, at, yaw, width, true)
		return
	add_child(shell)
	shell.position = at
	shell.rotation.y = yaw


func _warehouses() -> void:
	for z in [-2.5, 7.0, 16.0]:
		_building("bld_stone_barn", WAY + "storehouse.glb", Vector3(-7.3, 0, z), PI / 2, 7.3)
	_building("bld_taberna", QUARTER + "taberna_lod1.glb", Vector3(8, 0, 8), -PI / 2, 7)
	Art.place_model(self, WAY + "freight_table.glb", Vector3(2.65, 0, -1.25), PI / 2, 1.85, true)
	Art.place_model(self, TABLET, Vector3(2.76, .87, -.63), .18, .35)
	_writing_awning()
	Art.place_model(self, WAY + "grain_load.glb", Vector3(-3.1, 0, -3.4), .12, 1.9, true)
	# The cart (6 m with its shafts) stands on the open quay in front of the
	# middle warehouse; at x -5 it ran into the warehouse fronts.
	Art.place_model(self, WAY + "cart.glb", Vector3(-2.3, 0, 4.6), .05, 2.4, true)
	_barge(-4.8, false)


func _writing_awning() -> void:
	var linen := Art.textured_surface(
		preload("res://assets/interiors/textures/linen_albedo.png"), Color("a59a7e"), 1.7
	)
	var shade := Art.box(self, Vector3(3.8, .055, 2.6), Vector3(2.35, 2.68, -1.9), linen)
	shade.rotation.x = .13
	for x in [.52, 4.17]:
		for z in [-3.11, -.69]:
			var h: float = 2.68 - (float(z) + 1.9) * .13
			Art.cylinder(self, .055, h, Vector3(x, h * .5, z), _wood, .046, true)
	for z in [-3.1, -.7]:
		Art.box(
			self, Vector3(3.8, .13, .095), Vector3(2.35, 2.62 - (float(z) + 1.9) * .13, z), _wood
		)


func _salt_yard() -> void:
	Art.place_model(self, QUARTER + "insula_lod1.glb", Vector3(7.6, 0, 8), -PI / 2, 8.1, true)
	_building("bld_caupona", WAY + "road_inn.glb", Vector3(-7, 0, 13), PI / 2, 7.2)
	Art.place_model(self, WAY + "stall.glb", Vector3(-6, 0, 1.2), PI / 2, 3.3, true)
	for i in 3:
		var x := 3.0 + i * 2.4
		var salt := Art.material(Color("d8d0b6"))
		Art.box(self, Vector3(2.1, .14, 2.5), Vector3(x, .07, -4.8), _wood, true)
		Art.cylinder(self, .9, .53, Vector3(x, .36, -4.85), salt, .16)
	Art.place_model(self,
		"res://assets/meshy/props/world_crates_barrels_1.glb",
		Vector3(-6.4, 0, -4.5),
		.28,
		2.8,
		true
	)
	for i in 6:
		Art.place_model(self,
			AMPHORA, Vector3(-4.4 + (i % 3) * .46, 0, -3.0 - floorf(i / 3.0) * .50), i * .53, .40
		)
	Art.place_model(self, WAY + "freight_table.glb", Vector3(3, 0, .65), -PI / 2, 1.7, true)
	_barge(4.6, true)


func _barge(x: float, amphorae: bool) -> void:
	# A moored, shallow-draught river lighter, with raked ends and separate ribs.
	var vessel := Node3D.new()
	vessel.name = "TiberLighter" if amphorae else "RiverBarge"
	add_child(vessel)
	vessel.position = Vector3(x, -.94, -10.35)
	Art.box(vessel, Vector3(7.4, .14, 1.75), Vector3.ZERO, _wood)
	for sign_i: int in [-1, 1]:
		var side := Art.box(vessel, Vector3(7.6, .66, .13), Vector3(0, .22, .91 * sign_i), _wood)
		side.rotation.x = .17 * sign_i
		var end := Art.box(vessel, Vector3(.14, .87, 1.96), Vector3(3.82 * sign_i, .22, 0), _wood)
		end.rotation.z = -.40 * sign_i
	for rib in 8:
		Art.box(vessel, Vector3(.08, .12, 1.77), Vector3(-3.15 + rib * .90, .095, 0), _wood)
	for i in 4:
		if amphorae:
			Art.place_model(self, AMPHORA, vessel.position + Vector3(-1.8 + i * .65, .14, 0), .1 * i, .46)
		else:
			Art.place_model(self,
				WAY + "grain_load.glb", vessel.position + Vector3(-2.3 + i * 1.5, .14, 0), 0, .96
			)
