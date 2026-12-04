extends RefCounted
## One resident doe. Saved distance is measured along its clearing trail in metres.
const TRAIL: Array[Vector2] = [Vector2(-355,20),Vector2(-381,39),Vector2(-396,43),
	Vector2(-405,45),Vector2(-418,43),Vector2(-436,43),Vector2(-465,40),Vector2(-501,39)]
const MODES := ["rest","browse","alert","flee"]
const HABITAT_MODES := ["to_water","to_glade","graze","drink"]
const Land := preload("res://scripts/world/village/valdora_land.gd")
const CLEARING := Vector2(-405,45)
static var _trail: Curve2D
static var _habitat_trail: Curve2D

static func trail(habitat := false) -> Curve2D:
	if _trail == null:
		_trail = Curve2D.new()
		for p in TRAIL:
			_trail.add_point(p)
	if not habitat: return _trail
	if _habitat_trail == null:
		# Append, never rebase saved offsets on the original woodland trail.
		_habitat_trail = _trail.duplicate() as Curve2D
		for p: Vector2 in [Vector2(-511,54),Vector2(-482,70),Vector2(-394,77),Vector2(-290,79),
			Vector2(-171,69),Vector2(-93,63),Vector2(-48,55),Land.woodland_watering_bank()]:
			_habitat_trail.add_point(p)
	return _habitat_trail

static func fresh() -> Dictionary:
	return {"offset":trail().get_closest_offset(CLEARING),"direction":1,"mode":"rest","remaining":9.0,"phase":0.0}

static func valid(value: Variant) -> bool:
	if not value is Dictionary: return false
	var habitat: bool = value.has("habitat")
	if habitat and (typeof(value.habitat)!=TYPE_BOOL or not value.habitat): return false
	if value.size() != (6 if habitat else 5) or (value.get("mode") not in MODES and (not habitat or value.get("mode") not in HABITAT_MODES)):
		return false
	if typeof(value.get("direction")) not in [TYPE_FLOAT,TYPE_INT] or absf(float(value.direction)) != 1.0:
		return false
	for key in ["offset","remaining","phase"]:
		if typeof(value.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(value[key])):
			return false
	# JSON may round a baked float endpoint a few picometres upwards.
	return value.offset >= 0 and value.offset <= trail(habitat).get_baked_length()+1e-8 and value.phase >= 0 and value.phase < (36 if habitat else 3) and value.remaining >= 0 and value.remaining <= 36

static func position(record: Dictionary) -> Vector2:
	return trail(record.get("habitat",false)).sample_baked(record.offset)

static func facing(record: Dictionary) -> Vector2:
	var line := trail(record.get("habitat",false))
	var before := line.sample_baked(maxf(0,record.offset-.4))
	var after := line.sample_baked(minf(line.get_baked_length(),record.offset+.4))
	return before.direction_to(after) * float(record.direction)

static func animation(mode: String) -> String:
	match mode:
		"browse","to_water","to_glade": return "Walk"
		"graze": return "Graze"
		"drink": return "Drink"
		"flee": return "Run"
		_: return "Idle"

static func _enter(r: Dictionary, mode: String, seconds: float) -> void:
	if animation(r.mode) != animation(mode):
		r.phase = 0.0
	r.mode = mode
	r.remaining = seconds

static func sense(r: Dictionary, observer: Vector2, moving: bool, hour: float, dt: float) -> void:
	var p := position(r)
	var distance := p.distance_to(observer)
	var hears := moving and distance < 60.0
	var sees := distance < 12.0 or (distance < 40.0 and facing(r).dot(p.direction_to(observer)) > -.25)
	r.remaining = maxf(0,float(r.remaining)-dt)
	if r.mode not in ["alert","flee"] and (hears or sees):
		_enter(r,"alert",.72)
	elif r.mode == "alert" and r.remaining <= 0.0:
		if hears or sees:
			var line := trail(r.get("habitat",false))
			var ahead := line.sample_baked(minf(line.get_baked_length(),r.offset+12))
			var behind := line.sample_baked(maxf(0,r.offset-12))
			r.direction = 1 if ahead.distance_squared_to(observer) >= behind.distance_squared_to(observer) else -1
			_enter(r,"flee",10)
		else:
			_enter(r,"rest",8)
	elif r.get("habitat",false) and (r.mode not in ["alert","flee"] or (r.mode=="flee" and r.remaining<=0)):
		var water := (hour>=5 and hour<7) or (hour>=17 and hour<19)
		var feeding := (hour>=7 and hour<10) or (hour>=15 and hour<17) or (hour>=19 and hour<21)
		var goal := trail(true).get_baked_length() if water else trail().get_closest_offset(CLEARING)
		if absf(r.offset-goal)>.15:
			r.direction = 1 if goal>r.offset else -1
			_enter(r,"to_water" if water else "to_glade",0)
		else:
			_enter(r,"drink" if water else ("graze" if feeding else "rest"),0)
	elif r.remaining <= 0:
		if r.mode == "rest":
			_enter(r,"browse",16 if hour < 8 or hour > 17 else 7)
		else:
			_enter(r,"rest",12)

static func advance(r: Dictionary, metres: float) -> void:
	var habitat: bool = r.get("habitat",false)
	var length := trail(habitat).get_baked_length()
	if habitat and r.mode in ["rest","graze","drink","alert"]: return
	if habitat and r.mode=="to_glade":
		r.offset = move_toward(float(r.offset),trail().get_closest_offset(CLEARING),metres)
		return
	r.offset = clampf(float(r.offset) + metres * int(r.direction),0,length)
	if habitat and r.mode=="to_water": return
	if metres > 0.0 and (r.offset == 0.0 or r.offset == length):
		r.direction *= -1
		_enter(r,"rest",6.0)
