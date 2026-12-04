extends RefCounted
## Fictional regional drainage. X/Z metres; negative shore distance is water.
const HEADWATER := Vector2(5000, -5800)
const WEST_LAKE := Vector2(-17200, -6400)
const BRIDGE := Vector2(750, 1750)
const FORD := Vector2(-8500, 9500)
const WEST_FORD_Z := -1500.0
const EAST_FORD_START := Vector2(1090,-464)
const EAST_FORD_END := Vector2(1280,-571)
const WEST_BANK := EAST_FORD_START + (Vector2(860,-370) - EAST_FORD_START) * .32
const EAST_BANK := EAST_FORD_END + (Vector2(1500,-750) - EAST_FORD_END) * .18
const WOOD_GLADE := Vector2(-4330,-5925)
const RIDGE_LIMIT_M := 1680.0
const ALPINE_SPRING := Vector2(3700,-10400)

## Protected authored footprint, including the complete winding quarry road.
## Fade beyond its perimeter rather than clipping the height field at an edge.
static func landscape_weight(p: Vector2) -> float:
	var nearest := p.clamp(Vector2(-190,-850), Vector2(1630,310))
	return smoothstep(0, 400, p.distance_to(nearest))

static func alpine_brook(z: float) -> Vector2:
	var end := HEADWATER - Vector2(0,860)
	var t := clampf(inverse_lerp(ALPINE_SPRING.y,end.y,z),0,1)
	return Vector2(_reach(z,ALPINE_SPRING,end,220), lerpf(640,(15500-HEADWATER.y)*.0014,smoothstep(0,1,t)))

static func _reach(z: float, start: Vector2, end: Vector2, bend: float) -> float:
	var t := clampf((z - start.y) / (end.y - start.y), 0.0, 1.0)
	return lerpf(start.x, end.x, smoothstep(0.0, 1.0, t)) + bend * sin(TAU * t) * sin(PI * t)

static func river_x(z: float) -> float:
	if z < BRIDGE.y:
		return _reach(z, HEADWATER, BRIDGE, 640.0)
	if z < FORD.y:
		return _reach(z, BRIDGE, FORD, -730.0)
	return _reach(z, FORD, Vector2(-6500, 17800), 950.0)

static func tributary_x(z: float) -> float:
	return _reach(z, WEST_LAKE, FORD, -820.0)

static func woodland(p: Vector2) -> float:
	var d := minf(((p - Vector2(-4300,-5900)) / Vector2(2600,1250)).length(),
		((p - Vector2(9300,-4600)) / Vector2(3300,2050)).length())
	var opening := minf(p.distance_to(WOOD_GLADE),p.distance_to(Vector2(9360,-4550)))
	return (1.0-smoothstep(.62,1.0,d+.09*sin(p.x*.003)*cos(p.y*.004)))*smoothstep(17,35,opening)

static func _lake(p: Vector2, center: Vector2, radii: Vector2, level: float) -> Vector2:
	var d := (p - center) / radii
	return Vector2((d.length() - 1.0 + .045 * sin(d.x * 5.0) * cos(d.y * 4.0)) * radii.y, level)

static func shore(p: Vector2) -> Vector2:
	var coast := 14200.0 - .18 * p.x + 450.0 * sin(p.x * .00048)
	var water := Vector2(coast - p.y, 0)
	if p.y < HEADWATER.y and p.y > ALPINE_SPRING.y - 600:
		var brook := alpine_brook(p.y)
		var distance := Vector2(p.x-brook.x,minf(0,p.y-ALPINE_SPRING.y)).length()
		water = Vector2(distance-32,brook.y)
	if p.y >= HEADWATER.y:
		var width := lerpf(19, 62, smoothstep(0, 190, absf(p.y - BRIDGE.y)))
		var river := Vector2(absf(p.x - river_x(p.y)) - width, maxf(0.0, (15500 - p.y) * .0014))
		if river.x < water.x:
			water = river
	if p.y >= WEST_LAKE.y and p.y <= FORD.y:
		var t := inverse_lerp(WEST_LAKE.y, FORD.y, p.y)
		var branch := Vector2(absf(p.x - tributary_x(p.y)) - 34.0, lerpf(46.0, (15500 - FORD.y) * .0014, t))
		if branch.x < water.x:
			water = branch
	var lake := _lake(p, HEADWATER, Vector2(1320, 880), (15500 - HEADWATER.y) * .0014)
	if lake.x < water.x:
		water = lake
	lake = _lake(p, WEST_LAKE, Vector2(940, 510), 46.0)
	return lake if lake.x < water.x else water

static func sculpt(p: Vector2, original: float) -> float:
	var axis := -9350.0 + .075 * p.x + 650.0 * sin((p.x + 9500.0) * TAU / 20000.0)
	var flank := 1.0 - smoothstep(0, 4200, absf(p.y - axis))
	var saddle := smoothstep(0, 1750, minf(absf(p.x + 9500), absf(p.x - 10500)))
	var spur := .82 + .18 * sin(.0016 * p.x + sin(.0014 * p.y))
	var h := lerpf(original, 75.0 + 240.0 * saddle * spur, flank * flank)
	var weight := landscape_weight(p)
	var alpine_flank := 1.0 - smoothstep(0,2350,absf(p.y-axis))
	var summit := lerpf(730,RIDGE_LIMIT_M,saddle*spur)
	h = lerpf(h,summit,weight*alpine_flank)
	var water := shore(p)
	if p.y < HEADWATER.y+1200 and p.y > ALPINE_SPRING.y-2500 and absf(p.x-HEADWATER.x)<3500:
		# A broad glacial valley, not a narrow slot cut into a summit.
		var brook := alpine_brook(p.y)
		var distance := Vector2(p.x-brook.x,minf(0,p.y-ALPINE_SPRING.y)).length()
		var valley := (1.0-smoothstep(150,1850,distance))*(1.0-smoothstep(HEADWATER.y,HEADWATER.y+1200,p.y))
		h = lerpf(h,brook.y+minf(distance,200)*.06,valley*weight)
	if water.x >= 410.0:
		return h
	var ford := 1.0 - smoothstep(8.0, 95.0, absf(p.y - FORD.y))
	ford *= 1.0 - smoothstep(200, 400, absf(p.x - FORD.x))
	var west_ford := (1.0 - smoothstep(12, 100, absf(p.y - WEST_FORD_Z))) * (1.0 - smoothstep(120, 300, absf(p.x - tributary_x(WEST_FORD_Z))))
	var depth := lerpf(3.8, .25, maxf(ford, west_ford))
	# Cover a full collision triangle on either side of the surveyed road.
	# Otherwise the 20.83 m terrain lattice interpolates the deep channel
	# back across the route even if its analytic centre line is shallow.
	var offset := p.distance_to(Geometry2D.get_closest_point_to_segment(p, WEST_BANK, EAST_BANK))
	depth = lerpf(.18, depth, smoothstep(32, 75, offset))
	var bed := water.y - depth * smoothstep(0.0, 26.0, -water.x)
	var bank := minf(12.0, maxf(0, water.x) * .095)
	return lerpf(bed + bank, h, smoothstep(125, 410, water.x))
