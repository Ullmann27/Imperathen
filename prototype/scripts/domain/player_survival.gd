extends RefCounted
## Active simulation seconds and booked calendar passages have different units.
## Distances come only from the player capsule after a completed grounded move.
const Morning := preload("res://scripts/story/i01_three_cups.gd")
const Calendar := preload("res://scripts/domain/world_calendar.gd")
const Weather := preload("res://scripts/domain/local_weather.gd")
const Region := preload("res://scripts/world/world_stream_plan.gd")
const Land := preload("res://scripts/world/village/valdora_land.gd")
const ITEMS := {"bread":Vector2(25,0), "cheese":Vector2(20,0), "olives":Vector2(10,0),
	"dried_figs":Vector2(10,0), "stew":Vector2(25,8), "water":Vector2(0,35)}
const REAL_SECONDS_PER_GAME_HOUR := 150.0
const WATER_HOURS := 10.0
const FOOD_HOURS := 30.0
const WATER_DAMAGE_HOURS := 3.0
const FOOD_DAMAGE_HOURS := 12.0
const HOME := Vector3(-12.05, 1.35, 10.55)
const RECOVERY_HOURS := 2

static func available(world: Dictionary) -> bool:
	var village: Dictionary = world.get("village", {})
	if not village.get("enabled",false) or not village.has("unarmed") or world.get("progress",{}).get("career_terminal",false):
		return false
	if not village.has("childhood"):
		return true
	var child: Dictionary = village.childhood
	return child.get("screenplay",{}).get("i03s","") in ["complete","legacy"] and "deliver_food" in child.get("completed",[])


static func fresh() -> Dictionary:
	return {"food":100.0,"water":100.0,"damage_fraction":0.0,"trained_m":0.0,"exhausted":false,"meals":0,"rescues":0}


static func state(world: Dictionary) -> Dictionary:
	if not world.world_state.has("survival"):
		world.world_state.survival = fresh()
	return world.world_state.survival


static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() != fresh().size() or not value.get("exhausted") is bool:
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
	return 100.0 * 2.0/3.0 if minf(s.food,s.water) < 25.0 else 100.0


static func can_run(world: Dictionary) -> bool:
	var s: Dictionary = world.get("world_state",{}).get("survival",{})
	return s.is_empty() or (not s.exhausted and minf(s.water,s.food)>=10.0)


static func needs(world: Dictionary, hours: float, food_factor: float, water_factor: float) -> void:
	var s := state(world)
	var wet_rate := 100.0 / WATER_HOURS * water_factor
	var food_rate := 100.0 / FOOD_HOURS * food_factor
	var dry_hours := maxf(0.0, hours - s.water / wet_rate)
	var hungry_hours := maxf(0.0, hours - s.food / food_rate)
	s.water = maxf(0.0, s.water - hours*wet_rate)
	s.food = maxf(0.0, s.food - hours*food_rate)
	var damage := float(s.damage_fraction) + dry_hours*100.0/WATER_DAMAGE_HOURS + hungry_hours*100.0/FOOD_DAMAGE_HOURS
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


## The existing weather model has no temperature measurement. Clear summer
## midday and night are the reproducible local conditions used by this tuning.
static func climate_factors(world: Dictionary) -> Vector2:
	var clock: Dictionary = world.calendar.clock
	var hour := int(clock.second)/3600.0
	var season_month := int(Calendar.from_jdn(clock.jdn).month)
	var hot: bool = hour >= 11.0 and hour < 15.0 and season_month in [6,7,8] and Weather.for_state(world).kind == "clear"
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
	var climate := climate_factors(world)
	needs(world, seconds/REAL_SECONDS_PER_GAME_HOUR, climate.x*(1.0+0.5*jog_share+sprint_share), climate.y*(1.0+jog_share+2.0*sprint_share))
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


static func use(world: Dictionary, command: String) -> Dictionary:
	if not available(world) or world.village.raid.active or world.encounter.active:
		return {"ok":false,"message":"Jetzt ist keine ruhige Versorgung möglich."}
	var combat: Dictionary = world.village.unarmed
	if combat.technique != "" or combat.guard_remaining > 0.000001 or combat.dodge_remaining > 0.000001:
		return {"ok":false,"message":"Warte, bis die Bewegung beendet ist."}
	var s := state(world)
	if command == "drink_at_water":
		if source(world).is_empty() or s.water >= 99.999:
			return {"ok":false,"message":"Durst und eine erreichbare Wasserstelle sind erforderlich."}
		s.water = minf(100.0,s.water+35.0)
		return {"ok":true,"message":"Du trinkst an der Wasserstelle."}
	if not at_hearth(world) or s.food >= 99.999 or int(world.resources.grain)<1:
		return {"ok":false,"message":"Für den Brei brauchst du Hunger, Getreide und den Familientisch."}
	s.food = minf(100.0,s.food+25.0)
	s.meals += 1
	world.resources.grain -= 1
	return {"ok":true,"message":"Du isst eine Portion Getreidebrei."}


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
