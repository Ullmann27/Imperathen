extends RefCounted
## The eastern way out of Valdora. The visible entrance uses the existing
## village floor; the surveyed extension follows the streamed terrain to the
## old quarry and the spur to Weidenhof.

const WestTrail := preload("res://scripts/world/valdora_west_trail.gd")
const Childhood := preload("res://scripts/story/village_childhood.gd")
const Farm := preload("res://scripts/domain/valdora_farm.gd")
const Highroads := preload("res://scripts/world/land/regional_highroads.gd")
const WAYPOINTS: Array[Vector2] = [
	Vector2(46, -13), Vector2(90, -13), Highroads.EAST_FORK,
	Vector2(430, -149), Vector2(620, -238), Vector2(860, -370),
	Vector2(1090, -464), Vector2(1280, -571), Vector2(1500, -750),
]
const ROAD_ID := "home_village__stone_quarry"


static func length_m() -> float:
	var distance := 0.0
	for i in range(1, WAYPOINTS.size()):
		distance += WAYPOINTS[i - 1].distance_to(WAYPOINTS[i])
	return distance


static func map_points() -> Array:
	var points := []
	for waypoint: Vector2 in WAYPOINTS:
		points.append([waypoint.x, 0.0, waypoint.y])
	return points


static func add_entrance(sector: Node3D, sector_size: float) -> void:
	var start := WAYPOINTS[0]
	var entrance_end := WAYPOINTS[1]
	var area := Rect2(Vector2(sector.position.x, sector.position.z), Vector2.ONE * sector_size)
	if not area.has_point(start):
		return
	var entrance := MeshInstance3D.new()
	entrance.name = "EastGateFootpath"
	entrance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ground_strip := PlaneMesh.new()
	ground_strip.size = Vector2(start.distance_to(entrance_end), 2.8)
	entrance.mesh = ground_strip
	var middle := (start + entrance_end) * 0.5
	# 24 mm above the shaded village floor (-0.008 m), without a second body.
	entrance.position = Vector3(middle.x, 0.016, middle.y) - sector.position
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, cull_back;

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float noise_at(vec2 point) {
	vec2 cell = floor(point);
	vec2 t = fract(point);
	t = t * t * (3.0 - 2.0 * t);
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), t.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + 1.0), t.x), t.y);
}

void fragment() {
	vec2 metres = UV * vec2(44.0, 2.8);
	float wander = (noise_at(vec2(metres.x * 0.23, 0.35)) - 0.5) * 0.20;
	float verge = abs(UV.y - 0.5 + wander) * 2.0;
	float edge_noise = (noise_at(metres * 5.0) - 0.5) * 0.52;
	float earth = noise_at(metres * 2.3) * 0.62 + noise_at(metres * 21.0) * 0.38;
	float dirt = clamp(earth + (1.0 - verge) * 0.16, 0.0, 1.0);
	ALBEDO = mix(vec3(0.16, 0.125, 0.075), vec3(0.37, 0.30, 0.20), dirt);
	ROUGHNESS = 0.96;
	ALPHA = (1.0 - smoothstep(0.46, 0.92, verge + edge_noise))
		* smoothstep(0.0, 0.045, UV.x) * (1.0 - smoothstep(0.93, 1.0, UV.x));
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	entrance.material_override = material
	sector.add_child(entrance)


## Fictional wayside settlement on a spur at the third surveyed waypoint.
const HAMLET := Vector2(241,119)
## The walkable side of the stall, inside the actual journey pickup radius.
const BOARDING := Vector2(241,117.25)
const FREIGHT_DESK := Vector2(235.5,115)
const GATE_DEPOT := Vector2(51,-9.6)
const HAMLET_ID := "willow_station"
## Branch from the quarry road through the original PR 261 inn doorway.
const KALKHOF: Array[Vector2] = [WAYPOINTS[3],WAYPOINTS[3]+Vector2(3,9),
	WAYPOINTS[3]+Vector2(16,14),WAYPOINTS[3]+Vector2(16,8)]
const DESTINATIONS := {"mission":"Missionsziel","willow_station":"Weidenhof","stone_quarry":"Alter Steinbruch","home_village":"Valdora","freight_desk":"Ladetisch am Weidenhof","gate_depot":"Empfang am Osttor",
	"kalkhof":"Kalkhof · Herberge",
	"west_wood_edge":"Eichenweg","west_wood_glade":"Westliche Lichtung","west_ridge_outlook":"Felsblick über Valdora",
	"family_home":"Heimat · Familienhaus","wheat_farm":"Weizenhof","wheat_mill":"Handdrehmühle","travel_counter":"Abfahrt · Weidenhof"}
const NEW_EXACT_GOALS := ["home_village","family_home","wheat_farm","wheat_mill","travel_counter"]

static func destination(id: String) -> Vector2:
	if id == "kalkhof":
		return KALKHOF[-1]
	for place: Dictionary in WestTrail.PLACES:
		if place.id == id:
			return Vector2(place.position[0], place.position[2])
	if id == "freight_desk":
		return FREIGHT_DESK+Vector2(0,-1.35)
	if id == "gate_depot":
		return GATE_DEPOT+Vector2(0,-1.35)
	if id == HAMLET_ID:
		return HAMLET
	if id == "stone_quarry":
		return WAYPOINTS[-1]
	if id == "home_village":
		return Vector2.ZERO
	if id == "family_home":
		return Childhood.POINTS.family_entrance
	if id == "wheat_farm":
		return Farm.STATIONS.plot_east.at
	if id == "wheat_mill":
		return Farm.STATIONS.mill.at
	if id == "travel_counter":
		return BOARDING
	return WAYPOINTS[0]


## The old grid doesn't know the new farm furniture and is coarser than
## the entrance cheeks. Finish along the physically swept approaches.
static func approaches(id: String) -> PackedVector2Array:
	match id:
		"family_home": return PackedVector2Array([Vector2(-8.5,18.0),Vector2(-13,18.0),Vector2(-13,15.65)])
		"wheat_farm": return PackedVector2Array([Vector2(10.3,-7.2),Vector2(10.3,-12.7),Vector2(12.5,-13.65)])
		"wheat_mill": return PackedVector2Array([Vector2(15.6,-9.6)])
	return PackedVector2Array()

static func _road_offset(point: Vector2, path: Array[Vector2]) -> float:
	var best_distance := INF
	var best_offset := 0.0
	var offset := 0.0
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		var closest := Geometry2D.get_closest_point_to_segment(point,a,b)
		var distance := point.distance_squared_to(closest)
		if distance < best_distance:
			best_distance = distance
			best_offset = offset + a.distance_to(closest)
		offset += a.distance_to(b)
	return best_offset

static func route_between(start: Vector2, goal: Vector2) -> PackedVector2Array:
	var from_inn := _on_kalkhof_branch(start)
	var to_inn := _on_kalkhof_branch(goal)
	if from_inn == to_inn:
		return _along(start,goal,KALKHOF if from_inn else WAYPOINTS)
	var first := _along(start,KALKHOF[0],KALKHOF if from_inn else WAYPOINTS)
	first.append_array(_along(KALKHOF[0],goal,KALKHOF if to_inn else WAYPOINTS))
	return first

static func _on_kalkhof_branch(point: Vector2) -> bool:
	if point.distance_squared_to(KALKHOF[0]) > 33*33: return false
	var main_distance := INF
	for i in range(1,WAYPOINTS.size()):
		main_distance = minf(main_distance,point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,WAYPOINTS[i-1],WAYPOINTS[i])))
	for i in range(1,KALKHOF.size()):
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,KALKHOF[i-1],KALKHOF[i])) < main_distance:
			return true
	return false

static func _along(start: Vector2, goal: Vector2, path: Array[Vector2]) -> PackedVector2Array:
	var a := _road_offset(start,path)
	var b := _road_offset(goal,path)
	if a > b:
		var reversed := _along(goal,start,path)
		reversed.reverse()
		return reversed
	var line := PackedVector2Array([start])
	var offset := 0.0
	for i in range(1,path.size()):
		var prev := path[i-1]
		var next := path[i]
		var length := prev.distance_to(next)
		if a >= offset and a < offset + length:
			line.append(prev.lerp(next,(a-offset)/length))
		if offset+length > a and offset+length <= b:
			line.append(next)
		if b >= offset and b < offset+length:
			line.append(prev.lerp(next,(b-offset)/length))
		offset += length
	line.append(goal)
	return line

## Extend the dirt strip across the actual streamed collision terrain. Only
## segments whose midpoint belongs to this sector are built, including the spur.
## Half width of the drawn cart-track tread (add_tracks: alpha 0 at 1.5 m).
const TRACK_TREAD_HALF_M := 1.5


## Every regional cart-track segment [a, b] that add_tracks draws: the
## quarry footpath, the spur to the hamlet and the highroads.
static func track_links(highroads: Array = []) -> Array:
	var links: Array = []
	for i in range(2, WAYPOINTS.size()):
		links.append([WAYPOINTS[i-1],WAYPOINTS[i]])
	links.append([WAYPOINTS[2],HAMLET])
	links.append_array(highroads)
	return links


static func add_tracks(sector: Node3D, size_m: float, height: Callable, highroads: Array = []) -> void:
	var area := Rect2(Vector2(sector.position.x,sector.position.z),Vector2.ONE*size_m)
	var triangles := SurfaceTool.new()
	triangles.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for link: Array in track_links(highroads):
		var a: Vector2 = link[0]
		var b: Vector2 = link[1]
		if not Rect2(a,Vector2.ZERO).expand(b).grow(2.0).intersects(area):
			continue
		var side := a.direction_to(b).orthogonal()
		var parts := ceili(a.distance_to(b)/3.0)
		var reach := area.size.length()*.5+4
		var along := (area.get_center()-a).dot(a.direction_to(b))
		var step_m := a.distance_to(b)/parts
		for i in range(maxi(0,floori((along-reach)/step_m)),mini(parts,ceili((along+reach)/step_m))):
			var p := a.lerp(b,float(i)/parts)
			var q := a.lerp(b,float(i+1)/parts)
			if not area.has_point((p+q)*0.5):
				continue
			var edges := [-1.5,-1.14,-.61,.61,1.14,1.5]
			for j in range(edges.size()-1):
				for uv: Vector2 in [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
					var lateral: float = edges[j+int(uv.y)]
					var corner := p.lerp(q,uv.x)+side*lateral
					var ground := float(height.call(corner))
					var shade := .82 if is_equal_approx(absf(lateral),.61) else .97
					triangles.set_color(Color(shade,shade,shade,0 if absf(lateral)>=1.5 else .94))
					triangles.set_uv(corner*.38)
					triangles.set_normal(Vector3.UP)
					triangles.add_vertex(Vector3(corner.x, ground + .044,corner.y)-sector.position)
				count += 1
	if not count:
		return
	var strip := MeshInstance3D.new()
	strip.name = "CartTrack"
	strip.mesh = triangles.commit()
	var earth := StandardMaterial3D.new()
	earth.albedo_texture = preload("res://assets/village/track_color.png")
	earth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	earth.vertex_color_use_as_albedo = true
	earth.roughness = .98
	strip.material_override = earth
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sector.add_child(strip)
