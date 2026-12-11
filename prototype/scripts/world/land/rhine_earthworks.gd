extends RefCounted
## Only ground tiles intersecting a trench or a workshop pit get a finer mesh.
const Plan := preload("res://scripts/world/world_stream_plan.gd")
const DIVISIONS := 16

static func radius(houses: int) -> float:
	return maxf(24,ceili(houses/3.0)*33.0/TAU)

static func rim(center: Vector2,angle: float,r: float) -> Vector2:
	var axes := Vector2(.76,1.26) if Plan.Relief.shore(center).x < 350 else Vector2(1.13,.91)
	var phase := fmod(center.x*.01,TAU)
	return Vector2.from_angle(angle)*axes*r*(1+.07*sin(3*angle+phase)+.04*cos(5*angle-phase))

static func sectors(sites: Dictionary) -> Dictionary:
	var result := {}
	for site: Dictionary in sites.values():
		var center: Vector2 = site.center
		var r := radius(int(site.counts.longhouse))
		for i in int(site.counts.smithy):
			var pit := center+Vector2(10+i*9,8)
			_add(result,{"pit":pit,"bounds":Rect2(pit-Vector2(3.2,2.4),Vector2(7.7,4.8))})
		for ring in int(site.counts.palisade):
			for j in 28:
				if j in [6,7,20,21]: continue
				var a := center+rim(center,TAU*j/28,r+24.5+ring*4)
				var b := center+rim(center,TAU*(j+1)/28,r+24.5+ring*4)
				_add(result,{"a":a,"b":b,"bounds":Rect2(a,Vector2.ZERO).expand(b).grow(2.3)})
	return result

static func _add(result: Dictionary,cut: Dictionary) -> void:
	var bounds: Rect2 = cut.bounds
	var first := Plan.sector_for_position(Vector3(bounds.position.x,0,bounds.position.y))
	var last := Plan.sector_for_position(Vector3(bounds.end.x,0,bounds.end.y))
	for z in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var id := Plan.sector_id(Vector2i(x,z))
			if not result.has(id): result[id] = []
			result[id].append(cut)

static func depth(p: Vector2,cuts: Array) -> float:
	var d := 0.0
	for cut: Dictionary in cuts:
		if not cut.bounds.has_point(p): continue
		if cut.has("pit"):
			var q: Vector2 = p-cut.pit
			# The eastern end slopes gently up through the actual doorway.
			var width := 1.0-smoothstep(1.35,2.35,absf(q.y))
			d = maxf(d,.59*width*smoothstep(-3.2,-1.9,q.x)*(1.0-smoothstep(1.2,4.5,q.x)))
		else:
			var nearest := Geometry2D.get_closest_point_to_segment(p,cut.a,cut.b)
			d = maxf(d,.9*(1.0-smoothstep(.35,2.3,p.distance_to(nearest))))
	return d

static func triangle(a: float,b: float,c: float,d: float,f: Vector2) -> float:
	return a+(b-a)*f.x+(c-a)*f.y if f.x+f.y<=1 else d+(c-d)*(1-f.x)+(b-d)*(1-f.y)

static func append_tile(mesh: SurfaceTool,tile_id: int,p: Vector2,cell_origin: Vector2,size_m: float,h: Vector4,cuts: Array) -> void:
	var first := tile_id*(DIVISIONS+1)*(DIVISIONS+1)
	for z in DIVISIONS+1:
		for x in DIVISIONS+1:
			var f := Vector2(x,z)/DIVISIONS
			var at := p+f*size_m
			var y := triangle(h.x,h.y,h.z,h.w,f)-depth(at,cuts)
			var grade := Vector2(h.y-h.x,h.z-h.x)/size_m if f.x+f.y<=1 else Vector2(h.w-h.z,h.w-h.y)/size_m
			grade -= Vector2(depth(at+Vector2.RIGHT*.25,cuts)-depth(at-Vector2.RIGHT*.25,cuts),
				depth(at+Vector2.DOWN*.25,cuts)-depth(at-Vector2.DOWN*.25,cuts))/.5
			mesh.set_normal(Vector3(-grade.x,1,-grade.y).normalized())
			mesh.set_color(Color(0,0,0))
			mesh.set_uv(at*.04)
			mesh.add_vertex(Vector3(at.x-cell_origin.x,y-.06,at.y-cell_origin.y))
	for z in DIVISIONS:
		for x in DIVISIONS:
			var i := z*(DIVISIONS+1)+x
			for v: int in [i,i+1,i+DIVISIONS+1,i+1,i+DIVISIONS+2,i+DIVISIONS+1]:
				mesh.add_index(first+v)
