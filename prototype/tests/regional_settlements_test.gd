extends SceneTree
const Places := preload("res://scripts/world/land/regional_settlements.gd")
const Sim := preload("res://scripts/domain/tribal_world.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func _run() -> void:
	var world := Places.new()
	root.add_child(world)
	for id: String in Places.Roman.IDS:
		var p: Vector2 = world.places[id].center
		var at := Vector3(p.x,0,p.y)
		world.follow(at,12)
		var near: Node3D = world.residents[id]
		var shapes := near.find_children("*","CollisionShape3D",true,false).size()
		check(shapes >= 8 and near.find_children("*","CharacterBody3D",true,false).is_empty(),id+" solid architecture but no actor proxy")
		world.follow(at,17.5)
		check(world.residents[id] == near,id+" no rebuild within working hours")
		world.follow(at,22)
		check(world.residents[id] == near and not near.has_node("Workday"),id+" closing the yard removes wares without rebuilding its solid walls")
		check(world.residents[id].find_children("*","CollisionShape3D",true,false).size() < shapes,id+" no invisible daytime equipment overnight")
		world.follow(at,5)
		check(near.has_node("Workday") and near.get_meta("period")=="stores",id+" early deliveries use the store yard rather than the sales display")
		world.follow(at+Vector3.RIGHT*151,12)
		check(world.residents[id].lod == 1 and world.residents[id].find_children("*","CollisionShape3D",true,false).is_empty(),id+" no remote collision")
		world.follow(at+Vector3.RIGHT*601,12)
		check(world.residents[id].lod == 2 and world.residents[id].get_child_count() in [2,3],id+" batched distant roofline")
		world.follow(at+Vector3.RIGHT*3001,12)
		check(not world.residents.has(id),id+" distant site unloaded")
	await _rhine(world)
	world.free()
	_piles()
	print("REGIONAL_SETTLEMENTS_RESULT checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)

## Loose stock (logs, sacks, stone) rests on the ground: no vertex of its base
## hovers more than 3 cm over the terrain under it, level or on a slope.
func _piles() -> void:
	for slope: float in [0.0,.15]:
		var yard := Places.Yard.new()
		root.add_child(yard)
		yard.setup(Vector2(1000,1000),0,{},func(p: Vector2) -> float: return 20.0+(p.x-1000.0)*slope+(p.y-1000.0)*slope*.4)
		for kind: String in Places.Yard.PILES:
			yard.model(kind,0,0,30)
			var pose: Transform3D = yard.placed[-1][1]
			# The pile's base: vertices within 1.5 cm of its own bottom, in model
			# space. Every one must sit on (or in) the ground, also downhill.
			var local := PackedVector3Array()
			for part: Array in Places.Yard._parts(kind,0):
				for vertex: Vector3 in (part[0] as Mesh).get_faces():
					local.append((part[1] as Transform3D)*vertex)
			var low := INF
			for point: Vector3 in local:
				low = minf(low,point.y)
			var points := PackedVector3Array()
			var hover := -INF
			for point: Vector3 in local:
				if point.y-low < .015:
					var at := pose*point
					points.append(at)
					hover = maxf(hover,at.y-yard.height(Vector2(at.x,at.z)))
			print("YARD_PILE_GROUNDING %s slope=%.2f base_hover_m=%.4f" % [kind,slope,hover])
			check(points.size() > 0 and hover <= .03,"%s rests on the ground at slope %.2f (base hovers %.3f m)" % [kind,slope,hover])
		yard.free()

func _ray(a: Vector3,b: Vector3) -> Dictionary:
	return root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b))

func _rhine(world: Places) -> void:
	var tribes := Sim.new_state(58)
	var before := tribes.duplicate(true)
	var terrain := Places.Yard.Terrain.new()
	root.add_child(terrain)
	world.ground_changed.connect(terrain.set_earthworks)
	world.sync_tribes(tribes)
	check(world.pins.size()==6,"Only the six active tribes produce initial pins; no hidden band or unbuilt sites")
	for gid: String in ["ubii_rhine","eichenhang","ravensteg"]:
		var id := "tribe_%s_s1" % gid
		var s: Dictionary = tribes.groups[gid].settlements[0]
		var at: Vector2 = world.places[id].center
		var pos := Vector3(at.x,0,at.y)
		world.follow(pos,12)
		var yard: Places.Yard = world.residents[id]
		for kind: String in s.buildings:
			check(yard.buildings.get(kind,0) == s.buildings[kind],id+" actual built units "+kind)
		check(Places.Plan.Relief.shore(at).x>85,id+" on dry land")
		if gid == "ubii_rhine":
			await physics_frame
			await physics_frame
			var hall := Vector3(at.x,Places.Yard.Terrain.surface_height(at+Vector2(0,-7)),at.y-7)
			check(_ray(hall+Vector3(10,1.3,0),hall+Vector3(4,1.3,0)).is_empty(),"Open hall doorway has player-height clearance")
			check(not _ray(hall+Vector3(0,1.3,-5),hall+Vector3(0,1.3,-2)).is_empty(),"Actual hall side wall stops a physics ray")
			for i in 12: terrain.follow(pos,"balanced")
			await physics_frame
			await physics_frame
			var ring := Places.Yard.Terrain.Earth.radius(int(s.buildings.longhouse))+24.5
			var trench := at+Places.Yard.Terrain.Earth.rim(at,0,ring)
			var gate := at+Places.Yard.Terrain.Earth.rim(at,PI*.5,ring)
			for p: Vector2 in [at+Vector2(10,8),trench,gate]:
				var raw := Places.Yard.Terrain.surface_height(p)
				var expected := Places.Yard.Terrain.cut_surface(p,world.cuts)
				var origin := Vector3(p.x,raw+.10,p.y)
				var floor_hit := _ray(origin,origin-Vector3.UP*2)
				check(not floor_hit.is_empty() and absf(floor_hit.position.y-expected)<.025,"Physical ground agrees with the actual fine triangles at "+str(p))
				check((raw-expected>.44) if p!=gate else is_equal_approx(raw,expected),"Recessed workshop and trench, level gateway")
			world.follow(pos+Vector3.RIGHT*600,12)
			check(world.residents[id].lod==1 and world.residents[id].find_children("*","CollisionShape3D",true,false).is_empty(),"Middle zone has no stale walls")
			world.follow(pos+Vector3.RIGHT*3000,12)
			check(world.residents[id].lod==2,"Horizon silhouette through 3 km")
	check(tribes == before,"Architecture never advances or edits the simulation")
	var next := tribes.duplicate(true)
	var village: Dictionary = next.groups.eichenhang.settlements[0]
	village.buildings.smithy = 0
	village.damage = 70
	var founded: Dictionary = village.duplicate(true)
	founded.merge({"id":"s2","name":"Neugründung","lat":50.72,"lon":7.98},true)
	next.groups.eichenhang.settlements.append(founded)
	next.groups.ravensteg.status = "departed"
	world.sync_tribes(next)
	check(not world.residents.has("tribe_ravensteg_s1") and not world.places.has("tribe_ravensteg_s1") and world.places.has("tribe_eichenhang_s2"),"Departure unloads real yard; new foundation is not a cached initial pin")
	var at: Vector2 = world.places.tribe_eichenhang_s1.center
	world.follow(Vector3(at.x,0,at.y),12)
	check(not world.residents.tribe_eichenhang_s1.buildings.has("smithy"),"Updated building count removes workshop")
	world.sync_tribes(Sim.new_state(58,Sim.NO_SCENARIO))
	check(world.pins.is_empty() and world.places.size()==3 and not world.residents.has("tribe_eichenhang_s1"),"Changing era removes tribal architecture and all its pins")
	terrain.free()
