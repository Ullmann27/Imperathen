extends RefCounted
## Fictional households on late Republican trade routes. A trip parks the campaign
## capsule at Weidenhof. District coordinates never replace the village save.
const Calendar := preload("res://scripts/domain/world_calendar.gd")
const Party := preload("res://scripts/domain/travel_party.gd")
const COUNTER := Vector2(241,119)
const SPAWN := Vector2(0,4)
const SPEAKER := Vector2(1.25,-1)
const COMMANDS := {"port_depart":["city"],"port_answer":["choice"],"port_return":[]}
const CITIES := {
	"capua": {
		"name": "Capua", "quarter": "Hof der Gladiatorenschule", "actor": "rutilus", "speaker": "Rutilus",
		"role": "Freiwilliger in der Schule", "route": "Mit dem Kornwagen nach Capua",
		"opening": "Rutilus stellt seine Trinkschale auf den Brunnenrand. »Malchio und ich teilen das Brot. In den Büchern der Häuser stehen wir auf verschiedenen Seiten. Gehst du nach Valdora zurück? Dann nimm etwas für seine Schwester mit.«",
		"choices": {
			"letter": {"label": "Seinen Brief persönlich überbringen", "reply": "»Lies ihn ihr vor, falls sie darum bittet.« Rutilus nennt dir ihren Namen und die Gasse am Brunnen.", "record": "Rutilus vertraut dir einen Brief für Malchios Schwester in Valdora an."},
			"word": {"label": "Eine mündliche Nachricht mitnehmen", "reply": "»Sag ihr, wir essen noch zusammen. Mehr muss sie heute nicht wissen.« Malchio sieht kurz vom Hof herüber.", "record": "Am Hof in Capua hast du eine Nachricht für Malchios Schwester erhalten."}
		}
	},
	"aquileia":{
		"name":"Aquileia", "quarter":"Die Speicher am Fluss", "actor":"terentia", "speaker":"Terentia Prima",
		"role":"Lagerverwalterin", "route":"Mit dem Fuhrwerk nach Aquileia",
		"opening":"Terentia hält zwei Wachstafeln nebeneinander. »Cassia in Valdora hat zwölf Säcke bezahlt. Auf meiner Abschrift stehen zehn. Der Fuhrmann soll für den Rest haften. Er kann seinen Namen lesen, die Zahlen aber kaum. Was schreibe ich ins Buch?«",
		"choices":{
			"weigh":{"label":"Eine öffentliche Nachwägung verlangen","reply":"»Dann öffnen wir den Speicher in Gegenwart der Träger. Schick Cassia das Gewicht beider Ladungen.« Terentia setzt ihr Zeichen neben deinen Namen.","record":"Terentia lässt Cassias Getreide vor Zeugen wägen. Die Träger bürgen für die Waage."},
			"witness":{"label":"Den Fuhrmann als Zeugen eintragen","reply":"»Er soll seine Fracht selbst bezeugen. Meine Abschrift geht mit dir an Decimus.« Sie reicht dir die Nachricht zum Vorlesen.","record":"Der Fuhrmann aus Valdora hat ein eigenes Zeugnis. Decimus erhält Terentias Abschrift."}
		}
	},
	"ostia":{
		"name":"Ostia", "quarter":"Der Salzplatz am Tiber", "actor":"philon", "speaker":"Philon",
		"role":"Freigelassener Hafenarbeiter", "route":"Mit dem Handelstross nach Ostia",
		"opening":"Am Salzplatz wartet Philon auf seine Schicht. »Mein früherer Herr schickt eine versiegelte Bestellung. Seine Ware soll zuerst aufs Schiff. Wenn wir umladen, verpasst Valdoras Salz das Flussboot. Wenn ich widerspreche, trifft es morgen meine Leute.«",
		"choices":{
			"berth":{"label":"Für Valdoras vereinbarte Ladezeit eintreten","reply":"»Dann lege ich meine Marke neben deine. Die Leute am Kai wissen, wer das Wort gehalten hat.« Der Platz für Valdoras Säcke bleibt frei.","record":"Philon sichert Valdoras Salz den vereinbarten Ladeplatz. Der Speicherhalter kennt deinen Namen."},
			"share":{"label":"Die Träger beider Ladungen zusammenrufen","reply":"»Zwei kleine Partien statt einer großen. Ich will, dass beide Mannschaften zustimmen.« Erst als die Träger nicken, trägt er die Reihenfolge ein.","record":"Beide Mannschaften teilen den Laderaum. Philon verspricht Valdora den Rest mit dem nächsten Schiff."}
		}
	}
}


static func state(world: Dictionary) -> Dictionary:
	return world.get("world_state",{}).get("port_journeys",{"city":"","spot":[0,4],"answers":{}})


static func first_words(world: Dictionary, city: String) -> String:
	var answers: Dictionary = state(world).answers
	var link := ""
	if city=="ostia" and answers.has("aquileia"):
		link = "»Du warst bei Terentia am Speicher? Ihre Nachricht für die Träger ist angekommen.« "
	elif city=="aquileia" and answers.has("ostia"):
		link = "»Philon hat dich seiner Mannschaft empfohlen. Dann sollst du auch unsere Bücher sehen.« "
	return link + str(CITIES[city].opening)


static func reports(world: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var answers: Dictionary = state(world).answers
	for city: String in CITIES:
		if answers.has(city):
			lines.append("%s · %s" % [CITIES[city].name,CITIES[city].choices[answers[city]].record])
	return lines


static func valid(record: Variant) -> bool:
	if not record is Dictionary or record.size()!=3 or not record.has("city") or not record.has("spot") or not record.has("answers"):
		return false
	if typeof(record.city)!=TYPE_STRING or (record.city!="" and not CITIES.has(record.city)):
		return false
	if not record.spot is Array or record.spot.size()!=2 or not record.answers is Dictionary or record.answers.size()>CITIES.size():
		return false
	for coordinate in record.spot:
		if typeof(coordinate) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(coordinate)) or absf(float(coordinate))>45:
			return false
	for city in record.answers:
		if not CITIES.has(city) or not CITIES[city].choices.has(record.answers[city]):
			return false
	return true


static func travel_reason(world: Dictionary) -> String:
	if world.get("origin_id","")!="italia" or not world.get("village",{}).get("enabled",false):
		return "Die Fuhrleute fahren von Valdora."
	var year := Calendar.year_of(int(world.calendar.clock.jdn))
	if year < -58 or year > -48:
		return "Diese Familie empfängt ihre Handelspartner zwischen 58 und 48 v. Chr."
	if not world.village.childhood.screenplay.get("i03","") in ["complete","legacy"]:
		return "Erst Cassias Besorgung mit Marcus abschließen."
	if world.encounter.active or world.village.raid.active or not world.story.choices.is_empty() or Party.protected(world):
		return "Der Tross wartet, bis du deine laufende Aufgabe abgeschlossen hast."
	var here: Array = world.player.position
	if Vector2(float(here[0]),float(here[2])).distance_to(COUNTER)>2.8:
		return "Die Handelstrosse fahren am Schalter des Weidenhofs ab."
	return ""


static func apply(world: Dictionary, command: String, args: Dictionary) -> Dictionary:
	var record := state(world).duplicate(true)
	var city: String = record.city
	var message := ""
	match command:
		"port_depart":
			var why := travel_reason(world)
			if not why.is_empty(): return {"ok":false,"message":why}
			if city!="" or not CITIES.has(args.city): return {"ok":false,"message":"Diese Reise ist nicht verfügbar."}
			record.city = args.city
			record.spot = [SPAWN.x,SPAWN.y]
			message = "%s · %s" % [CITIES[args.city].name,CITIES[args.city].quarter]
		"port_answer":
			if city=="" or record.answers.has(city) or not CITIES[city].choices.has(args.choice):
				return {"ok":false,"message":"Diese Antwort ist hier nicht mehr möglich."}
			if Vector2(record.spot[0],record.spot[1]).distance_to(SPEAKER)>2.6:
				return {"ok":false,"message":"Komm für das Gespräch näher."}
			record.answers[city] = args.choice
			message = CITIES[city].choices[args.choice].record
		"port_return":
			if city=="": return {"ok":false,"message":"Du bist bereits in Valdora."}
			record.city = ""
			record.spot = [SPAWN.x,SPAWN.y]
			message = "Du kehrst mit dem Tross zum Weidenhof zurück."
		_: return {"ok":false,"message":"Unbekannte Reisehandlung."}
	world.world_state.port_journeys = record
	return {"ok":true,"message":message}
