extends SceneTree
## Isolated Godot engine test of actual unarmed practice and defence.
## No quest/world-save mutation or real phone performance is claimed.
const Training = preload("res://scripts/world/city_training.gd")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("CITY_TRAINING_TEST_REQUIRES_ISOLATION")
		quit(2)
		return
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		printerr("CITY_TRAINING_FAIL: "+description)

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var training := Training.new()
	world.add_child(training)
	await physics_frame
	_check(training.available, "The original village training dummy and combat state are available")
	_check(is_instance_valid(training.dummy),"The physical 3D training prop comes from an authored GLB")
	_check(training.state().get("practice_hits",-1) == 0,"Unarmed sandbox starts with no awarded practice hits")
	_check(not training.select_technique("elbow_right"), "An unearned elbow cannot be selected through the training UI")
	_check(not training.select_technique("thrust"), "The unarmed selector cannot grant a child a service weapon")
	_check(not training.select_technique("unknown"), "Unknown techniques leave the selected move intact")
	# The recovered contact data defines a real jab, not the previous 1.5 m
	# radius shortcut. The old 1.2 m position must now remain a miss.
	var distant := training.execute_attack(Vector3(0.0,0.92,-5.8),0.0)
	_check(bool(distant.get("ok",false)), "Out-of-reach input still permits a swing")
	for step in 55:
		await physics_frame
		training.tick(1.0/60.0)
	_check(training.state().get("practice_hits",-1) == 0,"A jab at the old 1.2 m position cannot fabricate a contact")
	for step in 60:
		training.tick(1.0/60.0)
	var attack := training.execute_attack(Vector3(0.0,0.92,-6.4),0.0)
	_check(bool(attack.get("ok",false)),"Age 12 unarmed jab can enter the combat timing authority")
	var observed_hit := false
	for step in 55:
		await physics_frame
		var event: Dictionary = training.tick(1.0/60.0)
		if bool(event.get("practice",false)):
			observed_hit = true
	_check(observed_hit,"Only a timed, facing-checked contact can award the one practice hit")
	_check(training.state().get("practice_hits",-1) == 1,"A completed strike awards exactly one hit")
	_check(training.state().get("stamina",100.0) < 100.0,"The strike consumes real sandbox stamina")
	_check(not bool(training.state().get("service_gear",true)),"A child does not receive adult Gladius or Scutum entitlement")
	var wrong_facing := training.execute_attack(Vector3(0.0,0.92,-6.4),PI)
	_check(bool(wrong_facing.get("ok",false)), "A swing facing away is allowed but cannot hit")
	for step in 55:
		await physics_frame
		training.tick(1.0/60.0)
	_check(training.state().get("practice_hits",-1) == 1, "A wrong-facing swing awards no additional hit")
	for step in 60:
		training.tick(1.0/60.0)
	var moving := training.execute_attack(Vector3(0.0,0.92,-6.4),0.0)
	_check(bool(moving.get("ok",false)), "A near swing may start before movement is observed")
	for step in 55:
		await physics_frame
		training.tick(1.0/60.0, Vector3(0.0,0.92,-5.8))
	_check(training.state().get("practice_hits",-1) == 1, "Observed position at contact prevents stale-position phantom hits")
	for step in 60:
		training.tick(1.0/60.0)
	var blocked := training.execute_block()
	_check(bool(blocked.get("ok",false)),"Unarmed guard uses the existing authoritative defence window")
	_check(training.state().get("guard_remaining",0.0)>0.0,"Defence has a measurable expiration time")
	for step in 70:
		await physics_frame
		training.tick(1.0/60.0)
	_check(training.state().get("guard_remaining",-1.0)<0.0001,"Guard automatically expires")
	_check(training.state().get("stamina",100.0)<=100.0,"Stamina remains bounded")
	# Earn the same unlocks as the campaign through actual timed contacts.
	# The selector does not maintain a second training counter or entitlement.
	for repetition in 7:
		var next: Dictionary = training.execute_attack(Vector3(0.0,0.92,-6.4),0.0)
		_check(bool(next.get("ok",false)), "A real practice jab starts for unlock %d" % repetition)
		_check(not training.select_technique("jab_left"), "Selection cannot replace an in-flight authoritative technique")
		for step in 90:
			training.tick(1.0/60.0)
	_check(training.state().get("practice_hits",-1)==8, "Eight actual contacts unlock elbows exactly once through existing progression")
	_check(training.select_technique("elbow_right"), "The earned right elbow is selectable")
	var elbow: Dictionary = training.execute_attack(Vector3(0.0,0.92,-6.58),0.0)
	_check(bool(elbow.get("ok",false)), "The selected elbow enters the original combat authority")
	_check(training.model.data.village.unarmed.technique=="elbow_right", "The UI selection controls the real strike, not only its label")
	var elbow_hits := 0
	for step in 75:
		var event: Dictionary = training.tick(1.0/60.0)
		if bool(event.get("practice",false)):
			elbow_hits += 1
	_check(elbow_hits==1 and training.state().get("practice_hits",-1)==9, "The measured elbow capsule awards exactly one real short-range contact")
	world.free()
	await process_frame
	print("CITY_TRAINING_RESULT "+JSON.stringify({"checks":checks,"failures":failures,"success":failures.is_empty(),"real_player_save":false,"android_device":false}))
	print("CITY_TRAINING_PASS" if failures.is_empty() else "CITY_TRAINING_FAIL")
	quit(0 if failures.is_empty() else 1)
