extends SceneTree
## The Italia player's presentation contract after the retired hero_quality
## figure was withdrawn (de159762): the player is the owner's original youth,
## LOD switching keeps that identity and its pose, and an adult player shows
## only its admitted combat-cast figure or nothing. The retired body never returns.

const Person := preload("res://scripts/visuals/village_person.gd")
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
const RETIRED := "res://assets/characters/hero_quality_"
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func triangles(person: Person) -> int:
	var total := 0
	for mesh: MeshInstance3D in person.body.find_children("*","MeshInstance3D",true,false):
		if not mesh.visible or not mesh.mesh:
			continue
		for surface in mesh.mesh.get_surface_count():
			var indices: int = mesh.mesh.surface_get_array_index_len(surface)
			total += (indices if indices > 0 else mesh.mesh.surface_get_array_len(surface)) / 3
	return total


func run() -> void:
	check(Person.youth_outfit_installed("civil"),"The owner's original civil youth is installed")
	if failures:
		print("HERO_FACE_TEST ",checks," checks, ",failures," failed")
		quit(1)
		return
	var hero := Person.new()
	var other := Person.new()
	root.add_child(hero)
	root.add_child(other)
	hero.set_process(false)
	other.set_process(false)
	hero.configure("player","italia",12)
	other.configure("player","italia",12)
	check(not hero.active_model_path.begins_with(RETIRED),"An unconfigured Italia player never falls back to the retired hero body")
	check(hero.configure_meshy_youth(true,"civil") and hero.active_model_path == hero.youth_path(0),"The Italia player selects the original civil youth")
	check(other.configure_meshy_youth(true,"civil") and other.body != hero.body,"A second actor keeps its own body instance")
	var skeletons := hero.body.find_children("*","Skeleton3D",true,false)
	check(skeletons.size() == 1 and skeletons[0].find_bone("Hand_R") >= 0 and skeletons[0].find_bone("Foot_L") >= 0,"The youth uses the gameplay bone names")
	for clip in ["idle","march","run","gather","talk","train","work","block","attack","hit","death","jab_right","front_kick"]:
		check(hero.animator != null and hero.animator.has_animation(clip),"Imported clip: "+clip)
	var previous_count := 1000000
	hero.sample_pose("gather",0.46)
	for level in 4:
		hero._reload(level)
		var count := triangles(hero)
		check(hero.active_model_path == hero.youth_path(level),"The requested original LOD %d is active" % level)
		check(count > 0 and count < previous_count,"LOD%d really reduces triangles: %d < %d" % [level,count,previous_count])
		check(hero.animator.current_animation == "gather" and is_equal_approx(hero.phase,0.46),"LOD preserves action and pose phase")
		previous_count = count
	hero._reload(0)
	other.free()
	hero.configure("player","italia",18)
	hero._reload(0)
	check(not hero.active_model_path.begins_with(RETIRED),"An adult player never shows the retired hero body")
	check(hero.active_model_path.is_empty() or AdultCast.accepts_combat("player",hero.active_model_path),"An adult player shows only the admitted combat-cast hero or nothing")
	hero.free()
	print("HERO_FACE_TEST ",checks," checks, ",failures," failed")
	quit(0 if failures == 0 else 1)
