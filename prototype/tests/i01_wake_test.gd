extends SceneTree
## VID-A wake on the boy's pallet (world/village/i01_wake.gd): which purchased
## Meshy clip each beat plays, how its time is sampled and where the body lies.
## The look of the shots is judged on renders, not here.

const I01Wake = preload("res://scripts/world/village/i01_wake.gd")
const CATALOG := "res://assets/meshy/motions/catalog.json"
const I01Film = preload("res://scripts/story/i01_film.gd")

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("I01_WAKE_FAIL: " + message)


func run() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG)).clips
	for clip: String in I01Wake.CLIPS:
		check(catalog.has(clip), "%s is a purchased library clip" % clip)
	var room := I01Wake.body("i01_a_room", 2.0)
	check(room.clip == I01Wake.SLEEP and bool(room.loop), "The room shot finds the boy asleep in a loop")
	var wake := I01Wake.body("i01_a_wake", 1.0)
	check(wake.clip == I01Wake.WAKE and not bool(wake.loop) and is_equal_approx(float(wake.seconds), 1.0), "The wake shot plays the wake clip once from its start")
	# From E3 on the boy stands at HOME, where he can see his father at the door.
	for beat in ["i01_a_joke", "i01_a_wait", "i01_a_clink", "i01_a_bed", ""]:
		check(I01Wake.body(beat, 1.0).is_empty(), "From %s on the boy stands as the film expects" % beat)
	# Only the two film beats before the joke carry a body, and they are VID-A beats.
	var beat_ids: Array[String] = []
	for beat: Dictionary in I01Film.vid_a({}).beats:
		beat_ids.append(str(beat.id))
	check(beat_ids.find("i01_a_room") == 0 and beat_ids.find("i01_a_wake") == 1 and beat_ids.find("i01_a_joke") == 2, "Room, wake and joke open VID-A in this order: %s" % [beat_ids.slice(0, 3)])
	check(is_equal_approx(I01Wake.normalized({"seconds": 5.0, "loop": true}, 4.0), 0.25), "A loop wraps")
	check(is_equal_approx(I01Wake.normalized({"seconds": 10.0, "loop": false}, 4.0), 1.0), "A one-shot holds its last frame")
	check(is_equal_approx(I01Wake.normalized({"seconds": -1.0, "loop": false}, 4.0), 0.0), "Negative time clamps to the first frame")
	check(I01Wake.normalized({"seconds": 1.0}, 0.0) == 0.0, "A clip without length samples its start")
	# Head end is the place's +X; the figure's +Z must point there.
	var along_z := Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3.ZERO)
	check(is_equal_approx(I01Wake.yaw(along_z), 0.0), "A place whose head end is +Z keeps the figure's yaw")
	var along_x := Transform3D(Basis.IDENTITY, Vector3.ZERO)
	check(is_equal_approx(I01Wake.yaw(along_x), PI * 0.5), "A place whose head end is +X turns the figure a quarter")
	var placed := I01Wake.origin(Transform3D(Basis.IDENTITY, Vector3(2, 0.5, 3)), Vector3(0.6, 0.4, -0.2), 0.9)
	check(placed.is_equal_approx(Vector3(1.4, 1.4, 3.2)), "The hips' offset is removed on the floor plane only: %s" % placed)
	var wall_west := Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(-15.23, 0.53, 10.45))
	var shift := I01Wake.room_shift(wall_west)
	check(shift.is_equal_approx(Vector3(I01Wake.ROOM_SHIFT, 0, 0)) and I01Wake.ROOM_SHIFT >= 0.10 and I01Wake.ROOM_SHIFT <= 0.18, "The lying body moves off the wall toward the room, horizontally and by a few centimetres: %s" % shift)
	var near := Marker3D.new()
	var far := Marker3D.new()
	root.add_child(near)
	root.add_child(far)
	near.global_position = Vector3(1, 0.5, 0)
	far.global_position = Vector3(4, 0.5, 0)
	near.add_to_group(I01Wake.SLEEP_GROUP)
	far.add_to_group(I01Wake.SLEEP_GROUP)
	check(I01Wake.nearest_place(self, Vector3.ZERO, 3.0) == near, "The nearest sleeping place is chosen")
	check(I01Wake.nearest_place(self, Vector3(10, 0, 0), 3.0) == null, "No place beyond reach")
	near.queue_free()
	far.queue_free()
	if failures == 0:
		print("I01_WAKE_PASS")
	quit(failures)
