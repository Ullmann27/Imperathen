extends SceneTree
const Map := preload("res://scripts/ui/regional_map.gd")
const Plan := preload("res://scripts/world/world_stream_plan.gd")
const HudStyle := preload("res://scripts/ui/roman_hud/hud_style.gd")
var failed := 0
var checks := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed+=1
		push_error(label)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var map := Map.new()
	root.add_child(map)
	root.size=Vector2i(1280,720)
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.update_view({"player":Vector2(241,119),"heading":0.0})
	await process_frame
	var canvas = map.canvas
	canvas.focus_player()
	check(canvas.center==Vector2(241,119),"Map centers on actual player")
	var p:=Vector2(123,-456)
	check(canvas.unproject(canvas.project(p)).distance_to(p)<.01,"World-to-pixel mapping is invertible")
	for i in 8:
		canvas.zoom(1)
	check(canvas.level==4 and Map.SPANS[canvas.level]==Plan.WORLD_SIZE_M,"Full regional extent available")
	for i in 8:
		canvas.zoom(-1)
	check(canvas.level==0,"Zoom cannot leave supported range")
	var captions := ["20 m","100 m","500 m","2 km","8 km"]
	for level in Map.SPANS.size():
		canvas.level = level
		check(canvas.scale_caption()==captions[level],"Exact valid scale caption at zoom level "+str(level))
	canvas.level=0
	map._select("market_town")
	check(map.route_button.disabled,"Unbuilt town cannot be selected as a live route")
	map._select("willow_station")
	check(not map.route_button.disabled,"Actual waystation is navigable")
	check(map.view.player==Vector2(241,119),"Panning or selecting cannot move player")
	var live_pins := preload("res://scripts/world/land/rhine_yards.gd").sites(preload("res://scripts/domain/tribal_world.gd").new_state(58))
	var pin: Dictionary = live_pins.tribe_ubii_rhine_s1.pin
	map.update_view({"player":Vector2(241,119),"tribal_places":[pin]})
	map._locate(pin.id)
	check(canvas.center == Map.Chart.position(pin) and map.details.text.contains("unbesetzt") and map.route_button.disabled,"Physical Rhine settlement can be located without promising a vendor or travel route")
	map.update_view({"player":Vector2(241,119)})
	check(map.details.text.contains("nicht als Ziel verfügbar") and not Map.Chart.places().has(pin),"A different save has no stale selected tribe pin")
	map._locate("gate_depot")
	check(canvas.level == 0 and not map.route_button.disabled and map.details.text.contains("Depot"),"Touch index locates and explains the working supply depot")
	map._locate("willow_station")
	canvas.level = 0
	canvas._pick(canvas.project(Map.Footpath.FREIGHT_DESK))
	check(map.selected == "freight_desk" and not map.route_button.disabled,"Second supply station can be selected independently of the adjacent hamlet")
	map._locate("market_town")
	check(canvas.level == 3 and map.details.text.contains("geplant") and map.route_button.disabled,"City is visible in the index with its real construction status")
	map._locate("willow_spring")
	check(map.route_button.disabled and map.details.text.contains("Wasserstelle"),"Spring is visible without inventing a delivery route")
	map._locate("east_road_ford")
	check(canvas.center == Vector2(1172,-510) and map.route_button.disabled,"Surveyed ford is a physical crossing, not a teleport")
	map._locate("alpine_spring")
	check(canvas.center == Plan.Relief.ALPINE_SPRING,"Map locates the actual head of the alpine stream")
	var router = preload("res://scripts/world/village/mission_route.gd").new()
	map._locate("kalkhof")
	var inn: Vector2 = Map.Footpath.destination("kalkhof")
	check(canvas.center==inn and not map.route_button.disabled and map.details.text.contains("unbesetzt"),"Inn entrance and map pin agree")
	for endpoints: Array in [[Vector2.ZERO,inn],[inn,Vector2.ZERO]]:
		var inn_path: PackedVector2Array = router.route(endpoints[0],endpoints[1])
		check(inn_path.has(Map.Footpath.KALKHOF[1]) and inn_path.has(Map.Footpath.KALKHOF[2]) and inn_path.has(Map.Footpath.WAYPOINTS[2]),"Kalkhof route uses the quarry road and doorway in both directions")
	var path: PackedVector2Array = router.route(Map.Footpath.HAMLET,Map.West.OUTLOOK)
	check(path.size() > 5 and path.has(Map.West.BRIDGE_EXIT) and path.has(Map.West.GLADE),"East to west crosses village, bridge and clearing")
	path = router.route(Map.West.OUTLOOK,Map.Footpath.HAMLET)
	check(path.has(Map.West.BRIDGE_EXIT) and path[-1].distance_to(Map.Footpath.HAMLET)<.01,"Return route reaches the correct east station")
	map._locate("west_ridge_outlook")
	check(not map.route_button.disabled and map.details.text.contains("Luftlinie"),"West trail lookup sets a reachable destination")
	await _check_touch_layout(map, Vector2i(390, 844), 1.0)
	await _check_touch_layout(map, Vector2i(480, 854), 1.5)
	await _check_touch_layout(map, Vector2i(1280, 720), 1.0)
	HudStyle.dp_override = 0.0
	var collapsing_canvas := Map.MapCanvas.new()
	root.add_child(collapsing_canvas)
	collapsing_canvas.size = Vector2(16, 12)
	collapsing_canvas.queue_redraw()
	await process_frame
	await process_frame
	check(collapsing_canvas.size.is_equal_approx(Vector2(16, 12)), "Transient canvas under the marker inset can be exercised")
	collapsing_canvas.free()
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" and not args.is_empty():
		var out := args[0]
		DirAccess.make_dir_recursive_absolute(out)
		for step in [[0,"local"],[1,"village"],[2,"routes"],[3,"district"],[4,"region"]]:
			canvas.level = int(step[0])
			canvas.center = Vector2(241,119) if canvas.level<4 else Vector2.ZERO
			canvas.queue_redraw()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			check(image!=null and not image.is_empty() and image.save_png(out.path_join("map-"+str(step[1])+".png"))==OK,"Actual rendered map: "+str(step[1]))
	map.free()
	print("REGIONAL_MAP_RESULT checks=%d failures=%d" % [checks, failed])
	print("REGIONAL_MAP_PASS" if failed==0 else "REGIONAL_MAP_FAIL")
	quit(0 if failed==0 else 1)

func _check_touch_layout(map: Map, viewport_size: Vector2i, units_per_dp: float) -> void:
	HudStyle.dp_override = units_per_dp
	root.size = viewport_size
	for _frame in 5:
		await process_frame
	var available := map.get_global_rect()
	var buttons := map.find_children("*", "Button", true, false)
	var placed: Array[Rect2] = []
	var minimum := HudStyle.TOUCH_MIN * units_per_dp
	check(buttons.size() == 7, "All seven map actions remain available")
	for node in buttons:
		var button := node as Button
		var bounds := button.get_global_rect()
		check(bounds.size.x >= minimum and bounds.size.y >= minimum,
			"Map action %s meets %.0f units on %s" % [button.text, minimum, viewport_size])
		check(available.encloses(bounds), "Map action %s stays visible on %s" % [button.text, viewport_size])
		for previous: Rect2 in placed:
			check(not previous.intersects(bounds), "Map actions do not overlap at %s" % viewport_size)
		placed.append(bounds)
	check(map.canvas.size.y >= 120.0, "Map remains readable after toolbar layout on %s" % viewport_size)
	check(map.details.get_visible_line_count() == map.details.get_line_count() and not map.details.clip_text,
		"Destination status is fully readable after resizing to %s" % viewport_size)
