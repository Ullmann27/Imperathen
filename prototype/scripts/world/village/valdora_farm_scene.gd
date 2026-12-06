extends Node3D
## Original Valdora assets plus locally authored station geometry. No figure,
## dialog or item authority here; every visible state follows the farm ledger.
const Farm := preload("res://scripts/domain/valdora_farm.gd")
const Art := preload("res://scripts/world/village_art.gd")
const BASKET := preload("res://assets/legio/neighbour_basket.glb")
const LOAF := preload("res://assets/operation_prima/table_bread.glb")
const JUG := preload("res://assets/legio/water_pitcher.glb")
const WOOD := preload("res://assets/legio/split_kindling.glb")
const DIRECTIONS := {"plot_west":"1 · Weizenbeet West", "plot_east":"1 · Weizenbeet Ost", "thresh":"2 · Tenne", "winnow":"3 · Worfelkorb und Sieb", "mill":"4 · Handdrehmühle", "oven":"5 · Backstelle"}
var stations := {}
var plots := {}
var _mill_top: Node3D
var _kernels: Node3D
var _unwinnowed: Node3D
var _testum: Node3D
var _bread: Node3D
var _bowl: Node3D
var _glow: Node3D
var _materials: Dictionary
var _elapsed := 0.0
var _swing_step := ""

func build(wheat: Mesh, sprouts: Mesh) -> void:
	_materials = {
		"wood":Art.material(Color("776146")), "wood_dark":Art.material(Color("483d31")),
		"packed":Art.material(Color("8b7250")), "raw":Art.material(Color("60492f")),
		"turned":Art.material(Color("584030")), "stone":Art.material(Color("68615a")),
		"dark":Art.material(Color("332e29")), "rim":Art.material(Color("ae8764")),
		"terracotta":Art.material(Color("ad5b41")), "ember":Art.material(Color("b84c29"),.86,false),
		"grain":Art.material(Color("c4a166"),.94,false), "pale":Art.material(Color("cab992"),.97,false),
	}
	(_materials.ember as StandardMaterial3D).emission_enabled = true
	(_materials.ember as StandardMaterial3D).emission = Color("9e321c")
	for id: String in Farm.STATIONS:
		var slot := Node3D.new()
		slot.name = id
		var at: Vector2 = Farm.STATIONS[id].at
		slot.position = Vector3(at.x,0,at.y)
		add_child(slot)
		stations[id] = slot
		var label := Art.label(slot,DIRECTIONS[id],Vector3(0,1.53,-.90),Color("f1d5a5"),30)
		label.name = "StationSign"
		label.pixel_size = .0028
		label.visibility_range_begin = 0.0
		label.visibility_range_end = 12.0
		label.outline_size = 4
		if id in Farm.PLOTS:
			_build_plot(slot,id,wheat,sprouts)
		else:
			match id:
				"thresh": _build_thresh(slot)
				"winnow": _build_winnow(slot)
				"mill": _build_mill(slot)
				"oven": _build_oven(slot)
	visible = false
	set_process(false)
	_toggle_colliders(false)

func _build_plot(slot: Node3D, id: String, wheat: Mesh, sprouts: Mesh) -> void:
	var strip := Art.box(slot,Vector3(3.55,.026,3.8),Vector3(0,.011,-2.46),_materials.raw)
	strip.name = "FieldBed"
	var rows := Node3D.new()
	rows.name = "TilledRows"
	slot.add_child(rows)
	for row in 6:
		var offset := (float(row)-2.5)*.51
		Art.box(rows,Vector3(.32,.058,3.62),Vector3(offset,.025,-2.46),_materials.turned)
	for x: float in [-1.77,1.77]:
		Art.box(slot,Vector3(.08,.27,.09),Vector3(x,.13,-.6),_materials.wood_dark)
	var young := _plants(slot,sprouts,0.42)
	young.name = "Sprouts"
	var heads := _plants(slot,wheat,0.94)
	heads.name = "Wheat"
	plots[id] = {"tilled":rows,"young":young,"wheat":heads}
	Art.batch_static(rows)

func _plants(slot: Node3D, mesh: Mesh, scale_factor: float) -> MultiMeshInstance3D:
	var patches := MultiMesh.new()
	patches.mesh = mesh
	patches.transform_format = MultiMesh.TRANSFORM_3D
	patches.instance_count = 48
	var rng := RandomNumberGenerator.new()
	rng.seed = 65411 + int(slot.position.x*10)
	for index in patches.instance_count:
		var x := float(index%6-2.5)*.51+rng.randf_range(-.05,.05)
		@warning_ignore("integer_division")
		var z := -.82 - float(index/6)*.46+rng.randf_range(-.08,.08)
		var basis := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*scale_factor*rng.randf_range(.9,1.07))
		patches.set_instance_transform(index,Transform3D(basis,Vector3(x,.061,z)))
	var result := MultiMeshInstance3D.new()
	result.multimesh = patches
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slot.add_child(result)
	return result

func _build_thresh(slot: Node3D) -> void:
	Art.cylinder(slot,1.02,.04,Vector3(0,.022,-.76),_materials.packed)
	for index in 9:
		var a := deg_to_rad(20.0 + index*19.0)
		var p := Vector3(cos(a),0,-sin(a))*1.01 + Vector3(0,.073,-.76)
		Art.sphere(slot,.12,p,_materials.stone,Vector3(1,.55,.72))
	var staff := Art.cylinder(slot,.026,.87,Vector3(.2,.104,-.70),_materials.wood_dark)
	staff.rotation_degrees = Vector3(8,15,85)
	_prop(slot,BASKET,Vector3(.78,.069,-1.30),1.0,12.0)
	_kernels = Node3D.new()
	slot.add_child(_kernels)
	for index in 12:
		var straw := Art.cylinder(_kernels,.011,.50,Vector3(-.27+float(index%4)*.06,.087+float(index%3)*.016,-.9+float(index%4)*.04),_materials.grain)
		straw.rotation_degrees = Vector3(88,0,-12+3*index)
	Art.batch_static(_kernels)

func _build_winnow(slot: Node3D) -> void:
	_stand(slot,Vector3(0,0,-1.06))
	_prop(slot,BASKET,Vector3(-.35,.67,-1.05),.86,-16.0)
	var sieve := Node3D.new()
	sieve.name = "CoarseSieve"
	sieve.position = Vector3(.26,.705,-1.05)
	slot.add_child(sieve)
	for index in 18:
		var a := TAU*index/18.0
		var part := Art.box(sieve,Vector3(.091,.078,.026),Vector3(.24*cos(a),.018,.24*sin(a)),_materials.rim)
		part.rotation.y = -a+PI*.5
	for index in range(-5,6):
		var offset := index*.039
		var width := 2.0*sqrt(.23*.23-offset*offset)
		Art.box(sieve,Vector3(width,.012,.008),Vector3(0,.003,offset),_materials.wood)
		Art.box(sieve,Vector3(.008,.010,width),Vector3(offset,.007,0),_materials.wood_dark)
	Art.batch_static(sieve)
	_unwinnowed = Art.sphere(sieve,.13,Vector3(0,.023,0),_materials.grain,Vector3(1,.28,.8))

func _build_mill(slot: Node3D) -> void:
	# Work from the north side. The table must not block the ordinary path
	# from the winnowing bench to the usable side of the mill.
	_stand(slot,Vector3(0,0,1.06))
	Art.cylinder(slot,.33,.13,Vector3(-.08,.71,1.07),_materials.stone)
	_mill_top = Node3D.new()
	_mill_top.name = "UpperMillstone"
	_mill_top.position = Vector3(-.08,.838,1.07)
	slot.add_child(_mill_top)
	Art.cylinder(_mill_top,.28,.13,Vector3.ZERO,_materials.stone,.24)
	Art.cylinder(_mill_top,.060,.013,Vector3(0,.064,0),_materials.dark)
	Art.cylinder(_mill_top,.032,.24,Vector3(.18,.15,-.08),_materials.wood_dark,.027)
	Art.cylinder(slot,.12,.07,Vector3(.43,.664,.8),_materials.terracotta,.15)
	Art.sphere(slot,.12,Vector3(.43,.702,.8),_materials.pale,Vector3(.89,.17,.89))

func _build_oven(slot: Node3D) -> void:
	var hearth := Art.box(slot,Vector3(1.48,.46,.88),Vector3(-.15,.23,-1.17),_materials.stone,true)
	hearth.name = "LowStoneHearth"
	for row in 3:
		for column in 5:
			Art.box(slot,Vector3(.265,.093,.069),Vector3(-.70+column*.276+(row%2)*.034,.09+row*.126,-.71),_materials.stone)
	Art.cylinder(slot,.36,.065,Vector3(-.39,.487,-1.20),_materials.dark)
	_glow = Art.cylinder(slot,.29,.012,Vector3(-.39,.525,-1.20),_materials.ember)
	_testum = Art.sphere(slot,.31,Vector3(-.39,.53,-1.20),_materials.terracotta,Vector3(1,.67,1))
	_testum.name = "OpenHearthClayCover"
	Art.cylinder(_testum,.037,.092,Vector3(0,.34,0),_materials.terracotta)
	_bowl = Art.cylinder(slot,.15,.07,Vector3(.35,.52,-1.05),_materials.terracotta,.19)
	_prop(slot,JUG,Vector3(.49,.46,-1.47),.74,-32.0)
	_prop(slot,WOOD,Vector3(-.92,0,-1.28),.75,11.0)
	_bread = _prop(slot,LOAF,Vector3(.27,.47,-.95),.80,-6.0)
	_bread.name = "BakedBread"

func _stand(slot: Node3D, at: Vector3) -> void:
	var board := Art.box(slot,Vector3(1.27,.09,.63),at+Vector3.UP*.61,_materials.wood,true)
	board.name = "WorkSurface"
	for x: float in [-.48,.48]:
		for z: float in [-.21,.21]:
			Art.box(slot,Vector3(.10,.59,.10),at+Vector3(x,.29,z),_materials.wood_dark)

func _prop(slot: Node3D, asset: PackedScene, at: Vector3, factor: float, yaw: float) -> Node3D:
	var node := asset.instantiate() as Node3D
	node.position = at
	node.scale = Vector3.ONE*factor
	node.rotation_degrees.y = yaw
	slot.add_child(node)
	return node

func _toggle_colliders(value: bool) -> void:
	for collider: StaticBody3D in find_children("*","StaticBody3D",true,false):
		collider.collision_layer = 1 if value else 0

func sync(world: Dictionary) -> void:
	var enabled := Farm.available(world)
	if enabled != visible:
		visible = enabled
		_toggle_colliders(enabled)
	if not enabled:
		return
	for id: String in plots:
		var phase := Farm.stage(world,id)
		plots[id].tilled.visible = phase != "fallow"
		plots[id].young.visible = phase in ["sprouted","tended"]
		plots[id].wheat.visible = phase == "ripe"
	var stored := Farm.view(world)
	_kernels.visible = int(stored.get("sheaves",0)) > 0
	_unwinnowed.visible = int(stored.get("unwinnowed",0)) > 0
	var oven := Farm.offer(world,"oven")
	_glow.visible = int(stored.get("loaded",0)) > 0
	_testum.visible = oven.verb != "collect"
	_bread.visible = oven.verb == "collect"
	_bowl.visible = not _bread.visible

func cue(verb: String) -> void:
	if verb != "grind":
		return
	_swing_step = verb
	_elapsed = 1.1
	set_process(true)

func _process(delta: float) -> void:
	if _swing_step == "grind":
		_mill_top.rotation.y = fposmod(_mill_top.rotation.y + minf(delta,.10)*TAU,TAU)
	_elapsed -= delta
	if _elapsed <= 0.0:
		_swing_step = ""
		set_process(false)
