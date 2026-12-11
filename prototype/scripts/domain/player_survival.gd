extends RefCounted
## Active simulation seconds and booked calendar passages have different units.
## Distances come only from the player capsule after a completed grounded move.
const Morning := preload("res://scripts/story/i01_three_cups.gd")
const Calendar := preload("res://scripts/domain/world_calendar.gd")
const Weather := preload("res://scripts/domain/local_weather.gd")
const Region := preload("res://scripts/world/world_stream_plan.gd")
const Land := preload("res://scripts/world/village/valdora_land.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const ITEMS := {"bread":Vector2(25,0), "cheese":Vector2(20,0), "olives":Vector2(10,0),
	"dried_figs":Vector2(10,0), "stew":Vector2(25,8), "water":Vector2(0,35)}
const REAL_SECONDS_PER_GAME_HOUR := 150.0
const WATER_HOURS := 10.0
const FOOD_HOURS := 30.0
const WATER_DAMAGE_HOURS := 3.0
const FOOD_DAMAGE_HOURS := 12.0
const HOME := Vector3(-12.05, 1.35, 10.55)
const RECOVERY_HOURS := 2
## Cold (Heinz 04.12.: freeze outdoors, lose strength and health, seek a house,
## a campfire or ride home). Felt temperature against a wool-clad comfort line;
## warmth falls and recovers per game hour and degree of difference.
const COMFORT_C := 10.0
const WARM_GAIN_PER_C_HOUR := 8.0
const CHILL_PER_C_HOUR := 4.0
## At zero warmth, health falls like thirst: 100 points in this many game hours.
const COLD_DAMAGE_HOURS := 4.0
const COLD_STAMINA_BELOW := 35.0
const COLD_RUN_BELOW := 20.0
const COLD_STIFF_BELOW := 8.0
const FIRE_HOURS := 3.0
const FIRE_REACH_M := 2.6
const FIRE_WOOD := 1
const FIRE_PLACE_M := 2.2
## Saves from before the cold step lack exactly these keys; state() adds them.
const COLD_KEYS := ["warmth","wet","fire_at","fire_hours","fires"]
## The family's own pantry (Heinz 10.12.2026: hunger must always find food in
## the village). Once the village grain is eaten up, the family table still
## serves the household's own fare, three meals a calendar day, refilled each
## morning: millet puls (millet porridge, the staple of the Po plain; Pliny,
## Naturalis historia 18.101), bread, goat cheese and an onion. These meals do
## not touch the village grain ("meals" stays the grain ledger of world_model).
const PANTRY_MEALS := 3
const PANTRY_FOOD := 25.0
## Below this a hungry player is told where food waits, and the family table
## answers the interact button directly.
const HUNGRY_BELOW := 50.0
## Saves from before the pantry lack exactly these keys; state() adds them.
const PANTRY_KEYS := ["pantry_left","pantry_jdn","home_meals"]

static func available(world: Dictionary) -> bool:
	var village: Dictionary = world.get("village", {})
	if not village.get("enabled",false) or not village.has("unarmed") or world.get("progress",{}).get("career_terminal",false):
		return false
	if not village.has("childhood"):
		return true
	var child: Dictionary = village.childhood
	return child.get("screenplay",{}).get("i03s","") in ["complete","legacy"] and "deliver_food" in child.get("completed",[])


static func fresh() -> Dictionary:
	return {"food":100.0,"water":100.0,"damage_fraction":0.0,"trained_m":0.0,"exhausted":false,"meals":0,"rescues":0,
		"warmth":100.0,"wet":0.0,"fire_at":[],"fire_hours":0.0,"fires":0,
		"pantry_left":PANTRY_MEALS,"pantry_jdn":-1,"home_meals":0}


static func state(world: Dictionary) -> Dictionary:
	if not world.world_state.has("survival"):
		world.world_state.survival = fresh()
	var s: Dictionary = world.world_state.survival
	if not s.has("warmth"):
		var full := fresh()
		for key: String in COLD_KEYS:
			s[key] = full[key]
	if not s.has("pantry_left"):
		var full := fresh()
		for key: String in PANTRY_KEYS:
			s[key] = full[key]
	return s


static func valid(value: Variant) -> bool:
	if not value is Dictionary or not value.get("exhausted") is bool:
		return false
	var cold := 0
	for key: String in COLD_KEYS:
		cold += int(value.has(key))
	var pantry := 0
	for key: String in PANTRY_KEYS:
		pantry += int(value.has(key))
	if cold not in [0, COLD_KEYS.size()] or pantry not in [0, PANTRY_KEYS.size()] or value.size() != fresh().size() - COLD_KEYS.size() - PANTRY_KEYS.size() + cold + pantry:
		return false
	if pantry > 0:
		for key: String in PANTRY_KEYS:
			var x: Variant = value.get(key)
			if typeof(x) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(x)) or float(x) != floor(float(x)):
				return false
		if value.pantry_left < 0 or value.pantry_left > PANTRY_MEALS or value.pantry_jdn < -1 or value.home_meals < 0 or value.home_meals > 1000000:
			return false
	if cold > 0:
		for key: String in ["warmth","wet","fire_hours","fires"]:
			var x: Variant = value.get(key)
			if typeof(x) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(x)) or float(x) < 0:
				return false
		var at: Variant = value.fire_at
		if not at is Array or at.size() not in [0,3] or (at.size() == 3) != (float(value.fire_hours) > 0.0):
			return false
		for x: Variant in at:
			if typeof(x) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(x)) or absf(float(x)) > 1000000.0:
				return false
		if value.warmth > 100 or value.wet > 1 or value.fire_hours > FIRE_HOURS or value.fires != floor(value.fires) or value.fires > 1000000:
			return false
	for key: String in ["food","water","damage_fraction","trained_m","meals","rescues"]:
		var x: Variant = value.get(key)
		if typeof(x) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(x)) or float(x) < 0:
			return false
	return value.food <= 100 and value.water <= 100 and value.damage_fraction < 1 and value.trained_m <= 1000000000.0 and value.meals == floor(value.meals) and value.meals <= 1000000 and value.rescues == floor(value.rescues) and value.rescues <= 1000000


static func level(s: Dictionary, age: int) -> int:
	var result := 1
	var metres := float(s.trained_m)
	while result < (10 if age < 18 else 20):
		var needed := 1000.0 + 100.0 * (result - 1)
		if metres < needed:
			break
		metres -= needed
		result += 1
	return result


static func limit(s: Dictionary) -> float:
	return 100.0 * 2.0/3.0 if minf(s.food,s.water) < 25.0 or float(s.get("warmth",100.0)) < COLD_STAMINA_BELOW else 100.0


static func can_run(world: Dictionary) -> bool:
	var s: Dictionary = world.get("world_state",{}).get("survival",{})
	return s.is_empty() or (not s.exhausted and minf(s.water,s.food)>=10.0 and float(s.get("warmth",100.0)) >= COLD_RUN_BELOW)


static func needs(world: Dictionary, hours: float, food_factor: float, water_factor: float) -> void:
	var s := state(world)
	var wet_rate := 100.0 / WATER_HOURS * water_factor
	var food_rate := 100.0 / FOOD_HOURS * food_factor
	var dry_hours := maxf(0.0, hours - s.water / wet_rate)
	var hungry_hours := maxf(0.0, hours - s.food / food_rate)
	s.water = maxf(0.0, s.water - hours*wet_rate)
	s.food = maxf(0.0, s.food - hours*food_rate)
	harm(world, dry_hours*100.0/WATER_DAMAGE_HOURS + hungry_hours*100.0/FOOD_DAMAGE_HOURS)


## Shared health loss of thirst, hunger and cold, with the child's rescue home.
static func harm(world: Dictionary, amount: float) -> void:
	var s := state(world)
	var damage := float(s.damage_fraction) + amount
	var points := floori(damage + 0.000000001)
	s.damage_fraction = maxf(0.0, damage-points)
	var before := int(world.player.health)
	if before <= 0 or points <= 0:
		return
	if points >= before and int(world.player.age) < 18:
		s.rescues += 1
		s.water = 45.0
		s.food = 45.0
		s.damage_fraction = 0.0
		s.exhausted = false
		s.warmth = 60.0
		s.wet = 0.0
		world.player.health = 35
		world.village.unarmed.stamina = 35.0
		world.player.position = [HOME.x, HOME.y, HOME.z]
	else:
		# The owner has not chosen an adult terminal outcome for deprivation.
		world.player.health = maxi(1,before-points)
	world.village.health_delta += int(world.player.health)-before


## Both input pace and the displacement of THIS physics move must agree.
static func measured(before: Vector3, after: Vector3, delta: float, running: bool, grounded: bool, speed_limit: float) -> Vector4:
	var step := after-before
	var metres := Vector2(step.x,step.z).length()
	if not grounded or not step.is_finite() or delta <= 0 or metres > speed_limit*delta+0.01 or metres < 0.00001:
		return Vector4.ZERO
	if not running or metres <= 1.45*delta:
		return Vector4(metres,0,0,0)
	var slope := step.y/metres
	return Vector4(0,metres,metres if slope > .06 else 0.0, metres if slope < -.06 else 0.0)


## Hunger and thirst tuning from before local_weather had temperature_c: clear
## summer midday and night stay the reproducible conditions. Cold is chill().
static func climate_factors(world: Dictionary, weather: Dictionary = {}) -> Vector2:
	var clock: Dictionary = world.calendar.clock
	var hour := int(clock.second)/3600.0
	var season_month := int(Calendar.from_jdn(clock.jdn).month)
	if weather.is_empty():
		weather = Weather.for_state(world)
	var hot: bool = hour >= 11.0 and hour < 15.0 and season_month in [6,7,8] and weather.kind == "clear"
	return Vector2(1.3 if hour < 6.0 or hour >= 20.0 else 1.0,1.5 if hot else 1.0)


## Returns this step's idle recovery rate. CombatActions applies it only to
## seconds outside a technique, so combat and running spend the same reserve.
static func exert(world: Dictionary, seconds: float, travel: Vector4, sprint_m := 0.0) -> float:
	var s := state(world)
	var age := int(world.player.age)
	var pace := 3.8 if age < 18 else 4.6
	var sprint_share := clampf(sprint_m/(seconds*pace*1.25),0.0,1.0)
	var jog_share := clampf((travel.y-sprint_m)/(seconds*pace),0.0,1.0-sprint_share)
	var run_share := jog_share + sprint_share
	var walk_share := clampf(travel.x/(seconds*1.45),0.0,1.0-run_share)
	var old_rescues := int(s.rescues)
	var weather := Weather.for_state(world)
	var climate := climate_factors(world, weather)
	needs(world, seconds/REAL_SECONDS_PER_GAME_HOUR, climate.x*(1.0+0.5*jog_share+sprint_share), climate.y*(1.0+jog_share+2.0*sprint_share))
	if int(s.rescues) != old_rescues:
		return 0.0
	chill(world, seconds/REAL_SECONDS_PER_GAME_HOUR, weather, clampf(0.3*walk_share+0.7*jog_share+sprint_share,0.0,1.0))
	if int(s.rescues) != old_rescues:
		return 0.0
	var combat: Dictionary = world.village.unarmed
	var tier := level(s,age)
	var full_run_seconds := lerpf(60,360,(tier-1)/19.0)
	var old_stamina := minf(limit(s),combat.stamina)
	var grade := 1.0 if travel.y<=0.0 else 1.0+(0.5*travel.z-0.2*travel.w)/travel.y
	var sprint_seconds := lerpf(10,40,(tier-1)/19.0)
	var cost := seconds*grade*100.0*(jog_share/full_run_seconds+sprint_share/sprint_seconds)
	combat.stamina = maxf(0.0,old_stamina-cost)
	if cost > 0.0:
		var spent_below_half := maxf(0.0,minf(cost,old_stamina)-maxf(0.0,old_stamina-50.0))
		var low_share := clampf(spent_below_half/cost,0.0,1.0)
		var carrying: bool = "kindling_bundle" in world.village.get("childhood",{}).get("carried",[])
		s.trained_m = minf(1000000000.0, s.trained_m+low_share*(1.5*travel.y if carrying else travel.y+0.5*travel.z))
	if combat.stamina <= .00001:
		s.exhausted = true
	var recovery := (100.0/15.0)*(1.0+0.25*(tier-1)/19.0)
	if limit(s) < 100.0:
		recovery *= 0.5
	return recovery*(1.0-run_share-0.65*walk_share)


## "home": the family house with its lit hearth; "house": any other Valdora
## house (no wind, no rain, walls keep some warmth); "": outdoors.
static func shelter(world: Dictionary) -> String:
	if world.get("origin_id","") != "italia":
		return ""
	var p: Array = world.player.position
	if float(p[1]) < -1.0 or float(p[1]) > Layout.HOUSE_FLOOR + 3.5:
		return ""
	var at := Vector2(p[0],p[2])
	for home: Dictionary in Layout.HOMES:
		var walls := Layout.house_footprint(home,-0.3)
		if walls.has_point(at):
			return "home" if walls.has_point(Vector2(HOME.x,HOME.z)) else "house"
	return ""


static func fire_distance(world: Dictionary) -> float:
	var s: Dictionary = world.get("world_state",{}).get("survival",{})
	var at: Array = s.get("fire_at",[])
	if at.size() != 3 or float(s.get("fire_hours",0.0)) <= 0.0:
		return INF
	var p: Array = world.player.position
	if absf(float(p[1])-float(at[1])) > 2.5:
		return INF
	return Vector2(p[0],p[2]).distance_to(Vector2(at[0],at[2]))


## Air at the player's height, wind and wet clothes outdoors; walls or the
## family hearth indoors; a burning campfire within reach warms like a room.
static func felt_temperature(world: Dictionary, weather: Dictionary) -> float:
	var p: Array = world.player.position
	var air := Weather.at_height(float(weather.get("temperature_c",15.0)), maxf(0.0,float(p[1])))
	var wet := float(world.get("world_state",{}).get("survival",{}).get("wet",0.0))
	var room := shelter(world)
	var felt := air - 1.6*float(weather.get("wind",0.0)) - 6.0*wet
	if room == "home":
		felt = maxf(air + 8.0, 19.0)
	elif room == "house":
		felt = maxf(air + 8.0, 12.0) - 3.0*wet
	var fire := fire_distance(world)
	if fire <= FIRE_REACH_M:
		felt = maxf(felt, 28.0 - 4.0*fire)
	return felt


## effort 0..1: walking and running make their own heat.
static func chill(world: Dictionary, hours: float, weather: Dictionary, effort := 0.0) -> void:
	if hours <= 0.0 or not is_finite(hours):
		return
	var s := state(world)
	var falling := float(weather.get("rain",0.0))*(1.0-0.65*float(weather.get("snow",0.0)))
	var outdoors := shelter(world).is_empty()
	if outdoors and falling > 0.05:
		s.wet = minf(1.0, s.wet + hours*3.0*falling)
	else:
		var drying := 3.0 if fire_distance(world) <= FIRE_REACH_M else (0.6 if not outdoors else 0.2)
		s.wet = maxf(0.0, s.wet - hours*drying)
	if s.fire_hours > 0.0:
		s.fire_hours = maxf(0.0, s.fire_hours - hours*(1.0+2.0*falling))
		if s.fire_hours <= 0.0:
			s.fire_at = []
	var difference := felt_temperature(world, weather) + 5.0*clampf(effort,0.0,1.0) - COMFORT_C
	if difference >= 0.0:
		s.warmth = minf(100.0, s.warmth + hours*difference*WARM_GAIN_PER_C_HOUR)
		return
	var rate := -difference*CHILL_PER_C_HOUR
	var frozen_hours := maxf(0.0, hours - s.warmth/rate)
	s.warmth = maxf(0.0, s.warmth - hours*rate)
	if frozen_hours > 0.0:
		harm(world, frozen_hours*100.0/COLD_DAMAGE_HOURS)


static func settle(world: Dictionary) -> void:
	var s := state(world)
	world.village.unarmed.stamina = minf(world.village.unarmed.stamina,limit(s))
	if world.village.unarmed.stamina >= 30.0:
		s.exhausted = false


static func source(world: Dictionary) -> String:
	if world.get("origin_id","") != "italia":
		return ""
	var p: Array = world.player.position
	var pos := Vector2(p[0],p[2])
	if pos.distance_to(Morning.POINTS.well) <= Morning.WELL_RANGE and absf(p[1]-HOME.y) <= 2.0:
		return "Dorfbrunnen"
	if pos.distance_to(Land.woodland_watering_bank()) <= 1.4 and absf(p[1]-Land.WATER_SURFACE_Y)<=2.0:
		return "Westliches Bachufer"
	var d := (pos-Region.SPRING)/Region.SPRING_RADII
	if d.length() <= 1.03 and absf(p[1]-Region.WATER_LEVEL) <= 2.0:
		return "Weidenquelle"
	var bank := Region.Relief.shore(pos)
	if bank.y > 0 and absf(bank.x) <= 3.0 and absf(p[1] - bank.y) <= 2.0:
		return "Süßwasserufer"
	return ""


static func at_hearth(world: Dictionary) -> bool:
	if world.get("origin_id","") != "italia":
		return false
	var p: Array = world.player.position
	return Vector2(p[0],p[2]).distance_to(Morning.POINTS.home_table) <= 2.2 and absf(p[1]-HOME.y) <= 2.0


static func use(world: Dictionary, command: String, args: Dictionary = {}) -> Dictionary:
	if not available(world) or world.village.raid.active or world.encounter.active:
		return {"ok":false,"message":"Jetzt ist keine ruhige Versorgung möglich."}
	var combat: Dictionary = world.village.unarmed
	if combat.technique != "" or combat.guard_remaining > 0.000001 or combat.dodge_remaining > 0.000001:
		return {"ok":false,"message":"Warte, bis die Bewegung beendet ist."}
	var s := state(world)
	if command == "make_fire":
		return _make_fire(world, s, args.get("at"))
	if command == "drink_at_water":
		if source(world).is_empty() or s.water >= 99.999:
			return {"ok":false,"message":"Durst und eine erreichbare Wasserstelle sind erforderlich."}
		s.water = minf(100.0,s.water+35.0)
		return {"ok":true,"message":"Du trinkst an der Wasserstelle."}
	if not at_hearth(world) or s.food >= 99.999:
		return {"ok":false,"message":"Essen gibt es zu Hause am Familientisch, sobald du Hunger hast."}
	if int(world.resources.grain) >= 1:
		s.food = minf(100.0,s.food+25.0)
		s.meals += 1
		world.resources.grain -= 1
		return {"ok":true,"message":"Du isst eine Portion Getreidebrei."}
	# The village grain is gone: the household's own fare, never the village's.
	_refill_pantry(world, s)
	if int(s.pantry_left) < 1:
		return {"ok":false,"message":"Die drei Mahlzeiten aus dem Familienvorrat sind für heute gegessen. Morgen früh ist er wieder gefüllt; bis dahin helfen Hof und Markt."}
	s.pantry_left = int(s.pantry_left) - 1
	s.home_meals = int(s.home_meals) + 1
	s.food = minf(100.0,s.food+PANTRY_FOOD)
	return {"ok":true,"message":"Aus dem Familienvorrat: Hirsebrei, Brot, Ziegenkäse und eine Zwiebel."}


## Meals the family table can still serve today: village grain first, then
## the household pantry (refilled each calendar day).
static func home_meals_left(world: Dictionary) -> int:
	var s := state(world)
	if int(world.resources.grain) >= 1:
		return int(world.resources.grain)
	return PANTRY_MEALS if int(s.pantry_jdn) != _today(world) else int(s.pantry_left)


static func _refill_pantry(world: Dictionary, s: Dictionary) -> void:
	var today := _today(world)
	if int(s.pantry_jdn) != today:
		s.pantry_jdn = today
		s.pantry_left = PANTRY_MEALS


static func _today(world: Dictionary) -> int:
	return int(world.get("calendar",{}).get("clock",{}).get("jdn",-1))


static func nourish(world: Dictionary, id: String) -> bool:
	if not available(world) or not ITEMS.has(id):
		return false
	var s := state(world)
	var gain: Vector2 = ITEMS[id]
	var food := minf(100.0,s.food+gain.x)
	var water := minf(100.0,s.water+gain.y)
	var changed: bool = food > s.food or water > s.water
	s.food = food
	s.water = water
	return changed


## The world proposes the ground spot in front of the player; the ledger only
## accepts one close, outdoors, dry enough and paid with one piece of wood.
static func _make_fire(world: Dictionary, s: Dictionary, at: Variant) -> Dictionary:
	if world.get("origin_id","") != "italia" or not shelter(world).is_empty():
		return {"ok":false,"message":"Ein Lagerfeuer legst du im Freien an."}
	if not at is Array or at.size() != 3:
		return {"ok":false,"message":"Hier ist kein Platz für ein Feuer."}
	for x: Variant in at:
		if typeof(x) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(x)):
			return {"ok":false,"message":"Hier ist kein Platz für ein Feuer."}
	var p: Array = world.player.position
	if Vector2(at[0]-p[0],at[2]-p[2]).length() > FIRE_PLACE_M or absf(float(at[1])-float(p[1])) > 2.0:
		return {"ok":false,"message":"Hier ist kein Platz für ein Feuer."}
	if fire_distance(world) <= 2.0*FIRE_REACH_M:
		return {"ok":false,"message":"Dein Feuer brennt schon hier."}
	if float(Weather.for_state(world).get("rain",0.0)) > 0.8:
		return {"ok":false,"message":"Im Sturmregen fängt kein Feuer."}
	if int(world.resources.wood) < FIRE_WOOD:
		return {"ok":false,"message":"Für ein Lagerfeuer brauchst du ein Stück Holz aus dem Vorrat."}
	world.resources.wood = int(world.resources.wood) - FIRE_WOOD
	s.fires += 1
	s.fire_at = [float(at[0]),float(at[1]),float(at[2])]
	s.fire_hours = FIRE_HOURS
	return {"ok":true,"message":"Du entfachst ein Lagerfeuer. Bleib nah dran, bis dir warm ist."}
