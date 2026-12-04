extends RefCounted

const Relief := preload("res://scripts/world/land/regional_relief.gd")
const Grove := preload("res://scripts/world/valdora_west_woods.gd")
const Road := preload("res://scripts/world/regional_footpath.gd")
## Along-road metres; neither the spring, the waystation nor the inn sits in a stand.
const STANDS := [{"leg":1,"start_m":50,"end_m":125,"width":23}, {"leg":2,"start_m":64,"end_m":222,"width":30}]
static var _trunk: CylinderShape3D

static func add_cell(cell: Node3D, size_m: float, surface: Callable) -> void:
	var origin := Vector2(cell.position.x,cell.position.z)
	var area := Rect2(origin,Vector2.ONE*size_m)
	var stems: Array[Transform3D] = []
	var batch := {}
	_road_verges(cell,area,surface,batch,stems)
	_backwoods(cell,area,surface,batch,stems)
	install_grove(cell,batch,stems)

static func install_grove(cell: Node3D, batch: Dictionary, stems: Array[Transform3D]) -> void:
	if batch.is_empty(): return
	var grove := Node3D.new()
	grove.name = "RegionalGrove"
	cell.add_child(grove)
	grove.set_meta("triangles",Grove.draw_batches(grove,batch))
	grove.set_meta("stems",stems)

static func _road_verges(cell: Node3D, area: Rect2, surface: Callable, batch: Dictionary, stems: Array[Transform3D]) -> void:
	for stand: Dictionary in STANDS:
		var anchor := Road.WAYPOINTS[int(stand.leg)]
		var forward := anchor.direction_to(Road.WAYPOINTS[int(stand.leg)+1])
		var start := anchor+forward*float(stand.start_m)
		var length := float(stand.end_m)-float(stand.start_m)
		var width := float(stand.width)
		if not Rect2(start,Vector2.ZERO).expand(start+forward*length).grow(width+2).intersects(area): continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 580400 + int(stand.leg)
		for shrub: bool in [false,true]:
			var spacing := 5.2 if shrub else 7.3
			for row in floori(length/spacing):
				for side: int in [-1,1]:
					for col in floori(width/spacing):
						var along := (row+rng.randf_range(.12,.88))*spacing
						var across := 4.5+(col+rng.randf_range(.05,.95))*spacing
						var at := start+forward*along+forward.orthogonal()*side*across
						var rim := smoothstep(0,14,minf(along,length-along))
						var thinning := rng.randf()
						var species := ("corylus_avellana" if thinning<.6 else "crataegus_monogyna") if shrub else ("quercus_robur" if thinning<.5 else "carpinus_betulus")
						var factor := rng.randf_range(.50,.84) if shrub else rng.randf_range(.78,1.12)
						var yaw := rng.randf_range(-PI,PI)
						if not area.has_point(at) or across>width*(.58+.42*rim) or thinning>.93: continue
						# Narrow on one side before the inn, so the walker sees the roof return.
						if side==1 and int(stand.leg)==2 and along>length*.7 and across<14: continue
						Grove.add_plant(batch,stems,cell.position,at,surface,species,factor,2 if across<12 else 3,yaw,not shrub)

static func _backwoods(cell: Node3D, area: Rect2, surface: Callable, batch: Dictionary, stems: Array[Transform3D]) -> void:
	var origin := area.position
	var size_m := area.size.x
	# Don't discard an entire sector just because its centre falls in a glade.
	if Relief.woodland(area.get_center())<=.01 and Relief.woodland(origin)<=.01 and Relief.woodland(area.end)<=.01 and Relief.woodland(origin+Vector2.RIGHT*size_m)<=.01 and Relief.woodland(origin+Vector2.DOWN*size_m)<=.01:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(origin))
	for row in 12:
		for column in 12:
			var at := origin+(Vector2(column,row)+Vector2(rng.randf_range(.1,.9),rng.randf_range(.1,.9)))*size_m/12
			var cover := Relief.woodland(at)
			if rng.randf() >= cover or Relief.shore(at).x<6: continue
			var select := rng.randf()
			var shrub := select<.20
			var species := "corylus_avellana" if shrub else ("carpinus_betulus" if select<.48 else ("quercus_robur" if at.x<0 else "quercus_cerris"))
			var scale3 := rng.randf_range(.5,.85) if shrub else rng.randf_range(.72,1.18)
			var lod := 2 if at.distance_to(Relief.WOOD_GLADE)<70 else 3
			Grove.add_plant(batch,stems,cell.position,at,surface,species,scale3,lod,rng.randf_range(-PI,PI),not shrub)

static func collision(cell: Node3D, enabled: bool) -> void:
	var grove := cell.get_node_or_null("RegionalGrove")
	if grove == null: return
	var old := grove.get_node_or_null("Trunks")
	if old:
		if not enabled: old.free()
		return
	if not enabled: return
	if _trunk == null:
		_trunk = CylinderShape3D.new()
		_trunk.radius = .31
		_trunk.height = 2.7
	var body := StaticBody3D.new()
	body.name = "Trunks"
	body.collision_mask = 0
	for pose: Transform3D in grove.get_meta("stems"):
		var shape := CollisionShape3D.new()
		shape.shape = _trunk
		shape.transform = pose
		body.add_child(shape)
	grove.add_child(body)
