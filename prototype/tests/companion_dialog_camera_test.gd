extends SceneTree
## Real Main -> GameWorld -> VillagePerson dialogue path, actual imported rigs,
## native Camera3D projection and physics. The fixture skips unrelated scenery
## and startup menus; no production methods are extracted or replaced.
## This is a focused integration regression, not a complete village walkthrough
## or a rendered/device acceptance test.
const WorldScript := preload("res://scripts/world/game_world.gd")
const MainScript := preload("res://scripts/main.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const UI := preload("res://scripts/ui/game_ui.gd")
const HudStyle := preload("res://scripts/ui/roman_hud/hud_style.gd")
const SIZES := [Vector2i(1280,720),Vector2i(2184,1968),Vector2i(1080,2520)]
## Existing phone-density fixtures from roman_hud_test.gd, not device readings.
const MOBILE_LAYOUTS := [[Vector2i(1680,720),1.76],[Vector2i(1280,1153),1.35],[Vector2i(1280,2986),3.14]]

class DialogWorld extends WorldScript:
	func _ready() -> void:
		set_physics_process(false)
		_built = true
		_preview = Node3D.new()
		add_child(_preview)
		_materials = {"timber":Art.material(Color.BROWN)}
		_create_player()
		_create_companion_and_training()
		_camera = Camera3D.new()
		_camera.name = "WorldCamera"
		_camera.fov = 54.0
		_camera.near = 0.12
		_camera.far = 200.0
		add_child(_camera)
		_camera.make_current()
		village_life_world = VillageLifeWorld.new()
		add_child(village_life_world)
		village_life_world.set_physics_process(false)
		# These builder-owned nodes otherwise remain orphaned in a small fixture.
		for helper: Node3D in [population,regional,grove,scenery,look,opening_props,crops]:
			if helper.get_parent() == null:
				add_child(helper)
			helper.set_process(false)
			helper.set_physics_process(false)

	## Main's real Continue path runs the production setup() on this world.
	## It gets the builder-owned nodes setup()/sync_state() address, built as
	## _build_scene builds them; the unrelated village scenery (regional
	## houses, terrain, vegetation) stays skipped like in _ready. Called only
	## after every framing check, so those keep their measured scene.
	func prepare_continue() -> void:
		regional.current_origin = "italia"
		# _create_atmosphere minus add_child: _ready already parented the look.
		_sun = look.setup(self, _village_environment, scenery.sky_material)
		_materials["earth"] = Art.material(Color(0.32, 0.33, 0.22))
		_materials["wheat"] = Art.material(Color(0.65, 0.59, 0.29))
		scenery.sow_field(crops)
		farm_scene = FarmScene.new()
		farm_scene.name = "ValdoraFarm"
		add_child(farm_scene)
		farm_scene.build((crops.get_node("GrainHeads") as MultiMeshInstance3D).multimesh.mesh, scenery._plant_mesh("meadow", .5))
		_hint = Art.label(_player, "", Vector3(0, 1.25, 0), Color(1, 0.92, 0.70), 33)
		_hint.visible = false
		_buildings_root = Node3D.new()
		_buildings_root.name = "PlayerBuildings"
		add_child(_buildings_root)
		_resources_root = Node3D.new()
		_resources_root.name = "WoodStocks"
		add_child(_resources_root)
		_enemies_root = Node3D.new()
		_enemies_root.name = "Encounter"
		add_child(_enemies_root)
		_squad_root = Node3D.new()
		_squad_root.name = "Squad"
		add_child(_squad_root)

class DialogMain extends MainScript:
	func _ready() -> void:
		set_process(false)

var checks := 0
var failures: Array[String] = []
var viewport: SubViewport
var game: DialogMain
var world: DialogWorld
var marcus: Person
var capture_dir := OS.get_environment("IMPERATHEN_COMPANION_CAMERA_CAPTURE")


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _frame() -> Dictionary:
	var head := marcus.gaze_anchor()
	var torso := world._companion.global_position + Vector3.UP * 0.95
	return {"camera":str(world._camera.global_position),
		"head_visible":world._camera.is_position_in_frustum(head),
		"torso_visible":world._camera.is_position_in_frustum(torso),
		"head_uv":world._camera.unproject_position(head)/Vector2(viewport.size),
		"torso_uv":world._camera.unproject_position(torso)/Vector2(viewport.size)}


func _check_dialog_frame(label: String) -> void:
	world._update_camera(1.0)
	var frame := _frame()
	var inset := Rect2(Vector2(0.04,0.04),Vector2(0.92,0.92))
	_check(frame.head_visible and inset.has_point(frame.head_uv),label+": actual eye anchor stays inside the image")
	_check(frame.torso_visible and inset.has_point(frame.torso_uv),label+": torso stays inside the image")
	var mask := 1 | world._player.collision_layer | world._companion.collision_layer
	var query := PhysicsRayQueryParameters3D.create(world._camera.global_position,marcus.gaze_anchor(),mask)
	query.exclude = [world._companion.get_rid()]
	_check(world.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),label+": speaker sightline clears scenery and the actual player collider")
	var sphere := SphereShape3D.new()
	sphere.radius = WorldScript.CameraObstruction.RADIUS
	var volume := PhysicsShapeQueryParameters3D.new()
	volume.shape = sphere
	volume.margin = WorldScript.CameraObstruction.MARGIN
	volume.collision_mask = mask
	volume.transform = Transform3D(Basis.IDENTITY,world._camera.global_position)
	_check(world.get_world_3d().direct_space_state.intersect_shape(volume,1).is_empty(),label+": native camera volume clears scenery and both actors")
	_check(world._camera.current and world._camera.cull_mask != 0,label+": camera ownership and culling remain enabled")
	print("COMPANION_DIALOG_FRAME ",label," ",JSON.stringify(frame))


func _close_by_choice() -> void:
	var close_button: Button
	for button: Button in game.ui._screen.find_children("*","Button",true,false):
		if button.text.contains("Weitergehen"):
			close_button = button
			break
	_check(is_instance_valid(close_button),"Actual greeting offers its existing close choice")
	if is_instance_valid(close_button):
		close_button.pressed.emit()
	world._update_camera(1.0)
	_check(game.screen == "playing" and world._active,"Close choice returns to gameplay")
	_check(world._gaze_dialog_actor == null and not marcus._conversation_focused,"Close choice releases gaze and conversation focus")


func _check_dialog_layout(size: Vector2i, scale: float, density: float = 1.0) -> void:
	viewport.size = size
	HudStyle.dp_override = density
	game.ui._ui_scale = scale
	game.ui._apply_scale(game.ui._root)
	game.ui._rebuild_layout()
	await process_frame
	await process_frame
	var panel := game.ui._screen.get_node_or_null("DialogStage") as Control
	_check(is_instance_valid(panel),"Actual dialogue panel exists for %s / scale %.2f" % [size,scale])
	if not is_instance_valid(panel):
		return
	panel.call("refit")
	await process_frame
	world._update_camera(1.0)
	var rect := panel.get_global_rect()
	var head_world := marcus.gaze_anchor()
	var torso_world := world._companion.global_position+Vector3.UP*0.95
	var head := world._camera.unproject_position(head_world)
	var torso := world._camera.unproject_position(torso_world)
	var inset := Rect2(Vector2(size)*0.04,Vector2(size)*0.92)
	_check(world._camera.is_position_in_frustum(head_world) and inset.has_point(head),"Layout keeps the eye anchor inside the image on %s / scale %.2f" % [size,scale])
	_check(world._camera.is_position_in_frustum(torso_world) and inset.has_point(torso),"Layout keeps the torso inside the image on %s / scale %.2f" % [size,scale])
	_check(not rect.has_point(head),"Actual dialog panel leaves the eye anchor clear on %s / scale %.2f" % [size,scale])
	_check(not rect.has_point(torso),"Actual dialog panel leaves the torso clear on %s / scale %.2f" % [size,scale])
	print("COMPANION_DIALOG_LAYOUT ",JSON.stringify({"viewport":str(size),"ui_scale":scale,
		"density_fixture":density,"panel":str(rect),"head":str(head),"torso":str(torso),"screen_scale":game.ui._screen_scale}))


func _setup_review(ground: StaticBody3D) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	# Neutral fixture lighting and a mesh of the actual test floor. These are
	# review aids, not the village's authored environment or its art approval.
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.16,0.18,0.20)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.65
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50,-30,0)
	sun.light_color = Color.WHITE
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	world.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var floor_box := BoxMesh.new()
	var ground_collision := ground.get_child(0) as CollisionShape3D
	floor_box.size = (ground_collision.shape as BoxShape3D).size
	floor_mesh.mesh = floor_box
	floor_mesh.material_override = WorldScript.Art.material(Color(0.38,0.38,0.38))
	ground.add_child(floor_mesh)


func _capture(label: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := capture_dir.path_join(label+".png")
	DirAccess.make_dir_recursive_absolute(capture_dir)
	var image := viewport.get_texture().get_image()
	_check(image != null and not image.is_empty() and image.save_png(path)==OK,"Actual rendered dialogue frame saved: "+label)
	var metadata := _frame()
	metadata["display_server"] = DisplayServer.get_name()
	metadata["size"] = [viewport.size.x,viewport.size.y]
	metadata["marcus_model"] = marcus.active_model_path
	metadata["player_model"] = world._figure.active_model_path
	metadata["fixture_lighting"] = "neutral white directional 1.3, ambient 0.65, grey floor"
	var receipt := FileAccess.open(capture_dir.path_join(label+".json"),FileAccess.WRITE)
	if receipt != null:
		receipt.store_string(JSON.stringify(metadata,"\t")+"\n")


func _run() -> void:
	viewport = SubViewport.new()
	viewport.size = SIZES[0]
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	game = DialogMain.new()
	viewport.add_child(game)
	game.model = Model.new()
	game.model.new_game("italia",true,true,false,true)
	_check(game.model.execute("village_childhood_action",{"action_id":"i01_yard"}).get("ok",false),"Real I01 yard choice accepted")
	world = DialogWorld.new()
	game.world = world
	viewport.add_child(world)
	world._state = game.model.data
	world.village_life_world.state = game.model.data
	world._sync_companion()
	world._figure.configure_meshy_youth(true,WorldScript.YouthOutfit.for_state(game.model.data))
	marcus = world._companion.get_node("Figure") as Person
	game.model.npc_observations = world.npc_observations
	game.model.npc_sight_check = world.npc_sight_clear
	game.ui = UI.new()
	viewport.add_child(game.ui)
	game.ui._state = game.model.data
	game.ui.action_requested.connect(game._on_ui_action)
	game.screen = "playing"
	game.session_started = true
	world.action_requested.connect(game._on_world_action)
	var ground := StaticBody3D.new()
	var ground_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0,0.2,30.0)
	ground_shape.shape = box
	ground.position.y = -0.1
	ground.add_child(ground_shape)
	world.add_child(ground)
	_setup_review(ground)
	_check(marcus.is_marcus_figure(),"Production companion uses the actual Marcus family")
	# The expected rig follows the production rule (YouthOutfit.for_state and
	# runtime_outfit), not a hard-coded file family.
	var youth_outfit := WorldScript.YouthOutfit.runtime_outfit("italia",12,WorldScript.YouthOutfit.for_state(game.model.data))
	var youth_prefix := String(WorldScript.YouthOutfit.RESOURCES[youth_outfit].path).get_slice("%d",0) if WorldScript.YouthOutfit.RESOURCES.has(youth_outfit) else ""
	print("COMPANION_DIALOG_PLAYER_RIG ",JSON.stringify({"outfit":youth_outfit,"expected_prefix":youth_prefix,"active":world._figure.active_model_path}))
	_check(not youth_prefix.is_empty() and world._figure.active_model_path.begins_with(youth_prefix),"Fixture player uses the production childhood outfit")
	var mesh_count := 0
	for mesh: MeshInstance3D in marcus.body.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh and mesh.is_visible_in_tree():
			mesh_count += 1
	_check(world._companion.is_visible_in_tree() and marcus.body.is_visible_in_tree() and mesh_count>0,"Actual Marcus hierarchy and mesh surfaces are visible")
	for gap: float in [2.8,0.8]:
		world._player.position = world._companion.position+Vector3(0,1.0,-gap)
		game.model.set_player_position(world._player.global_position)
		world._state = game.model.data
		world.village_life_world.state = game.model.data
		world._camera_yaw = 0.0
		world._camera_pitch = WorldScript.START_PITCH
		world._person_zoom = 3.05
		world._camera_initialized = false
		world._camera_obstruction.reset()
		world.set_active(true)
		await physics_frame
		await physics_frame
		world._update_camera(1.0)
		var free_transform := world._camera.global_transform
		var player_at := world._player.global_position
		var companion_at := world._companion.global_position
		if gap>2.0:
			for size: Vector2i in SIZES:
				viewport.size = size
				var negative := _frame()
				_check(not negative.head_visible and not negative.torso_visible,"Negative control: away-facing gameplay camera misses speaker on %s" % size)
		world.perform_interaction()
		# Opening may flush elapsed gameplay time; only the paused dialogue
		# frames below must leave the authoritative clock unchanged.
		var clock_before: float = game.model.data.world_seconds
		_check(game.screen == "dialog" and not world._active,"Real proximity interaction opens and pauses the Marcus dialogue")
		_check(world._gaze_dialog_actor == marcus and marcus._conversation_focused,"Real greeting owns the existing gaze and conversation focus")
		_check(game.ui._dialog_data.title == "Marcus · am Brunnen","Actual I01 well greeting is shown")
		_check(game.ui._dialog_data.choices.any(func(c:Dictionary)->bool: return c.get("action","")=="i01_contact_marcus"),"Actual I01 contact option is offered")
		for size: Vector2i in SIZES:
			viewport.size = size
			_check_dialog_frame("gap %.1f / %s" % [gap,size])
			if gap>2.0 and size in [SIZES[0],SIZES[2]]:
				await _capture("marcus-dialog-%dx%d" % [size.x,size.y])
		if gap>2.0:
			for scale: float in [1.0,1.25]:
				for size: Vector2i in SIZES:
					await _check_dialog_layout(size,scale)
				for layout: Array in MOBILE_LAYOUTS:
					await _check_dialog_layout(layout[0],scale,layout[1])
			HudStyle.dp_override = 0.0
			viewport.size = SIZES[2]
			game.ui._rebuild_layout()
			await process_frame
			await process_frame
			# One real wall blocks the established dialogue view. Recomposition
			# must use the existing native collision owner, not move the cast.
			var eye := marcus.gaze_anchor()
			var original_lens := world._camera.global_position
			var wall := StaticBody3D.new()
			var wall_shape := CollisionShape3D.new()
			var wall_box := BoxShape3D.new()
			wall_box.size = Vector3(2.2,3.0,0.12)
			wall_shape.shape = wall_box
			wall.add_child(wall_shape)
			world.add_child(wall)
			wall.global_position = eye.lerp(original_lens,0.6)
			var axis := original_lens-eye
			wall.rotation.y = atan2(axis.x,axis.z)
			await physics_frame
			await physics_frame
			var blocked := PhysicsRayQueryParameters3D.create(eye,original_lens,1)
			_check(not world.get_world_3d().direct_space_state.intersect_ray(blocked).is_empty(),"Negative control: actual wall blocks the original dialogue lens")
			world._camera_initialized = false
			_check_dialog_frame("wall / portrait")
			await _check_dialog_layout(MOBILE_LAYOUTS[2][0],1.25,MOBILE_LAYOUTS[2][1])
			HudStyle.dp_override = 0.0
			wall.free()
			await physics_frame
		_check(world._player.global_position == player_at and world._companion.global_position == companion_at,"Dialogue framing does not move either actor")
		_check(world._camera_yaw == 0.0 and world._camera_pitch == WorldScript.START_PITCH and world._person_zoom == 3.05,"Dialogue preserves user orbit and zoom")
		_check(game.model.data.world_seconds == clock_before,"Dialogue framing does not advance simulation")
		game._on_go_back_requested()
		_check(game.screen == "dialog" and world._gaze_dialog_actor == marcus,"Existing Back policy keeps the open choice and its focus")
		_close_by_choice()
		_check(world._camera.global_transform.is_equal_approx(free_transform),"Close restores the exact prior free camera")
		_check(game.model.data.village.childhood.screenplay.i01_contacts.is_empty(),"Leaving the greeting records no invented contact")
	# Resumed input uses the existing real movement/camera methods.
	var old_at := world._player.global_position
	var old_camera := world._camera.global_transform
	world.apply_camera_look(Vector2(30,8))
	world.set_touch_move(Vector2.RIGHT)
	for step in 6:
		world._move_player(1.0/60.0)
		await physics_frame
	world.set_touch_move(Vector2.ZERO)
	world._update_camera(1.0)
	_check(world._player.global_position.distance_to(old_at)>0.001 and not world._camera.global_transform.is_equal_approx(old_camera),"Resumed native movement and camera look respond to input")
	_check(world._gaze_dialog_actor == null and not marcus._conversation_focused,"Movement does not revive dialogue focus")
	# Main's existing scene/menu transition must release the same ownership.
	world.perform_interaction()
	_check(game.screen == "dialog" and marcus._conversation_focused,"Dialogue can open again after resumed movement")
	# The main menu ends the session; only Continue loads it again. The life is
	# saved first, as "Speichern und Hauptmenü" does before the menu.
	_check(game._save(false).get("ok",false),"Real save before the menu transition succeeds")
	game._show_menu()
	world._update_camera(1.0)
	_check(game.screen == "menu" and world._mode == "city" and world._gaze_dialog_actor == null and not marcus._conversation_focused,"Main scene/menu transition releases dialogue camera and talk state")
	world.prepare_continue()
	var continue_button: Button
	for button: Button in game.ui._screen.find_children("*","Button",true,false):
		if button.text == "Fortsetzen":
			continue_button = button
			break
	_check(is_instance_valid(continue_button) and not continue_button.disabled,"Main menu offers the real Continue choice for the saved life")
	if is_instance_valid(continue_button):
		continue_button.pressed.emit()
	await process_frame
	world._update_camera(1.0)
	_check(game.session_started and game.screen == "playing","Continue loads the saved life back into gameplay")
	_check(world._mode == "person" and world._active and world._gaze_dialog_actor == null,"Returning from menu has no stale dialogue focus")
	world._companion.hide()
	world.perform_interaction()
	_check(game.screen == "playing" and world._gaze_dialog_actor == null,"Hidden Marcus cannot acquire dialogue focus")
	world._companion.show()
	game._stop_opening_voice()
	viewport.free()
	await process_frame
	print("COMPANION_DIALOG_CAMERA_RESULT checks=%d failures=%d visible_meshes=%d" % [checks,failures.size(),mesh_count])
	print("COMPANION_DIALOG_CAMERA_PASS" if failures.is_empty() else "COMPANION_DIALOG_CAMERA_FAIL")
	quit(0 if failures.is_empty() else 1)
