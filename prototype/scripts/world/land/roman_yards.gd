extends RefCounted
## Fictional late-Republican sites. Market equipment is not a staffed shop.
const Yard := preload("res://scripts/world/land/settlement_yard.gd")
const IDS := ["western_farm","eastern_quarries","river_town"]
const LANE_WEST := 51.0
const LANE_EAST := 54.2
const QUARRY_APPROACH: Array[Vector2] = [Vector2(5,9),Vector2(2,-12),Vector2(-4,-15),Vector2(-4,-24),Vector2(7,-24)]

static func build(y: Yard, id: String) -> void:
	match id:
		"western_farm": _farm(y)
		"eastern_quarries": _quarry(y)
		"river_town": _port(y)

static func activity(y: Yard,id: String,period: String) -> void:
	if y.lod != 0 or period == "night": return
	match id:
		"western_farm":
			if period == "market": y.model("sacks",-17,0)
			else: y.model("basket",-22,5)
		"eastern_quarries":
			if period == "market": y.model("table",-9,-1,-10)
			else: y.model("basket",-22,-1)
		"river_town":
			for z: int in [-17,17]:
				if period == "market":
					y.model("table",_bank(y,z)+27,z,65)
					y.model("basket",_bank(y,z)+27,z,65,Vector3.ONE,.88)
				else:
					y.model("amphora",_bank(y,z)+15,z+3.1)

static func _farm(y: Yard) -> void:
	y.model("villa",-5,-14)
	for z: int in [-8,6,20]:
		y.model("store",-24,z,90)
		y.model("inn",16,z,-90)
	y.model("workshop",-7,19,180)
	y.model("barn",-35,14,90)
	if y.lod > 0: return
	y.path(Vector2(-1,43),Vector2(-1,-10),4)
	y.path(Vector2(-22,13),Vector2(14,13),3)
	y.path(Vector2(-20,-2),Vector2(15,-2),3)
	y.model("shrine",3.9,30,65)
	y.model("olive",7.8,31,42)
	for z: float in [27.0,31.0,35.0]:
		y.model("wall",-5.4,z,87)
	_cart(y,Vector2(-8,34),-14)
	y.model("well",4,4)
	y.model("trough",-17,7,90)
	y.model("table",-17,0)
	y.field(Vector2(-49,-21),27,18)
	y.field(Vector2(24,7),20,22)
	for i in 10:
		y.model("olive",-35+(i%5)*7.4,-32-floori(i/5.0)*9+sin(i)*1.5,i*53)

static func _quarry(y: Yard) -> void:
	y.model("quarry",0,-24)
	for i in 4:
		y.model("inn",-24+i*13,14+i*2,-10)
	for i in 3:
		y.model("workshop",15 if i==2 else -20+i*14,-4+i*2,170)
	y.model("store",-34,0,90)
	y.model("barn",30,3,155)
	if y.lod > 0: return
	y.path(Vector2(-44,2),Vector2(38,14),4)
	for i in 3:
		y.model("limestone",-39+i*3.1,-1.7,-35+i*31,Vector3.ONE*(.64+i*.13))
	_cart(y,Vector2(-31,8),64)
	for i in range(1,QUARRY_APPROACH.size()):
		y.path(QUARRY_APPROACH[i-1],QUARRY_APPROACH[i],3.2)
	y.model("trough",-12,5,-10)
	_cart(y,Vector2(21,8),90)
	for i in 6:
		var x := 16.0 + i % 3 * 2.2
		var z := -13.0 + floori(i/3.0)*2
		var h := y.height(Vector2(x,z))+.36
		y.beam(Vector3(x-1,h,z),Vector3(x+1,h,z),1.2,.72,"stone")

static func _port(y: Yard) -> void:
	# The storage street follows the bend; inland lanes fan out from the basilica.
	for i in 7:
		var z := -39.0 + 13*i
		var bank := _bank(y,z)
		y.model("store",bank+15,z,62,Vector3(1.4,1.08,1.0))
		if i % 2 == 0: y.model("taberna",bank+34,z,-112)
		if y.lod == 0:
			var end := z+13
			y.path(Vector2(bank+24,z),Vector2(_bank(y,end)+24,end),5,"stone")
			if i in [1,4,6]: _pier(y,bank,z)
	for i in 4:
		y.model("insula",17+i*1.1,-28+i*19,84)
		y.model("taberna",39+i*1.1,-26+i*19,-90)
	y.model("basilica",27,-54,5)
	y.model("villa",54,-42,90)
	y.model("villa",68,18,85)
	for z: int in [-29,-18,-7,14,25,36]:
		y.model("fabrica" if z in [-18,25] else "domus",LANE_WEST,z,180)
		y.model("fabrica" if z==14 else "domus",LANE_EAST,z)
	if y.lod > 0: return
	var lane := (LANE_WEST+LANE_EAST)*.5
	y.path(Vector2(lane,-36),Vector2(lane,45),LANE_EAST-LANE_WEST,"stone")
	y.path(Vector2(28,-36),Vector2(lane,-36),3.2,"stone")
	y.path(Vector2(32,45),Vector2(lane,45),3.2,"stone")
	y.path(Vector2(27,-45),Vector2(33,46),6,"stone")
	y.path(Vector2(_bank(y,6)+23,6),Vector2(57,6),4,"stone")
	y.path(Vector2(_bank(y,-42)+23,-42),Vector2(47,-43),3.5,"stone")
	y.model("well",47,10)
	for z: int in [-17,17]:
		y.model("stall",_bank(y,z)+30,z,65)
	for i in 12:
		var z := -31.0 + (i%4)*19.0
		y.model("amphora",_bank(y,z)+11+i/4,z+i%3*1.1,i*17)
	for i in 3:
		_cart(y,Vector2(_bank(y,i*22-19)+23,i*22-19),25)

static func _cart(y: Yard,p: Vector2,yaw: float) -> void:
	y.model("cart",p.x,p.y,yaw)
	for side: int in [-1,1]:
		var wheel := p+Vector2(side*.77,-.16).rotated(-deg_to_rad(yaw))
		y.model("wheel",wheel.x,wheel.y,yaw,Vector3.ONE,.53+y.height(p)-y.height(wheel))

static func _bank(y: Yard,z: float) -> float:
	return Yard.Terrain.Plan.Relief.river_x(y.center.y+z)+62-y.center.x

static func _pier(y: Yard,bank: float,z: float) -> void:
	var top := y.height(Vector2(bank+10,z))
	y.path(Vector2(bank+10,z),Vector2(bank+23,z),3)
	y.beam(Vector3(bank-11,top-.12,z),Vector3(bank+10,top-.12,z),3,.24,"wood")
	for i: int in [0,5,10,15]:
		for side: int in [-1,1]:
			var x := bank-10+i
			var p := Vector3(x,top+.38,z+side*1.35)
			y.beam(p-Vector3.UP*5,p,.25,.25,"wood")
