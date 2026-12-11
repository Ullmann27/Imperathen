extends RefCounted
## A fictional compression onto the regional tributary, not historical map coordinates.
const Yard := preload("res://scripts/world/land/settlement_yard.gd")
const Relief := preload("res://scripts/world/land/regional_relief.gd")
static var _gable := PrismMesh.new()
static var _smoke_material: ShaderMaterial
static var _smoke_card := QuadMesh.new()

static func project(site: Dictionary) -> Vector2:
	var north := float(site.lat)-50.58
	var z := Relief.WEST_FORD_Z-north*6300.0
	var across := (float(site.lon)-7.30+north*(.17/.15))*2900.0+70.0
	return Vector2(Relief.tributary_x(z)+across+signf(across)*145,z)

static func sites(state: Dictionary) -> Dictionary:
	var result := {}
	if state.get("scenario","") != "bc58_rhine": return result
	for gid: String in state.groups:
		var group: Dictionary = state.groups[gid]
		if group.kind != "tribe" or group.status != "active": continue
		for s: Dictionary in group.settlements:
			var id := "tribe_%s_%s" % [gid,s.id]
			var p := project(s)
			var main: bool = gid == "ubii_rhine" and s.id == "s1"
			result[id] = {"center":p,"counts":s.buildings.duplicate(),"fields":s.fields,"damage":s.damage,
				"fuel":int(group.stock.wood)>0 and int(group.stock.ore)>0,
				"pasture":int(group.stock.cattle) if s.id == group.settlements[0].id else 0,
				"pin":{"id":id,"name":s.name,"position":[p.x,0.0,p.y],"kind":"town" if main else "village",
					"content_status":"built_settlement"}}
	return result

static func _rim(y: Yard,angle: float,radius: float) -> Vector2:
	return Yard.Terrain.Earth.rim(y.center,angle,radius)

## Keep the path from the south opening clear, including roof overhangs.
static func _beside_lane(p: Vector2) -> Vector2:
	if p.y>0:
		p.x += (1.0 if p.x>=0 else -1.0)*9.0*(1.0-smoothstep(9.0,28.0,absf(p.x)))
	return p

static func activity(y: Yard,site: Dictionary,period: String) -> void:
	if period == "night": return
	var smithies := int(site.counts.smithy)
	for i in smithies:
		if site.fuel and fposmod(i*71.0+45,100.0)>=float(site.damage):
			_smoke(y,Vector2(11+i*9,12))
	if y.lod == 0 and int(site.counts.hall)+smithies>0:
		if period == "market":
			y.model("table",-5,1.5)
			y.model("basket",-5,1.5,0,Vector3.ONE,.88)
		elif int(site.counts.granary)>0:
			y.model("basket",-11,5)

static func build(y: Yard, site: Dictionary) -> void:
	var counts: Dictionary = site.counts
	var n := int(counts.longhouse)
	var clusters := maxi(1,ceili(n/3.0))
	var radius := Yard.Terrain.Earth.radius(n)
	var phase := fmod(absf(y.center.x)*.017,TAU)
	for i in n:
		var angle := phase + TAU*floori(i/3.0)/clusters
		var out := Vector2.from_angle(angle)
		var side := Vector2(-out.y,out.x)
		var offset: float = [-10.0,10.0,1.0][i%3]
		var farm := _rim(y,angle,radius)
		var p := _beside_lane(farm + out*(13.0 if i%3==2 else 0.0) + side*offset)
		var yaw := -rad_to_deg(angle)+(-8.0 if i%2 else 9.0)
		var burned := fposmod(i*61.0+3,100.0) < float(site.damage)
		if i == 0 or y.lod == 1:
			_house(y,p,11.0,5.3,yaw,burned,i==0,false)
		else:
			y.model("longhouse",p.x,p.y,yaw,Vector3.ONE,0,burned)
		if i%3 == 0 and y.lod == 0:
			var turn := farm*.40+side*(4 if i%2 else -3)
			y.path(turn,_beside_lane(farm+out*6),2.4)
			y.path(Vector2(signf(turn.x)*5,turn.y*.45),turn,2.2)
			var fence := farm+out*11+side*7.5
			var shift := _beside_lane(fence)-fence
			_fence(y,fence+shift-side*3.5,fence+shift+side*3.5)
		y.buildings.longhouse = i+1
	for kind: String in ["hall","smithy","granary","watchpost","palisade"]:
		for i in int(counts[kind]):
			var burned := fposmod(i*71.0+kind.length()*9,100.0) < float(site.damage)
			match kind:
				"hall": _house(y,Vector2(0,-7),16,7.6,0,burned,true,true)
				"smithy":
					var p := Vector2(10+i*9,8)
					_house(y,p,6,4.4,0,burned,true,false)
					var kiln := p+Vector2(1,4)
					if y.lod == 0:
						_furnace(y,kiln)
						# Low earth shoulders shelter the work floor on three sides.
						for dz: int in [-2,2]:
							var h := y.height(p+Vector2(0,dz))
							y.beam(Vector3(p.x-3,h,p.y+dz),Vector3(p.x+2.7,h,p.y+dz),.85,.78,"soil")
				"granary": _granary(y,Vector2(-13-i%3*7,4+floori(i/3.0)*9),burned)
				"watchpost": _tower(y,_rim(y,PI*.5,radius+18)+Vector2(6,0),burned)
				"palisade": _perimeter(y,radius+21+i*4)
			y.buildings[kind] = i+1
	if y.lod != 0: return
	var gate := _rim(y,PI*.5,radius+33)
	y.path(gate,Vector2(0,0),3.7)
	y.path(Vector2(-17,0),Vector2(16,0),2.8)
	if site.fuel and int(counts.smithy)>0:
		y.model("woodpile",gate.x+5.0,gate.y-2.0,32)
		# The ore that the fuel condition already asks for: bog iron beside the fuel.
		y.model("ore",gate.x+7.7,gate.y-3.7,32)
	if site.pin.kind=="town" and int(counts.hall)>0:
		for side: int in [-1,1]:
			var z := float(side)*2.1
			y.beam(Vector3(4.0,y.height(Vector2(4,z))+.29,z),Vector3(7.0,y.height(Vector2(7,z))+.29,z),.50,.52,"wood")
	elif int(counts.watchpost)>0 and int(counts.smithy)==0:
		y.model("table",gate.x-5.0,gate.y-3,76)
		y.model("pitcher",gate.x-5.0,gate.y-3,15,Vector3.ONE,.88)
	var fields := int(site.fields)
	for i in ceili(fields/30.0):
		var angle := phase+(i+0.5)*TAU/maxi(3,ceili(fields/30.0))
		var p := _rim(y,angle,radius+41)
		y.field(p,12.0,mini(30,fields-i*30))
	if int(site.pasture)>0:
		var edge := _rim(y,PI*.5,radius+32)+Vector2(-12,0)
		var width := clampf(sqrt(float(site.pasture)),6,28)
		_fence(y,edge,edge-Vector2(width,0))
		_fence(y,edge-Vector2(width,0),edge-Vector2(width,-13))
		_fence(y,edge-Vector2(width,-13),edge+Vector2(0,13))

static func _floor_frame(y: Yard,p: Vector2,yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,deg_to_rad(yaw)),Vector3(p.x,y.height(p),p.y))

static func _house(y: Yard,p: Vector2,length: float,width: float,yaw: float,burned: bool,open: bool,hall: bool) -> void:
	var frame := _floor_frame(y,p,yaw)
	var a := length*.5
	var b := width*.5
	var eave := 2.9 if hall else 2.05
	var roof := 3.2 if hall else 2.05
	var wall := "charred" if burned else "daub"
	var timber := "charred" if burned else "wood"
	if y.lod == 2:
		y.model("longhouse",p.x,p.y,yaw,Vector3(length/12,(eave+roof)/4.4,width/5.8),0,burned)
		return
	for sign_x: int in [-1,1]:
		for z in [-b,b]:
			var post := frame*Vector3(sign_x*(a-.25),0,z)
			y.beam(post-Vector3.UP*.45,post+Vector3.UP*eave,.26,.26,timber)
	for z: float in [-b,b]:
		y.beam(frame*Vector3(-a,eave*.5-.24,z),frame*Vector3(a,eave*.5-.24,z),.23,eave+.48,wall)
	for x: float in [-a,a]:
		var gap := .92 if open and x>0 else 0.0
		for sign_z: int in [-1,1]:
			y.beam(frame*Vector3(x,eave*.5-.24,sign_z*gap),frame*Vector3(x,eave*.5-.24,sign_z*b),.22,eave+.48,wall)
		y.beam(frame*Vector3(x,eave,-b),frame*Vector3(x,eave,b),.25,.25,timber)
		var end := frame.translated_local(Vector3(x,eave+roof*.5,0)).rotated_local(Vector3.UP,PI*.5)
		y.piece(_gable,end.scaled_local(Vector3(b*2,roof,.18)),wall,false)
		if y.lod == 0:
			y.beam(frame*Vector3(x+.10*signf(x),eave,0),frame*Vector3(x+.10*signf(x),eave+roof,0),.14,.18,timber,false)
	for sign_z: int in [-1,1]:
		var ridge := frame*Vector3(0,eave+roof,0)
		var lip := frame*Vector3(0,eave-.15,sign_z*(b+.68))
		y.beam(ridge,lip,length+1.5,.28,"charred" if burned else "thatch")
	if y.lod == 0 and open:
		for x: float in [-a*.60,0.0,a*.6]:
			for z: float in [-b*.51,b*.51]:
				y.beam(frame*Vector3(x,-.45,z),frame*Vector3(x,eave+roof*.48,z),.22,.22,timber)
		y.beam(frame*Vector3(-a*.50,.25,-b+.65),frame*Vector3(a*.40,.25,-b+.65),.55,.50,timber)
		if hall:
			y.beam(frame*Vector3(-a+.8,.14,-b+1),frame*Vector3(-a+.8,.14,b-1),1.25,.28,"wood")

static func _granary(y: Yard,p: Vector2,burned: bool) -> void:
	if y.lod == 2:
		y.model("barn",p.x,p.y,0,Vector3.ONE,.7,burned)
		return
	var frame := _floor_frame(y,p,0)
	for x: float in [-1.6,1.6]:
		for z: float in [-1.2,1.2]:
			y.beam(frame*Vector3(x,-.4,z),frame*Vector3(x,1.2,z),.35,.35,"wood")
	y.beam(frame*Vector3(-2,1.75,0),frame*Vector3(2,1.75,0),3.1,1.5,"charred" if burned else "wood")
	for side: int in [-1,1]:
		y.beam(frame*Vector3(0,3.54,0),frame*Vector3(0,2.4,side*1.94),4.5,.2,"thatch")

static func _tower(y: Yard,p: Vector2,burned: bool) -> void:
	var frame := _floor_frame(y,p,0)
	var mat := "charred" if burned else "wood"
	for x: float in [-1.55,1.55]:
		for z: float in [-1.55,1.55]:
			y.beam(frame*Vector3(x,-.7,z),frame*Vector3(x,6.1,z),.32,.32,mat)
	y.beam(frame*Vector3(-1.85,4,0),frame*Vector3(1.85,4,0),3.7,.3,mat)
	for sign_z: int in [-1,1]:
		y.beam(frame*Vector3(-1.65,4.85,sign_z*1.65),frame*Vector3(1.65,4.85,sign_z*1.65),.16,.22,mat)
		y.beam(frame*Vector3(0,7.15,0),frame*Vector3(0,5.95,sign_z*2.15),4.3,.24,"thatch")

static func _furnace(y: Yard,p: Vector2) -> void:
	var frame := _floor_frame(y,p,0)
	var shaft := CylinderMesh.new()
	shaft.radial_segments = 12
	shaft.rings = 0
	shaft.bottom_radius = .79
	shaft.top_radius = .40
	shaft.height = 1.65
	shaft.cap_top = false
	y.piece(shaft,frame.translated_local(Vector3.UP*.8),"clay",true)

static func _smoke(y: Yard,p: Vector2) -> void:
	if _smoke_material == null:
		_smoke_material = ShaderMaterial.new()
		_smoke_material.shader = preload("res://scripts/world/land/kiln_smoke.gdshader")
		_smoke_card.size = Vector2(3.2,6)
	var wisp := MeshInstance3D.new()
	wisp.mesh = _smoke_card
	wisp.material_override = _smoke_material
	wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wisp.position = Vector3(p.x,y.height(p)+4.65,p.y)
	wisp.name = "KilnSmoke"
	y.add_child(wisp,true)

static func _fence(y: Yard,a: Vector2,b: Vector2) -> void:
	var n := ceili(a.distance_to(b)/3.2)
	var prev := Vector3.ZERO
	for i in n+1:
		var p := a.lerp(b,float(i)/n)
		var base := Vector3(p.x,y.height(p),p.y)
		y.beam(base-Vector3.UP*.1,base+Vector3.UP*1.13,.14,.14,"wood")
		if i:
			for h: float in [.42,.85]:
				y.beam(prev+Vector3.UP*h,base+Vector3.UP*h,.095,.12,"wood")
		prev = base

static func _perimeter(y: Yard,r: float) -> void:
	var n := 28
	for i in n:
		# Two openings keep the approach and the fields connected; never seal the ring.
		if i in [6,7,20,21]: continue
		var a := _rim(y,TAU*i/n,r)
		var b := _rim(y,TAU*(i+1)/n,r)
		var k := ceili(a.distance_to(b)/1.44)
		if y.lod != 0:
			y.beam(Vector3(a.x,y.height(a)+1.08,a.y),Vector3(b.x,y.height(b)+1.08,b.y),.33,2.2,"wood",false)
			continue
		for j in k:
			var p := a.lerp(b,(j+.5)/k)
			y.model("pales",p.x,p.y,-rad_to_deg(a.angle_to_point(b)),Vector3(a.distance_to(b)/(k*1.44),1,1))
