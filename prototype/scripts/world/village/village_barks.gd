extends Node3D
## Short spoken-text reactions of village residents when the player walks up.
## Presentation only: reads the saved behavior intent, mood and calendar, and
## never credits social memory, trust, goods or quest progress. Texts live in
## res://assets/village/barks/village_barks.json (text only, no recordings).

const SmartObjects = preload("res://scripts/world/village/village_smart_objects.gd")
const PATH := "res://assets/village/barks/village_barks.json"
const ENTER_RANGE := 3.2
## Hysteresis: a resident only speaks again after the player left this range.
const LEAVE_RANGE := 4.6
const PERSON_COOLDOWN := 40.0
const GLOBAL_GAP := 4.0
const SHOW_SECONDS := 3.4
const FADE_SECONDS := .6
## Above the 2.05 m nameplate so both can be read together.
const HEIGHT := 2.32
## Vendors call their goods across this distance (beyond ENTER_RANGE).
const MARKET_EARSHOT := 9.0
const SILENT := ["socialize", "absent", "yield"]
static var _data: Dictionary = {}
var _inside: Dictionary = {}
var _last_spoken: Dictionary = {}
var _last_any := -1000000.0
var _last_called: Dictionary = {}
var _showing: Dictionary = {}
var spoken: Array[Dictionary] = []


static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary and parsed.get("format") == "imperathen-village-barks":
			_data = parsed
	return _data


static func hour_of(state: Dictionary) -> float:
	var clock: Variant = state.get("calendar", {}).get("clock", {})
	if clock is Dictionary and clock.has("second"):
		return fposmod(float(clock.second) / 3600.0, 24.0)
	return 12.0


static func stable_seed(id: String, slot: int) -> int:
	var result := 2166136261
	for byte in (id + ":" + str(slot)).to_utf8_buffer():
		result = ((result ^ int(byte)) * 16777619) & 0x7fffffff
	return result


## Pure choice of the bark group for one resident; "" means stay silent.
static func group_for(id: String, intent: Dictionary, water_stage: String, hour: float) -> String:
	if intent.is_empty():
		return ""
	var activity := str(intent.get("activity", ""))
	if activity in SILENT:
		return ""
	if activity in ["alert", "flee", "assist"]:
		return "alarm"
	if activity == "space":
		return "space"
	if water_stage == "draw":
		return "well.draw"
	if water_stage == "carry":
		return "well.carry"
	var mood := str(intent.get("mood", "calm"))
	if mood == "wary":
		return "greet.wary"
	if activity == "work":
		var call := SmartObjects.market_call(id)
		if not call.is_empty():
			return call
		var interest := "work." + str(intent.get("interest", ""))
		return interest if data().get("lines", {}).has(interest) else "work.default"
	if activity == "errand":
		return "errand.basket"
	if activity == "meal":
		return "meal.cup"
	if mood == "tired":
		return "greet.tired"
	if activity == "greet" or mood == "content" or str(intent.get("relationship", {}).get("status", "")) == "friend":
		return "greet.warm"
	return "greet.morning" if hour < 11.0 else "greet.evening" if hour >= 17.0 else "greet.day"


static func line(group: String, id: String, slot: int) -> String:
	var options: Array = data().get("lines", {}).get(group, [])
	if options.is_empty():
		return ""
	return str(options[stable_seed(id, slot) % options.size()])


## Called each frame by the population with the real player position.
## `intents` maps resident id -> NpcBehavior.view() result; `water` maps
## id -> runtime water stage. Returns the id that started speaking, or "".
func update(actors: Dictionary, player: Vector3, now: float, intents: Dictionary, water: Dictionary, hour: float, enabled: bool, focused: String) -> String:
	_fade(actors, now)
	if not enabled or not player.is_finite():
		_hide_all(actors)
		return ""
	var started := ""
	for id: String in actors:
		var actor: Node3D = actors[id]
		if not is_instance_valid(actor) or not actor.visible:
			_inside.erase(id)
			continue
		var distance := Vector2(player.x, player.z).distance_to(Vector2(actor.global_position.x, actor.global_position.z))
		if distance > LEAVE_RANGE:
			_inside.erase(id)
			continue
		if distance > ENTER_RANGE or _inside.has(id):
			continue
		_inside[id] = true
		if not started.is_empty() or id == focused or now - _last_any < GLOBAL_GAP:
			continue
		if now - float(_last_spoken.get(id, -1000000.0)) < PERSON_COOLDOWN:
			continue
		var group := group_for(id, intents.get(id, {}), str(water.get(id, {}).get("stage", "")), hour)
		var text := line(group, id, int(now / 60.0))
		if text.is_empty():
			continue
		_last_spoken[id] = now
		_last_any = now
		_show(id, actor, text, now)
		spoken.append({"id":id, "group":group, "text":text, "at":now})
		if spoken.size() > 16:
			spoken.pop_front()
		started = id
	if started.is_empty():
		started = _market_calls(actors, player, now, intents, focused)
	return started


## Vendors at their stall call out their goods to a player within earshot,
## at most every MARKET_CALL_SECONDS; never while the player stands in front.
func _market_calls(actors: Dictionary, player: Vector3, now: float, intents: Dictionary, focused: String) -> String:
	if now - _last_any < GLOBAL_GAP:
		return ""
	for id: String in SmartObjects.MARKETS:
		var actor: Node3D = actors.get(id)
		if not is_instance_valid(actor) or not actor.visible or id == focused:
			continue
		var intent: Dictionary = intents.get(id, {})
		if str(intent.get("activity", "")) != "work" or str(intent.get("mood", "")) in ["wary", "tense"]:
			continue
		var distance := Vector2(player.x, player.z).distance_to(Vector2(actor.global_position.x, actor.global_position.z))
		if distance <= ENTER_RANGE or distance > MARKET_EARSHOT:
			continue
		if now - float(_last_called.get(id, -1000000.0)) < SmartObjects.MARKET_CALL_SECONDS:
			continue
		var group := SmartObjects.market_call(id)
		var text := line(group, id, int(now / SmartObjects.MARKET_CALL_SECONDS))
		if text.is_empty():
			continue
		_last_called[id] = now
		_last_any = now
		_show(id, actor, text, now)
		spoken.append({"id":id, "group":group, "text":text, "at":now})
		if spoken.size() > 16:
			spoken.pop_front()
		return id
	return ""


func _show(id: String, actor: Node3D, text: String, now: float) -> void:
	var label := actor.get_node_or_null("Bark") as Label3D
	if label == null:
		label = Label3D.new()
		label.name = "Bark"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = .0021
		label.font_size = 30
		label.outline_size = 9
		label.modulate = Color("f4ead2")
		label.outline_modulate = Color(0.12, 0.09, 0.06, 0.85)
		label.width = 520.0
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.position = Vector3(0, HEIGHT, 0)
		label.visibility_range_end = 11.0
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		actor.add_child(label)
	label.text = text
	label.modulate.a = 1.0
	label.outline_modulate.a = .85
	label.visible = true
	_showing[id] = now


func _fade(actors: Dictionary, now: float) -> void:
	for id: String in _showing.keys():
		var actor: Node3D = actors.get(id)
		var label := actor.get_node_or_null("Bark") as Label3D if is_instance_valid(actor) else null
		var age := now - float(_showing[id])
		if label == null or age >= SHOW_SECONDS or age < 0.0:
			if label != null:
				label.visible = false
			_showing.erase(id)
			continue
		var alpha := clampf((SHOW_SECONDS - age) / FADE_SECONDS, 0.0, 1.0)
		label.modulate.a = alpha
		label.outline_modulate.a = .85 * alpha


func _hide_all(actors: Dictionary) -> void:
	for id: String in _showing.keys():
		var actor: Node3D = actors.get(id)
		if is_instance_valid(actor):
			var label := actor.get_node_or_null("Bark") as Label3D
			if label != null:
				label.visible = false
	_showing.clear()


func showing(id: String) -> bool:
	return _showing.has(id)
