extends SceneTree
func _initialize() -> void:
	var AdultCast = load("res://scripts/visuals/adult_cast.gd")
	var C = load("res://scripts/visuals/meshy_character_registry.gd")
	print("SEV complete=", AdultCast.complete("severus"), " set=", C.has_complete_set("story_severus"))
	quit()
