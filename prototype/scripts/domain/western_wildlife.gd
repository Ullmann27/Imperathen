extends RefCounted
## One resident doe. Saved distance is measured along its clearing trail in metres.
const TRAIL: Array[Vector2] = [Vector2(-355,20),Vector2(-381,39),Vector2(-396,43),
	Vector2(-405,45),Vector2(-418,43),Vector2(-436,43),Vector2(-465,40),Vector2(-501,39)]
const MODES := ["rest","browse","alert","flee"]
static var _trail: Curve2D

static func trail() -> Curve2D:
	if _trail == null:
		_trail = Curve2D.new()
		for p in TRAIL:
			_trail.add_point(p)
	return _trail

static func fresh() -> Dictionary:
	return {"offset":trail().get_closest_offset(Vector2(-405,45)),"direction":1,"mode":"rest","remaining":9.0,"phase":0.0}

static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 5 or value.get("mode") not in MODES:
		return false
	if typeof(value.get("direction")) not in [TYPE_FLOAT,TYPE_INT] or absf(float(value.direction)) != 1.0:
		return false
	for key in ["offset","remaining","phase"]:
		if typeof(value.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(value[key])):
			return false
	return value.offset >= 0 and value.offset <= trail().get_baked_length() and value.phase >= 0 and value.phase < 3 and value.remaining >= 0 and value.remaining <= 36

static func position(record: Dictionary) -> Vector2:
	return trail().sample_baked(record.offset)

static func facing(record: Dictionary) -> Vector2:
	var line := trail()
	var before := line.sample_baked(maxf(0,record.offset-.4))
	var after := line.sample_baked(minf(line.get_baked_length(),record.offset+.4))
	return before.direction_to(after) * float(record.direction)

static func animation(mode: String) -> String:
	match mode:
		"browse": return "Walk"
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
	if r.mode in ["rest","browse"] and (hears or sees):
		_enter(r,"alert",.72)
	elif r.mode == "alert" and r.remaining <= 0.0:
		if hears or sees:
			var ahead := trail().sample_baked(minf(trail().get_baked_length(),r.offset+12))
			var behind := trail().sample_baked(maxf(0,r.offset-12))
			r.direction = 1 if ahead.distance_squared_to(observer) >= behind.distance_squared_to(observer) else -1
			_enter(r,"flee",10)
		else:
			_enter(r,"rest",8)
	elif r.remaining <= 0:
		if r.mode == "rest":
			_enter(r,"browse",16 if hour < 8 or hour > 17 else 7)
		else:
			_enter(r,"rest",12)

static func advance(r: Dictionary, metres: float) -> void:
	var length := trail().get_baked_length()
	r.offset = clampf(float(r.offset) + metres * int(r.direction),0,length)
	if metres > 0.0 and (r.offset == 0.0 or r.offset == length):
		r.direction *= -1
		_enter(r,"rest",6.0)
