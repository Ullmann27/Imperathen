extends RefCounted
## Fictional lives in the documented world of the late-Republican ludus.
## Visits use the campaign port waypoint, never a second player/save or combat.
const CONTACTS := {"rutilus":Vector2(1.25,-1.0),"malchio":Vector2(-3.4,-3.6),"ledgers":Vector2(3.4,-4.4)}
const REACH := 2.6
const ACTION_SITE := {"hear_rutilus":"rutilus","hear_malchio":"malchio","read_ledgers":"ledgers","attest_both":"ledgers","pledge_rutilus":"ledgers","receive_news":"rutilus"}
const DECISIONS := ["attest_both","pledge_rutilus"]
const LABELS := {"rutilus":"Mit Rutilus sprechen","malchio":"Mit Malchio sprechen","ledgers":"Zur Schreibtischlaube"}
const TITLES := {"rutilus":"Rutilus · freiwilliger Kämpfer","malchio":"Malchio · versklavter Kämpfer","ledgers":"Wachstafeln der Häuser Calavius und Vibius"}
const START := "Rutilus wartet am Hof. »Malchio und ich teilen seit dem Winter den Platz am Herd. Ich habe freiwillig unterschrieben, um die Schuld meiner Familie zu bezahlen. Er konnte nie wählen. Seit Vibius und Calavius um den Schulhof streiten, steht dieselbe Lieferung in beiden Büchern. Ich kenne meine Schuld. Diese hier ist nicht meine.«"
const WITNESS := "Malchio spricht leise. »Rutilus hat mir seine Hälfte vom Brot gegeben, als der Verwalter meine Ration strich. Ich will meinen Freund nicht verlieren. Aber wenn du nur für ihn aussagst, glauben sie wieder, dass ich nichts zu sagen habe. Sieh die Zeichen auf den Tafeln an.«"
const LEDGERS := "Eine Lieferung Gerste, dasselbe Siegel des Fuhrmanns, zwei verschiedene Einträge. Das Haus Calavius will Rutilus weiter im Hof behalten. Das Haus Vibius will den Verlust über den Vertrag oder über Malchios Arbeit hereinholen. Du kannst beide Einträge bezeugen oder nur Rutilus’ ursprüngliche Abmachung bestätigen. Keine Aussage allein entlässt Malchio aus der Sklaverei."
const NEXT := {
	"attest_both": "Rutilus lässt Platz auf der Bank. »Beide Tafeln sind jetzt im Buch. Die doppelte Schuld ist gestrichen. Aber Vibius hat Malchio fortschaffen lassen, ehe er noch einmal gehört werden konnte. Er bat mich, die Bank nicht wegzuräumen.« Malchios Platz im Hof bleibt leer.",
	"pledge_rutilus": "Rutilus wartet am Hof. »Calavius hält sich an meine erste Abmachung. Für Malchio ändert sich nichts. Seit unser Name allein auf der Tafel steht, schläft er in der Kammer des anderen Hauses. Wenn ich ihn rufe, wendet er sich ab.« Malchio ist noch hier, spricht aber nicht mehr für Rutilus.",
}

static func view(world: Dictionary) -> Dictionary:
	return world.get("world_state",{}).get("capua_ludus",{})

static func _in_capua(world: Dictionary) -> bool:
	return world.get("origin_id", "") == "italia" and not world.get("progress",{}).get("career_terminal",false) \
		and str(world.get("world_state",{}).get("port_journeys",{}).get("city", "")) == "capua"

static func _near(world: Dictionary, id: String) -> bool:
	if not _in_capua(world) or not CONTACTS.has(id):
		return false
	var spot: Variant = world.world_state.port_journeys.get("spot",[])
	if not spot is Array or spot.size() != 2 or typeof(spot[0]) not in [TYPE_INT,TYPE_FLOAT] or typeof(spot[1]) not in [TYPE_INT,TYPE_FLOAT]:
		return false
	var at := Vector2(spot[0],spot[1])
	return at.is_finite() and at.distance_to(CONTACTS[id]) <= REACH

static func _option(action: String, label: String) -> Dictionary:
	return {"id":action,"label":label,"enabled":true}

static func site_action(world: Dictionary, id: String) -> Dictionary:
	if not CONTACTS.has(id):
		return {}
	var record := view(world)
	var stage := str(record.get("stage","arrival"))
	var options: Array[Dictionary] = []
	var text := ""
	match id:
		"rutilus":
			match stage:
				"arrival":
					text = START
					options.append(_option("hear_rutilus","Auch Malchio anhören"))
				"rutilus": text = "»Frag Malchio am westlichen Rand des Hofes. Er kennt beide Siegel.«"
				"malchio", "ledger": text = "»Die beiden Tafeln liegen unter der östlichen Laube. Lies sie selbst, ehe du gehst.«"
				"decision":
					if bool(record.get("departed",false)):
						text = str(NEXT[record.choice])
						if not bool(record.get("resolved",false)):
							options.append(_option("receive_news","Die Nachricht ins Reisebuch nehmen"))
					else:
						text = "»Jetzt wissen die beiden Häuser von der Aussage. Wenn du wiederkommst, werde ich dir erzählen, was sie daraus gemacht haben.«"
		"malchio":
			match str(record.get("malchio_status","present")):
				"transferred": text = "Die Bank ist leer. Ein gefaltetes Tuch liegt an der Stelle, an der Malchio gestern saß. Rutilus weiß, was geschehen ist."
				"estranged": text = "Malchio antwortet, ohne zur Bank zu sehen. »Ich habe gehört, wessen Name das Buch trägt. Geh zu Rutilus, wenn du mehr hören willst.«"
				_:
					if stage == "arrival":
						text = "Malchio hält Abstand. Rutilus wollte zuerst selbst erklären, warum er den Fuhrmann gesucht hat."
					else:
						text = WITNESS
						if stage == "rutilus":
							options.append(_option("hear_malchio","Seine Aussage anhören und am Tisch nachsehen"))
		"ledgers":
			if stage in ["arrival","rutilus"]:
				text = "Zwei Tafeln, von verschiedenen Händen geschrieben. Sprich zuerst mit Rutilus und Malchio."
			elif stage == "malchio":
				text = LEDGERS
				options.append(_option("read_ledgers","Beide Einträge vergleichen"))
			elif stage == "ledger":
				text = LEDGERS
				options.append(_option("attest_both","Beide Tafeln öffentlich bezeugen"))
				options.append(_option("pledge_rutilus","Nur Rutilus’ ursprüngliche Abmachung bezeugen"))
			else:
				text = "Die doppelte Buchung ist als Widerspruch vermerkt." if record.choice == "attest_both" else "Nur Rutilus’ ursprüngliche Abmachung ist bestätigt. Die zweite Forderung steht noch im Buch."
	return {"label":LABELS[id],"enabled":_near(world,id),"title":TITLES[id],"text":text,"choices":options}

static func apply(world: Dictionary, action: String) -> Dictionary:
	if not ACTION_SITE.has(action):
		return _result(false,"Dieser Auftrag gehört nicht zur Schule in Capua.")
	var offer := site_action(world,ACTION_SITE[action])
	if not offer.get("enabled",false):
		return _result(false,"Die Szene ist nur am erreichbaren Ort in Capua verfügbar.")
	var allowed := false
	for option: Dictionary in offer.choices:
		if option.id == action and option.enabled:
			allowed = true
			break
	if not allowed:
		return _result(false,"Diese Entscheidung ist noch nicht möglich oder schon eingetragen.")
	var record := view(world)
	match action:
		"hear_rutilus":
			world.world_state.capua_ludus = {"version":1,"stage":"rutilus","choice":"","departed":false,"resolved":false,"malchio_status":"present"}
			return _result(true,"Du kennst Rutilus’ Abmachung. Geh zu Malchio am westlichen Hofrand.")
		"hear_malchio":
			record.stage = "malchio"
			return _result(true,"Malchio hat seine eigene Aussage gegeben. Die Tafeln liegen unter der östlichen Laube.")
		"read_ledgers":
			record.stage = "ledger"
			return _result(true,"Du hast die Einträge verglichen. Sprich an der Laube deine Entscheidung aus.")
		"attest_both", "pledge_rutilus":
			record.stage = "decision"
			record.choice = action
			return _result(true,"Ein Zeuge hat beide Tafeln ins Buch genommen." if action == "attest_both" else "Ein Zeuge hat nur Rutilus’ erste Abmachung ins Buch genommen.")
		"receive_news":
			record.resolved = true
			return _result(true,str(NEXT[record.choice]))
	return _result(false,"Unbekannte Handlung.")

## Called only by the actual successful journey return in the candidate.
static func note_departure(world: Dictionary) -> void:
	var record := view(world)
	if record.get("stage","") != "decision" or bool(record.get("departed",false)):
		return
	record.departed = true
	record.malchio_status = "transferred" if record.choice == "attest_both" else "estranged"

static func valid(world: Dictionary, value: Variant) -> bool:
	if world.get("origin_id","") != "italia" or not value is Dictionary or value.size() != 6:
		return false
	if value.get("version") != 1 or value.get("stage") not in ["rutilus","malchio","ledger","decision"] or not value.get("departed") is bool or not value.get("resolved") is bool:
		return false
	if value.stage != "decision":
		return value.get("choice") == "" and not value.departed and not value.resolved and value.get("malchio_status") == "present"
	if value.get("choice") not in DECISIONS or value.resolved and not value.departed:
		return false
	var expected := "present"
	if value.departed:
		expected = "transferred" if value.choice == "attest_both" else "estranged"
	return value.get("malchio_status") == expected

static func _result(ok: bool, message: String) -> Dictionary:
	return {"ok":ok,"message":message}
