extends CanvasLayer
## An independent camera in its own World3D. No player, clock, horse, purchase or save.
signal leave_requested
signal walk_requested(place: String)
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const Far := preload("res://scripts/world/land/far_relief.gd")
const Settlements := preload("res://scripts/world/land/regional_settlements.gd")
const City := preload("res://scripts/world/city_exploration.gd")
const Look := preload("res://scripts/rendering/village_look.gd")
const Pad := preload("res://scripts/ui/touch_pad.gd")
const TouchLook := preload("res://scripts/ui/touch_look.gd")
var profile := "low"
var tribes := {}
var first_place := "kalkhof"
var allow_city_walk := true
var camera := Camera3D.new()
var region := Node3D.new()
var land := Terrain.new()
var far_land := Far.new()
var yards := Settlements.new()
var stage := Node3D.new()
var rome: Node3D
var country: City.Outskirts
var stops := {}
var selected := ""
var focus := Vector2.ZERO
var distance := 55.0
var yaw := .58
var tilt := .44
var index := OptionButton.new()
var caption := Label.new()
var walk := Button.new()
var pad := Pad.new()
var look := TouchLook.new()
var hud := Control.new()
var sun := DirectionalLight3D.new()
var regional_light := Environment.new()
var city_light: Environment
var sky := ShaderMaterial.new()

func _ready() -> void:
	layer = 50
	var frame := SubViewportContainer.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d = true
	view.gui_disable_input = true
	frame.add_child(view)
	view.add_child(stage)
	stage.add_child(camera)
	camera.far = Far.CAMERA_FAR_M
	camera.current = true
	stage.add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 105
	sky.shader = preload("res://scripts/world/village/clouds.gdshader")
	sky.set_shader_parameter("cloud_field",preload("res://assets/village/sky_clouds.png"))
	Look.configure_environment(regional_light,sky)
	stage.add_child(region)
	for part: Node3D in [land,far_land,yards]: region.add_child(part)
	yards.ground_changed.connect(land.set_earthworks)
	yards.sync_tribes(tribes)
	for poi: Dictionary in Terrain.Plan.POIS:
		if poi.content_status in ["built_settlement","built_landscape","inhabited_waystation","visible_workplace"]:
			stops[poi.id] = {"title":poi.name,"at":Vector2(poi.position[0],poi.position[2])}
	for pin: Dictionary in yards.pins:
		stops[pin.id] = {"title":pin.name,"at":Vector2(pin.position[0],pin.position[2])}
	var road := Terrain.Footpath.WAYPOINTS
	stops.road_wood = {"title":"Waldweg zum Kalkhof","at":road[2]+road[2].direction_to(road[3])*145}
	stops.headwater = {"title":"See am Gebirgsfuß","at":Terrain.Plan.Relief.HEADWATER+Vector2(1000,470)}
	stops.rome_forum = {"title":"Rom · Forum · 100 n. Chr.","at":Vector2(-40,-83)}
	stops.rome_arena = {"title":"Rom · Kolosseum · 100 n. Chr.","at":Vector2(181,-42)}
	stops.rome_farm = {"title":"Rom · Straße zum Gutshof","at":City.Outskirts.FARM}
	stops.rome_quarry = {"title":"Rom · Dorf an der Oststraße","at":City.Outskirts.QUARRY}
	_controls()
	select_place(first_place)

func _controls() -> void:
	add_child(hud)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_layout)
	_layout()
	var safe := MarginContainer.new()
	hud.add_child(safe)
	safe.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	safe.add_theme_constant_override("margin_left",12)
	safe.add_theme_constant_override("margin_top",8)
	var column := VBoxContainer.new()
	safe.add_child(column)
	var bar := HFlowContainer.new()
	column.add_child(bar)
	bar.add_child(index)
	index.custom_minimum_size.y = 48
	for id: String in stops:
		index.add_item(stops[id].title)
		index.set_item_metadata(index.item_count-1,id)
	index.item_selected.connect(func(i: int): select_place(index.get_item_metadata(i)))
	_button(bar,"SurveyRange","Nähe / Überblick",func(): distance = 115 if distance<45 else 15; _pose())
	_button(bar,"SurveyEpoch","Stadt ↔ Land",func(): select_place("river_town" if selected.begins_with("rome_") else "rome_forum"))
	walk.name = "SurveyWalk"
	walk.text = "Hier mit Figur gehen"
	walk.custom_minimum_size.y = 48
	walk.disabled = not City.can_tour_architecture()
	walk.pressed.connect(func(): walk_requested.emit(selected))
	bar.add_child(walk)
	_button(bar,"SurveyBack","Zurück",func(): leave_requested.emit())
	column.add_child(caption)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_constant_override("outline_size",5)
	add_child(look)
	look.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	look.look_changed.connect(_turn)
	look.zoom_changed.connect(func(factor: float): distance=clampf(distance*factor,5,320); _pose())
	hud.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	pad.offset_left=14
	pad.offset_top=-112
	pad.offset_right=112
	pad.offset_bottom=-14

func _layout() -> void:
	var area := City.SafeArea.for_viewport(get_viewport())
	hud.position = area.position
	hud.size = area.size

func _button(bar: Control,id: String,text: String,action: Callable) -> void:
	var b := Button.new()
	b.name = id
	b.text = text
	b.custom_minimum_size.y = 48
	bar.add_child(b)
	b.pressed.connect(action)

func select_place(id: String) -> void:
	if not stops.has(id):
		push_error("Unbekanntes Besichtigungsziel: "+id)
		return
	var imperial := id.begins_with("rome_")
	if imperial and rome==null:
		var jdn := City.Calendar.to_jdn(100,6,1)
		rome = City.dated_city(jdn,true,{})
		if rome==null:
			caption.text = "Das originale Stadtmodell ist nicht installiert."
			return
		stage.add_child(rome)
		City.tune_forum_mortar(rome)
		City.add_monument(rome,profile,jdn)
		country = City.Outskirts.new()
		rome.add_child(country)
	selected = id
	if imperial:
		if city_light==null: city_light = City.VivaAtmosphere.environment(profile)
		camera.environment = city_light
		City.VivaAtmosphere.configure_sun(sun,profile)
		yards.unload()
	else:
		camera.environment = regional_light
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 105
		Look.apply_season_light(0,sun,regional_light,sky)
		Look.apply_solar_time(15,0,sun,regional_light,sky)
	region.visible = not imperial
	if rome!=null: rome.visible = imperial
	focus = stops[id].at
	distance = 160 if id=="rome_arena" else (95 if id in ["rome_forum","river_town"] else 52)
	yaw = .58
	tilt = .46
	if id=="rome_forum":
		yaw = .25
		distance = 72
		tilt = .27
	if id=="road_wood":
		var axis := Terrain.Footpath.WAYPOINTS[2].direction_to(Terrain.Footpath.WAYPOINTS[3])
		yaw = atan2(-axis.x,-axis.y)
		distance = 10
		tilt = .14
	for i in index.item_count:
		if index.get_item_metadata(i)==id: index.select(i)
	caption.text = ("Rom · 100 n. Chr." if imperial else "Regionalwelt · 58 v. Chr.")+"   |   Nur Kamera · Ziehen: drehen · Stick/WASD: fliegen"
	walk.visible = imperial and allow_city_walk
	if walk.visible and walk.disabled:
		caption.text += " · Zum Gehen fehlt das Original des Jungen."
	_pose()

func _process(delta: float) -> void:
	if selected.is_empty() or index.get_popup().visible: return
	var keys := Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	focus += (keys+pad.axis).limit_length(1).rotated(-yaw)*clampf(distance*1.7,18,460)*delta
	var limit := City.State.LIMIT-1 if selected.begins_with("rome_") else Terrain.Plan.WORLD_HALF_M-350
	focus = focus.clamp(Vector2.ONE*-limit,Vector2.ONE*limit)
	_pose()
	if region.visible:
		var pos := Vector3(focus.x,Terrain.surface_height(focus),focus.y)
		land.follow(pos,profile)
		far_land.follow(pos,profile)
		yards.follow(pos,15)
		land.waystation.follow_architecture(focus)
	elif country!=null:
		country.follow(focus)

func _turn(offset: Vector2) -> void:
	yaw -= offset.x*.007
	tilt = clampf(tilt+offset.y*.005,.13,1.35)
	_pose()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
		_turn(event.relative)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		distance=clampf(distance*(.78 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.28),5,320)
		_pose()

func _pose() -> void:
	var target := Vector3(focus.x,2.4,focus.y)
	target.y += Terrain.cut_surface(focus,yards.cuts) if region.visible else City.Outskirts.floor_height(focus)
	camera.position = target+Vector3(0,sin(tilt),cos(tilt)).rotated(Vector3.UP,yaw)*distance
	var at := Vector2(camera.position.x,camera.position.z)
	var floor_m := Terrain.surface_height(at) if region.visible else City.Outskirts.floor_height(at)
	camera.position.y = maxf(camera.position.y,floor_m+1.65)
	camera.look_at(target)
