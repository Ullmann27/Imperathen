extends SceneTree
# Targeted native fixture for the actual I-03 camera, not a story playthrough.
const World := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Director := preload("res://scripts/cinematic/opening_director.gd")
const Film := preload("res://scripts/story/i03_film.gd")
const YouthOutfit := preload("res://scripts/visuals/youth_outfit.gd")
var checks := 0
var failures := 0
func _initialize() -> void: _run.call_deferred()
func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _run() -> void:
	var model := Model.new()
	model.new_game("italia",true,true,false,true)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_physics_process(false)
	var player := world.get_cinematic_figure("player")
	var actor := world.get_node_or_null("Marcus") as Node3D
	_check(is_instance_valid(player) and is_instance_valid(actor), "production world instantiates both live actors")
	if failures:
		world.free()
		quit(1)
		return
	# Fixture advances only their positions/presence as at the station.
	actor.visible = true
	var player_body := player.get_parent() as Node3D
	player_body.global_position = world.get_cinematic_anchor("i03_coins") + Vector3(0,0.75,1.1)
	actor.global_position = player_body.global_position + Vector3(0,0,-1.7)
	var marcus := world.get_cinematic_figure("marcus")
	var director := Director.new()
	root.add_child(director)
	var ready := director.setup(world)
	_check(ready and marcus != player, "camera uses distinct real roles")
	if not ready or not is_instance_valid(marcus):
		director.free()
		world.free()
		quit(1)
		return
	var current := Film.vid_b(model.data,{})
	_check(current.get("id","") == Film.VID_B and String(current.get("location","")).contains("Cassias Stand"), "authored station film identity")
	var beat: Dictionary = {}
	for b in current.beats:
		if b.get("id","") == "i03_b_look": beat = b
	_check(beat.get("shot_id","") == "duo_react" and beat.get("actor_id","") == "marcus","actual silent reverse shot from station film")
	director.mission_actor_id = "marcus"
	director.begin_beat("",String(beat.get("id","")))
	_check(director.play("duo_react",2.2,false,0.0), "camera plays the real station reaction")
	# The production childhood player, as game_world.gd selects it from the same
	# state (YouthOutfit.for_state, with its installed stand-in), at exact LOD0.
	var player_age := int((model.data.get("player", {}) as Dictionary).get("age", 12))
	var outfit := YouthOutfit.runtime_outfit(String(model.data.get("origin_id", "italia")), player_age, YouthOutfit.for_state(model.data))
	var expected_path := String(YouthOutfit.RESOURCES[outfit].path) % 0 if YouthOutfit.RESOURCES.has(outfit) else ""
	var found_path := String(player.get("active_model_path"))
	print("I03_REVERSE_CUT player outfit=", outfit, " expected=", expected_path, " found=", found_path)
	_check(not expected_path.is_empty() and found_path == expected_path, "close-up uses the production childhood player at exact LOD0: expected '%s', found '%s'" % [expected_path, found_path])
	_check(bool(marcus.call("is_marcus_figure")) and String(marcus.get("active_model_path")).ends_with("_0.glb"), "Marcus keeps his separate mesh")
	var player_face := director._face_anchor(player, player.global_position + Vector3.UP*.36)
	var marcus_face := director._face_anchor(marcus, marcus.global_position + Vector3.UP*.42)
	var rev: Array = director._duo_framing("duo_react")
	var close: Array = director._duo_framing("duo_close")
	_check(Vector3(rev[2]).distance_to(player_face)<.001 and Vector3(rev[2]).distance_to(marcus_face)>.30, "reaction camera points to the player face")
	_check(Vector3(close[2]).distance_to(marcus_face)<.001 and Vector3(close[2]).distance_to(player_face)>.30, "the alternate close camera points to Marcus")
	director.finish()
	director.free()
	world.free()
	print("I03_REVERSE_CUT_NATIVE checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
