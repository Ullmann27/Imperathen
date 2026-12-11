extends SceneTree
## Production bodies, swept collisions and animation following an actual intention.

const Model = preload("res://scripts/domain/world_model.gd")
const World = preload("res://scripts/world/game_world.gd")
const Behavior = preload("res://scripts/domain/npc_behavior.gd")
const Life = preload("res://scripts/story/village_life.gd")
const Layout = preload("res://scripts/world/village/village_layout.gd")
const Population = preload("res://scripts/world/village/village_population.gd")
const LocalNavigation = preload("res://scripts/world/village/village_local_navigation.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


## Longest way a resident walking at 0.9 m/s needs to brake to a stand.
const STOPPING_M := 0.09


func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		push_error(message)


func _run() -> void:
	var model := Model.new()
	model.new_game("italia",true,true)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_physics_process(false)
	model.npc_observations = world.npc_observations
	await physics_frame
	await physics_frame
	_check(world.population.actors.size() == 28 and world.village_life_world.actors.size() == 15,"Decisions reuse all existing residents without duplicate bodies")
	var population: Node3D = world.population
	var actor: CharacterBody3D = population.actors.marcellus
	var behavior: Dictionary = model.data.village.behavior.people.marcellus
	var original := actor.position
	behavior.activity = "explore"
	behavior.reason = "curiosity"
	population.sync_behavior(model.data)
	for tick in 20:
		await physics_frame
		population.advance_to(float(tick+1)*0.1)
	_check(actor.position.distance_to(original) > 1.0,"Curiosity causes real collision-checked movement along a village path")
	_check(float(population.behavior_observations().marcellus.route_distance) > 1.0,"Observed route progress follows the actual body")
	_check(actor.get_meta("activity","") == "march" and actor.get_node("Figure").speed > 0.1,"Walking intent is visible through the production locomotion driver")
	# A resident may become tired anywhere, not only at the workplace.
	behavior.activity = "rest"
	behavior.reason = "tired"
	var offsite_rest := actor.position
	var offsite_distance := float(population.behavior_observations().marcellus.route_distance)
	for tick in 7:
		await physics_frame
		population.advance_to(population.seconds+0.1)
	# A walker brakes to a stand (PedestrianStep.BRAKING) instead of freezing in
	# mid-stride: at his 0.9 m/s that is at most 0.9²/(2·5) = 8.1 cm.
	var stopped := actor.position.distance_to(offsite_rest)
	var progress := float(population.behavior_observations().marcellus.route_distance)-offsite_distance
	_check(stopped < STOPPING_M,"Rest away from work stops actual travel within one braking distance (%.3f m)" % stopped)
	_check(progress > -0.001 and progress < STOPPING_M,"Rest does not rewind the resident's route progress (%.3f m)" % progress)
	_check(actor.get_node("Figure").speed < 0.06,"Offsite rest stops the actual locomotion driver")
	behavior.activity = "work"
	behavior.reason = "daily_work"
	# He walks back and brakes early at his station; give him the time that takes.
	for tick in 60:
		await physics_frame
		population.advance_to(population.seconds+0.1)
		if tick >= 23 and actor.get_node("Figure").speed < 0.06:
			break
	_check(actor.position.distance_to(original) < 0.15,"Work choice returns through the same safe corridor to the workplace")
	_check(actor.get_meta("intent","") == "work" and actor.get_node("Figure").speed < 0.06,"The resident stops before working")
	behavior.activity = "rest"
	behavior.reason = "tired"
	var resting := actor.position
	for tick in 7:
		await physics_frame
		population.advance_to(population.seconds+0.1)
	_check(actor.position.distance_to(resting) < STOPPING_M,"A break actually stops travel instead of only changing a caption")
	_check(actor.get_node("Figure").speed < 0.06,"A resting resident does not walk in place")
	# Human proximity uses the same physical body; a swept step cannot go through
	# a nearby building while attempting to be courteous.
	behavior.activity = "yield"
	behavior.reason = "personal_space"
	population.update_nearby(actor.global_position+Vector3(-.7,.9,0),true)
	var before_yield := actor.position
	# He turns toward the free side before he steps (3.5 rad/s): up to 0.9 s.
	for tick in 15:
		await physics_frame
		population.advance_to(population.seconds+0.1)
	_check(actor.position.x > before_yield.x+0.08,"A passerby physically gives the nearby player some room")
	_check(actor.position.distance_to(original) < .8,"Courtesy stays inside a bounded local corridor")
	# Authoritative family/quest locations and hitboxes stay aligned.
	for id: String in ["julia","silvanus","sextus"]:
		var at := Life.actor_position(model.data,id)
		var actual: Vector3 = world.village_life_world.actor_position(id)
		_check(Vector2(actual.x,actual.z).is_equal_approx(at),"Quest and physical position remain identical for "+id)
		_check(world.village_life_world.actors[id].collision_layer == Layout.CITIZEN_LAYER,"Alive quest resident keeps the expected physical body: "+id)
	Behavior.observe(model.data,world.npc_observations())
	_check(model.data.village.behavior.people.marcellus.observed and model.data.village.behavior.people.julia.observed,"The live observer records background and story people")
	_check(model._validate_state(model.data).is_empty(),"World observations do not change domain or resource validity")
	var saved_position: Array = model.data.village.behavior.people.marcellus.position.duplicate()
	var saved_distance := float(model.data.village.behavior.people.marcellus.route_distance)
	population.advance_to(0.0,true)
	_check(actor.position.is_equal_approx(Vector3(float(saved_position[0]),float(saved_position[1]),float(saved_position[2]))),"Reload placement restores the saved physical position")
	_check(is_equal_approx(float(population.behavior_observations().marcellus.route_distance),saved_distance),"Reload placement preserves route progress")
	# Block the next route segment with a real collision shape, then observe
	# travel. No direct position assignment is allowed to tunnel past it.
	behavior.activity = "explore"
	behavior.reason = "curiosity"
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.25,2.4,2.4)
	shape.shape = box
	wall.position = actor.position+Vector3(.9,1.2,0)
	wall.add_child(shape)
	world.add_child(wall)
	await physics_frame
	for tick in 30:
		await physics_frame
		population.advance_to(float(tick+1)*0.1)
	_check(actor.position.x < wall.position.x-.35,"An autonomous goal cannot move its real body through a wall")
	_check(actor.get_meta("yielding",false),"Blocked autonomous movement is recorded rather than teleported")
	population.set_active(false)
	var paused: Array = population.snapshot()
	population.advance_to(15.0)
	_check(population.snapshot() == paused,"Pausing stops autonomous movement and its animation driver")
	await _check_raider_binding(world,model.data)
	world.queue_free()
	await process_frame
	await _check_local_social_navigation()
	await _check_raider_authority()
	if failures.is_empty():
		print("NPC behavior world: %d checks passed" % checks)
		quit(0)
	else:
		print("NPC behavior world: %d failures / %d checks" % [failures.size(),checks])
		quit(1)


func _check_local_social_navigation() -> void:
	# Independent production-population fixture with exactly two real bodies.
	# The wall is deliberately not part of the authored village route.
	var model := Model.new()
	model.new_game("italia",true,true)
	var stage := Node3D.new()
	root.add_child(stage)
	var population := Population.new()
	stage.add_child(population)
	var flavia_item := Layout.resident("flavia")
	population._add_resident(flavia_item,4)
	population._add_resident(Layout.resident("bassa"),18)
	var actor: CharacterBody3D = population.actors.flavia
	var peer: CharacterBody3D = population.actors.bassa
	var start := actor.position
	peer.position = start+Vector3(3.0,0.0,0.0)
	var target := start+Vector3(1.7,0.0,0.0)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.position = start+Vector3(.85,1.2,0.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.25,2.4,1.0)
	shape.shape = box
	wall.add_child(shape)
	stage.add_child(wall)
	var resident: Dictionary = model.data.village.behavior.people.flavia
	resident.activity = "socialize"
	resident.reason = "company"
	resident.partner = "bassa"
	var neighbor: Dictionary = model.data.village.behavior.people.bassa
	neighbor.activity = "rest"
	neighbor.reason = "tired"
	Behavior.observe(model.data,population.behavior_observations(),true)
	population.sync_behavior(model.data)
	population.set_active(true)
	await physics_frame
	await physics_frame
	_check(not LocalNavigation.clear_leg(actor,actor.global_position,target),"A direct conversation route is physically obstructed")
	var path := LocalNavigation.plan(actor,target)
	_check(path.size() == 2,"The local planner finds a two-leg detour around the real obstruction")
	var bypassed := false
	var crossed_wall := false
	for tick in 90:
		await physics_frame
		population.advance_to(population.seconds+.1)
		Behavior.observe(model.data,population.behavior_observations(),true)
		var p := actor.position-start
		bypassed = bypassed or absf(p.z) > .8
		crossed_wall = crossed_wall or (absf(p.x-.85) < .30 and absf(p.z) < .60)
	_check(bypassed and not crossed_wall,"The production body walks around rather than through the wall")
	_check(actor.position.distance_to(peer.position) <= 1.5 and actor.position.distance_to(peer.position) >= .95,"Social movement reaches a bounded personal-space distance off the authored route")
	_check(actor.get_meta("social_arrived",false) and actor.get_node("Figure").speed < .06,"Arrival stops locomotion before a conversation gesture")
	var arrived := actor.position
	peer.visible = false
	peer.collision_layer = 0
	Behavior.observe(model.data,population.behavior_observations(),true)
	for tick in 10:
		await physics_frame
		population.advance_to(population.seconds+.1)
	_check(actor.position.distance_to(arrived) < .04 and not actor.get_meta("social_arrived",true),"A hidden partner ends the approach instead of sending the resident to a stale point")
	resident.activity = "work"
	resident.reason = "daily_work"
	resident.partner = ""
	for tick in 100:
		await physics_frame
		population.advance_to(population.seconds+.1)
	_check(actor.position.distance_to(start) < .16,"After social travel the resident physically returns to the original workplace")
	_check(actor.get_node("Figure").speed < .06,"Returning to work ends the walking animation")
	# A completely blocked destination is never accepted as a traversable leg.
	var enclosure := StaticBody3D.new()
	enclosure.collision_layer = 1
	enclosure.position = target+Vector3.UP*1.2
	var enclosure_shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = Vector3(1.0,2.4,1.0)
	enclosure_shape.shape = solid
	enclosure.add_child(enclosure_shape)
	stage.add_child(enclosure)
	await physics_frame
	await physics_frame
	_check(LocalNavigation.plan(actor,target).is_empty(),"A target inside solid geometry yields no path")
	stage.queue_free()
	await process_frame


func _check_raider_binding(world: Node3D, data: Dictionary) -> void:
	# Isolated presentation fixture: no battle commands, rewards or live-save
	# mutation. Exercise the real VillageLifeWorld creation/binding path.
	var original := JSON.stringify(data)
	var fixture := data.duplicate(true)
	fixture.village.raid.active = true
	fixture.village.raid.status = "active"
	fixture.village.raid.enemies = [{"id":"binding_raider","x":-5.0,"z":-62.0,
		"health":45,"max_health":45,"attack_timer":0.9,"loot_timer":0.0}]
	world.village_life_world.sync_state(fixture,"balanced")
	var raiders: Dictionary = world.village_life_world.raiders
	_check(raiders.has("binding_raider"),"Production village raid creates the observed attacker body")
	if not raiders.has("binding_raider"):
		return
	world.village_life_world.set_physics_process(false)
	var raider: CharacterBody3D = raiders.binding_raider
	var figure: Node3D = raider.get_node("Figure")
	_check(raider.visible and raider.collision_layer == 1,"Live attacker owns the visible swept collision body")
	_check(figure.speed == 0.0,"Spawning at a saved position does not invent a stride from the world origin")
	var spawn := raider.position
	fixture.world_seconds += .1
	fixture.village.raid.enemies[0].x += .12
	world.village_life_world.sync_state(fixture,"balanced")
	_check(raider.position == spawn,"A new domain target cannot teleport the raider mesh or collision body")
	await physics_frame
	for frame in 6:
		var before := raider.position
		world.village_life_world._advance_raiders(1.0/60.0)
		var travelled := raider.position.distance_to(before)
		_check(travelled <= .02001 and is_equal_approx(figure.speed,travelled*60.0),"Raider stride speed follows actual swept per-frame displacement")
	_check(raider.position.distance_to(spawn+Vector3(.12,0,0)) < .0001,"Six physics steps reach the domain endpoint without overshooting")
	# An attacker without an approved figure of his own shows nobody (AdultCast,
	# owner's rule of 03.12.2026: no old kit figure steps in). His collision
	# body, stride and obstacle handling are judged all the same; his rig only
	# when such a figure exists.
	var raider_shown: bool = is_instance_valid(figure.body) and not figure.body.find_children("*","MeshInstance3D",true,false).is_empty()
	_check(raider_shown or figure.active_model_path.is_empty(),"An attacker without an approved figure shows no body and names no model")
	if raider_shown:
		_check(figure.meshy_asset_id == "unit_germanic_axe_fighter" and figure.active_model_path.begins_with("res://assets/meshy/characters/unit_germanic_axe_fighter_"),"VillageLifeWorld selects the actual imported Meshy axe fighter")
		figure.set_process(false)
		figure._process(.13)
		var rigs: Array[Node] = figure.body.find_children("*","Skeleton3D",true,false)
		var meshes: Array[Node] = figure.body.find_children("*","MeshInstance3D",true,false)
		var skinned_bodies := 0
		for mesh: MeshInstance3D in meshes:
			if mesh.skin != null:
				skinned_bodies += 1
		_check(rigs.size() == 1 and skinned_bodies == 1 and rigs[0].get_bone_count() == 15,"Bound raider carries exactly one imported skinned body and one 15-joint rig")
		_check(figure.animator != null and figure.animator.has_animation("march") and figure.animator.has_animation("attack") and figure.clip == "march","Raid movement reaches the actual imported locomotion clip")
		if rigs.size() == 1:
			var rig := rigs[0] as Skeleton3D
			var foot := rig.find_bone("Foot_R")
			if foot >= 0:
				rig.force_update_all_bone_transforms()
				var before := rig.get_bone_global_pose(foot).origin
				fixture.world_seconds += .1
				fixture.village.raid.enemies[0].x += .12
				world.village_life_world.sync_state(fixture,"balanced")
				world.village_life_world._advance_raiders(.1)
				figure._process(.1)
				rig.force_update_all_bone_transforms()
				_check(before.distance_to(rig.get_bone_global_pose(foot).origin) > .001,"Production raid driver animates the bound foot relative to its actually moving body")
			else:
				_check(false,"Bound raid rig exposes its animated foot")
	# A newly inserted obstacle must also stop the interpolated body. The model's
	# own sweep remains a separate rule check; rendering cannot bypass it.
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.12,2.2,2.0)
	wall_shape.shape = box
	wall.add_child(wall_shape)
	wall.position = spawn+Vector3(.75,1.1,0)
	world.add_child(wall)
	await physics_frame
	fixture.world_seconds += .1
	fixture.village.raid.enemies[0].x += 2.0
	world.village_life_world.sync_state(fixture,"balanced")
	for frame in 90:
		world.village_life_world._advance_raiders(1.0/60.0)
	_check(raider.position.x < wall.position.x-.33 and figure.speed < .001,"A collision blocks the real interpolated raider and stops foot cycling")
	var paused_at := raider.position
	world.village_life_world.set_active(false)
	world.village_life_world._advance_raiders(.1)
	_check(raider.position == paused_at and figure.speed == 0.0,"Pause freezes the target follower and its speed")
	world.village_life_world.set_active(true)
	fixture.village.raid.enemies[0].health = 0
	world.village_life_world.sync_state(fixture,"balanced")
	world.village_life_world._advance_raiders(.1)
	_check(raider.position == paused_at and raider.collision_layer == 0 and figure.speed == 0.0,"A defeated raider stops and removes its collision blocker")
	wall.free()
	_check(JSON.stringify(data) == original,"Rendering a raid fixture cannot grant rewards or mutate the live domain")


func _check_raider_authority() -> void:
	var model := Model.new()
	model.new_game("italia",true,false,true)
	model.data.village.raid.number = 1
	Life._begin_raid(model.data)
	var first: String = model.data.village.raid.enemies[0].id
	for index in model.data.village.raid.enemies.size():
		if index > 0:
			model.data.village.raid.enemies[index].x = -20.0-index*2
			model.data.village.raid.enemies[index].z = -70.0
	model.set_player_position(Vector3(-1,.91,-62))
	_check(model._validate_state(model.data).is_empty(),"Physical raid fixture starts from a valid authoritative world")
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_physics_process(false)
	world.village_life_world.set_physics_process(false)
	world.set_raid_physics_authority(true)
	model.raid_observations = world.raid_observations
	model.combat_sight_check = world.combat_sight_clear
	model.combat_motion_check = world.combat_safe_motion
	var actor: CharacterBody3D = world.village_life_world.raiders[first]
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.12,2.2,2)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(-3.8,1.1,-62)
	world.add_child(wall)
	await physics_frame
	await physics_frame
	var max_error := 0.0
	var health := int(model.data.player.health)
	for frame in 180:
		world.village_life_world._advance_raiders(1.0/60.0)
		model.advance(1.0/60.0)
		world.sync_combat_state(model.data)
		var saved: Dictionary = model.data.village.raid.enemies[0]
		max_error = maxf(max_error,Vector2(saved.x,saved.z).distance_to(Vector2(actor.global_position.x,actor.global_position.z)))
	_check(max_error < .000001,"Combat coordinates exactly follow the visible swept body on every physics tick")
	_check(actor.position.x < wall.position.x-.33,"The authoritative raid body cannot advance through a wall")
	_check(model.data.player.health == health,"Blocked raiders cannot deal damage from an invisible position beyond the wall")
	_check(model._validate_state(model.data).is_empty(),"Continuous observed movement preserves the complete world schema")
	# Commands also sample the body, even between two simulation ticks.
	wall.free()
	await physics_frame
	world.village_life_world._advance_raiders(1.0/60.0)
	var guard: Dictionary = model.execute("village_unarmed_guard",{})
	_check(guard.ok and is_equal_approx(float(model.data.village.raid.enemies[0].x),actor.position.x),"A combat command refreshes its target position before validating contact")
	var path := "user://raid_authority_%s.json" % Time.get_ticks_usec()
	world.village_life_world._advance_raiders(1.0/60.0)
	_check(model.save_game(path).ok,"The actual physical raid position is saveable")
	var restored := Model.new()
	_check(restored.load_game(path).ok and is_equal_approx(float(restored.data.village.raid.enemies[0].x),actor.position.x),"Save/load retains the physical target rather than an ahead-of-body destination")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".bak"))
	var old := float(model.data.village.raid.enemies[0].x)
	model.raid_observations = func(): return {"world_id":"different_world","positions":{first:Vector2(99,99)}}
	model._observe_raid_positions(model.data)
	_check(is_equal_approx(float(model.data.village.raid.enemies[0].x),old),"A stale renderer from another world cannot replace saved raid coordinates")
	world.free()
