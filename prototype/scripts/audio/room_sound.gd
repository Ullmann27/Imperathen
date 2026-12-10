extends Node3D
## Room sound of the I-01 morning in and around the family house.
##
## Owned by the world (not by the opening director), so the eaves, the fire
## and Silvanus' hammer keep sounding across the hand-over from film to play.
## Everything audible is derived from the save state plus a few presentation
## switches (hammer rhythm, bread knife) that films and room lines set; none
## of it is saved. Sounds are the procedural set from
## tools/audio/synth_room_sfx.py and the existing metal/wood impacts.
##
## Spannung entsteht durch Wegfall (docs/16_opening/I01_BECHER_EINSTIEG_REGIE_20261210.md):
## the hammer has the states regular, pause and slow; when it stops, only the
## eaves and the fire remain.

const AudioBuses = preload("res://scripts/audio/audio_buses.gd")
const I01 = preload("res://scripts/story/i01_three_cups.gd")
const SFX := "res://assets/audio/sfx/"
const ROOM := SFX + "room/"
## baker_home sits at (-13, 0, 11), yaw 0; floor paving at 0.3925
## (village_layout.gd, i01_props.gd). Door in the +Z wall, west leaf hinge at
## local (-0.575, 2.15); hearth zone at local (1.62, 1.50)
## (valdora_house_family.gd, household_designs.gd).
const PLACES := {
	"eaves": Vector3(-12.45, 2.35, 13.55),
	"hearth": Vector3(-11.38, 0.75, 12.5),
	# West hinge post of the door (valdora_house_family.gd: leaf hinged at local (-0.575, 2.15)).
	"door_post": Vector3(-13.575, 1.3, 13.15),
	"table": Vector3(-14.1, 1.30, 10.39),
	# The cup shelf on the west wall (i01_props.gd anchor "i01_shelf").
	"shelf": Vector3(-15.32, 1.47, 12.05),
	"well": Vector3(-7.0, 1.0, 6.0),
	# Marcus' family stall is not placed in the layout yet (open decision 2);
	# until then the lame ox is heard from the lane behind his place at the well.
	"stall": Vector3(-4.6, 1.0, 3.8),
}
const LOOPS := {"eaves": "drip_loop_00", "hearth": "fire_loop_00"}
const LOOP_DB := {"eaves": -6.0, "hearth": -9.0}
const HAMMER_MODES := ["off", "regular", "pause", "slow"]
## Seconds between blows and level per rhythm. "slow" is what Silvanus does
## after the coin: still working, no longer in time.
const HAMMER := {"regular": {"gap": 0.82, "jitter": 0.08, "db": -4.0}, "slow": {"gap": 1.75, "jitter": 0.35, "db": -10.0}}
const KNIFE_GAP := 1.05
const LIMP_GAP := 2.6
const EVENTS := {
	"coin_cup": {"files": ["room/coin_cup_00", "room/coin_cup_01", "room/coin_cup_02"], "place": "table", "db": -2.0},
	"hammer_hard": {"files": ["impact/metal_wood_heavy_00", "impact/metal_wood_heavy_01"], "place": "door_post", "db": 0.0},
	"splash": {"files": ["room/splash_00", "room/splash_01", "room/splash_02"], "place": "well", "db": -3.0},
	"crank": {"files": ["crossbow/crank_00", "crossbow/crank_01", "crossbow/crank_02"], "place": "well", "db": -8.0},
	"cart_far": {"files": ["room/cart_far_00"], "place": "", "db": -10.0},
	"march_far": {"files": ["room/march_far_00"], "place": "", "db": -10.0},
}

var hammer_mode := "off"
var knife_active := false
var _active := false
## Silvanus works at the door (I01.presentation): his slow hammer is the
## room's state in play; films override it with their cues.
var _door_work := false
var _world_active := true
## main.gd suspends the world during films; the I-01 films still need the room.
var _film_active := false
var _audible := false
## Open hand-overs (film -> play). While one is open the switches only record
## their new values; the room applies the end state once when it closes.
var _handover_depth := 0
var _handover_pending := false
## Whether the loops are logically running, and how often they were started.
## A stop/restart shows up here even where no audio device plays them.
var _loops_on := false
var loop_starts := 0
var _players := {}
var _event_pool: Array[AudioStreamPlayer3D] = []
var _far: AudioStreamPlayer
var _cache := {}
var _rng := RandomNumberGenerator.new()
var _next := {"hammer": 0.0, "knife": 0.0, "limp": 0.0}
var _clock := 0.0
var _last_variant := {}
## Played one-shots, newest last (tests and the capture log read it).
var history: Array[String] = []


func _ready() -> void:
	name = "RoomSound"
	_rng.seed = 5801
	# Headless checks have no audio device; logic and history still run.
	# Movie Maker captures record the dummy driver's mix, so they play.
	_audible = DisplayServer.get_name() != "headless" and (AudioServer.get_driver_name() != "Dummy" or OS.has_feature("movie"))
	if _audible:
		AudioBuses.ensure_layout()
	for loop: String in LOOPS:
		_players[loop] = _make_player(PLACES[loop], AudioBuses.AMBIENCE, float(LOOP_DB[loop]))
		_players[loop].stream = _stream("room/" + str(LOOPS[loop]))
	for i in 6:
		var p := _make_player(Vector3.ZERO, AudioBuses.SFX, 0.0)
		_event_pool.append(p)
	_far = AudioStreamPlayer.new()
	_far.bus = AudioBuses.AMBIENCE
	add_child(_far)
	set_process(false)


func _make_player(at: Vector3, bus: StringName, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = bus
	p.volume_db = db
	p.unit_size = 2.5
	p.max_distance = 40.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_cutoff_hz = 7000.0
	p.attenuation_filter_db = -10.0
	p.position = at
	add_child(p)
	return p


## I-01 runs from the waking film until the first completed task closes the
## morning; afterwards the house is quiet apart from the world's own ambience.
func sync_state(state: Dictionary) -> void:
	var active: bool = I01.active(state)
	var door := active and bool(I01.presentation(state).get("silvanus_at_door", false))
	if active == _active and door == _door_work:
		return
	_active = active
	if door != _door_work:
		_door_work = door
		if not _film_active:
			set_hammer("slow" if door else "off")
	if not active:
		hammer_mode = "off"
		knife_active = false
	_apply()


func set_world_active(active: bool) -> void:
	_world_active = active
	_apply()


func set_film_active(active: bool) -> void:
	if active == _film_active:
		return
	_film_active = active
	_apply()


func is_active() -> bool:
	return _active and (_world_active or _film_active)


## Film -> play is one hand-over: main.gd releases the film before the world
## resumes. Between begin and end the room keeps playing as it is, and the
## state both switches end in is applied once, so eaves and hearth continue
## at their loop position instead of being stopped and restarted. A hand-over
## that ends in a suspended world (menu, held scene) still falls silent.
func begin_handover() -> void:
	_handover_depth += 1


func end_handover() -> void:
	if _handover_depth == 0:
		return
	_handover_depth -= 1
	if _handover_depth == 0 and _handover_pending:
		_handover_pending = false
		_apply()


## Playback position of a loop in seconds, -1 when it is not playing.
func loop_position(loop: String) -> float:
	var p: AudioStreamPlayer3D = _players.get(loop)
	if p == null or not p.playing:
		return -1.0
	return p.get_playback_position()


func set_hammer(mode: String) -> void:
	if not mode in HAMMER_MODES:
		push_warning("RoomSound: unknown hammer mode " + mode)
		return
	if mode == hammer_mode:
		return
	hammer_mode = mode
	_next.hammer = _clock + (0.15 if mode == "regular" else 0.6)


func set_knife(active: bool) -> void:
	knife_active = active
	_next.knife = _clock + 0.2


## Single events: coin_cup, hammer_hard, splash, crank, cart_far, march_far.
func play_event(id: String, at: Variant = null) -> bool:
	if not EVENTS.has(id):
		push_warning("RoomSound: unknown event " + id)
		return false
	var spec: Dictionary = EVENTS[id]
	history.append(id)
	if history.size() > 64:
		history.pop_front()
	if not is_active() and id != "march_far":
		return false
	var file := _variant(id, spec.files)
	if str(spec.place).is_empty():
		_far.stream = _stream(file)
		_far.volume_db = float(spec.db)
		if _audible:
			_far.play()
		return true
	var p := _free_player()
	p.stream = _stream(file)
	p.volume_db = float(spec.db) + _rng.randf_range(-1.0, 1.0)
	p.pitch_scale = _rng.randf_range(0.97, 1.03)
	p.position = at if at is Vector3 else PLACES[str(spec.place)]
	if _audible:
		p.play()
	return true


func snapshot() -> Dictionary:
	var loops := {}
	for loop: String in LOOPS:
		loops[loop] = is_active()
	return {"active": is_active(), "hammer": hammer_mode, "knife": knife_active, "loops": loops,
		"loops_running": _loops_on, "loop_starts": loop_starts, "history": history.duplicate()}


func _apply() -> void:
	if _handover_depth > 0:
		_handover_pending = true
		return
	var on := is_active()
	if on != _loops_on:
		_loops_on = on
		loop_starts += int(on)
	for loop: String in LOOPS:
		var p: AudioStreamPlayer3D = _players[loop]
		if on and _audible and not p.playing:
			# Start inside the loop so the eaves never begin on the same drop.
			p.play(_rng.randf_range(0.0, maxf(p.stream.get_length() - 0.5, 0.0)))
		elif not on and p.playing:
			p.stop()
	set_process(on)


func _process(delta: float) -> void:
	_clock += delta
	if hammer_mode in HAMMER and _clock >= float(_next.hammer):
		var rhythm: Dictionary = HAMMER[hammer_mode]
		_blow(float(rhythm.db))
		_next.hammer = _clock + float(rhythm.gap) + _rng.randf_range(-float(rhythm.jitter), float(rhythm.jitter))
	if knife_active and _clock >= float(_next.knife):
		_one_shot(_variant("knife", ["room/knife_crust_00", "room/knife_crust_01", "room/knife_crust_02"]), PLACES.table, -8.0)
		_next.knife = _clock + KNIFE_GAP + _rng.randf_range(-0.15, 0.2)
	if _clock >= float(_next.limp):
		_one_shot(_variant("limp", ["room/limp_00", "room/limp_01"]), PLACES.stall, -6.0)
		_next.limp = _clock + 3.9 + LIMP_GAP + _rng.randf_range(0.0, 3.0)


func _blow(db: float) -> void:
	# Light and heavy blows alternate unevenly, as when a nail is set and driven.
	var heavy := _rng.randf() < 0.35
	var group := "metal_wood_heavy" if heavy else "metal_wood_light"
	_one_shot(_variant(group, ["impact/%s_00" % group, "impact/%s_01" % group, "impact/%s_02" % group, "impact/%s_03" % group]),
		PLACES.door_post, db - (0.0 if heavy else 3.0))


func _one_shot(file: String, at: Vector3, db: float) -> void:
	var p := _free_player()
	p.stream = _stream(file)
	p.position = at
	p.volume_db = db + _rng.randf_range(-1.5, 1.5)
	p.pitch_scale = _rng.randf_range(0.96, 1.04)
	if _audible:
		p.play()


func _free_player() -> AudioStreamPlayer3D:
	for p: AudioStreamPlayer3D in _event_pool:
		if not p.playing:
			return p
	# All busy: take the oldest voice rather than drop the newest event.
	var p: AudioStreamPlayer3D = _event_pool.pop_front()
	_event_pool.append(p)
	p.stop()
	return p


## Round robin without immediate repeats.
func _variant(group: String, files: Array) -> String:
	if files.size() == 1:
		return str(files[0])
	var index := _rng.randi_range(0, files.size() - 1)
	if index == int(_last_variant.get(group, -1)):
		index = (index + 1) % files.size()
	_last_variant[group] = index
	return str(files[index])


func _stream(file: String) -> AudioStream:
	var path := SFX + file + ".wav"
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
		if _cache[path] == null:
			push_warning("RoomSound: missing " + path)
	return _cache[path]
