extends SceneTree
## Loads the real doe in the streamed west clearing, crosses its alert radius,
## then leaves and reloads the persistent state. Optional renderer evidence: -- <dir>
const GameWorld := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Wildlife := preload("res://scripts/domain/western_wildlife.gd")
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const WorldState := preload("res://scripts/domain/world_state.gd")
var checks := 0
var failures := 0
var directory := ""

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		directory = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(directory)
		if DisplayServer.get_name()!="headless":
			RenderingServer.render_loop_enabled=false
	var model := Model.new()
	model.new_game("italia",true,true)
	var world := GameWorld.new()
	root.add_child(world)
	world.set_quality("low")
	world.setup(model.data)
	world.set_active(false)
	world.set_process(false)
	world.set_physics_process(false)
	var doe = world.western_doe
	var at := Vector2(-405,45)
	var distant := Vector3.ZERO
	var nearby := Vector3(at.x+9,Terrain.surface_height(at)+1.4,at.y)
	world.regional_terrain.follow(nearby,"low")
	for i in 12:
		world.regional_terrain.follow(nearby,"low")
		await physics_frame
	check(not model.data.world_state.has("west_roe"),"Existing campaigns need no wildlife migration")
	doe.follow(model.data,nearby,Vector3.ZERO,false,0)
	check(is_instance_valid(doe.actor),"Meshy wildlife runtime overlay loads in the normal world")
	if not is_instance_valid(doe.actor):
		world.free()
		quit(1)
		return
	var record: Dictionary = model.data.world_state.west_roe
	var skeleton: Skeleton3D = doe.actor.find_children("*","Skeleton3D",true,false)[0]
	check(skeleton.get_bone_count()==51 and doe.animator.has_animation("Idle") and doe.animator.has_animation("Walk") and doe.animator.has_animation("Run"),"51 real bones and three playable animation resources")
	for n in ["frontToe_L","frontToe_R","rearToe_L","rearToe_R"]:
		check(skeleton.find_bone(n)>=0 or skeleton.find_bone(n.replace("_","."))>=0,"Named hoof "+n)
	var actual := doe.actor.global_position as Vector3
	var camera: Camera3D = world._camera
	camera.global_position = actual+Vector3(2.8,1.05,2.2)
	camera.look_at(actual+Vector3.UP*.53)
	camera.fov = 39
	await _capture("01-Waldlichtung",camera)
	var grounded := 0.0
	for tick in 50:
		doe.follow(model.data,nearby,Vector3.ZERO,true,1.0/60)
		if record.mode=="alert":
			grounded += 1.0/60
	check(grounded >= .68 and record.mode=="flee","Close observer triggers a visible warning before flight")
	var offset := float(record.offset)
	for tick in 120:
		doe.follow(model.data,nearby,Vector3.ZERO,true,1.0/60)
		if tick==20:
			camera.global_position = doe.actor.global_position+Vector3(3.2,1.35,1.8)
			camera.look_at(doe.actor.global_position+Vector3.UP*.55)
			await _capture("02-Flucht",camera)
	var moved := absf(float(record.offset)-offset)
	check(moved>3.5 and moved<7.0,"Flight covers a measured distance in the persisted clearing")
	var snapshot := JSON.stringify(record)
	doe.follow(model.data,distant,Vector3.ZERO,false,0)
	check(not is_instance_valid(doe.actor) and JSON.stringify(record)==snapshot,"Unload frees only the visual instance")
	var restored: Dictionary = model.data.duplicate(true)
	restored.world_state.west_roe = JSON.parse_string(snapshot)
	var validation := WorldState.validate(restored)
	check(validation.is_empty(),"Save validator accepts the persistent doe: "+validation+" "+snapshot)
	check(not Wildlife.valid({"mode":"flee","offset":999999}),"Corrupt wildlife record is rejected")
	doe.follow(restored,nearby,Vector3.ZERO,false,0)
	check(is_instance_valid(doe.actor) and is_equal_approx(float(restored.world_state.west_roe.offset),float(record.offset)) and is_equal_approx(float(restored.world_state.west_roe.phase),float(record.phase)) and restored.world_state.west_roe.mode==record.mode,"Loading restores the original position, clip phase and direction")
	var save_path := "user://roe-encounter-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	var loaded := Model.new()
	check(model.save_game(save_path).ok and loaded.load_game(save_path).ok, "The original encounter survives a disk save after unloading")
	var before_near := JSON.stringify(loaded.data.world_state.west_roe)
	doe.follow(loaded.data,distant,Vector3.ZERO,true,.1)
	check(doe.actor==null and JSON.stringify(loaded.data.world_state.west_roe)==before_near, "Distant updates leave the unloaded animal and save alone")
	doe.follow(loaded.data,nearby,Vector3.ZERO,false,0)
	check(is_instance_valid(doe.actor) and doe.animator.current_animation=="Run" and JSON.stringify(loaded.data.world_state.west_roe)==before_near, "Returning restores this doe and its actual flight phase")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	world.free()
	if not directory.is_empty():
		RenderingServer.render_loop_enabled=true
	print("VALDORA_ROE_ENCOUNTER checks=%d failures=%d warning=%.3fs flight=%.3fm/2s" % [checks,failures,grounded,moved])
	quit(1 if failures else 0)

func _capture(label: String, _camera: Camera3D) -> void:
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		return
	await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	check(image!=null and not image.is_empty() and image.save_png(directory.path_join(label+".png"))==OK,"Game camera capture "+label)
