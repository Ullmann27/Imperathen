extends RefCounted
## Cartography in world X/Z metres. Both relief layers sample the terrain used by Godot.
const Plan := preload("res://scripts/world/world_stream_plan.gd")
const Trail := preload("res://scripts/world/valdora_west_trail.gd")
const Footpath := preload("res://scripts/world/regional_footpath.gd")
const Woods := preload("res://scripts/world/valdora_west_woods.gd")
const REGION := Rect2(-Plan.WORLD_HALF_M, -Plan.WORLD_HALF_M, Plan.WORLD_SIZE_M, Plan.WORLD_SIZE_M)
const DISTRICT := Rect2(-1260, -1170, 3200, 2000)
const INK := Color("#253a33")
const CREAM := Color("#fff1cc")
const WATER := Color("#387477")
const SUPPLY := Color("#80502f")
const FOREST := Color("#365942")
const TONES := {
	"forest": Color("#98aa87"), "highland": Color("#c2b699"),
	"river": Color("#bdc0a3"), "coast": Color("#c1c6ab"),
	"quarry": Color("#c5b7a0"), "farmland": Color("#c9bf9f"),
	"wetland": Color("#abba9b"), "valley": Color("#c4bc9b"),
}
static var _textures := {}
static var _places: Array[Dictionary] = []

static func places(view: Dictionary = {}) -> Array[Dictionary]:
	if _places.is_empty():
		for place: Dictionary in Plan.POIS:
			var item := place.duplicate()
			if item.id == "home_village":
				item.name = "Valdora"
			_places.append(item)
		_places.append_array(Trail.landscape_places())
		for entry: Array in [["freight_desk","Ladetisch","supply",Footpath.FREIGHT_DESK],
				["gate_depot","Depot am Osttor","supply",Footpath.GATE_DEPOT],
				["western_lake","Westlicher Bergsee","water",Plan.Relief.WEST_LAKE],
				["east_road_ford","Furt an der Oststraße","ford",Vector2(1172,-510)],
				["alpine_spring","Quelle im Hochtal","water",Plan.Relief.ALPINE_SPRING],
				["western_ford","Furt am Seeabfluss","ford",Vector2(Plan.Relief.tributary_x(Plan.Relief.WEST_FORD_Z),Plan.Relief.WEST_FORD_Z)],
				["river_lake","See am Flussursprung","water",Plan.Relief.HEADWATER],
				["willow_spring","Weidenquelle","water",Plan.SPRING]]:
			var pos: Vector2 = entry[3]
			_places.append({"id":entry[0],"name":entry[1],"kind":entry[2],
				"position":[pos.x,0.0,pos.y],"content_status":"built_landscape"})
		for entry: Array in [["family_home","Familienhaus","home","map_home"],
				["wheat_farm","Weizenhof","agriculture","map_farm"],
				["wheat_mill","Handdrehmühle","mill","map_farm"]]:
			var pos := Footpath.destination(entry[0])
			_places.append({"id":entry[0],"name":entry[1],"kind":entry[2],"view_flag":entry[3],
				"position":[pos.x,0.0,pos.y],"content_status":"built_landscape"})
	if not view.get("tribal_places",[]).is_empty():
		var current := _places.duplicate()
		current.append_array(view.tribal_places)
		return current
	return _places

static func position(place: Dictionary) -> Vector2:
	return Vector2(place.position[0], place.position[2])

static func visible_at(place: Dictionary, level: int) -> bool:
	if place.content_status == "planned":
		return level >= 2
	if place.kind in ["supply", "water", "glade", "wood_edge"]:
		return level <= 2
	if place.kind in ["home","agriculture","mill"]:
		return level == 0
	return level <= 3 or place.kind in ["village","town","port","fort"]

static func listed(place: Dictionary, view: Dictionary) -> bool:
	return not place.has("view_flag") or bool(view.get(place.view_flag,false))

static func _biome_ink(at: Vector2) -> Color:
	var x := 0 if at.x < 0 else 1
	var y := 0 if at.y < 0 else 1
	var boundary := Vector2(-4000 if x == 0 else 4000,-4000 if y == 0 else 4000)
	var tx := smoothstep(boundary.x-1200,boundary.x+1200,at.x)
	var ty := smoothstep(boundary.y-1200,boundary.y+1200,at.y)
	var nw: Color = TONES[Plan.REGION_BIOMES[y][x]]
	var ne: Color = TONES[Plan.REGION_BIOMES[y][x+1]]
	var sw: Color = TONES[Plan.REGION_BIOMES[y+1][x]]
	var se: Color = TONES[Plan.REGION_BIOMES[y+1][x+1]]
	return nw.lerp(ne,tx).lerp(sw.lerp(se,tx),ty)

static func relief(bounds: Rect2) -> Texture2D:
	if _textures.has(bounds):
		return _textures[bounds]
	var local := bounds == DISTRICT
	var dims := Vector2i(480,300) if local else Vector2i(480,480)
	var step := bounds.size / Vector2(dims)
	var heights := PackedFloat32Array()
	heights.resize((dims.x + 1) * (dims.y + 1))
	for y in range(dims.y + 1):
		for x in range(dims.x + 1):
			heights[y*(dims.x+1)+x] = Plan.terrain_height(bounds.position+(Vector2(x,y)+Vector2(.5,.5))*step)
	var img := Image.create_empty(dims.x, dims.y, false, Image.FORMAT_RGBA8)
	var contour := 8.0 if local else 32.0
	for y in dims.y:
		for x in dims.x:
			var i := y*(dims.x+1)+x
			var h := heights[i]
			var east := heights[i+1]-h
			var south := heights[i+dims.x+1]-h
			var at := bounds.position+(Vector2(x,y)+Vector2(.5,.5))*step
			var base := _biome_ink(at)
			base = base.lerp(FOREST, Plan.Relief.woodland(at) * .65)
			if local and Woods.WOOD.has_point(at):
				base = base.lerp(Color("#778e66"),Woods.ground_tint(at).r)
			var slope := clampf((east/step.x + south/step.y)*1.6,-.24,.24)
			var paper := .018 * sin(float(x*13+y*7)) * cos(float(y*17+x))
			base = base.lerp(Color("#f7e7c7"), clampf(h/360.0,0,.68))
			base = base.lerp(Color("#edeae4"), smoothstep(420,Plan.Relief.RIDGE_LIMIT_M,h))
			var light := slope+paper
			base = base.lightened(light) if light > 0 else base.darkened(-light)
			var spread := maxf(absf(east),absf(south))
			if spread > .12:
				var distance := absf(fposmod(h+.5*contour,contour)-.5*contour)
				base = base.lerp(INK, .26 * (1.0-smoothstep(0.0,spread*.85,distance)))
			var water := Plan.Relief.shore(at)
			if water.x < 0 and h <= water.y:
				base = Color("#84aaa5").lerp(WATER, smoothstep(0, 4, water.y - h))
			if local:
				var margin := mini(mini(x,dims.x-1-x),mini(y,dims.y-1-y))
				base.a = smoothstep(0.0,18.0,margin)
			img.set_pixel(x,y,base)
	var texture := ImageTexture.create_from_image(img)
	_textures[bounds] = texture
	return texture

static func symbol(c: Control, at: Vector2, kind: String, planned: bool, selected: bool) -> void:
	var color := INK
	if kind == "water":
		color = WATER
	elif kind in ["supply","agriculture","mill"]:
		color = SUPPLY
	elif kind in ["wood_edge","glade","lookout"]:
		color = FOREST
	if planned:
		color = Color("#646757")
	if selected:
		c.draw_circle(at,13.5,Color("#f8c763"),true,-1,true)
	c.draw_circle(at,10.5,CREAM,true,-1,true)
	c.draw_circle(at,9,color,true,-1,true)
	var line := CREAM
	match kind:
		"town","village","hamlet","port","fort","home":
			c.draw_polyline(PackedVector2Array([at+Vector2(-6,0),at+Vector2(0,-5),at+Vector2(6,0)]),line,1.7,true)
			c.draw_rect(Rect2(at+Vector2(-4,0),Vector2(8,5)),line)
			c.draw_rect(Rect2(at+Vector2(-1,2),Vector2(2,3)),color)
		"supply":
			c.draw_rect(Rect2(at-Vector2(5,4),Vector2(10,8)),line,false,1.5)
			c.draw_line(at-Vector2(4,3),at+Vector2(4,3),line,1.5,true)
			c.draw_line(at+Vector2(-4,3),at+Vector2(4,-3),line,1.5,true)
		"agriculture":
			for x: float in [-3.0,0.0,3.0]:
				c.draw_line(at+Vector2(x-2,4),at+Vector2(x+2,-4),line,1.45,true)
		"mill":
			c.draw_arc(at,4.2,0,TAU,16,line,1.5,true)
			c.draw_circle(at,1.3,line,true,-1,true)
			c.draw_line(at+Vector2(3.2,-2.5),at+Vector2(6,-5),line,1.5,true)
		"water":
			c.draw_colored_polygon(PackedVector2Array([at+Vector2(0,-6),at+Vector2(4,1),at+Vector2(-4,1)]),line)
			c.draw_circle(at+Vector2(0,1),4,line,true,-1,true)
		"wood_edge","glade","woodcamp":
			c.draw_colored_polygon(PackedVector2Array([at+Vector2(0,-6),at+Vector2(5,3),at+Vector2(-5,3)]),line)
			c.draw_line(at+Vector2(0,3),at+Vector2(0,6),line,2)
		"quarry","pass","lookout":
			c.draw_polyline(PackedVector2Array([at+Vector2(-6,4),at+Vector2(-1,-4),at+Vector2(2,1),at+Vector2(4,-2),at+Vector2(6,4)]),line,1.6,true)
		_:
			c.draw_arc(at,3.8,0,TAU,16,line,2,true)
