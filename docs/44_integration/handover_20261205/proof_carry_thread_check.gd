extends SceneTree
const Motions := preload("res://scripts/visuals/meshy_motion_library.gd")
const KEYS := ["talk_with_right_hand_open", "agree_gesture", "idle_4", "listening_gesture", "idle_3", "confused_scratch", "short_breathe_and_look_around", "idle_2", "long_breathe_and_look_around", "idle_6", "idle_12", "collect_object", "male_bend_over_pick_up", "wave_one_hand", "talk_with_hands_open", "talk_with_left_hand_raised"]

func _figure(asset: String) -> Array:
	var scene := (load("res://assets/meshy/characters/%s_0.glb" % asset) as PackedScene).instantiate()
	root.add_child(scene)
	var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var skeleton := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	return [scene, player, skeleton]

func _same(a: Animation, b: Animation) -> String:
	if a == null or b == null: return "null"
	if a.get_track_count() != b.get_track_count() or absf(a.length - b.length) > 1e-6 or a.loop_mode != b.loop_mode: return "shape"
	for t in a.get_track_count():
		if a.track_get_path(t) != b.track_get_path(t) or a.track_get_key_count(t) != b.track_get_key_count(t): return "track %d" % t
		for k in a.track_get_key_count(t):
			if a.track_get_key_value(t, k) != b.track_get_key_value(t, k) or a.track_get_key_time(t, k) != b.track_get_key_time(t, k): return "key %d/%d" % [t, k]
	return ""

func _initialize() -> void:
	var fails := 0
	for asset: String in ["story_julia", "story_player_youth", "story_cassia"]:
		var a := _figure(asset)
		# Reference: synchronous, as before.
		var t0 := Time.get_ticks_usec()
		var reference := {}
		for key: String in KEYS:
			if (a[1] as AnimationPlayer).has_animation(key) or not Motions.has_clip(key):
				continue
			var made: Animation = Motions._carry_over(a[1], a[2], asset, key)
			if made != null:
				reference[key] = made
		var sync_ms := (Time.get_ticks_usec() - t0) / 1000.0
		var b := a
		t0 = Time.get_ticks_usec()
		var queued := Motions.prepare(b[1], b[2], asset, KEYS)
		var prep_ms := (Time.get_ticks_usec() - t0) / 1000.0
		# Ask for the first two at once (claimed or waited), the rest after the workers finish.
		var worst := 0.0
		var i := 0
		var waited := 0
		for key: String in KEYS:
			if i == 2:
				while Motions.pending() > 0 and waited < 20000:
					OS.delay_msec(5); waited += 5
			var s := Time.get_ticks_usec()
			var ok := Motions.ensure(b[1], b[2], asset, key)
			var ms := (Time.get_ticks_usec() - s) / 1000.0
			if i >= 2: worst = maxf(worst, ms)
			i += 1
			if not reference.has(key):
				continue
			if ok != reference.has(key):
				print("FAIL %s %s ok mismatch" % [asset, key]); fails += 1; continue
			if ok:
				var why := _same(reference[key], (b[1] as AnimationPlayer).get_animation(key))
				if why != "":
					print("FAIL %s %s differs: %s" % [asset, key, why]); fails += 1
		print("%s: %d clips; sync %.1f ms; prepare %.1f ms main thread, %d queued; worker wait %d ms; worst ensure after warm-up %.2f ms" % [asset, reference.size(), sync_ms, prep_ms, queued, waited, worst])
	print("RESULT fails=%d pending=%d" % [fails, Motions.pending()])
	quit(1 if fails else 0)
