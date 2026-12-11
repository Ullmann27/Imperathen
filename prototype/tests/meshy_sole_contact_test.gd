extends SceneTree
## Soles on the floor, read from the real skinned triangles of every Meshy
## story figure: its own clips and library clips carried over to it.
##
## Meshy delivers its standing clips with the soles some three centimetres
## below the floor and its walk up to three above (measured 03.12.2026). The
## game lifts each clip by the measured amount; this test skins the vertices of
## the feet on the CPU at every fifth of a second and checks where they stand.
## Joint heights cannot show it: a pitched foot hides a sunk heel.
##
## Needs the private story figures and the motion packs. A missing figure is a
## failure, not a pass. Headless measurement; no device evidence.
const Library = preload("res://scripts/visuals/meshy_motion_library.gd")
const MODEL := "res://assets/meshy/characters/%s_%d.glb"
const FIGURES := ["story_julia", "story_silvanus", "story_aurelia", "story_decimus", "story_cassia", "story_severus", "story_marcus", "story_titus",
	"story_gaius", "story_felix", "story_octavia",
	"story_town_freedman", "story_town_servant", "story_town_farmer", "story_town_greying_man",
	"story_town_cloth_merchant", "story_town_townsman", "story_town_woman",
	# The player as the village boy (05.12.2026), on his own Meshy rig.
	"story_player_youth"]
## The commissioned fighters who walk and fight on their own Meshy clips in the
## game (MeshyCharacters.COMBAT_CAST, 11.12.2026). They take no clip of the
## motion library, so only their own clips are measured.
const FIGHTERS := ["combat_hero", "combat_legionary", "combat_raider"]
## Their falls end with the body on the ground, not on the soles, and are not
## grounded (tools/characters/ground_meshy_motion_library.py FALLS).
const FALLS := ["death", "dying_backwards", "knock_down"]
const FEET := ["Foot_L", "Foot_R", "Toe_L", "Toe_R"]
const OFF_GROUND := ["Climbing", "FallingFreely", "HangingfromLedge", "Swimming"]
## Moves the game teaches or shows, always measured; every EVERY-th other clip
## of the catalog is measured with them.
const ALWAYS := ["right_hand_sword_slash", "left_jab_from_guard", "archery_shot", "idle_4", "talk_passionately", "male_bend_over_pick_up"]
const EVERY := 9
## Where the soles may stand off the floor for most of a clip (15th
## percentile of the sampled frames).
## Vertices this close above the lowest one of the bound foot count as sole.
const SOLE_BAND_M := 0.03
const OWN_LIMIT_M := 0.006
const CARRIED_LIMIT_M := 0.015

var checks := 0
var failures: Array[String] = []
var rows: Array = []
var output := ""
var raw := false
## --bake=FILE measures every library clip on every figure as delivered and
## writes the heights (tools/characters/ground_meshy_motion_library.py stores
## them); it checks nothing.
var bake := ""
var tier := 0
var own_only := false
var only: Array = []
var step := 0.05


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		elif arg == "--raw":
			raw = true
		elif arg.begins_with("--bake="):
			bake = arg.trim_prefix("--bake=")
			raw = true
			# The two near tiers stand alike within 3 mm; the far ones do not
			# (Marcus' third tier stands 11 mm higher), and nobody sees those close.
			tier = 1
		elif arg.begins_with("--tier="):
			tier = int(arg.trim_prefix("--tier="))
		elif arg == "--own-only":
			own_only = true
		elif arg.begins_with("--figures="):
			only = Array(arg.trim_prefix("--figures=").split(","))
	_run.call_deferred()


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


## Vertices bound mostly to the feet: [{place, binds, weights}] per mesh, with
## the bind poses and the joint of each bind.
func _feet(scene: Node3D, skeleton: Skeleton3D) -> Array:
	var found: Array = []
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var shape := node as MeshInstance3D
		if shape.mesh == null or shape.skin == null:
			continue
		var joints := PackedInt32Array()
		var poses: Array[Transform3D] = []
		var foot_binds := {}
		for index in shape.skin.get_bind_count():
			var name := String(shape.skin.get_bind_name(index))
			var joint := skeleton.find_bone(name) if not name.is_empty() else shape.skin.get_bind_bone(index)
			joints.append(joint)
			poses.append(shape.skin.get_bind_pose(index))
			if joint >= 0 and skeleton.get_bone_name(joint) in FEET:
				foot_binds[index] = true
		var vertices: Array = []
		var heights: Array[float] = []
		for surface in shape.mesh.get_surface_count():
			var arrays := shape.mesh.surface_get_arrays(surface)
			var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if places.is_empty() or bones.size() != places.size() * 4:
				continue
			for v in places.size():
				var amount := 0.0
				for slot in 4:
					if foot_binds.has(bones[v * 4 + slot]):
						amount += weights[v * 4 + slot]
				if amount >= 0.5:
					heights.append(places[v].y)
					vertices.append([places[v], [bones[v * 4], bones[v * 4 + 1], bones[v * 4 + 2], bones[v * 4 + 3]], [weights[v * 4], weights[v * 4 + 1], weights[v * 4 + 2], weights[v * 4 + 3]]])
		if not vertices.is_empty():
			# The sole decides while standing and walking; of the rest of the
			# foot every sixth vertex is kept for lying and kneeling.
			var lowest: float = heights.min()
			var kept: Array = []
			for v in vertices.size():
				if heights[v] <= lowest + SOLE_BAND_M or v % 6 == 0:
					kept.append(vertices[v])
			found.append({"joints": joints, "poses": poses, "vertices": kept})
	return found


## Lowest foot vertex over the model's origin in one pose (skeleton space).
func _lowest(feet: Array, pose: Array, to_model: Transform3D) -> float:
	var low := INF
	for part: Dictionary in feet:
		var joints: PackedInt32Array = part.joints
		var poses: Array[Transform3D] = part.poses
		var rows_y: Array = []
		rows_y.resize(joints.size())
		for vertex: Array in part.vertices:
			var height := 0.0
			for slot in 4:
				var weight: float = vertex[2][slot]
				if weight <= 0.0:
					continue
				var bind: int = vertex[1][slot]
				if rows_y[bind] == null:
					var whole: Transform3D = to_model * (pose[joints[bind]] as Transform3D) * poses[bind]
					rows_y[bind] = [Vector3(whole.basis.x.y, whole.basis.y.y, whole.basis.z.y), whole.origin.y]
				height += weight * ((rows_y[bind][0] as Vector3).dot(vertex[0]) + float(rows_y[bind][1]))
			low = minf(low, height)
	return low


func _measure(feet: Array, frame: Dictionary, animation: Animation, to_model: Transform3D) -> Dictionary:
	var tracks: Dictionary = Library._tracks(animation)
	var lows: Array[float] = []
	var time := 0.0
	while time <= animation.length:
		lows.append(_lowest(feet, Library._pose(frame, animation, tracks, time), to_model))
		time += step
	lows.sort()
	return {"lowest_m": lows[0], "p15_m": lows[int(lows.size() * 0.15)], "median_m": lows[lows.size() / 2]}


func _run() -> void:
	Library.raw_ground = raw
	var catalog: Dictionary = Library.catalog()
	_check(not catalog.is_empty(), "The motion catalog is installed")
	var carried: Array = ALWAYS.duplicate()
	var keys: Array = catalog.keys()
	keys.sort()
	for index in keys.size():
		if index % EVERY == 0 and not (str(catalog[keys[index]].sub_category) in OFF_GROUND) and not carried.has(keys[index]):
			carried.append(keys[index])
	if not bake.is_empty():
		carried = keys.filter(func(key: String) -> bool: return not (str(catalog[key].sub_category) in OFF_GROUND))
	var baked := {}
	var measured := 0
	for asset: String in FIGURES + Library.IDLE_4_FIGURES + FIGHTERS:
		if not only.is_empty() and not only.has(asset):
			continue
		if not ResourceLoader.exists(MODEL % [asset, tier], "PackedScene"):
			_check(false, "%s is installed (private model; without it nothing is measured)" % asset)
			continue
		var scene: Node3D = (load(MODEL % [asset, tier]) as PackedScene).instantiate()
		root.add_child(scene)
		var animator: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var own: Array = Array(animator.get_animation_list()).map(func(name: StringName) -> String: return str(name))
		Library.ground_own(animator, skeleton, asset)
		var frame: Dictionary = Library._frame(skeleton)
		var to_model := Transform3D.IDENTITY
		var node: Node = skeleton
		while node != null and node != scene:
			if node is Node3D:
				to_model = (node as Node3D).transform * to_model
			node = node.get_parent()
		var feet := _feet(scene, skeleton)
		_check(not feet.is_empty(), "%s has vertices bound to its feet" % asset)
		if feet.is_empty():
			continue
		var worst_own := 0.0
		var worst_carried := 0.0
		baked[asset] = {"own": {}, "library": {}}
		for clip: String in own:
			if asset in FIGHTERS and clip in FALLS and bake.is_empty():
				continue
			var result := _measure(feet, frame, animator.get_animation(clip), to_model)
			measured += 1
			if not bake.is_empty():
				baked[asset].own[clip] = {"p15_m": snappedf(float(result.p15_m), 0.0001), "lowest_m": snappedf(float(result.lowest_m), 0.0001), "median_m": snappedf(float(result.median_m), 0.0001)}
				continue
			worst_own = maxf(worst_own, absf(float(result.p15_m)))
			rows.append({"figure": asset, "clip": clip, "own": true, "p15_cm": snappedf(float(result.p15_m) * 100.0, 0.01), "lowest_cm": snappedf(float(result.lowest_m) * 100.0, 0.01)})
			if not raw:
				_check(absf(float(result.p15_m)) <= OWN_LIMIT_M, "%s %s (own clip): soles within %.0f mm of the floor (%.1f mm)" % [asset, clip, OWN_LIMIT_M * 1000.0, float(result.p15_m) * 1000.0])
		var shown_clips: Array = Library.PORT_GESTURES if asset in Library.IDLE_4_FIGURES else carried
		if asset in FIGHTERS:
			shown_clips = []
		for key: String in ([] if own_only else shown_clips):
			if not Library.ensure(animator, skeleton, asset, key):
				_check(false, "%s takes the library clip %s" % [asset, key])
				continue
			var result := _measure(feet, frame, animator.get_animation(key), to_model)
			measured += 1
			if not bake.is_empty():
				baked[asset].library[key] = {"p15_m": snappedf(float(result.p15_m), 0.0001), "lowest_m": snappedf(float(result.lowest_m), 0.0001), "median_m": snappedf(float(result.median_m), 0.0001)}
				continue
			worst_carried = maxf(worst_carried, absf(float(result.p15_m)))
			rows.append({"figure": asset, "clip": key, "own": false, "p15_cm": snappedf(float(result.p15_m) * 100.0, 0.01), "lowest_cm": snappedf(float(result.lowest_m) * 100.0, 0.01)})
			if not raw:
				_check(absf(float(result.p15_m)) <= CARRIED_LIMIT_M, "%s %s (library clip): soles within %.0f mm of the floor (%.1f mm)" % [asset, key, CARRIED_LIMIT_M * 1000.0, float(result.p15_m) * 1000.0])
		print("MESHY_SOLE_CONTACT_FIGURE %s own=%d worst_own=%.1f mm carried=%d worst_carried=%.1f mm" % [asset, own.size(), worst_own * 1000.0, (0 if own_only else shown_clips.size()), worst_carried * 1000.0])
		scene.queue_free()
	if not bake.is_empty():
		var bake_file := FileAccess.open(bake, FileAccess.WRITE)
		bake_file.store_string(JSON.stringify({"schema": "imperathen.meshy-sole-bake/v1", "tier": tier, "step_s": step, "figures": baked}, " ") + "\n")
		bake_file.close()
		print("MESHY_SOLE_CONTACT_BAKED figures=%d clips=%d" % [baked.size(), measured])
		quit(0)
		return
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema": "imperathen.meshy-sole-contact/v1", "android_device_test": false, "raw": raw, "measured_clips": measured, "checks": checks, "failures": failures, "rows": rows}, " ") + "\n")
		file.close()
	print("MESHY_SOLE_CONTACT_RESULT checks=%d failures=%d measured=%d raw=%s" % [checks, failures.size(), measured, str(raw)])
	print("MESHY_SOLE_CONTACT_PASS" if failures.is_empty() else "MESHY_SOLE_CONTACT_FAIL")
	quit(0 if failures.is_empty() else 1)
