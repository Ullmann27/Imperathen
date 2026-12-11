extends Node3D
## A modest courtyard, quarters and two record desks. This is a fictional
## late Republican school, not an archaeological model of Batiatus' ludus.
const Art := preload("res://scripts/world/village_art.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const Story := preload("res://scripts/domain/capua_ludus.gd")
const Cast := preload("res://scripts/visuals/adult_cast.gd")
const CastReport := preload("res://scripts/visuals/adult_cast_report.gd")
const JUG := preload("res://assets/legio/water_pitcher.glb")
const TABLET := preload("res://assets/legio/sextus_tablet.glb")
const BASKET := preload("res://assets/legio/neighbour_basket.glb")
const MONUMENT_SURFACES := "res://assets/monuments/textures/"
const CITY_BUILDINGS := "res://assets/world_expansion/architecture/"
const ACTORS := {"rutilus":29,"malchio":36}
const ROUNDS := {"rutilus":Vector2(2.07,-1.08),"malchio":Vector2(-3.00,-4.42)}
const WALK := {"rutilus":0.94,"malchio":0.82}
## The spectator stands at the southern edge. Adults use separate measured
## lanes, their original march/idle, and never reach into the other's space.
const WATCH := Vector2(0,.90)
const PRACTICE_START := {"rutilus":Vector2(1.34,-1.03),"malchio":Vector2(-2.95,-3.36)}
const PRACTICE_END := {"rutilus":Vector2(.25,-1.24),"malchio":Vector2(-1.95,-2.86)}
const PRACTICE_WATCH_DISTANCE := 1.22
const PRACTICE_SAFE_DISTANCE := 1.05
const PRACTICE_LABELS := {
	"":"Übungsstunde · hier zuschauen", "line_up":"Übungsstunde · Aufstellung",
	"ready":"Übungsstunde · ruhiger Stand", "step_in":"Übungsstunde · Schritt nach vorn",
	"hold":"Übungsstunde · Stand halten", "step_out":"Übungsstunde · zur Markierung zurück",
	"finish":"Übungsstunde · Ende",
}
## The imported rolling walking toes reach ~3 cm below this hard courtyard.
## Ease the clearance into the scene presentation while moving, not the idle
## base. CharacterCore still applies its own support-foot correction.
const WALK_SOLE_CLEARANCE := .028
const PRACTICE_TURN_CLEARANCE := .017
const PRACTICE_WALK_CLEARANCE := {"rutilus":.064,"malchio":.051}
var _figures: Dictionary = {}
var _anchors: Dictionary = {}
var _rounds: Dictionary = {}
var _materials: Dictionary
var _built := false
var _reported := ""
var _plaque: Label3D
var _folded: Node3D
var _practice_sign: Label3D
var _practice_phase := ""
var _practice_seconds := 0.0
var _watch_seconds := 0.0
var _next_practice := 0.0

static func installed() -> bool:
	return Cast.complete("rutilus") and Cast.complete("malchio")

func build(city: String) -> void:
	if _built or city != "capua":
		return
	_built = true
	_materials = {
		"sand": _surface("sand", Color("d6c9b1"), .70),
		"dust": _surface("sand", Color("e5d4b9"), 1.05),
		"stone": _surface("travertine", Color("d3c9b7"), .68),
		"stone_shade": _surface("travertine_paving", Color("b7b5a7"), .76),
		"lime": _surface("plaster", Color("faf6e9"), .59),
		"tile": _surface("roof_tile", Color("e3c8b1"), .57),
		"beam": _surface("wood_dark", Color("ead4ba"), .92),
		"wood": _surface("wood", Color("e1c4a2"), .97),
		"cloth":Art.material(Color("89847b")), "cloth_red":Art.material(Color("874b3d")),
		"red":Art.material(Color("8c5847")), "blue":Art.material(Color("667c79")),
	}
	var yard := Node3D.new()
	yard.name = "TrainingCourtyard"
	add_child(yard)
	Art.box(yard,Vector3(15.5,.20,15.0),Vector3(0,-.10,-2.1),_materials.sand,true)
	# Keep the visual dust just above the physical courtyard, not 2 cm
	# above the real shoe contact surface.
	Art.box(yard,Vector3(7.7,.015,5.9),Vector3(0,-.0055,-2.1),_materials.dust)
	_wall(yard,Vector3(-7.65,0,-1.9),Vector3(.32,1,14.4),2.3)
	_wall(yard,Vector3(7.65,0,-1.9),Vector3(.32,1,14.4),2.3)
	_wall(yard,Vector3(0,0,-9.25),Vector3(15.5,1,.34),2.5)
	# A single forecourt gateway keeps the actual player inside the district.
	_wall(yard,Vector3(-4.5,0,5.15),Vector3(6.3,1,.3),2.1)
	_wall(yard,Vector3(4.5,0,5.15),Vector3(6.3,1,.3),2.1)
	Art.box_collider(yard,Vector3(3.0,.90,.34),Vector3(0,.45,5.5))
	Art.box(yard,Vector3(3.0,.78,.28),Vector3(0,.39,5.49),_materials.wood)
	_sign(yard,"CAPUA · LUDUS",Vector3(0,1.56,4.8),31)
	# Boundary posts mark the sand court without adding any combat targets.
	for x: float in [-3.9,3.9]:
		for z: float in [1.0,-5.18]:
			Art.cylinder(yard,.075,1.02,Vector3(x,.51,z),_materials.beam,.068)
	_practice_sign = _sign(yard,PRACTICE_LABELS[""],Vector3(WATCH.x,1.65,WATCH.y-.90),24)
	_practice_sign.name = "PracticeNotice"
	_practice_sign.visibility_range_end = 10.0
	_practice_sign.hide()
	# Flat marks, not tools or targets. They don't have colliders.
	for point: Vector2 in PRACTICE_START.values():
		Art.box(yard,Vector3(.32,.004,.075),Vector3(point.x,.004,point.y),_materials.lime)
	_neighbouring_street()
	_quarters()
	_accounts()
	for id: String in ACTORS:
		_actor(id,int(ACTORS[id]))
	Art.batch_static(yard)

func _surface(finish: String, tint: Color, repeats_per_metre: float) -> StandardMaterial3D:
	return Art.textured_surface(
		load(MONUMENT_SURFACES + finish + "_albedo.jpg"), tint, repeats_per_metre,
		load(MONUMENT_SURFACES + finish + "_normal.jpg")
	)

func _neighbouring_street() -> void:
	# Roofs outside the closed courtyard give the gate and the two desks a city context.
	var street := Node3D.new()
	street.name = "StreetBeyondTheLudus"
	add_child(street)
	Art.place_model(street, CITY_BUILDINGS + "insula_lod2.glb", Vector3(-7.8,0,-19.4), .11, 9.8)
	Art.place_model(street, CITY_BUILDINGS + "taberna_lod2.glb", Vector3(3.4,0,-18.8), -.09, 7.0)
	Art.place_model(street, CITY_BUILDINGS + "insula_lod2.glb", Vector3(14.2,0,-13.0), -1.41, 7.6)


func _quarters() -> void:
	var house := Node3D.new()
	house.name = "SleepingQuartersAndHearth"
	add_child(house)
	var at := Vector3(-5.4,0,-7.10)
	Art.box(house,Vector3(3.7,.04,3.7),at+Vector3.UP*.016,_materials.stone_shade)
	_wall(house,at+Vector3(1.75,0,-.45),Vector3(.20,1,2.4),2.0)
	_wall(house,at+Vector3(-.78,0,1.72),Vector3(1.95,1,.22),2.0)
	_roof(house,at,Vector2(3.7,3.5),2.20)
	for x: float in [-1.4,1.48]:
		Art.box(house,Vector3(.16,2.11,.16),at+Vector3(x,1.05,1.64),_materials.beam)
	for offset: Vector3 in [Vector3(-.94,0,-.64),Vector3(.76,0,-.46)]:
		var bed := Art.box(house,Vector3(.74,.30,1.65),at+offset+Vector3.UP*.15,_materials.wood,true)
		Art.box(bed,Vector3(.71,.102,1.53),Vector3(0,.204,0),_materials.cloth)
		Art.box(bed,Vector3(.66,.09,.38),Vector3(0,.281,-.52),_materials.cloth_red)
	var seat := Art.box(house,Vector3(1.18,.40,.42),Vector3(-4.35,.20,-3.96),_materials.wood,true)
	seat.name = "SharedBench"
	_folded = Art.box(seat,Vector3(.24,.09,.25),Vector3(.28,.237,.045),_materials.cloth_red)
	Art.cylinder(house,.35,.15,Vector3(-5.60,.075,-4.71),_materials.stone)
	Art.cylinder(house,.26,.011,Vector3(-5.60,.157,-4.71),_materials.beam)
	_prop(house,JUG,Vector3(-5.23,.04,-4.42),.88)
	_prop(house,BASKET,Vector3(-4.86,.02,-6.10),.85)
	_sign(house,"Teilquartier · Bank und Herd",Vector3(-4.76,1.52,-5.23),27)
	Art.batch_static(house,[_folded])

func _accounts() -> void:
	var desks := Node3D.new()
	desks.name = "TwoHouseRecords"
	add_child(desks)
	var at := Vector3(5.43,0,-6.7)
	Art.box(desks,Vector3(3.6,.04,3.14),at+Vector3.UP*.014,_materials.stone)
	_wall(desks,at+Vector3(1.53,0,0),Vector3(.22,1,2.9),2.42)
	_roof(desks,at,Vector2(3.45,3.12),2.42)
	for x: float in [-1.5,1.42]:
		Art.box(desks,Vector3(.18,2.40,.18),at+Vector3(x,1.2,1.45),_materials.beam)
	for index in 2:
		var x := 4.65 + float(index)*1.55
		var z := -6.10 - float(index)*.08
		var table := Art.box(desks,Vector3(1.12,.13,.69),Vector3(x,.73,z),_materials.wood,true)
		for leg: Vector3 in [Vector3(-.42,-.379,-.25),Vector3(.42,-.379,-.25),Vector3(-.42,-.379,.25),Vector3(.42,-.379,.25)]:
			Art.box(table,Vector3(.10,.69,.10),leg,_materials.beam)
		_prop(table,TABLET,Vector3(-.09,.077,.09),.77)
		var sign_paint: Material = _materials.red if index == 0 else _materials.blue
		Art.box(desks,Vector3(.63,.39,.052),Vector3(x,1.45,z-.34),sign_paint)
		_sign(desks,"CALAVIVS" if index == 0 else "VIBIVS",Vector3(x,1.45,z-.29),23)
	_plaque = _sign(desks,"Zwei Häuser · zwei Tafeln", Vector3(4.20,1.32,-5.18),27)
	Art.batch_static(desks)

func _wall(group: Node3D, at: Vector3, size: Vector3, h: float) -> void:
	var total := Vector3(size.x,h,size.z)
	Art.box(group,total,at+Vector3.UP*h*.5,_materials.lime,true)
	Art.box(group,Vector3(size.x+.05,.32,size.z+.05),at+Vector3.UP*.16,_materials.stone)
	Art.box(group,Vector3(size.x+.15,.14,size.z+.13),at+Vector3.UP*(h+.034),_materials.tile)

func _roof(group: Node3D, at: Vector3, size: Vector2, height: float) -> void:
	var plate := Art.box(group,Vector3(size.x,.095,size.y),at+Vector3.UP*height,_materials.tile)
	plate.rotation_degrees.x = 7.0
	for index in ceili(size.x/.18):
		var ridge := Art.cylinder(plate,.033,size.y,Vector3(-size.x*.5+.09+float(index)*.18,.056,0),_materials.tile)
		ridge.rotation_degrees.x = 90.0

func _prop(group: Node3D, source: PackedScene, at: Vector3, factor: float) -> Node3D:
	var item := source.instantiate() as Node3D
	item.position = at
	item.scale = Vector3.ONE*factor
	group.add_child(item)
	return item

func _sign(group: Node3D, text: String, at: Vector3, size: int) -> Label3D:
	var label := Art.label(group,text,at,Color("efe0c4"),size)
	label.visibility_range_end = 12.0
	label.pixel_size = .0028
	label.outline_size = 3
	return label

func _actor(id: String, age: int) -> void:
	if not Cast.complete(id):
		return
	var person := Person.new()
	person.name = "Original_" + id
	var at: Vector2 = Story.CONTACTS[id]
	var anchor := CharacterBody3D.new()
	anchor.name = id.capitalize() + "Place"
	anchor.position = Vector3(at.x,0,at.y)
	anchor.collision_layer = 0
	anchor.collision_mask = 1
	anchor.rotation.y = PI
	var body_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.69
	capsule.radius = .21
	body_shape.shape = capsule
	body_shape.position.y = .87
	anchor.add_child(body_shape)
	add_child(anchor)
	person.position.y = .90
	anchor.add_child(person)
	person.set_cinematic_detail(true)
	if not person.configure_named_adult(id,age) or not Cast.accepts(id,person.active_model_path):
		CastReport.note_named(null, "capua", id, id.capitalize())
		remove_child(anchor)
		anchor.free()
		return
	_figures[id] = person
	_anchors[id] = anchor
	_rounds[id] = {"toward":false,"rest":6.0 if id == "rutilus" else 9.0}

func speaker() -> Person:
	return speaker_by_id("rutilus")

func speaker_by_id(id: String) -> Person:
	var figure: Person = _figures.get(id)
	return figure if is_instance_valid(figure) and figure.visible else null

func sync_state(world: Dictionary) -> void:
	var record := Story.view(world)
	var status := str(record.get("malchio_status","present"))
	if not _built or _reported == status:
		return
	_reported = status
	var malchio: Person = _figures.get("malchio")
	if is_instance_valid(malchio):
		malchio.visible = status != "transferred"
		var place: CharacterBody3D = _anchors.malchio
		place.rotation.y = PI if status != "estranged" else -PI * .64
	_folded.visible = status == "transferred"
	_plaque.text = {"present":"Zwei Häuser · zwei Tafeln","transferred":"Doppelbuchung vermerkt","estranged":"Nur ein Vertrag bestätigt"}.get(status,"Zwei Häuser · zwei Tafeln")
	if status != "present":
		_finish_practice()
	_practice_sign.visible = _practice_cast_present()

func _physics_process(delta: float) -> void:
	# Unequal short rounds on the real floor portray ordinary life indoors.
	# Preserve each actor's measured stride, pause at talk, no object in hand.
	var step := minf(delta,.10)
	if step <= .000001:
		return
	if _tick_practice(step):
		return
	for id: String in _figures:
		var person := speaker_by_id(id)
		if not is_instance_valid(person):
			continue
		# The port dialogue samples external poses and temporarily clears
		# _conversation_focused. Don't call drive() and clear that pose here.
		if person._posed:
			person.position.y = move_toward(person.position.y,.90,.14*step)
			continue
		if person._conversation_focused or (id == "malchio" and _reported == "estranged") or not person.can_play("march"):
			_drive_round(person,0.0,step)
			continue
		var round: Dictionary = _rounds[id]
		if float(round.rest) > 0.0:
			round.rest = maxf(0.0,float(round.rest)-step)
			_drive_round(person,0.0,step)
			continue
		var anchor: CharacterBody3D = _anchors[id]
		var target: Vector2 = ROUNDS[id] if not round.toward else Story.CONTACTS[id]
		var onto := target-Vector2(anchor.position.x,anchor.position.z)
		if onto.length() < .045:
			round.toward = not bool(round.toward)
			round.rest = 6.0 if id == "rutilus" else 9.0
			_drive_round(person,0.0,step)
			continue
		var facing := atan2(-onto.x,-onto.y)
		anchor.rotation.y = rotate_toward(anchor.rotation.y,facing,3.8*step)
		if absf(wrapf(facing-anchor.rotation.y,-PI,PI)) > .24:
			_drive_round(person,0.0,step)
			continue
		var motion := onto.limit_length(float(WALK[id])*step)
		var before := anchor.position
		var hit := anchor.move_and_collide(Vector3(motion.x,0,motion.y))
		_drive_round(person,before.distance_to(anchor.position)/step,step)
		if hit != null:
			round.toward = not bool(round.toward)
			round.rest = 3.0

func _drive_round(person: Person, speed: float, delta: float) -> void:
	person.drive(speed)
	var clearance := WALK_SOLE_CLEARANCE * smoothstep(.10,.60,speed)
	person.position.y = move_toward(person.position.y,.90 + clearance,.14*delta)


func _drive_practice(id: String, person: Person, speed: float, delta: float) -> void:
	person.drive(speed)
	# Keep a small allowance while planted to turn, and another while
	# rolling through the original walking pose. Idle settles separately.
	var clearance := lerpf(PRACTICE_TURN_CLEARANCE,float(PRACTICE_WALK_CLEARANCE[id]),smoothstep(.10,.60,speed))
	person.position.y = move_toward(person.position.y,.90 + clearance,.14*delta)


func practice_phase() -> String:
	return _practice_phase


func _practice_cast_present() -> bool:
	if _reported != "present":
		return false
	for id: String in ACTORS:
		var person := speaker_by_id(id)
		if not is_instance_valid(person) or not Cast.accepts(id,person.active_model_path) or not person.can_play("march"):
			return false
	return true


func _tick_practice(step: float) -> bool:
	_next_practice = maxf(0.0,_next_practice-step)
	var host := get_parent()
	var visitor := host.get_node_or_null("Player") as CharacterBody3D
	var acceptable := is_instance_valid(visitor) and _practice_cast_present()
	var still := false
	if acceptable:
		var player := to_local(visitor.global_position)
		var here := Vector2(player.x,player.z)
		acceptable = not bool(host.get("modal")) and here.distance_to(WATCH) <= PRACTICE_WATCH_DISTANCE
		still = visitor.is_on_floor() and Vector2(visitor.velocity.x,visitor.velocity.z).length() < .12
		for id: String in ACTORS:
			var adult: Person = _figures[id]
			var anchor: CharacterBody3D = _anchors[id]
			acceptable = acceptable and not adult._conversation_focused and not adult._posed \
				and here.distance_to(Vector2(anchor.position.x,anchor.position.z)) > PRACTICE_SAFE_DISTANCE
	if not acceptable:
		var was_active := not _practice_phase.is_empty()
		if was_active:
			_finish_practice()
		_watch_seconds = 0.0
		return was_active
	if _practice_phase.is_empty():
		_watch_seconds = _watch_seconds+step if still and _next_practice <= 0.0 else 0.0
		if _watch_seconds < .72:
			return false
		_set_practice("line_up")
		# Keep the real clips on the same clock as the swept movement.
		# Software rendering can deliver several physics ticks per draw.
		for person: Person in _figures.values():
			person.set_process(false)
	_practice_seconds += step
	match _practice_phase:
		"line_up", "step_in", "step_out":
			var all_ready := true
			for id: String in ACTORS:
				var at: Vector2 = PRACTICE_END[id] if _practice_phase == "step_in" else PRACTICE_START[id]
				var moved := _practice_step(id,at,step)
				if moved < 0:
					_finish_practice()
					return true
				all_ready = all_ready and moved > 0
			if all_ready:
				_set_practice({"line_up":"ready","step_in":"hold","step_out":"finish"}[_practice_phase])
			elif _practice_seconds > 5.0:
				_finish_practice()
		"ready", "hold", "finish":
			_practice_stand(step)
			if _practice_phase == "ready" and _practice_seconds >= .58:
				_set_practice("step_in")
			elif _practice_phase == "hold" and _practice_seconds >= .88:
				_set_practice("step_out")
			elif _practice_phase == "finish" and _practice_seconds >= .48:
				_finish_practice()
	if not _practice_phase.is_empty():
		for person: Person in _figures.values():
			person._process(step)
	return true


func _set_practice(phase: String) -> void:
	_practice_phase = phase
	_practice_seconds = 0.0
	if is_instance_valid(_practice_sign):
		_practice_sign.text = PRACTICE_LABELS[phase]


func _finish_practice() -> void:
	if _practice_phase.is_empty():
		return
	_set_practice("")
	_watch_seconds = 0.0
	_next_practice = 5.0
	for id: String in _figures:
		var person: Person = _figures[id]
		if is_instance_valid(person):
			person.set_process(true)
			if not person._posed and not person._conversation_focused:
				_drive_round(person,0.0,0.0)


## A positive receipt means this actor has reached the mark, a negative
## receipt means a collider interrupted the exercise. No reposition jump.
func _practice_step(id: String, goal: Vector2, delta: float) -> int:
	var anchor: CharacterBody3D = _anchors[id]
	var person: Person = _figures[id]
	var offset := goal-Vector2(anchor.position.x,anchor.position.z)
	var remaining := offset.length()
	if remaining < .035:
		_drive_practice(id,person,0.0,delta)
		return 1
	var facing := atan2(-offset.x,-offset.y)
	anchor.rotation.y = rotate_toward(anchor.rotation.y,facing,3.8*delta)
	if absf(wrapf(facing-anchor.rotation.y,-PI,PI)) > .24:
		_drive_practice(id,person,0.0,delta)
		return 0
	var speed := minf(float(WALK[id]),maxf(.27,remaining*3.6))
	var motion := offset.limit_length(speed*delta)
	var before := anchor.position
	var hit := anchor.move_and_collide(Vector3(motion.x,0,motion.y))
	_drive_practice(id,person,before.distance_to(anchor.position)/delta,delta)
	return -1 if hit != null else 0


func _practice_stand(delta: float) -> void:
	for id: String in ACTORS:
		var person: Person = _figures[id]
		var anchor: CharacterBody3D = _anchors[id]
		var other: CharacterBody3D = _anchors["malchio" if id == "rutilus" else "rutilus"]
		var toward := other.position-anchor.position
		anchor.rotation.y = rotate_toward(anchor.rotation.y,atan2(-toward.x,-toward.z),3.8*delta)
		_drive_round(person,0.0,delta)
