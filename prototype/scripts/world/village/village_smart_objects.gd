extends RefCounted
## Authored smart objects of the Valdora village: where a resident's saved
## daily intention becomes a visible action (drawing water, working at a
## bench, calling out at a market stall). Pure data and pure functions.
## Never grants goods, water, money, quest progress or relationships; the
## domain (NpcBehavior / VillageEconomy / I-01 water booking) stays authoritative.

const Workplaces := preload("res://scripts/world/village/authored_workplace_catalog.gd")
const WELL := Vector2(-7.0, 6.0)
## Ring radius .49 m (village_well.glb at FOOTPRINT .53) plus a .29 m citizen
## capsule and clearance. The player's operator stations lie on the east side
## (i01_props WELL_OPERATOR +x); residents only use the west half.
const WELL_STATIONS := [Vector2(-7.95, 6.0), Vector2(-7.67, 6.67), Vector2(-7.67, 5.33)]
## A resident yields the whole well while the player is this close to it, so
## the I-01 approach arc around the ring can never be blocked by a body.
const WELL_PLAYER_CLEARANCE := 4.0
const WELL_DRAW_SECONDS := 4.2
const WELL_ARRIVAL := .22
## Households close to the well fetch water during their saved afternoon
## errand window instead of walking to the end of their personal route.
const WATER_CARRIERS := {"flavia":0, "gaia":1}
## A body that cannot reach its station in this time keeps its ordinary errand.
const WELL_APPROACH_TIMEOUT := 30.0
## LocalNavigation plans at most 6 m; long approaches advance in short legs.
const APPROACH_LEG := 4.5

## Existing authored work spots and the object each worker faces
## (frontier_dressing.gd: pottery, scribe desk, cloth market, wagon).
const WORKBENCHES := {
	"gaius":{"object":"pottery", "face":Vector2(-14.0, -24.0), "range":1.6},
	"cassian":{"object":"scribe_desk", "face":Vector2(15.7, -23.3), "range":2.2},
	# Original GLB anchors fabrica01_anvil_Interaction_Target / TAB_Counter_top.
	"nerva":{"object":"anvil", "face":Vector2(Workplaces.FABRICA_ORIGIN.x - 1.95, Workplaces.FABRICA_ORIGIN.z + 0.30), "range":0.26},
	"octavia":{"object":"taberna_counter", "face":Vector2(Workplaces.TABERNA_ORIGIN.x - 4.05, Workplaces.TABERNA_ORIGIN.z + 0.31), "range":0.26},
	"terentia":{"object":"pottery", "face":Vector2(-13.45, -24.0), "range":1.0},
	"licinia":{"object":"weaving_household", "face":Vector2(-5.0, 24.0), "range":1.0},
}
const MARKETS := {
	"sabina":{"object":"cloth_market", "face":Vector2(34.0, 18.0), "call":"call.textiles", "range":1.6},
	"titus":{"object":"wagon", "face":Vector2(7.4, 24.0), "call":"call.general", "range":4.8},
}
const MARKET_CALL_SECONDS := 14.0
## These traders use the original safe corridors. Only the time of each
## occupation-specific trip and its presentation label are authored here.
const TRADE_ERRANDS := {
	"gaius": {"hours": Vector2(9.0, 10.0), "label": "Geht vom Töpferhof zur nördlichen Quergasse"},
	"sabina": {"hours": Vector2(14.0, 15.0), "label": "Geht vom Tuchstand zu Tullia am Ostweg"},
	"terentia": {"hours": Vector2(10.0, 11.0), "label": "Bringt Töpferware vom Hof an den nördlichen Weg"},
	"licinia": {"hours": Vector2(15.0, 16.0), "label": "Bringt Gewebe aus Minas Haushalt an die Südstraße"},
}


static func water_station(id: String) -> Vector2:
	if not WATER_CARRIERS.has(id):
		return Vector2.INF
	return WELL_STATIONS[int(WATER_CARRIERS[id]) % WELL_STATIONS.size()]


## Next short leg towards the station (y kept from `at`).
static func approach_target(id: String, at: Vector3) -> Vector3:
	var station := water_station(id)
	if station == Vector2.INF or not at.is_finite():
		return Vector3.INF
	var leg := (station - Vector2(at.x, at.z)).limit_length(APPROACH_LEG)
	return Vector3(at.x + leg.x, at.y, at.z + leg.y)


static func well_free_for_residents(player: Vector3) -> bool:
	if not player.is_finite():
		return true
	return Vector2(player.x, player.z).distance_to(WELL) > WELL_PLAYER_CLEARANCE


## Runtime-only water errand stage: "" (not a carrier / not on errand),
## "approach", "draw", "carry". `stage` is the previous runtime record.
static func water_stage(id: String, activity: String, at: Vector3, player: Vector3, stage: Dictionary, elapsed: float) -> Dictionary:
	if not WATER_CARRIERS.has(id) or activity != "errand":
		return {}
	var current := str(stage.get("stage", "approach"))
	var clock := float(stage.get("clock", 0.0))
	if current == "carry":
		return {"stage":"carry", "clock":0.0}
	if not well_free_for_residents(player):
		# Step back to the personal route; resume the errand afterwards.
		return {"stage":"yield", "clock":clock}
	var station := water_station(id)
	var here := Vector2(at.x, at.z)
	if current == "skip":
		return {"stage":"skip", "clock":0.0}
	if current in ["approach", "yield"]:
		if here.distance_to(station) <= WELL_ARRIVAL:
			return {"stage":"draw", "clock":0.0, "burst":true}
		clock = clock + maxf(elapsed, 0.0) if current == "approach" else 0.0
		if clock >= WELL_APPROACH_TIMEOUT:
			return {"stage":"skip", "clock":0.0}
		return {"stage":"approach", "clock":clock}
	if current == "draw":
		clock += maxf(elapsed, 0.0)
		if clock >= WELL_DRAW_SECONDS:
			return {"stage":"carry", "clock":0.0, "burst":true}
		return {"stage":"draw", "clock":clock}
	return {"stage":"approach", "clock":0.0}


static func prop_for(activity: String, water: Dictionary) -> String:
	if str(water.get("stage", "")) == "carry":
		return "water"
	return "basket" if activity == "errand" else "cup" if activity == "meal" else ""


## Point a standing worker or vendor faces while busy; Vector2.INF if none.
static func work_focus(id: String, activity: String, at: Vector3, home: Vector3) -> Vector2:
	if activity != "work":
		return Vector2.INF
	var spec: Dictionary = WORKBENCHES.get(id, MARKETS.get(id, {}))
	if spec.is_empty():
		return Vector2.INF
	if Vector2(at.x, at.z).distance_to(Vector2(home.x, home.z)) > float(spec.range):
		return Vector2.INF
	return spec.face


## Weather protection belongs to a specific authored place, not to an
## occupation or all citizens. No shelter is assumed in a stripped build.
static func has_covered_workplace(id: String) -> bool:
	if id not in ["nerva", "octavia"]:
		return false
	var site := Workplaces.resident_site(id)
	return ResourceLoader.exists(Workplaces.scene_path(site)) and ResourceLoader.exists(Workplaces.collision_path(site))


static func errand_hours(id: String) -> Vector2:
	return TRADE_ERRANDS.get(id, {}).get("hours", Vector2.INF)


static func errand_label(id: String) -> String:
	return TRADE_ERRANDS.get(id, {}).get("label", "")


static func market_call(id: String) -> String:
	return str(MARKETS.get(id, {}).get("call", ""))
