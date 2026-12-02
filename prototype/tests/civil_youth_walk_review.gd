extends "res://tests/character_cast_motion_review.gd"
## Capture the civilian gameplay presenter, a touch reversal and one domain-timed action.
const Entry := preload("res://tests/youth_combat_entry_test.gd")
const State := preload("res://scripts/domain/world_model.gd")
const Combat := preload("res://scripts/domain/combat_actions.gd")
var world: Entry.EntryWorld
var game := State.new()
var commands := 0
var sampled_action := false

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()

func _command(action: String, args: Dictionary) -> void:
	game.set_player_position(world._player.position)
	var result := game.execute(action,args)
	if action == "village_unarmed_attack" and bool(result.get("ok",false)):
		commands += 1
	world._actions.sync(game.data)

func _run() -> void:
	_setup()
	world = Entry.EntryWorld.new()
	stage.add_child(world)
	game.new_game("italia",true,true,true)
	world._state = game.data
	world._mode = "person"
	world._active = true
	world._camera_yaw = 0.0
	world._actions.state = game.data
	world.action_requested.connect(_command)
	world._player.position = Vector3(0,.91,.9)
	world._figure.rotation.y = 0.0
	world._figure.set_process(false)
	world._figure.set_physics_process(false)
	world._figure.set_ambient_gaze(false)
	world._figure._check_lod = 10000.0
	if not world._figure.configure_meshy_youth(true,"civil") or not world._figure._uses_youth_mocap():
		printerr("Civilian performance requires the original recorded gait and action library.")
		quit(2)
		return
	title.text = "Valdora   /   Junger Hauptcharakter"
	# Low side view with a fixed floor reference throughout the reversal.
	cam.position = Vector3(4.0,1.35,1.35)
	cam.fov = 34.0
	cam.look_at(Vector3(0,.80,-.7))
	for tick in 505:
		await physics_frame
		match tick:
			0: cue.text = "Zivile Spielfigur"
			24:
				cue.text = "Gehen"
				world.set_touch_move(Vector2.UP)
			146:
				cue.text = "Bremsen"
				world.set_touch_move(Vector2.ZERO)
			194:
				cue.text = "Kehrtwende"
				world.set_touch_move(Vector2.DOWN)
			296:
				cue.text = "Anhalten"
				world.set_touch_move(Vector2.ZERO)
			354:
				cue.text = "Trainingsbewegung"
				world.perform_attack("jab_right")
		world._move_player(1.0/60)
		world._animate_figure()
		world._advance_pending_attack()
		if Combat.busy(game.data):
			world._actions.sync(game.data)
			if world._figure.animator.current_animation == &"jab_right":
				sampled_action = true
			Combat.advance(game.data,1.0/60)
			world._actions.sync(game.data)
		world._figure._process(1.0/60)
	print("CIVIL_PRESENTATION ",world._figure.active_model_path," actions=",commands," recorded_action=",sampled_action)
	quit(0 if commands == 1 and sampled_action else 1)
