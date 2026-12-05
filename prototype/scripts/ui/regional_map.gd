extends Control
## Original north-up cartography of the actual regional plan. Planned places
## and roads are explicitly different from playable landmarks. Selecting a
## destination only changes navigation; it cannot move the player.
signal destination_selected(id: String)
signal close_requested
signal atlas_requested
const Plan := preload("res://scripts/world/world_stream_plan.gd")
const Footpath := preload("res://scripts/world/regional_footpath.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const HudStyle := preload("res://scripts/ui/roman_hud/hud_style.gd")
const Chart := preload("res://scripts/ui/regional_cartography.gd")
const West := preload("res://scripts/world/valdora_west_trail.gd")
const Land := preload("res://scripts/world/village/valdora_land.gd")
const SPANS := [90.0,360.0,1800.0,8000.0,Plan.WORLD_SIZE_M]
var canvas: MapCanvas
var index: MenuButton
var allow_atlas := true
var details: Label
var route_button: Button
var selected := ""
var view := {}
var _index_key := ""
var _actions: Array[Button] = []

func _ready() -> void:
	name = "RegionalMap"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = Color("1e2926")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation",6)
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,10)
	var header := HFlowContainer.new()
	header.add_theme_constant_override("h_separation", 6)
	header.add_theme_constant_override("v_separation", 4)
	layout.add_child(header)
	var title := Label.new()
	title.text = "Karte von Valdora"
	title.add_theme_font_size_override("font_size",19)
	title.add_theme_color_override("font_color",Color("e7d5ae"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_button(header,"−",func(): canvas.zoom(1))
	_button(header,"+",func(): canvas.zoom(-1))
	_button(header,"Mein Standort",func(): canvas.focus_player())
	index = MenuButton.new()
	index.text = "Orte"
	index.add_theme_font_size_override("font_size",14)
	header.add_child(index)
	_actions.append(index)
	var menu := index.get_popup()
	menu.index_pressed.connect(func(item: int): _locate(str(menu.get_item_metadata(item))))
	if allow_atlas:
		_button(header,"Atlas",func(): atlas_requested.emit())
	_button(header,"Zurück",func(): close_requested.emit())
	canvas = MapCanvas.new()
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(canvas)
	canvas.place_selected.connect(_select)
	var footer := HBoxContainer.new()
	layout.add_child(footer)
	details = Label.new()
	details.text = "Ort antippen oder unter „Orte“ wählen. Gestrichelte Wege sind geplant."
	details.add_theme_color_override("font_color",Color("e1d9bc"))
	details.add_theme_font_size_override("font_size",13)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(details)
	route_button = _button(footer,"Route setzen",_route)
	route_button.disabled = true
	resized.connect(_refresh_action_sizes)
	get_viewport().size_changed.connect(_refresh_action_sizes)
	_refresh_action_sizes()
	update_view(view)
	canvas.focus_player()

func _button(parent: Control, caption: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.add_theme_font_size_override("font_size",14)
	button.pressed.connect(handler)
	parent.add_child(button)
	_actions.append(button)
	return button

func _refresh_action_sizes() -> void:
	var side := ceilf(HudStyle.TOUCH_MIN * HudStyle.units_per_dp(get_viewport()))
	for button in _actions:
		button.custom_minimum_size = Vector2.ONE * side

func update_view(next: Dictionary) -> void:
	view = next
	if is_instance_valid(canvas):
		canvas.update_view(view)
	if is_instance_valid(index):
		var key := str([view.get("map_home",false),view.get("map_farm",false),view.get("map_trips",{}),view.get("tribal_places",[])])
		if _index_key != key:
			_index_key = key
			_rebuild_index()
			if not selected.is_empty():
				_select(selected)

func _rebuild_index() -> void:
	var menu := index.get_popup()
	menu.clear()
	for section in ["Siedlungen & Wege","Versorgung & Wasser","Geplante Orte"]:
		menu.add_separator(section)
		for place in Chart.places(view):
			if not Chart.listed(place,view):
				continue
			var group := "Siedlungen & Wege"
			if place.content_status == "planned":
				group = "Geplante Orte"
			elif place.kind in ["water","supply","agriculture","mill"]:
				group = "Versorgung & Wasser"
			if group == section:
				menu.add_item(place.name)
				menu.set_item_metadata(menu.item_count-1,place.id)
	var trips: Dictionary = view.get("map_trips",{})
	if not trips.is_empty():
		menu.add_separator("Reisen ab Weidenhof")
		for id: String in trips:
			var card: Dictionary = trips[id]
			menu.add_item(str(card.name) if card.enabled else "%s · noch nicht verfügbar" % card.name)
			menu.set_item_metadata(menu.item_count-1,id)

func _locate(id: String) -> void:
	if view.get("map_trips",{}).has(id):
		canvas.center = Footpath.HAMLET
		canvas.level = 1
		_select(id)
		return
	for place in Chart.places(view):
		if place.id == id and Chart.listed(place,view):
			canvas.center = Chart.position(place)
			canvas.level = 3 if place.content_status == "planned" else (0 if place.kind in ["supply","water","home","agriculture","mill"] else 1)
			_select(id)
			return

func _select(id: String) -> void:
	selected = id
	var trips: Dictionary = view.get("map_trips",{})
	if trips.has(id):
		var card: Dictionary = trips[id]
		canvas.selected = "willow_station"
		canvas.queue_redraw()
		route_button.text = "Zum Tross"
		route_button.disabled = not bool(card.enabled)
		details.text = "%s · Reise ab Weidenhof\n%s" % [card.name,"Der Fußweg endet am Tross. Dort die Fahrt wählen." if card.enabled else card.reason]
		return
	canvas.selected = id
	canvas.queue_redraw()
	route_button.text = "Route setzen"
	route_button.disabled = true
	for place in Chart.places(view):
		if place.id == id and Chart.listed(place,view):
			route_button.disabled = not Footpath.DESTINATIONS.has(id)
			var player: Vector2 = view.get("player",Vector2.ZERO)
			var metres := player.distance_to(Chart.position(place))
			var distance := "%d m" % roundi(metres) if metres < 1000 else ("%.1f km" % (metres/1000)).replace(".",",")
			var status := "Ohne markierten Weg" if route_button.disabled else "Route verfügbar"
			if place.content_status == "planned":
				status = "geplant"
			elif place.content_status == "built_settlement":
				status = "Begehbar · Rollen unbesetzt"
			elif place.kind == "water":
				status = "Wasserstelle"
			details.text = "%s  ·  %s Luftlinie  ·  %s" % [place.name,distance,status]
			if id == "willow_station" and not trips.is_empty():
				var names := PackedStringArray()
				for card: Dictionary in trips.values():
					if card.enabled:
						names.append(card.name)
				details.text += "\nTross nach %s. Wähle die Fahrt unter „Orte“." % ", ".join(names) if not names.is_empty() else "\nDerzeit keine Fahrt verfügbar. Reiseziele stehen unter „Orte“."
			return
	details.text = "Dieser Ort ist derzeit nicht als Ziel verfügbar."

func _route() -> void:
	if not route_button.disabled:
		destination_selected.emit(selected)

class MapCanvas extends Control:
	signal place_selected(id: String)
	const LABEL_INSET := Vector2(12, 12)
	var view := {}
	var center := Vector2.ZERO
	var level := 1
	var selected := ""
	var terrain: Texture2D
	var district: Texture2D
	var _dragged := false
	var _press := Vector2.ZERO
	var _touch_id := -1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		resized.connect(queue_redraw)
		terrain = Chart.relief(Chart.REGION)
		district = Chart.relief(Chart.DISTRICT)

	func update_view(next: Dictionary) -> void:
		if view!=next:
			view = next
			queue_redraw()

	func focus_player() -> void:
		center = view.get("player",Vector2.ZERO)
		level = 1
		queue_redraw()

	func zoom(direction: int) -> void:
		level = clampi(level+direction,0,SPANS.size()-1)
		_clamp_center()
		queue_redraw()

	func pixels_per_m() -> float:
		return maxf(1.0,minf(size.x,size.y)-20.0)/float(SPANS[level])

	func project(point: Vector2) -> Vector2:
		return size*.5+(point-center)*pixels_per_m()

	func unproject(pixel: Vector2) -> Vector2:
		return center+(pixel-size*.5)/pixels_per_m()

	func _clamp_center() -> void:
		center = center.clamp(Vector2.ONE*-Plan.WORLD_HALF_M,Vector2.ONE*Plan.WORLD_HALF_M)

	func _pan(delta: Vector2) -> void:
		center -= delta/pixels_per_m()
		_clamp_center()
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP and event.pressed:
				zoom(-1)
			elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
				zoom(1)
			elif event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed:
					_press=event.position
					_dragged=false
				elif not _dragged:
					_pick(event.position)
			accept_event()
		elif event is InputEventMouseMotion and (event.button_mask&MOUSE_BUTTON_MASK_LEFT)!=0:
			_dragged = _dragged or event.position.distance_to(_press)>5
			if _dragged:
				_pan(event.relative)
			accept_event()
		elif event is InputEventScreenTouch:
			if event.pressed and _touch_id<0:
				_touch_id=event.index
				_press=event.position
				_dragged=false
			elif event.index==_touch_id and not event.pressed:
				if not event.canceled and not _dragged:
					_pick(event.position)
				_touch_id=-1
			accept_event()
		elif event is InputEventScreenDrag and event.index==_touch_id:
			_dragged = _dragged or event.position.distance_to(_press)>5
			if _dragged:
				_pan(event.relative)
			accept_event()

	func _pick(pixel: Vector2) -> void:
		var best := 23.0
		var found := ""
		for point in Chart.places(view):
			if not Chart.listed(point,view) or not Chart.visible_at(point,level):
				continue
			var pos := project(Vector2(point.position[0],point.position[2]))
			var distance := pos.distance_to(pixel)
			if distance<best:
				best=distance
				found=point.id
		if not found.is_empty():
			selected=found
			place_selected.emit(found)
			queue_redraw()

	func _relief(texture: Texture2D, world: Rect2) -> void:
		var bounds := Rect2(project(world.position),world.size*pixels_per_m())
		var visible_map := bounds.intersection(Rect2(Vector2.ZERO,size))
		if visible_map.has_area():
			var ratio := texture.get_size()/bounds.size
			draw_texture_rect_region(texture,visible_map,Rect2((visible_map.position-bounds.position)*ratio,visible_map.size*ratio))

	func _path(points: PackedVector2Array, color: Color, width: float) -> void:
		var pixels := PackedVector2Array()
		for point in points:
			pixels.append(project(point))
		_line(pixels,color,width)

	func _water() -> void:
		var water := PackedVector2Array()
		var radius := Plan.SPRING_RADII * .6 # intersection of the water plane and bowl
		for i in 48:
			water.append(project(Plan.SPRING + Vector2.from_angle(i*TAU/48.0)*radius))
		draw_colored_polygon(water,Color("#6e9a98"))
		var brook := PackedVector2Array()
		for z in range(-60,int(Land.FEN_END_Z),2):
			brook.append(Vector2(Land.brook_x(z) if z < Land.OPEN_WATER_END_Z else Land.channel_x(z),z))
		_path(brook,Color("#69928c"),maxf(1.3,4*pixels_per_m()))

	func _key(at: Vector2) -> void:
		var font := ThemeDB.fallback_font
		var text_color := Color("#f0e2c6")
		draw_rect(Rect2(at,Vector2(185,173)),Color("#253b33"))
		draw_line(at+Vector2(14,32),at+Vector2(170,32),Color("#817c60"))
		draw_string(font,at+Vector2(14,23),"Zeichenerklärung",HORIZONTAL_ALIGNMENT_LEFT,-1,15,text_color)
		var entries := [["village","Siedlung"],["supply","Versorgung"],["water","Wasserstelle"],["lookout","Aussicht"]]
		for i in entries.size():
			var row := at+Vector2(24,49+i*24)
			Chart.symbol(self,row,entries[i][0],false,false)
			draw_string(font,row+Vector2(19,5),entries[i][1],HORIZONTAL_ALIGNMENT_LEFT,-1,14,text_color)
		draw_dashed_line(at+Vector2(14,150),at+Vector2(35,150),text_color,1.5,4)
		draw_string(font,at+Vector2(43,155),"Geplanter Weg",HORIZONTAL_ALIGNMENT_LEFT,-1,14,text_color)

	func _label(at: Vector2, caption: String, planned: bool, occupied: Array[Rect2]) -> void:
		var font := ThemeDB.fallback_font
		var dim := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14)+Vector2(4,2)
		for offset: Vector2 in [Vector2(13,-dim.y*.5),Vector2(-dim.x-13,-dim.y*.5),Vector2(-dim.x*.5,13),Vector2(-dim.x*.5,-dim.y-13)]:
			var box := Rect2(at+offset,dim)
			if not Rect2(Vector2.ONE*3,size-Vector2.ONE*6).encloses(box):
				continue
			if occupied.any(func(other: Rect2): return other.intersects(box)):
				continue
			occupied.append(box)
			var baseline := box.position+Vector2(2,font.get_ascent(14))
			draw_string_outline(font,baseline,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14,4,Color("#e9dfc3"))
			draw_string(font,baseline,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#4f5348") if planned else Chart.INK)
			break

	func _line(points: PackedVector2Array, color: Color, width: float, dashed: bool = false) -> void:
		if points.size()<2:
			return
		var polygon := PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)])
		for clipped: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(points,polygon):
			if clipped.size()<2:
				continue
			if dashed:
				for i in range(1,clipped.size()):
					draw_dashed_line(clipped[i-1],clipped[i],color,width,7.0,true)
			else:
				draw_polyline(clipped,color,width,true)

	# All current kilometre rulers are whole numbers. Avoid unsupported %g,
	# which raised a Godot runtime error while the graphical test still passed.
	func scale_caption() -> String:
		var ruler := int([20,100,500,2000,8000][level])
		return "%d km" % int(float(ruler) / 1000.0) if ruler >= 1000 else "%d m" % ruler

	func _draw() -> void:
		# A wrapping toolbar can briefly collapse the canvas during a resize.
		# No markers can fit until there is room for the label inset.
		if size.x <= LABEL_INSET.x * 2.0 or size.y <= LABEL_INSET.y * 2.0:
			return
		draw_rect(Rect2(Vector2.ZERO,size),Color("34443c"))
		var scale := pixels_per_m()
		_relief(terrain,Chart.REGION)
		if level <= 2:
			_relief(district,Chart.DISTRICT)
			_water()
			_path(West.route_points(),Color("#705f42"),4.2)
			_path(West.route_points(),Color("#f4deaa"),2.0)
		# Actual trail is the authored polyline, not a straight planner link.
		for road: Dictionary in Plan.roads():
			if road.content_status=="surfaced_track":
				_path(Plan.Highroads.paths(Plan.POIS)[road.id],Color("dfbd83"),2.4)
				continue
			if level < 2 or road.content_status=="walkable_track":
				continue
			var a: Array = road.start
			var b: Array = road.end
			_line(PackedVector2Array([project(Vector2(a[0],a[2])),project(Vector2(b[0],b[2]))]),Color(.2,.24,.2,.56),1.4,true)
		var actual := PackedVector2Array()
		for point: Vector2 in Footpath.WAYPOINTS:
			actual.append(project(point))
		_line(actual,Color("433929"),4.5)
		_line(actual,Color("e4c388"),2.4)
		_line(PackedVector2Array([project(Footpath.WAYPOINTS[2]),project(Footpath.HAMLET)]),Color("e4c388"),2.4)
		var courtyard := PackedVector2Array()
		for point: Vector2 in Footpath.KALKHOF: courtyard.append(project(point))
		_line(courtyard,Color("e4c388"),2.4)
		if level<=1:
			_line(PackedVector2Array([project(Vector2(0,-49)),project(Vector2(0,28))]),Color("d8c397"),3)
			for home: Dictionary in Layout.HOMES:
				var footprint: Rect2=Layout.house_footprint(home)
				var box:=Rect2(project(footprint.position),footprint.size*scale).intersection(Rect2(Vector2.ZERO,size))
				if box.has_area():
					draw_rect(box,Color("6b4f3a"))
					draw_rect(box,Color("e0cda2"),false,1)
		var route := PackedVector2Array()
		for waypoint: Vector2 in view.get("route",PackedVector2Array()):
			route.append(project(waypoint))
		_line(route,Color("3a3327"),5)
		_line(route,Color("ffe3a0"),2.5)
		var font := ThemeDB.fallback_font
		var occupied: Array[Rect2] = [Rect2(8,8,44,55),Rect2(8,size.y-48,155,42)]
		var marker_area := Rect2(LABEL_INSET,size-LABEL_INSET*2)
		var visible_places: Array[Dictionary] = []
		for place in Chart.places(view):
			var at := project(Chart.position(place))
			if not Chart.listed(place,view) or not Chart.visible_at(place,level) or not marker_area.has_point(at):
				continue
			if place.id == selected:
				visible_places.push_front(place)
			else:
				visible_places.append(place)
			occupied.append(Rect2(at-Vector2.ONE*10,Vector2.ONE*20))
		for place in visible_places:
			_label(project(Chart.position(place)),str(place.name),place.content_status=="planned",occupied)
		for i in range(visible_places.size()-1,-1,-1):
			var place := visible_places[i]
			Chart.symbol(self,project(Chart.position(place)),place.kind,place.content_status=="planned",place.id==selected)
		if view.get("has_target",false):
			var target := project(view.target)
			if marker_area.has_point(target):
				var gem := PackedVector2Array([target+Vector2(0,-12),target+Vector2(8,-3),target+Vector2(0,7),target+Vector2(-8,-3)])
				draw_colored_polygon(gem,Color("#e19a39"))
				gem.append(gem[0])
				draw_polyline(gem,Chart.INK,2,true)
		var player: Vector2 = view.get("player",Vector2.ZERO)
		var player_at := project(player)
		if Rect2(Vector2.ZERO,size).has_point(player_at):
			var heading := -float(view.get("heading",0.0))
			var direction := Vector2(sin(heading),-cos(heading))
			draw_circle(player_at,11,Color(.08,.12,.10,.8))
			draw_colored_polygon(PackedVector2Array([player_at+direction*10,player_at-direction*6+direction.orthogonal()*6,player_at-direction*3,player_at-direction*6-direction.orthogonal()*6]),Color("ffffff"))
		draw_circle(Vector2(30,34),20,Color("#31463d"),true,-1,true)
		draw_arc(Vector2(30,34),18,0,TAU,40,Chart.CREAM,1,true)
		draw_colored_polygon(PackedVector2Array([Vector2(30,26),Vector2(35,42),Vector2(30,39),Vector2(25,42)]),Chart.CREAM)
		draw_string(font,Vector2(26,24),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Chart.CREAM)
		if level == 4:
			var margin := project(Vector2.ONE*-Plan.WORLD_HALF_M).x
			if margin >= 211 and size.y > 260:
				_key(Vector2(12, size.y*.5-86))
		var ruler := float([20.0,100.0,500.0,2000.0,8000.0][level])
		var start := Vector2(14,size.y-20)
		draw_rect(Rect2(start-Vector2(6,19),Vector2(ruler*scale+12,27)),Chart.INK)
		draw_line(start,start+Vector2(ruler*scale,0),Chart.CREAM,2.0)
		draw_string(font,start+Vector2(0,-5),scale_caption(),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("fff0cf"))
