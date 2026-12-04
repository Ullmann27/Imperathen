extends SceneTree
## Domain states only. No animal, clip, hoof or mouth contact is admitted here.
const Life := preload("res://scripts/domain/western_wildlife.gd")
var failures: Array[String] = []

func _initialize() -> void:
	var renderer := preload("res://scripts/world/western_doe.gd").new()
	if not ResourceLoader.exists(renderer.MODEL):
		var public_world := {"village":{"enabled":true},"world_state":{}}
		renderer.follow(public_world,Vector3(Life.CLEARING.x,0,Life.CLEARING.y),Vector3.ZERO,true,.1)
		_check(renderer.actor==null and not public_world.world_state.has("west_roe"),"No absent animal or newly simulated resident without its original")
	renderer.free()
	var r := Life.fresh()
	var before := Life.position(r)
	var saved := r.duplicate()
	r.habitat = true
	_check(Life.valid(saved) and Life.position(r).distance_to(before)<.02,"Old saved position is unchanged when the habitat is admitted")
	var far := Vector2(1800,1800)
	Life.sense(r,far,false,6,.1)
	_check(r.mode=="to_water","Dawn starts the journey, not a drink on the clearing")
	_travel(r,"drink",6)
	var shore := Life.Land.water_distance(Life.position(r),-95)
	_check(shore>=0 and shore<.4 and Life.position(r).distance_to(Life.Land.woodland_watering_bank())<.18,"Drinking only on the real west bank")
	var at := Life.position(r)
	Life.advance(r,1)
	_check(Life.position(r)==at,"Standing drink does not slide")
	var hydrated: Dictionary = JSON.parse_string(JSON.stringify(r))
	_check(Life.valid(hydrated) and Life.position(hydrated).distance_to(at)<.01,"Habitat state survives JSON round trip: %s vs route end %.12f" % [JSON.stringify(hydrated),Life.trail(true).get_baked_length()])
	Life.sense(r,at,true,6,.1)
	_check(r.mode=="alert","Animal stops drinking when disturbed")
	Life.sense(r,at,true,6,1)
	_check(r.mode=="flee" and r.direction==-1,"Flight from the watering bank leads back onto land")
	Life.sense(hydrated,far,false,8,.1)
	_travel(hydrated,"graze",8)
	_check(Life.position(hydrated).distance_to(Life.CLEARING)<.18,"Grazing only after reaching the clearing")
	Life.sense(hydrated,far,false,13,.1)
	_check(hydrated.mode=="rest","Midday rest on the clearing")
	hydrated.erase("habitat")
	hydrated.mode = "drink"
	_check(not Life.valid(hydrated),"No drinking mode in a legacy record")
	print("WEST_BROOK_HABITAT_RESULT ",JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)

func _travel(r: Dictionary, mode: String, hour: float) -> void:
	for i in 2000:
		Life.advance(r,.5)
		Life.sense(r,Vector2(1800,1800),false,hour,.1)
		if r.mode==mode: return
	_check(false,"Never reached "+mode)

func _check(ok: bool, message: String) -> void:
	if not ok: failures.append(message)
