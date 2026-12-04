extends SceneTree
## Review renderer: only the figures' own Meshy clips (no procedural pose).
const Person = preload("res://scripts/visuals/village_person.gd")
var OUT := ""
var _cam: Camera3D
var _rig := {}
var _scenes: Array = []
var _si := -1
var _shots: Array = []
var _shot := -1
var _pending := ""
var _yaw := 0.0
var _measure := {}

func _person(kind: String) -> Person:
	var p := Person.new()
	get_root().add_child(p)
	p.set_process(false)
	match kind:
		"hero":
			p.configure("player", "italia", 18)
			p.set_service_gear(true)
		"axe":
			p.configure("enemy", "germania", 30)
			p.configure_meshy("unit_germanic_axe_fighter")
		"youth":
			p.configure("player", "italia", 12)
			p.configure_meshy_youth(true, "civil")
		"raider":
			p.configure("enemy", "germania", 28)
			p.configure_appearance("spearman", 0)
	print("RIG ", kind, " ", p.active_model_path, " clips=", p.animator.get_animation_list() if p.animator else [])
	return p

func _skeleton(p: Person) -> Skeleton3D:
	return p.body.find_children("*", "Skeleton3D", true, false)[0]

func _bone(p: Person, name: String) -> Vector3:
	var sk := _skeleton(p)
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(name)).origin

## Farthest point of the right-hand weapon mesh from the hand, or the fist.
func _tip(p: Person, fist: bool) -> Vector3:
	var hand := _bone(p, "Hand_R")
	if fist:
		return hand
	var best := hand
	for att: BoneAttachment3D in p.body.find_children("*", "BoneAttachment3D", true, false):
		if att.bone_name != "Hand_R":
			continue
		for m: MeshInstance3D in att.find_children("*", "MeshInstance3D", true, false):
			if not m.is_visible_in_tree() or m.mesh == null:
				continue
			var box := m.get_aabb()
			for i in 8:
				var w := m.global_transform * box.get_endpoint(i)
				if w.distance_to(hand) > best.distance_to(hand):
					best = w
	return best

func _initialize() -> void:
	OUT = OS.get_environment("DUEL_OUT")
	_yaw = deg_to_rad(float(OS.get_environment("DUEL_YAW"))) if not OS.get_environment("DUEL_YAW").is_empty() else 0.0
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.64, 0.71, 0.78)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.58, 0.58, 0.62)
	env.environment.ambient_light_energy = 0.9
	get_root().add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.shadow_enabled = true
	get_root().add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new(); plane.size = Vector2(16, 16); ground.mesh = plane
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.47, 0.41, 0.31); mat.roughness = 1.0
	ground.material_override = mat
	get_root().add_child(ground)
	_cam = Camera3D.new(); _cam.fov = 36
	get_root().add_child(_cam)
	# label, attacker, clip, fist, defender, reaction clip, reaction lead (s), torso depth (m)
	_scenes = [
		["1_held_schwerthieb_gegen_axtkaempfer", "hero", "attack", false, "axe", "hit", 0.0, 0.13],
		["2_axtkaempfer_hieb_gegen_held_block", "axe", "attack", false, "hero", "block", 0.35, 0.13],
		["3_axtkaempfer_hieb_trifft_held", "axe", "attack", false, "hero", "hit", 0.0, 0.13],
		["4_junge_rechte_gerade_gegen_pluenderer", "youth", "jab_right", true, "raider", "hit", 0.0, 0.13]]
	for k in ["hero", "axe", "youth", "raider"]:
		_rig[k] = _person(k)
		(_rig[k] as Person).position = Vector3(0, -40, 0)
	_next_scene()

func _clip_len(p: Person, clip: String) -> float:
	var name: String = p._clip_variant(clip) if p.has_method("_clip_variant") else clip
	if p.animator and p.animator.has_animation(name):
		return p.animator.get_animation(name).length
	if p.animator and p.animator.has_animation(clip):
		return p.animator.get_animation(clip).length
	return 1.0

func _next_scene() -> void:
	_si += 1
	if _si >= _scenes.size():
		quit(0)
		return
	var sc: Array = _scenes[_si]
	for k: String in _rig:
		(_rig[k] as Person).position = Vector3(0, -40, 0)
	var a: Person = _rig[sc[1]]
	var d: Person = _rig[sc[4]]
	a.position = Vector3.ZERO
	a.rotation = Vector3.ZERO
	_measure = {"length":_clip_len(a, sc[2]), "i":0, "best_t":0.0, "best_tip":Vector3.ZERO, "last_t":-1.0}
	_shot = -2


func _measured_setup() -> void:
	var sc: Array = _scenes[_si]
	var a: Person = _rig[sc[1]]
	var d: Person = _rig[sc[4]]
	var length: float = _measure.length
	var best_t: float = _measure.best_t
	var best_tip: Vector3 = _measure.best_tip
	var bearing := Vector2(best_tip.x, best_tip.z).normalized()
	var dist := Vector2(best_tip.x, best_tip.z).length() + float(sc[7]) - 0.02
	d.position = Vector3(bearing.x * dist, 0, bearing.y * dist)
	var back := -d.position
	d.rotation = Vector3(0, atan2(back.x, back.z), 0)
	print("SCENE ", sc[0], " clip_len=", length, " contact_t=", best_t, " tip=", best_tip, " defender_at=", d.position)
	var dlen := _clip_len(d, sc[5])
	var times := [0.0, best_t * 0.55, maxf(0.0, best_t - 4.0 / 60.0), best_t, best_t + 10.0 / 60.0]
	var names := ["stellung", "ausholen", "kurz_davor", "treffer", "danach"]
	_shots.clear()
	for i in times.size():
		var t: float = times[i]
		var r := t - (best_t - float(sc[6]))
		_shots.append({"name":names[i], "t":t, "a_phase":clampf(t / length, 0, 1), "d_clip": sc[5] if r >= 0.0 else ("ready" if d.animator.has_animation("ready") else "idle"), "d_phase": clampf(r / dlen, 0, 1) if r >= 0.0 else 0.0})
	var mid := d.position * 0.5
	var across := Vector3(bearing.x, 0, bearing.y).cross(Vector3.UP).normalized()
	var offset := (across * 3.1).rotated(Vector3.UP, _yaw)
	_cam.look_at_from_position(mid + offset + Vector3(0, 1.4, 0), mid + Vector3(0, 1.05, 0))
	DirAccess.make_dir_recursive_absolute(OUT + "/" + str(sc[0]))
	_shot = -1

func _process(_delta: float) -> bool:
	if _si >= _scenes.size():
		return true
	if not _pending.is_empty():
		get_root().get_viewport().get_texture().get_image().save_png(_pending)
		_pending = ""
	if _shot == -2:
		var sc0: Array = _scenes[_si]
		var a0: Person = _rig[sc0[1]]
		var length: float = _measure.length
		if float(_measure.last_t) >= 0.0:
			var tip := _tip(a0, sc0[3])
			if tip.z > Vector3(_measure.best_tip).z and float(_measure.last_t) < length * 0.9:
				_measure.best_t = _measure.last_t
				_measure.best_tip = tip
		var i: int = _measure.i
		if i / 60.0 <= length:
			a0.sample_pose(sc0[2], (i / 60.0) / length)
			_measure.last_t = i / 60.0
			_measure.i = i + 1
			return false
		_measured_setup()
		return false
	_shot += 1
	if _shot >= _shots.size():
		_next_scene()
		return false
	var sc: Array = _scenes[_si]
	var s: Dictionary = _shots[_shot]
	(_rig[sc[1]] as Person).sample_pose(sc[2], s.a_phase)
	(_rig[sc[4]] as Person).sample_pose(s.d_clip, s.d_phase)
	_pending = "%s/%s/%d_%s.png" % [OUT, sc[0], _shot, s.name]
	print("SHOT ", sc[0], " ", s)
	return false
