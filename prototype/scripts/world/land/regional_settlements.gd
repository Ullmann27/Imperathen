extends Node3D
## Architecture only. No NPC, voice, vendor, animal or actor proxy is created here.
signal ground_changed(cuts: Dictionary)
const Roman := preload("res://scripts/world/land/roman_yards.gd")
const Yard := preload("res://scripts/world/land/settlement_yard.gd")
const Plan := preload("res://scripts/world/world_stream_plan.gd")
const Rhine := preload("res://scripts/world/land/rhine_yards.gd")
const KalkhofSite := preload("res://scripts/world/east_road/kalkhof_site.gd")
const KALKHOF_SCENE := preload("res://scenes/east_road/kalkhof_site.tscn")
var kalkhof: KalkhofSite
var places := {}
var residents := {}
var pins: Array[Dictionary] = []
var _tribes := {}
var cuts := {}
var _ground_key := []

func sync_tribes(committed: Dictionary, force := false) -> void:
	if not force and is_same(committed,_tribes): return
	_tribes = committed
	var new_sites := Rhine.sites(committed)
	var key := []
	for site: Dictionary in new_sites.values():
		key.append([site.center,site.counts.longhouse,site.counts.smithy,site.counts.palisade])
	if key != _ground_key:
		_ground_key = key
		cuts = Yard.Terrain.Earth.sectors(new_sites)
		ground_changed.emit(cuts)
	var next_pins: Array[Dictionary] = []
	for id: String in places.keys():
		if places[id].has("pin") and not new_sites.has(id):
			places.erase(id)
			if residents.has(id):
				residents[id].free()
				residents.erase(id)
	for id: String in new_sites:
		if not places.has(id) or new_sites[id] != places[id]:
			places[id] = new_sites[id]
			if residents.has(id):
				residents[id].free()
				residents.erase(id)
		next_pins.append(places[id].pin)
	pins = next_pins

func _ready() -> void:
	for poi: Dictionary in Plan.POIS:
		if poi.id in Roman.IDS:
			places[poi.id] = {"center":Vector2(poi.position[0],poi.position[2])}

func follow(player: Vector3, hour: float) -> void:
	var p := Vector2(player.x,player.z)
	var distance_to_inn := p.distance_to(KalkhofSite.Weg.KALKHOF[-1])
	if distance_to_inn <= 160 or (kalkhof != null and distance_to_inn <= 185):
		if kalkhof == null:
			kalkhof = KALKHOF_SCENE.instantiate()
			add_child(kalkhof)
		kalkhof.waren(roundi(hour*3600))
		kalkhof.waldrand_hoeren(player)
	elif kalkhof != null:
		kalkhof.free()
		kalkhof = null
	var period := "market" if hour>=7 and hour<18 else ("stores" if hour>=5 and hour<20 else "night")
	for id: String in places:
		var site: Dictionary = places[id]
		var distance := p.distance_to(site.center)
		var level := 0 if distance <= 150 else (1 if distance <= 600 else 2)
		if residents.has(id):
			var current: Yard = residents[id]
			if distance <= 3000 and current.lod == level:
				_update_activity(current,id,site,period)
				continue
			current.free()
			residents.erase(id)
		if distance > 3000: continue
		var yard := Yard.new()
		yard.name = id
		yard.setup(site.center,level,cuts if site.has("pin") and level==0 else {})
		if site.has("pin"):
			Rhine.build(yard,site)
		else:
			Roman.build(yard,id)
		yard.finish()
		add_child(yard)
		residents[id] = yard
		_update_activity(yard,id,site,period)

func _update_activity(yard: Yard,id: String,site: Dictionary,period: String) -> void:
	if yard.lod>0 and not site.get("fuel",false): return
	if yard.get_meta("period","")==period: return
	yard.set_meta("period",period)
	var old := yard.get_node_or_null("Workday")
	if old: old.free()
	if period=="night": return
	var tools := Yard.new()
	tools.name = "Workday"
	tools.setup(yard.center,yard.lod,yard.cuts)
	if site.has("pin"): Rhine.activity(tools,site,period)
	else: Roman.activity(tools,id,period)
	tools.finish()
	tools.position = Vector3.ZERO
	if tools.get_child_count(): yard.add_child(tools)
	else: tools.free()

func unload() -> void:
	if kalkhof != null:
		kalkhof.free()
		kalkhof = null
	for yard: Yard in residents.values(): yard.free()
	residents.clear()
