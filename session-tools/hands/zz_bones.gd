extends SceneTree
func _initialize() -> void:
	var Reg = load("res://scripts/visuals/meshy_character_registry.gd")
	var list: Array = Array(Reg.SUPPORTED).map(func(a): return Reg.PATH % [a, 0])
	list.append_array(["res://assets/characters/hero_meshy_italia_civil_0.glb", "res://assets/characters/marcus_quality_0.glb"])
	for path: String in list:
		if not ResourceLoader.exists(path):
			print("MISSING ", path); continue
		var scene: Node = (load(path) as PackedScene).instantiate()
		var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var out := {}
		for side in ["L", "R"]:
			var hand := sk.find_bone("Hand_" + side)
			var names := []
			if hand >= 0:
				var stack := Array(sk.get_bone_children(hand))
				while not stack.is_empty():
					var b: int = stack.pop_back()
					names.append(sk.get_bone_name(b))
					stack.append_array(Array(sk.get_bone_children(b)))
			out[side] = names
		print("HANDS ", path.get_file(), " bones=", sk.get_bone_count(), " L=", out.L.size(), " R=", out.R.size(), " ", out.L)
		if sk.find_bone("Hand_L") < 0:
			var all := []
			for i in sk.get_bone_count(): all.append(sk.get_bone_name(i))
			print("  ALL ", all)
		scene.free()
	quit(0)
