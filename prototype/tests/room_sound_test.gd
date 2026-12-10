extends SceneTree
## I-01 room sound: derived from the save state only, keeps running through
## the films (world suspended), stops with the first completed task, resolves
## every sound it can play to an imported stream, and never repeats a variant
## twice in a row.

const RoomSound = preload("res://scripts/audio/room_sound.gd")
const I01 = preload("res://scripts/story/i01_three_cups.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _state(status: String, completed: Array) -> Dictionary:
	var screenplay := I01.fresh_state()
	screenplay.i01 = status
	return {"village": {"childhood": {"completed": completed, "screenplay": screenplay}}}


func _run() -> void:
	var room := RoomSound.new()
	root.add_child(room)
	_check(not room.is_active(), "silent before any state")
	room.sync_state(_state("pending", []))
	_check(room.is_active() and room.snapshot().loops.eaves and room.snapshot().loops.hearth, "I-01 morning: eaves and hearth on")
	_check(room.hammer_mode == "slow", "Silvanus works at the door: in play his hammer goes slowly until a film cue changes it")
	room.set_world_active(false)
	_check(not room.is_active(), "suspended world without a film is silent (menu)")
	room.set_film_active(true)
	_check(room.is_active(), "the I-01 films keep the room audible while the world is suspended")
	room.set_film_active(false)
	room.set_world_active(true)
	for mode: String in ["regular", "pause", "slow", "off"]:
		room.set_hammer(mode)
		_check(room.hammer_mode == mode, "hammer state " + mode)
	room.set_hammer("loud")
	_check(room.hammer_mode == "off", "unknown hammer state is refused")
	for id: String in RoomSound.EVENTS:
		_check(room.play_event(id), "event plays while active: " + id)
	_check(not room.play_event("thunder"), "unknown event is refused")
	var files: Array = []
	for id: String in RoomSound.EVENTS:
		files.append_array(RoomSound.EVENTS[id].files)
	for loop: String in RoomSound.LOOPS:
		files.append("room/" + str(RoomSound.LOOPS[loop]))
	files.append_array(["room/knife_crust_00", "room/knife_crust_01", "room/knife_crust_02", "room/limp_00", "room/limp_01"])
	for group: String in ["metal_wood_heavy", "metal_wood_light"]:
		for i in 4:
			files.append("impact/%s_%02d" % [group, i])
	for file: String in files:
		var stream: AudioStream = room._stream(file)
		_check(stream is AudioStreamWAV, "imported: " + file)
	for loop: String in RoomSound.LOOPS:
		var wav: AudioStreamWAV = room._stream("room/" + str(RoomSound.LOOPS[loop]))
		_check(wav != null and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD, "loops forward: " + loop)
	var last := ""
	var repeats := 0
	for i in 40:
		var picked: String = room._variant("coin", RoomSound.EVENTS.coin_cup.files)
		repeats += int(picked == last)
		last = picked
	_check(repeats == 0, "coin variants never repeat back to back")
	var breakfast := _state("pending", [])
	breakfast.village.childhood.screenplay.i01_meal = "done"
	room.set_hammer("slow")
	room.sync_state(breakfast)
	_check(room.is_active() and room.hammer_mode == "off", "at breakfast Silvanus sits at the table: his hammer rests")
	room.set_hammer("regular")
	room.set_knife(true)
	room.sync_state(_state("pending", ["mother_morning"]))
	_check(not room.is_active() and room.hammer_mode == "off" and not room.knife_active, "first completed task closes the morning sound")
	_check(not room.play_event("coin_cup"), "no room events once the morning is over")
	room.sync_state(_state("complete", []))
	_check(not room.is_active(), "completed I-01 stays silent")
	room.queue_free()
	print("ROOM_SOUND_RESULT checks=%d failures=%d" % [checks, failures.size()])
	for failure: String in failures:
		print("FAIL ", failure)
	if failures.is_empty():
		print("ROOM_SOUND_PASS")
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
