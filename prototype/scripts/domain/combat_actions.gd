extends RefCounted
## Timed, offline combat authority. The renderer cannot award a hit.
## This keeps the coordinating childhood branch's eleven-field v1 save contract.
## The caller supplies geometry and the existing world's damage transaction.
##
## Level A (D-026): contact is not scheduled. Every 60 Hz clip frame inside the
## technique's live window sweeps the strike capsule measured from the
## displayed animation (melee/melee_track_data.gd) against the target's body
## capsule; the hit is booked on exactly that frame. windup/active/reach/
## arc_dot below are the measured values (tests keep them in sync with the
## track data) and are informational for UI and target selection.

const PRACTICE_POINT := Vector2(0.0, -7.0)
const STAMINA_LIMIT := 100.0
const STAMINA_RECOVERY := 12.0
const EPSILON := 0.000001
const MIN_CONTACT_DISTANCE := 0.25
const GUARD_COST := 10.0
const GUARD_SECONDS := 0.85
const Abilities = preload("res://scripts/story/chapter_abilities.gd")
const CityTrade = preload("res://scripts/city_trade.gd")
const DODGE_SECONDS := 0.65
const Tracks = preload("res://scripts/domain/melee/melee_tracks.gd")
const YouthOutfit = preload("res://scripts/visuals/youth_outfit.gd")
const MeshyCharacters = preload("res://scripts/visuals/meshy_character_registry.gd")
## TrainingGround post collision cylinder (game_world.gd): radius 0.16, 2 m.
const PRACTICE_RADIUS := 0.16
const PRACTICE_HEIGHT := 2.0
## Adult player body scale (village_person.gd size factor for age >= 18).
const ADULT_BODY_SCALE := 1.14
const TECHNIQUES := {
	"jab_left":{"label":"Linke Gerade", "short":"Gerade L", "duration":0.62, "windup":0.1833, "active":0.1167, "reach":0.8985, "arc_dot":0.69, "damage":6, "cost":7.0, "practice":0, "family":"fist"},
	"jab_right":{"label":"Rechte Gerade", "short":"Gerade R", "duration":0.68, "windup":0.2167, "active":0.1333, "reach":0.8315, "arc_dot":0.64, "damage":7, "cost":8.0, "practice":0, "family":"fist"},
	"hook_left":{"label":"Linker Haken", "short":"Haken L", "duration":0.82, "windup":0.2500, "active":0.1167, "reach":0.7856, "arc_dot":0.63, "damage":9, "cost":11.0, "practice":3, "family":"fist"},
	"hook_right":{"label":"Rechter Haken", "short":"Haken R", "duration":0.82, "windup":0.2500, "active":0.1167, "reach":0.6897, "arc_dot":0.63, "damage":9, "cost":11.0, "practice":3, "family":"fist"},
	"uppercut_left":{"label":"Linker Uppercut", "short":"Uppercut L", "duration":0.9, "windup":0.2500, "active":0.1333, "reach":0.6270, "arc_dot":0.79, "damage":10, "cost":13.0, "practice":6, "family":"fist"},
	"uppercut_right":{"label":"Rechter Uppercut", "short":"Uppercut R", "duration":0.9, "windup":0.2500, "active":0.2833, "reach":0.6774, "arc_dot":0.79, "damage":10, "cost":13.0, "practice":6, "family":"fist"},
	"elbow_left":{"label":"Linker Ellenbogen", "short":"Ellenbogen L", "duration":0.94, "windup":0.1833, "active":0.5500, "reach":0.6020, "arc_dot":0.56, "damage":9, "cost":13.0, "practice":8, "family":"elbow"},
	"elbow_right":{"label":"Rechter Ellenbogen", "short":"Ellenbogen R", "duration":0.94, "windup":0.2000, "active":0.5167, "reach":0.5774, "arc_dot":0.56, "damage":9, "cost":13.0, "practice":8, "family":"elbow"},
	"headbutt":{"label":"Kopfstoß", "short":"Kopfstoß", "duration":0.76, "windup":0.1333, "active":0.3000, "reach":0.6643, "arc_dot":0.92, "damage":7, "cost":12.0, "practice":8, "family":"head"},
	"front_kick":{"label":"Frontkick", "short":"Frontkick", "duration":1.05, "windup":0.2167, "active":0.2833, "reach":1.0506, "arc_dot":0.52, "damage":11, "cost":15.0, "practice":4, "family":"kick"},
	"side_kick":{"label":"Sidekick", "short":"Sidekick", "duration":1.2, "windup":0.1000, "active":0.5000, "reach":1.0346, "arc_dot":0.46, "damage":12, "cost":18.0, "practice":10, "family":"kick"},
	"high_kick":{"label":"Highkick", "short":"Highkick", "duration":1.3, "windup":0.1333, "active":0.5833, "reach":0.9120, "arc_dot":0.47, "damage":12, "cost":21.0, "practice":14, "family":"kick"},
	"cut_inward":{"label":"Gladius · Innenhieb", "short":"Innenhieb", "duration":0.90, "windup":0.3333, "active":0.1500, "reach":1.4399, "arc_dot":0.0, "damage":16, "cost":14.0, "practice":0, "family":"sword"},
	"cut_outward":{"label":"Gladius · Außenhieb", "short":"Außenhieb", "duration":0.94, "windup":0.2667, "active":0.2333, "reach":1.5050, "arc_dot":0.08, "damage":16, "cost":14.0, "practice":0, "family":"sword"},
	"thrust":{"label":"Gladius · Stoß", "short":"Stoß", "duration":0.82, "windup":0.2167, "active":0.2500, "reach":1.6194, "arc_dot":0.7, "damage":18, "cost":15.0, "practice":0, "family":"sword"},
	"overhead":{"label":"Gladius · Überkopfhieb", "short":"Oben", "duration":1.12, "windup":0.4333, "active":0.2500, "reach":1.5424, "arc_dot":0.41, "damage":22, "cost":21.0, "practice":0, "family":"sword"},
	"turn_cut":{"label":"Gladius · Drehhieb", "short":"Drehhieb", "duration":1.24, "windup":0.5000, "active":0.2000, "reach":1.4733, "arc_dot":0.0, "damage":20, "cost":23.0, "practice":0, "family":"sword"}
}
const COMMAND_FIELDS := {
	"village_unarmed_attack":["technique", "target_id", "facing_x", "facing_z"],
	"village_unarmed_guard":[], "village_unarmed_dodge":[]
}
const STATE_FIELDS := ["version", "stamina", "practice_hits", "resolved_hits", "elapsed", "technique", "target_id", "facing", "resolved", "guard_remaining", "dodge_remaining"]


static func start(data: Dictionary) -> void:
	data.village.unarmed = {"version":1, "stamina":100.0, "practice_hits":0, "resolved_hits":0,
		"elapsed":0.0, "technique":"", "target_id":"", "facing":[0.0,-1.0], "resolved":true,
		"guard_remaining":0.0, "dodge_remaining":0.0}


static func enabled(data: Dictionary) -> bool:
	return typeof(data.get("village")) == TYPE_DICTIONARY and data.village.has("unarmed")


static func is_armed(id: String) -> bool:
	return TECHNIQUES.has(id) and TECHNIQUES[id].family == "sword"


static func service_gear(data: Dictionary) -> bool:
	# The existing adult training transaction explicitly commissions a soldier.
	# Derive issued service equipment from that saved, validated progression;
	# never from age alone, a cosmetic prop or a caller-supplied inventory flag.
	var player: Dictionary = data.get("player", {})
	var progress: Dictionary = data.get("progress", {})
	return enabled(data) and _integer(player.get("age"),18,250018) and player.get("role","") == "soldier" and progress.get("training_complete") == true and progress.get("stage","") in ["trained","skirmish","aftermath","ended","fallen"] and CityTrade.service_gear(data)


static func available(data: Dictionary, id: String) -> bool:
	if not enabled(data) or typeof(data.village.unarmed) != TYPE_DICTIONARY or not TECHNIQUES.has(id):
		return false
	if is_armed(id):
		return service_gear(data)
	var count: Variant = data.village.unarmed.get("practice_hits")
	return _integer(count, 0, 1000) and int(count) >= int(TECHNIQUES[id].practice)


static func validate_arguments(command: String, args: Dictionary) -> String:
	if not COMMAND_FIELDS.has(command) or not _keys(args, COMMAND_FIELDS[command]):
		return "Der Kampfbefehl enthält fehlende oder unerlaubte Angaben."
	if command != "village_unarmed_attack":
		return ""
	if typeof(args.technique) != TYPE_STRING or not TECHNIQUES.has(args.technique):
		return "Diese Kampftechnik ist unbekannt."
	if typeof(args.target_id) != TYPE_STRING or args.target_id.is_empty() or args.target_id.length() > 64:
		return "Der Angriff benötigt eine gültige Zielkennung."
	if not _number(args.facing_x, -1.1, 1.1) or not _number(args.facing_z, -1.1, 1.1):
		return "Die Blickrichtung für diesen Schlag ist ungültig."
	var facing := Vector2(float(args.facing_x), float(args.facing_z))
	if facing.length() < 0.9 or facing.length() > 1.1:
		return "Die Blickrichtung für diesen Schlag ist ungültig."
	return ""


static func execute(data: Dictionary, command: String, args: Dictionary) -> Dictionary:
	var error := validate_arguments(command, args)
	if not error.is_empty():
		return _result(false, error)
	if not enabled(data):
		return _result(false, "Diese Partie verwendet noch die frühere Kampfsteuerung.")
	error = validate(data)
	if not error.is_empty():
		return _result(false, error)
	if not _alive(data):
		return _result(false, "Die Figur kann gerade keine Kampfbewegung ausführen.")
	var combat: Dictionary = data.village.unarmed
	if busy(data):
		return _result(false, "Lass die aktuelle Bewegung ausklingen.")
	if command != "village_unarmed_attack":
		var dodge := command == "village_unarmed_dodge"
		var cost := 16.0 if dodge else GUARD_COST
		if float(combat.stamina) + EPSILON < cost:
			return _result(false, "Du brauchst einen Augenblick, um wieder Luft zu bekommen.")
		combat.stamina = maxf(0.0, float(combat.stamina) - cost)
		combat.dodge_remaining = DODGE_SECONDS if dodge else 0.0
		# Chapter I lesson „Sieh hin, bevor du Kraft brauchst“ (I-05) lengthens the guard.
		var guard_bonus := guard_bonus_seconds(data)
		combat.guard_remaining = 0.0 if dodge else GUARD_SECONDS + guard_bonus
		_set_defense_windows(data, 0.0 if dodge else 0.75 + guard_bonus, 0.55 if dodge else 0.0)
		return _result(true, "Du weichst aus." if dodge else "Du gehst in Deckung.")
	if not available(data, args.technique):
		return _result(false, "Der Gladius gehört zur abgeschlossenen erwachsenen Soldatenausbildung." if is_armed(args.technique) else "Diese Technik lernst du durch kontrollierte Treffer am Übungspfahl.")
	var spec: Dictionary = TECHNIQUES[args.technique]
	if float(combat.stamina) + EPSILON < float(spec.cost):
		return _result(false, "Für diese Bewegung fehlt Ausdauer. Atme kurz durch.")
	if args.target_id not in ["air", "practice"] and _enemy(data, args.target_id).is_empty():
		return _result(false, "Dieses Ziel gehört nicht zum laufenden Kampf.")
	var facing := Vector2(float(args.facing_x), float(args.facing_z)).normalized()
	combat.stamina = maxf(0.0, float(combat.stamina) - float(spec.cost))
	combat.technique = args.technique
	combat.target_id = args.target_id
	combat.facing = [facing.x, facing.y]
	combat.elapsed = 0.0
	combat.resolved = false
	return _result(true, str(spec.label) + ".")


## The callbacks run against the caller's candidate transaction, never a renderer.
## sight_check(Vector2 from, Vector2 to) -> bool must confirm world geometry.
## apply_hit(Dictionary data, String target_id, int damage) -> bool owns health,
## encounter outcome and progression. Missing callbacks grant no combat hit.
static func advance(data: Dictionary, delta: float, sight_check: Callable = Callable(), apply_hit: Callable = Callable(), recovery_rate: float = STAMINA_RECOVERY) -> Dictionary:
	var event := {"hit":false, "practice":false, "interrupted":false, "finished":false, "technique":"", "target_id":""}
	if not enabled(data) or not is_finite(delta) or delta <= 0.0 or delta > 3600.0 or not validate(data).is_empty():
		return event
	var combat: Dictionary = data.village.unarmed
	if not _alive(data):
		event.interrupted = interrupt(data)
		return event
	var busy_seconds := maxf(float(combat.guard_remaining), float(combat.dodge_remaining))
	var old_guard := float(combat.guard_remaining)
	var old_dodge := float(combat.dodge_remaining)
	combat.guard_remaining = maxf(0.0, float(combat.guard_remaining) - delta)
	combat.dodge_remaining = maxf(0.0, float(combat.dodge_remaining) - delta)
	var raid: Variant = data.get("village", {}).get("raid")
	if typeof(raid) == TYPE_DICTIONARY:
		# Life normally consumes/ticks these windows. Its raid clock intentionally
		# pauses during the older military encounter, so expiration must still
		# clear protection instead of leaving a stale future raid block.
		if old_guard > 0.0 and float(combat.guard_remaining) <= EPSILON and raid.has("block_window"):
			raid.block_window = 0.0
		if old_dodge > 0.0 and float(combat.dodge_remaining) <= EPSILON and raid.has("dodge_window"):
			raid.dodge_window = 0.0
	if combat.technique.is_empty():
		combat.stamina = minf(STAMINA_LIMIT, float(combat.stamina) + maxf(0.0, delta - busy_seconds) * recovery_rate)
		return event
	var timing := measured(combat.technique, data)
	var length := duration(combat.technique, data)
	var previous := float(combat.elapsed)
	var elapsed := minf(length, previous + delta)
	combat.elapsed = elapsed
	event.technique = combat.technique
	event.target_id = combat.target_id
	# Sweep every clip frame crossed by this tick, including a low-frame-rate
	# tick spanning the window. A missed contact may still occur on a later
	# live frame; a hit consumes the window before the authoritative callback.
	if not combat.resolved:
		var target := _target(data, combat.target_id)
		for frame in range(Tracks.frame_of(previous) + 1, Tracks.frame_of(elapsed) + 1):
			if target.is_empty() or combat.resolved:
				break
			if frame < int(timing.start) or frame > int(timing.end):
				continue
			if _swept_contact(data, combat.technique, frame, target, sight_check).is_empty():
				continue
			event.contact_frame = frame
			if combat.target_id == "practice":
				combat.resolved = true
				combat.practice_hits = mini(1000, int(combat.practice_hits) + 1)
				event.practice = true
			elif apply_hit.is_valid():
				combat.resolved = true
				var before_health := int(target.get("health",-1))
				var target_position := Vector2(float(target.x),float(target.z))
				var accepted: Variant = apply_hit.call(data, combat.target_id, hit_damage(data, combat.technique, frame))
				if typeof(accepted) == TYPE_BOOL and accepted:
					combat.resolved_hits = mini(1000000, int(combat.resolved_hits) + 1)
					event.hit = true
					event["before_health"] = before_health
					event["after_health"] = _recorded_enemy_health(data,str(combat.target_id))
					event["target_position"] = target_position
					event["armed"] = is_armed(str(combat.technique))
	if Tracks.frame_of(elapsed) >= int(timing.end):
		combat.resolved = true
	if elapsed + EPSILON >= length:
		_clear_motion(combat)
		event.finished = true
	var idle_seconds := maxf(0.0, delta - maxf(0.0, length - previous))
	combat.stamina = minf(STAMINA_LIMIT, float(combat.stamina) + idle_seconds * recovery_rate)
	return event


static func interrupt(data: Dictionary) -> bool:
	if not enabled(data) or not validate(data).is_empty():
		return false
	var changed := busy(data)
	var combat: Dictionary = data.village.unarmed
	_clear_motion(combat)
	combat.guard_remaining = 0.0
	combat.dodge_remaining = 0.0
	_set_defense_windows(data, 0.0, 0.0)
	return changed


static func busy(data: Dictionary) -> bool:
	if not enabled(data) or typeof(data.village.unarmed) != TYPE_DICTIONARY:
		return false
	var combat: Dictionary = data.village.unarmed
	return not str(combat.get("technique", "")).is_empty() or float(combat.get("guard_remaining", 0.0)) > EPSILON or float(combat.get("dodge_remaining", 0.0)) > EPSILON


static func phase(id: String, elapsed: float, data: Dictionary = {}) -> String:
	if not TECHNIQUES.has(id) or not is_finite(elapsed) or elapsed < 0.0 or elapsed + EPSILON >= duration(id, data):
		return "idle"
	var timing := measured(id, data)
	var frame := Tracks.frame_of(elapsed)
	if frame < int(timing.start):
		return "windup"
	if frame <= int(timing.end):
		return "active"
	return "recovery"


## Damage of the village's saved player path. NOT yet on the shared D-042
## balance file: this authority keeps its own per-technique values
## (TECHNIQUES.damage) and the city-trade bonuses, because the raid and
## encounter targets it strikes (health 45-60, no armour, zone or skill
## model) are tuned to them and are owned by other branches. Learned skill
## (as competence) and issued equipment (as quality) are separate, bounded
## multipliers. Level A proper (melee_core.gd) uses combat_formula.gd only.
static func hit_damage(data: Dictionary, technique: String, _contact_frame: int) -> int:
	var base := float(TECHNIQUES[technique].damage)
	var learned := float(CityTrade.damage_bonus(data, false))
	var equipped := float(CityTrade.damage_bonus(data, is_armed(technique))) - learned
	return int(clampf(roundf(base * clampf(1.0 + learned / base, 0.5, 1.5) * clampf(1.0 + equipped / base, 0.85, 1.25)), 1.0, 250.0))


## Measured phase boundaries (clip frames at 60 Hz) of a technique.
static func measured(id: String, data: Dictionary = {}) -> Dictionary:
	return Tracks.timing(strike_kit(id, data), id)


static func strike_kit(id: String, data: Dictionary = {}) -> String:
	if is_armed(id):
		return Tracks.PLAYER_ARMED
	var years := int(data.get("player", {}).get("age", 0))
	var outfit := YouthOutfit.runtime_outfit(str(data.get("origin_id", "")), years, YouthOutfit.for_state(data))
	# The Meshy village boy (05.12.2026) and the grown player on his own Meshy
	# figure strike with Meshy library clips at the clips' own speed
	# (village_person.gd PLAYER_YOUTH_TECHNIQUES, 11.12.2026). Their contact
	# frames and hit windows are measured on those clips as shown (kits
	# youth_meshy and hero_meshy). A technique without such a clip (the
	# headbutt) keeps the kit it had.
	if outfit == YouthOutfit.MESHY:
		return Tracks.PLAYER_YOUTH_MESHY if Tracks.has_move(Tracks.PLAYER_YOUTH_MESHY, id) else "youth_" + YouthOutfit.CIVIL
	if outfit.is_empty() and years >= 18 and MeshyCharacters.has_complete_set(str(MeshyCharacters.COMBAT_CAST.player)) and Tracks.has_move(Tracks.PLAYER_HERO_MESHY, id):
		return Tracks.PLAYER_HERO_MESHY
	return Tracks.PLAYER_UNARMED if outfit.is_empty() else "youth_" + outfit


## Seconds a technique lasts for this player: the measured length of the kit he
## strikes with (a Meshy clip from guard to guard), else the shared table.
static func duration(id: String, data: Dictionary = {}) -> float:
	if not TECHNIQUES.has(id):
		return 0.0
	var timing := measured(id, data)
	return float(timing.duration) if not timing.is_empty() else float(TECHNIQUES[id].duration)


## The visual body and contact profile share one resource selection. The
## command/state contract stays v1; no renderer can award or fabricate a hit.
static func aim_dot(id: String, data: Dictionary = {}) -> float:
	var track := Tracks.move(strike_kit(id, data), id)
	if track.is_empty():
		return 1.0
	var arc: Array = track.arc_deg
	var angle := maxf(absf(float(arc[0])), absf(float(arc[1])))
	return maxf(0.0, cos(deg_to_rad(angle)))


## The armed kit and the grown player's Meshy kit were measured on the adult
## body; the youth's unarmed tracks scale with age.
static func strike_scale(data: Dictionary, id: String) -> float:
	if is_armed(id) or strike_kit(id, data) == Tracks.PLAYER_HERO_MESHY:
		return 1.0
	var age: Variant = data.get("player", {}).get("age")
	return ADULT_BODY_SCALE if _number(age, 18.0, 1000000.0) else 1.0


static func view(data: Dictionary) -> Dictionary:
	if not enabled(data) or not validate(data).is_empty():
		return {}
	var result: Dictionary = data.village.unarmed.duplicate(true)
	result["phase"] = phase(result.technique, float(result.elapsed), data)
	result["progress"] = 0.0 if result.technique.is_empty() else clampf(float(result.elapsed) / duration(result.technique, data), 0.0, 1.0)
	result["techniques"] = []
	result["service_gear"] = service_gear(data)
	for id: String in TECHNIQUES:
		if is_armed(id) and not service_gear(data):
			continue
		var item: Dictionary = TECHNIQUES[id].duplicate(true)
		item["id"] = id
		item["duration"] = duration(id, data)
		var timing := measured(id, data)
		item["contact_profile"] = strike_kit(id, data)
		item["windup"] = float(timing.start_s)
		item["active"] = float(int(timing.end) - int(timing.start) + 1) / float(Tracks.FPS)
		item["reach"] = float(timing.reach) * strike_scale(data, id) + float(Tracks.kit("raider").radius)
		item["arc_dot"] = aim_dot(id, data)
		item["active_start"] = float(timing.start_s)
		item["contact_peak"] = float(timing.peak_s)
		item["active_end"] = float(int(timing.end) + 1) / float(Tracks.FPS)
		item["recovery"] = float(item.duration) - float(item.active_end)
		item["available"] = available(data, id)
		result.techniques.append(item)
	return result


static func validate(data: Dictionary) -> String:
	if not enabled(data):
		return ""
	var v: Variant = data.village.unarmed
	if not _keys(v, STATE_FIELDS):
		return "Ungültiger Vertrag für unbewaffnete Bewegung."
	if not _integer(v.version, 1, 1) or typeof(v.resolved) != TYPE_BOOL or typeof(v.technique) != TYPE_STRING or typeof(v.target_id) != TYPE_STRING:
		return "Unbekannte Nahkampfversion oder Technik."
	for pair: Array in [["stamina",100.0],["elapsed",1.3],["guard_remaining",GUARD_SECONDS + guard_bonus_seconds(data)],["dodge_remaining",DODGE_SECONDS]]:
		if not _number(v[pair[0]], 0.0, float(pair[1]) + EPSILON):
			return "Ungültige Ausdauer oder Bewegungszeit."
	if not _integer(v.practice_hits, 0, 1000) or not _integer(v.resolved_hits, 0, 1000000):
		return "Ungültiger Trefferzähler."
	if typeof(v.facing) != TYPE_ARRAY or v.facing.size() != 2:
		return "Die Nahkampfrichtung fehlt."
	for value: Variant in v.facing:
		if not _number(value, -1.000001, 1.000001):
			return "Ungültige Nahkampfrichtung."
	if absf(Vector2(float(v.facing[0]), float(v.facing[1])).length() - 1.0) > 0.00001:
		return "Die Nahkampfrichtung muss normiert sein."
	if float(v.guard_remaining) > EPSILON and float(v.dodge_remaining) > EPSILON:
		return "Deckung und Ausweichen können nicht gleichzeitig aktiv sein."
	if v.technique.is_empty():
		if not v.target_id.is_empty() or float(v.elapsed) != 0.0 or not v.resolved:
			return "Beendete Bewegung enthält noch einen Trefferauftrag."
	else:
		if not available(data, v.technique) or v.target_id.is_empty() or v.target_id.length() > 64 or float(v.elapsed) >= duration(v.technique, data):
			return "Unzulässige aktive Nahkampfbewegung."
		if float(v.guard_remaining) > EPSILON or float(v.dodge_remaining) > EPSILON:
			return "Ein Angriff darf keine zweite Abwehrbewegung enthalten."
		if not v.resolved and Tracks.frame_of(float(v.elapsed)) >= int(measured(v.technique, data).end):
			return "Eine erholende Bewegung darf keinen offenen Treffer enthalten."
	return ""


## Swept contact of the displayed strike at one clip frame. The world still
## confirms an unobstructed line (walls, other residents) via sight_check.
static func _swept_contact(data: Dictionary, technique: String, frame: int, target: Dictionary, sight_check: Callable) -> Dictionary:
	if not sight_check.is_valid():
		return {}
	var position: Variant = data.get("player", {}).get("position")
	if typeof(position) != TYPE_ARRAY or position.size() != 3:
		return {}
	if not _number(position[0], -1000000.0, 1000000.0) or not _number(position[2], -1000000.0, 1000000.0) or not _number(target.get("x"), -1000000.0, 1000000.0) or not _number(target.get("z"), -1000000.0, 1000000.0):
		return {}
	var from := Vector2(float(position[0]), float(position[2]))
	var to := Vector2(float(target.x), float(target.z))
	if from.distance_to(to) < MIN_CONTACT_DISTANCE:
		return {}
	var combat: Dictionary = data.village.unarmed
	var facing := Vector2(float(combat.facing[0]), float(combat.facing[1]))
	var yaw := atan2(-facing.x, -facing.y)
	var practice := target.has("practice")
	var body := Tracks.kit("raider")
	var radius := PRACTICE_RADIUS if practice else float(body.radius)
	var height := PRACTICE_HEIGHT if practice else float(body.height)
	var contact := Tracks.sweep_body(strike_kit(technique, data), technique, strike_scale(data, technique), Vector3(from.x, 0.0, from.y), yaw, frame, Vector3(to.x, 0.0, to.y), radius, height)
	if contact.is_empty():
		return {}
	var clear: Variant = sight_check.call(from, to)
	return contact if typeof(clear) == TYPE_BOOL and clear else {}


## After the final hit the encounter may already be marked inactive. Read
## the committed health without requiring an enemy to still be targetable.
static func _recorded_enemy_health(data: Dictionary,id: String) -> int:
	for encounter: Dictionary in [data.get("village",{}).get("raid",{}),data.get("encounter",{})]:
		for enemy: Dictionary in encounter.get("enemies",[]):
			if str(enemy.get("id",""))==id:
				return int(enemy.get("health",-1))
	return -1


static func _enemy(data: Dictionary, id: String) -> Dictionary:
	for encounter: Dictionary in [data.get("village", {}).get("raid", {}), data.get("encounter", {})]:
		if not encounter.get("active", false):
			continue
		for enemy: Dictionary in encounter.get("enemies", []):
			if str(enemy.get("id", "")) == id and _integer(enemy.get("health"), 1, 1000000):
				return enemy
	return {}


static func _target(data: Dictionary, id: String) -> Dictionary:
	if id == "practice":
		return {"x":PRACTICE_POINT.x, "z":PRACTICE_POINT.y, "practice":true}
	if id == "air":
		return {}
	return _enemy(data, id)


static func _alive(data: Dictionary) -> bool:
	return _integer(data.get("player", {}).get("health"), 1, 1000000) and not data.get("progress", {}).get("career_terminal", false)


static func guard_bonus_seconds(data: Dictionary) -> float:
	return Abilities.effect_value(data, "block_window_bonus_seconds") + CityTrade.guard_bonus_seconds(data)


static func _set_defense_windows(data: Dictionary, guard: float, dodge: float) -> void:
	var raid: Variant = data.get("village", {}).get("raid")
	if typeof(raid) == TYPE_DICTIONARY and raid.has("block_window") and raid.has("dodge_window"):
		raid.block_window = guard
		raid.dodge_window = dodge


static func _clear_motion(combat: Dictionary) -> void:
	combat.technique = ""
	combat.target_id = ""
	combat.elapsed = 0.0
	combat.resolved = true


static func _keys(value: Variant, keys: Array) -> bool:
	if typeof(value) != TYPE_DICTIONARY or value.size() != keys.size():
		return false
	for key: String in keys:
		if not value.has(key):
			return false
	return true


static func _number(value: Variant, minimum: float, maximum: float) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and float(value) >= minimum and float(value) <= maximum


static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return _number(value, float(minimum), float(maximum)) and floorf(float(value)) == float(value)


static func _result(ok: bool, message: String) -> Dictionary:
	return {"ok":ok, "message":message}
