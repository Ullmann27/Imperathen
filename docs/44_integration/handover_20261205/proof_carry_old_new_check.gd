extends SceneTree
const New := preload("res://scripts/visuals/meshy_motion_library.gd")
var Old: GDScript

func _initialize() -> void:
	Old = load("<HEAD-8ae4a842-Kopie von meshy_motion_library.gd>")
	var fails := 0
	var compared := 0
	for asset: String in ["story_julia", "story_player_youth", "story_town_servant", "story_marcus", "story_silvanus"]:
		var path := "res://assets/meshy/characters/%s_0.glb" % asset
		if not ResourceLoader.exists(path):
			print("skip ", asset); continue
		var scene := (load(path) as PackedScene).instantiate()
		root.add_child(scene)
		var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var skeleton := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		for key: String in ["talk_with_right_hand_open", "idle_3", "male_bend_over_pick_up", "wave_one_hand", "agree_gesture"]:
			if player.has_animation(key): continue
			var a: Animation = Old._carry_over(player, skeleton, asset, key)
			var b: Animation = New._carry_over(player, skeleton, asset, key)
			if a == null and b == null: continue
			compared += 1
			if a == null or b == null or a.get_track_count() != b.get_track_count():
				print("FAIL ", asset, " ", key, " shape"); fails += 1; continue
			for t in a.get_track_count():
				if a.track_get_key_count(t) != b.track_get_key_count(t) or a.track_get_path(t) != b.track_get_path(t):
					print("FAIL track ", asset, key, t); fails += 1; break
				var bad := false
				for k in a.track_get_key_count(t):
					if a.track_get_key_value(t, k) != b.track_get_key_value(t, k):
						bad = true; break
				if bad:
					print("FAIL value ", asset, " ", key, " ", t); fails += 1; break
		scene.queue_free()
	print("RESULT compared=%d fails=%d" % [compared, fails])
	quit(1 if fails else 0)
