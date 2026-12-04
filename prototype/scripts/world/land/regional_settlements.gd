extends Node3D
## Architecture only. No NPC, voice, vendor, animal or actor proxy is created here.
const Roman := preload("res://scripts/world/land/roman_yards.gd")
const Yard := preload("res://scripts/world/land/settlement_yard.gd")
const Plan := preload("res://scripts/world/world_stream_plan.gd")
const Rhine := preload("res://scripts/world/land/rhine_yards.gd")
var places := {}
var residents := {}
var pins: Array[Dictionary] = []
var _tribes := {}

func sync_tribes(committed: Dictionary, force := false) -> void:
	if not force and is_same(committed,_tribes): return
	_tribes = committed
	var new_sites := Rhine.sites(committed)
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
	var day := hour >= 7 and hour < 18
	for id: String in places:
		var site: Dictionary = places[id]
		var distance := p.distance_to(site.center)
		var level := 0 if distance <= 150 else (1 if distance <= 600 else 2)
		var key := [level,day if level == 0 or site.get("fuel",false) and int(site.counts.smithy)>0 else false]
		if residents.has(id):
			var current: Yard = residents[id]
			if distance <= 3000 and current.get_meta("key") == key: continue
			current.free()
			residents.erase(id)
		if distance > 3000: continue
		var yard := Yard.new()
		yard.name = id
		yard.setup(site.center,level)
		if site.has("pin"):
			Rhine.build(yard,site,day)
		else:
			Roman.build(yard,id,day)
		yard.finish()
		yard.set_meta("key",key)
		add_child(yard)
		residents[id] = yard
