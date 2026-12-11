extends SceneTree
## Exercise the same touch-input and CharacterBody code used by both on-foot worlds.
const Fixtures := preload("res://tests/youth_combat_entry_test.gd")
const Floor := preload("res://tests/motion_core_sources.gd")
const DT := 1.0 / 60.0
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for city_mode in [false, true]:
		var host: Node3D = Fixtures.EntryCity.new() if city_mode else Fixtures.EntryWorld.new()
		root.add_child(host)
		Floor.add_floor(host)
		var body: CharacterBody3D
		var figure: Node3D
		if city_mode:
			body = host.player
			figure = host.figure
			host._yaw = 0.0
		else:
			body = host._player
			figure = host._figure
			host._camera_yaw = 0.0
			host._mode = "person"
			host._active = true
		body.position = Vector3(0, .91, 0)
		figure.rotation.y = 0.0
		figure.set_ambient_gaze(false)
		await physics_frame
		for i in 12:
			await physics_frame
			if city_mode: host._physics_process(DT)
			else: host._move_player(DT)
		var rearward_travel := 0.0
		var rearward_ticks := 0
		var top_speed := 0.0
		if city_mode: host._touch_move = Vector2.DOWN
		else: host.set_touch_move(Vector2.DOWN)
		for i in 125:
			await physics_frame
			var before := body.position
			if city_mode: host._physics_process(DT)
			else: host._move_player(DT)
			var facing := Vector3.FORWARD.rotated(Vector3.UP, figure.rotation.y)
			var travel := Vector2(body.position.x - before.x, body.position.z - before.z).length()
			if facing.dot(Vector3.BACK) < 0:
				rearward_travel += travel
				rearward_ticks += 1
			top_speed = maxf(top_speed, travel / DT)
		print("REVERSE_INPUT ", "Stadt" if city_mode else "Dorf", " rear_m=", rearward_travel, " rear_ticks=",rearward_ticks," top_mps=",top_speed)
		if rearward_ticks == 0 or rearward_travel > .001 or top_speed < 1.0:
			failed = true
		host.free()
	quit(1 if failed else 0)
