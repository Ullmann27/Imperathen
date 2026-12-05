extends Node3D
## Streams the original Meshy skin; the animal's behaviour and location belong to the save.
const Life := preload("res://scripts/domain/western_wildlife.gd")
const MODEL := "res://assets/meshy/wildlife/roe_doe.glb"
const CONTACTS := "res://assets/meshy/wildlife/roe_contacts.json"
const FootPlacement := preload("res://scripts/world/roe_foot_placement.gd")
const STREAM_RADIUS := 105.0
var actor: Node3D
var animator: AnimationPlayer
var contact_data: Dictionary
var _load_failed := false
var _last_world: Dictionary
var _feet: FootPlacement
var _habitat_admitted := false


func _stream() -> bool:
	if is_instance_valid(actor):
		return true
	if _load_failed:
		return false
	_load_failed = true
	if not ResourceLoader.exists(MODEL) or not FileAccess.file_exists(CONTACTS):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONTACTS))
	var asset := load(MODEL) as PackedScene
	if not parsed is Dictionary or parsed.get("calibration", 0) != 1 or asset == null:
		return false
	var instance := asset.instantiate() as Node3D
	var players := instance.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty() or instance.find_child("WesternRoeHoofCalibration1", true, false) == null:
		instance.free()
		return false
	animator = players[0]
	for clip: String in ["Idle", "Walk", "Run"]:
		if (
			not animator.has_animation(clip)
			or not _valid_profile(parsed.get(clip), clip, animator.get_animation(clip).length)
		):
			instance.free()
			return false
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_feet = FootPlacement.new()
	if not _feet.bind(instance):
		instance.free()
		return false
	actor = instance
	actor.name = "ValdoraRoeDoe"
	add_child(actor)
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	contact_data = parsed
	# Bachufer-Darstellung ungetestet, braucht private Dateien und Bildfreigabe.
	_habitat_admitted = parsed.get("habitat_release","")=="west_brook_v1"
	if _habitat_admitted:
		for action: String in ["Drink","Graze"]:
			if not animator.has_animation(action) or animator.get_animation(action).length>36 or not _valid_profile(parsed.get(action),action,animator.get_animation(action).length):
				push_error("Westliches Bachufer: Freigabe ohne kalibrierten Originalclip "+action)
				_unload()
				return false
			animator.get_animation(action).loop_mode = Animation.LOOP_LINEAR
	_load_failed = false
	return true


func _valid_profile(raw: Variant, clip: String, seconds: float) -> bool:
	if not raw is Dictionary or not raw.get("soles") is Array or not raw.get("travel") is Array:
		return false
	var count := roundi(seconds * 60.0)
	if (
		count < 2
		or absf(float(raw.get("duration", 0)) - seconds) > .002
		or raw.soles.size() != count + 1
		or raw.travel.size() != count
	):
		return false
	if clip != "Idle" and (not raw.get("clearance") is Array or raw.clearance.size() != count + 1):
		return false
	for i in count + 1:
		if not raw.soles[i] is Array or raw.soles[i].size() != 4:
			return false
		if clip != "Idle" and (not raw.clearance[i] is Array or raw.clearance[i].size() != 4):
			return false
		for h in 4:
			var point: Variant = raw.soles[i][h]
			if not point is Array or point.size() != 3:
				return false
			for axis: Variant in point:
				if not (axis is float or axis is int) or not is_finite(float(axis)):
					return false
			if clip != "Idle":
				var gap: Variant = raw.clearance[i][h]
				if not (gap is float or gap is int) or not is_finite(float(gap)) or float(gap) < 0:
					return false
		if i < count:
			var travel: Variant = raw.travel[i]
			if not (travel is float or travel is int) or not is_finite(float(travel)) or travel < 0:
				return false
	return true


func _unload() -> void:
	if is_instance_valid(actor):
		actor.hide()
		actor.queue_free()
		actor = null
		animator = null
		_feet = null


func follow(
	world: Dictionary, observer: Vector3, velocity: Vector3, active: bool, delta: float, brook_source_z := -95.0
) -> void:
	if not is_same(_last_world, world):
		_unload()
		_load_failed = false
		_last_world = world
	if not world.get("village", {}).get("enabled", false) or not world.has("world_state"):
		_unload()
		return
	var here := Vector2(observer.x, observer.z)
	var storage: Dictionary = world.world_state
	var record: Dictionary = storage.get("west_roe", {})
	var p := Life.position(record) if not record.is_empty() else Vector2(-405, 45)
	if p.distance_to(here) > STREAM_RADIUS:
		_unload()
		return
	if not _stream():
		return
	_feet.brook_source_z = brook_source_z
	if record.is_empty():
		record = Life.fresh()
		storage.west_roe = record
	if _habitat_admitted:
		record.habitat = true
	elif record.has("habitat"):
		# A saved drinking or grazing animal cannot be shown with a substitute clip.
		_unload()
		_load_failed = true
		push_warning("Die freigegebenen Bachufer-Bewegungen dieses Rehs fehlen.")
		return
	var dt := clampf(delta, 0, .1) if active else 0.0
	if dt > 0:
		var second := float(world.get("calendar", {}).get("clock", {}).get("second", 12 * 3600))
		Life.sense(
			record, here, Vector2(velocity.x, velocity.z).length() > 1.0, second / 3600.0, dt
		)
	var clip := Life.animation(record.mode)
	var profile: Dictionary = contact_data[clip]
	var duration: float = profile.duration
	var phase := fposmod(float(record.phase), duration)
	var next := fposmod(phase + dt, duration)
	var steps: Array = profile.travel
	var f := phase / duration * steps.size()
	var movement := float(steps[mini(floori(f), steps.size() - 1)]) * dt
	if dt > 0:
		Life.advance(record, movement)
		if clip != Life.animation(record.mode):
			clip = Life.animation(record.mode)
			profile = contact_data[clip]
			duration = profile.duration
			next = 0
		record.phase = next
	_feet.restore()
	if animator.current_animation != clip:
		animator.play(clip)
	animator.seek(next, true)
	var at := Life.position(record)
	var dir := Life.facing(record)
	var right := Vector2(dir.y, -dir.x)
	var origin_y := _feet.ground_height(at)
	var fwd := Vector3(dir.x, _feet.ground_height(at + dir) - origin_y, dir.y).normalized()
	var side := Vector3(right.x, _feet.ground_height(at + right) - origin_y, right.y).normalized()
	var up := fwd.cross(side).normalized()
	var basis_at := Basis(up.cross(fwd).normalized(), up, fwd)
	var soles: Array = profile.soles
	var sample := next / duration * (soles.size() - 1)
	var frame := mini(floori(sample), soles.size() - 2)
	var adjustment := -INF
	var local_soles: Array[Vector3] = []
	for hoof in 4:
		var a: Array = soles[frame][hoof]
		var b: Array = soles[frame + 1][hoof]
		var foot := Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), sample - frame)
		local_soles.append(foot)
		var relative := basis_at * foot
		var below := _feet.ground_height(at + Vector2(relative.x, relative.z))
		adjustment = maxf(adjustment, below - origin_y - relative.y)
	# A bound has an airborne phase. Retain the clearance above the contact envelope.
	if clip == "Run":
		adjustment = maxf(0, adjustment)
	actor.transform = Transform3D(basis_at, Vector3(at.x, origin_y + adjustment, at.y))
	if clip != "Idle" and profile.has("clearance"):
		var clearance: Array = profile.clearance
		var desired := PackedFloat32Array()
		for h in 4:
			desired.append(lerpf(clearance[frame][h], clearance[frame + 1][h], sample - frame))
		_feet.plant(actor, clip, local_soles, desired)
	else:
		_feet.plant(actor, clip, local_soles, PackedFloat32Array([0, 0, 0, 0]))
