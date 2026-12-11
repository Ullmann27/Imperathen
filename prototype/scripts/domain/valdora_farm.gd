extends RefCounted
## The family's allotment is not village grain, trade stock or a story parcel.
## All conversion is on the checked WorldModel candidate, once per command.
const Survival := preload("res://scripts/domain/player_survival.gd")
const Combat := preload("res://scripts/domain/combat_actions.gd")
const Clock := preload("res://scripts/domain/world_clock.gd")
const COMMAND_FIELDS := {"farm_work":["station","verb"], "farm_eat":[]}
const PLOTS := ["plot_west", "plot_east"]
const INVENTORY := ["seed", "sheaves", "unwinnowed", "kernels", "flour", "dough", "bread"]
const SEED_CAP := 4
const BAG_CAP := 12
const GERMINATE := 16
const RIPE := 46
const BAKE_SECONDS := 12
const REACH := 1.18
const STATIONS := {
	"plot_west":{"at":Vector2(7.7,-14.1), "name":"Weizenbeet West", "verbs":["prepare","sow","weed","harvest"]},
	"plot_east":{"at":Vector2(12.5,-14.1), "name":"Weizenbeet Ost", "verbs":["prepare","sow","weed","harvest"]},
	"thresh":{"at":Vector2(12.5,-11.3), "name":"Tenne", "verbs":["thresh"]},
	"winnow":{"at":Vector2(15.6,-11.3), "name":"Worfelkorb und Sieb", "verbs":["winnow"]},
	"mill":{"at":Vector2(15.6,-7.7), "name":"Handdrehmühle", "verbs":["grind"]},
	"oven":{"at":Vector2(12.2,-7.7), "name":"Backstelle · Tonhaube", "verbs":["knead","fire","collect"]},
}
const LABELS := {"prepare":"Boden lockern", "sow":"Weizen säen · 1 Saatgut", "weed":"Beet jäten", "harvest":"Ähren ernten", "thresh":"Ähren ausdreschen", "winnow":"Worfeln und sieben", "grind":"Körner mahlen", "knead":"Mehl und Wasser kneten", "fire":"Unter der Tonhaube backen", "collect":"Frisches Brot mitnehmen"}

static func available(world: Dictionary) -> bool:
	return world.get("origin_id", "") == "italia" and Survival.available(world)

static func _plot() -> Dictionary:
	return {"state":"fallow", "sown":0, "weeded":false}

static func _fresh() -> Dictionary:
	return {"version":1,"plots":{"plot_west":_plot(),"plot_east":_plot()},"seed":2,"sheaves":0,"unwinnowed":0,"kernels":0,"flour":0,"dough":0,"bread":0,"oven":0,"loaded":0}

## Active playing time matures crops without a second calendar. Booked
## calendar travel or sleep counts too. Pausing, loading and closing do not.
## Free play on the world clock (world_state.roaming_seconds, ba67a750) is the
## same active playing time that world_seconds already counts: count it once.
static func _now(world: Dictionary) -> int:
	var roaming := floori(float(world.get("world_state", {}).get("roaming_seconds", 0.0)))
	return Clock.total_seconds(world) - roaming + floori(float(world.get("world_seconds", 0.0)))

static func view(world: Dictionary) -> Dictionary:
	return world.get("world_state", {}).get("farm", {})

static func bread(world: Dictionary) -> int:
	return int(view(world).get("bread", 0))

static func describe(world: Dictionary) -> String:
	var farm := view(world)
	if farm.is_empty():
		return "Beim ersten Lockern erhältst du zwei Reserven Saatgut für die beiden Weizenbeete."
	return "Saatgut %d · Ähren %d · Ungesichtet %d · Körner %d · Mehl %d · Teig %d · Brot %d" % [farm.seed,farm.sheaves,farm.unwinnowed,farm.kernels,farm.flour,farm.dough,farm.bread]

static func nearest(world: Dictionary, position: Vector3) -> String:
	if not available(world) or not position.is_finite() or position.y < -0.5 or position.y > 2.45:
		return ""
	var best := ""
	var limit := REACH
	for id: String in STATIONS:
		var distance := Vector2(position.x,position.z).distance_to(STATIONS[id].at)
		if distance <= limit:
			limit = distance
			best = id
	return best

static func stage(world: Dictionary, id: String) -> String:
	var plot: Dictionary = view(world).get("plots", {}).get(id, {})
	var current := str(plot.get("state", "fallow"))
	if current != "seeded":
		return current
	var elapsed := _now(world) - int(plot.sown)
	if elapsed >= RIPE:
		return "ripe"
	if elapsed >= GERMINATE:
		return "tended" if plot.weeded else "sprouted"
	return "seeded"

static func offer(world: Dictionary, id: String) -> Dictionary:
	if not STATIONS.has(id):
		return {}
	var name := String(STATIONS[id].name)
	var farm := view(world)
	var verb := ""
	var note := ""
	if id in PLOTS:
		match stage(world,id):
			"fallow": verb = "prepare"
			"prepared":
				if int(farm.get("seed", 0)) > 0:
					verb = "sow"
				else:
					note = "Kein Saatgut. Reinige eine Ernte am Sieb."
			"seeded": note = "Keimt noch. Komm nach etwas Spielzeit wieder."
			"sprouted": verb = "weed"
			"tended": note = "Der Weizen reift. Kehre zur Ernte zurück."
			"ripe": verb = "harvest"
	else:
		match id:
			"thresh":
				verb = "thresh" if int(farm.get("sheaves",0)) > 0 else ""
				note = "Du brauchst geerntete Ähren."
			"winnow":
				verb = "winnow" if int(farm.get("unwinnowed",0)) >= 2 else ""
				note = "Dresche die Ähren erst auf der Tenne."
			"mill":
				verb = "grind" if int(farm.get("kernels",0)) > 0 else ""
				note = "Worfle und siebe das Korn zuerst."
			"oven":
				if int(farm.get("loaded",0)) > 0:
					if _now(world) >= int(farm.oven) + BAKE_SECONDS:
						verb = "collect"
					else:
						note = "Das Brot bäckt noch unter der Tonhaube."
				elif int(farm.get("dough",0)) > 0:
					verb = "fire"
				elif int(farm.get("flour",0)) > 0:
					verb = "knead"
				else:
					note = "Mahle sauberes Korn zu Mehl. Wasser und Glut stehen am Backplatz bereit."
	return {"station":id,"verb":verb,"title":name,"hint":name + " · " + str(LABELS.get(verb,note)),"note":note}

static func valid(world: Dictionary, value: Variant) -> bool:
	if not value is Dictionary or value.size() != 11 or not _int(value.get("version"), 1, 1):
		return false
	var now := _now(world)
	if not _int(value.get("oven"), 0, now) or not _int(value.get("loaded"), 0, 2) or (int(value.oven) == 0) != (int(value.loaded) == 0):
		return false
	for id: String in INVENTORY:
		if not _int(value.get(id), 0, SEED_CAP if id == "seed" else BAG_CAP):
			return false
	var plots: Variant = value.get("plots")
	if not plots is Dictionary or plots.size() != PLOTS.size():
		return false
	for id: String in PLOTS:
		var plot: Variant = plots.get(id)
		if not plot is Dictionary or plot.size() != 3 or plot.get("state") not in ["fallow","prepared","seeded"] or not plot.get("weeded") is bool or not _int(plot.get("sown"),0,now):
			return false
		if (int(plot.sown) == 0) == (plot.state == "seeded") or plot.weeded and plot.state != "seeded":
			return false
	return world.get("origin_id", "") == "italia"

static func normalize(value: Dictionary) -> void:
	for key: String in INVENTORY + ["version","oven","loaded"]:
		value[key] = int(value[key])
	for id: String in PLOTS:
		value.plots[id].sown = int(value.plots[id].sown)

static func _int(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and float(value) == floorf(float(value)) and int(value) >= low and int(value) <= high

static func validate_arguments(command: String, args: Dictionary) -> String:
	if command == "farm_eat":
		return "" if args.is_empty() else "Brotessen benötigt keine Warenkennung."
	if not args.get("station") is String or not STATIONS.has(args.station) or not args.get("verb") is String or args.verb not in STATIONS[args.station].verbs:
		return "Diese Arbeit gehört nicht an diese Station."
	return ""

static func apply(world: Dictionary, command: String, args: Dictionary) -> Dictionary:
	if not available(world) or world.village.raid.status in ["warning","active"] or world.village.raid.active or world.encounter.active or Combat.busy(world):
		return _result(false,"Feldarbeit und Brotversorgung sind erst nach den ersten Dorfaufgaben und in ruhiger Lage verfügbar.")
	var farm := view(world)
	if command == "farm_eat":
		if bread(world) <= 0 or not Survival.nourish(world,"bread"):
			return _result(false,"Du brauchst Hunger und ein Brot aus deinem Vorrat.")
		farm.bread = int(farm.bread)-1
		return _result(true,"Du isst ein Stück von deinem selbst gebackenen Brot.")
	var p: Array = world.player.position
	var id := str(args.station)
	if nearest(world,Vector3(p[0],p[1],p[2])) != id:
		return _result(false,"Geh direkt an die beschriftete Arbeitsstelle.")
	var verb := str(args.verb)
	var job := offer(world,id)
	if job.verb != verb:
		return _result(false,job.note if not str(job.note).is_empty() else "Dieser Schritt ist jetzt noch nicht an der Reihe.")
	if farm.is_empty():
		farm = _fresh()
		world.world_state.farm = farm
	var amount := 0
	match verb:
		"prepare":
			farm.plots[id].state = "prepared"
			return _result(true,"Der Boden ist locker. Säe nun ein Maß Weizen. " + describe(world))
		"sow":
			farm.seed -= 1
			farm.plots[id] = {"state":"seeded","sown":_now(world),"weeded":false}
			return _result(true,"Die Saat ist im Boden. Jäte, sobald die Halme auflaufen.")
		"weed":
			farm.plots[id].weeded = true
			return _result(true,"Das Unkraut ist entfernt. Dieses Beet bringt mehr Ähren.")
		"harvest":
			amount = 2 if farm.plots[id].weeded else 1
			if int(farm.sheaves) + amount > BAG_CAP:
				return _full()
			farm.sheaves += amount
			farm.plots[id] = _plot()
			return _result(true,"Geerntet: %d Maß Ähren. Bring sie zur Tenne neben den Beeten." % amount)
		"thresh":
			amount = mini(2,int(farm.sheaves))
			if int(farm.unwinnowed) + amount + 1 > BAG_CAP:
				return _full()
			farm.sheaves -= amount
			farm.unwinnowed += amount + 1
			return _result(true,"Die Körner sind gelöst. Jetzt an Worfelkorb und Sieb die Spreu trennen.")
		"winnow":
			amount = mini(3,int(farm.unwinnowed))
			var reserve := 1 if int(farm.seed) < SEED_CAP else 0
			if int(farm.kernels) + amount - reserve > BAG_CAP:
				return _full()
			farm.unwinnowed -= amount
			farm.seed += reserve
			farm.kernels += amount - reserve
			return _result(true,"Der Wind trägt die Spreu fort. Das Sieb hält grobe Reste zurück. %s Zur Handdrehmühle." % ("Ein Maß bleibt Saatgut." if reserve == 1 else "Der Saatvorrat ist voll."))
		"grind":
			amount = mini(2,int(farm.kernels))
			if int(farm.flour) + amount > BAG_CAP:
				return _full()
			farm.kernels -= amount
			farm.flour += amount
			return _result(true,"Saubere Körner sind jetzt Mehl. Knete es an der Backstelle mit Wasser.")
		"knead":
			amount = mini(2,int(farm.flour))
			if int(farm.dough) + amount > BAG_CAP:
				return _full()
			farm.flour -= amount
			farm.dough += amount
			return _result(true,"Der Teig ist geknetet. Lege ihn unter die heiße Tonhaube.")
		"fire":
			amount = mini(2,int(farm.dough))
			farm.dough -= amount
			farm.loaded = amount
			farm.oven = _now(world)
			return _result(true,"Die Glut bäckt das Brot unter der Tonhaube. Warte kurz.")
		"collect":
			if int(farm.bread) + int(farm.loaded) > BAG_CAP:
				return _full()
			farm.bread += farm.loaded
			farm.loaded = 0
			farm.oven = 0
			return _result(true,"Das Brot liegt im Vorrat. Öffne Pause → Versorgung, um es zu essen.")
	return _result(false,"Diese Arbeit ist hier nicht möglich.")

static func _full() -> Dictionary:
	return _result(false,"Dieser Vorrat ist voll. Verarbeite zuerst einen Teil oder iss etwas Brot.")

static func _result(ok: bool, message: String) -> Dictionary:
	return {"ok":ok,"message":message}
