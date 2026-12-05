extends SceneTree
## Captures the production GameWorld and WorldCamera in an isolated scene.
## Actor rendering and input are off. No save is written or cast gate altered.
const GameWorld := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Clock := preload("res://scripts/domain/world_clock.gd")
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const HEIGHT_M := 1.60
const SHOTS := {
	"01-Eichenweg": [Vector2(-302,1.3),Vector2(-335,10),1.25,54.0],
	"02-Waldlichtung": [Vector2(-377,36),Vector2(-407,46),1.25,54.0],
	"03-Rueckenanstieg": [Vector2(-513,36),Vector2(-550,23),1.42,54.0],
	"04-Blick-nach-Valdora": [Vector2(-574,-24),Vector2(-13,10),3.7,54.0],
	"05-Valdora-im-Tal-Detail": [Vector2(-574,-24),Vector2(-13,10),3.7,32.0],
}
var out := ""

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	_run.call_deferred()

func _run() -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i.ZERO
	RenderingServer.render_loop_enabled = false
	var state := Model.new()
	state.new_game("italia",true,true)
	Clock.book(state.data,"wait",maxi(0,13*3600-int(state.data.calendar.clock.second)),"Landschaftskamera",true)
	var world := GameWorld.new()
	root.add_child(world)
	world.set_quality("low")
	world.setup(state.data)
	world.set_active(false)
	world.set_physics_process(false)
	world.set_process(false)
	world._figure.hide()
	for shape: Node in world._player.get_children():
		if shape is GeometryInstance3D:
			shape.hide()
	for actor: Node in world.get_tree().get_nodes_in_group("village_people"):
		if actor is Node3D:
			actor.hide()
	var camera := world._camera
	camera.make_current()
	var rows := {}
	for title: String in SHOTS:
		var shot: Array = SHOTS[title]
		var ground: Vector2 = shot[0]
		var target: Vector2 = shot[1]
		var point := Vector3(ground.x,Terrain.surface_height(ground),ground.y)
		world._player.position = point + Vector3.UP*.90
		for tick: int in 24:
			world.regional_terrain.follow(point,"low")
		await physics_frame
		camera.fov = float(shot[3])
		var focus := Vector3(target.x,Terrain.surface_height(target)+float(shot[2]),target.y)
		camera.look_at_from_position(point+Vector3.UP*HEIGHT_M,focus,Vector3.UP)
		if world.vegetation != null:
			world.vegetation.set_player_position(point)
			world.vegetation.set_wind_time(2.0)
		for frame: int in 3:
			await process_frame
			RenderingServer.force_draw(false)
		var image := root.get_texture().get_image()
		if image == null or image.is_empty() or image.save_png(out.path_join(title+".png")) != OK:
			quit(1)
			return
		rows[title] = {"camera":str(camera.global_position),"target":str(focus),"fov":camera.fov,"relative_height_m":HEIGHT_M,"engine":Engine.get_version_info().string,"quality":"low","hour":13,"mode":"production landscape, QA-camera placed at player eye height; no actors"}
		print("WEST_TRAIL_CAMERA ",title," ",str(camera.global_position))
	var receipt := FileAccess.open(out.path_join("native-cameras.json"),FileAccess.WRITE)
	receipt.store_string(JSON.stringify(rows,"\t")+"\n")
	RenderingServer.render_loop_enabled = true
	world.queue_free()
	await process_frame
	quit()
