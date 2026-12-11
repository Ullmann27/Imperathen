extends SceneTree
## The actual GameWorld Player and walking function, from Valdora over its
## existing wooden bridge and along the full west route. No motion shortcuts.
const World := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Plan := preload("res://scripts/world/world_stream_plan.gd")
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const Trail := preload("res://scripts/world/valdora_west_trail.gd")
const DT := 1.0/60.0

func _initialize() -> void:
	Engine.physics_ticks_per_second = 60
	_run.call_deferred()

func _run() -> void:
	var model := Model.new()
	model.new_game("italia",true,true,false,true)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_quality("low")
	_freeze(world)
	var terrain: Node3D = world.regional_terrain
	var body := world.get_node("Player") as CharacterBody3D
	var points := Trail.route_points()
	var start := Vector2(-19.7,Trail.ENTRY.y)
	body.position = Vector3(start.x,1.08,start.y)
	body.velocity = Vector3.ZERO
	world.set_touch_move(Vector2.ZERO)
	world._camera_yaw = 0.0
	for frame: int in 55:
		await physics_frame
		terrain.call("follow",body.position,"low")
		body.velocity = Vector3(0,body.velocity.y-19.6*DT,0)
		body.move_and_slide()
	var ready := body.is_on_floor()
	var waypoint := 0
	var gate := false
	var bridge := false
	var lost := 0
	var travelled := 0.0
	var frames := 0
	var stalled := 0
	var floor_error := 0.0
	var sectors := {}
	for frame: int in 31500:
		await physics_frame
		var here := Vector2(body.position.x,body.position.z)
		var heading := here.direction_to(points[waypoint])
		terrain.call("follow",body.position,"low",body.get_real_velocity())
		world.set_touch_move(heading)
		world._move_player(DT)
		var at := Vector2(body.position.x,body.position.z)
		var step := at.distance_to(here)
		travelled += step
		stalled = stalled+1 if step < .002 else 0
		frames += 1
		lost += int(not body.is_on_floor())
		gate = gate or (here.x > -21.0 and at.x <= -21.0 and absf(at.y-4.0) < .75)
		bridge = bridge or (at.x > -31.0 and at.x < -25.0 and body.position.y > .95 and body.is_on_floor())
		if at.x < -94.0:
			floor_error = maxf(floor_error,absf(body.position.y-.90-Terrain.surface_height(at)))
		sectors[Plan.sector_id(Plan.sector_for_position(body.position))] = true
		if stalled > 100:
			break
		if at.distance_to(points[waypoint]) <= .18:
			waypoint += 1
			if waypoint >= points.size():
				break
	var finish := Vector2(body.position.x,body.position.z)
	var ok := ready and gate and bridge and waypoint == points.size() and finish.distance_to(Trail.OUTLOOK)<=.18 and lost<=2 and floor_error<.085
	print("WEST_TRAIL_GAMEPLAY ",JSON.stringify({"result":"PASS" if ok else "FAIL","waypoints_reached":waypoint,"waypoints":points.size(),"end":[finish.x,finish.y],"crossed_west_gate":gate,"crossed_original_bridge":bridge,"floor_losses":lost,"floor_offset_error_m":floor_error,"ground_distance_m":travelled,"sim_seconds":frames*DT,"sectors":sectors.size()}))
	world.free()
	quit(0 if ok else 1)

func _freeze(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child: Node in node.get_children():
		_freeze(child)
