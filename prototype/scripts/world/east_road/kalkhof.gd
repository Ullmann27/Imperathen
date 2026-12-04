extends Node3D
## Eine begehbare Vorschau ohne Zugriff auf Kampagnenspeicher oder Valdoras Einstieg.

const Weg := preload("res://scripts/world/regional_footpath.gd")
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const Modell := preload("res://scripts/domain/world_model.gd")
const Licht := preload("res://scripts/rendering/village_look.gd")
const Kalender := preload("res://scripts/domain/world_calendar.gd")
const Ton := preload("res://scripts/audio/audio_buses.gd")
const Schritte := [
	preload("res://assets/audio/sfx/footstep/dirt_00.wav"),
	preload("res://assets/audio/sfx/footstep/dirt_01.wav"),
	preload("res://assets/audio/sfx/footstep/stone_00.wav"),
	preload("res://assets/audio/sfx/footstep/stone_01.wav")]
const ABZWEIG: Vector2 = Weg.WAYPOINTS[3]
const GEHTEMPO := 1.45
const LAUFTEMPO := 3.8
const RADIUS := 85.0
const MORGEN := 9 * 3600
const FEIERABEND := 18 * 3600

var terrain := Terrain.new()
var modell := Modell.new()
var _schrittweg := 0.0
var _linker_fuss := false
var _phase := ""
@onready var gast: CharacterBody3D = $Gast
@onready var augen: Camera3D = $Gast/Augen
@onready var hof: Node3D = $Hof
@onready var haus: Node3D = $Hof/Herberge
@onready var speicher: Node3D = $Hof/Speicher
@onready var status: Label = $Anzeige/Status
@onready var wind: AudioStreamPlayer3D = $Waldrand

func _ready() -> void:
	add_child(terrain)
	hof.position = Vector3(ABZWEIG.x, 0.0, ABZWEIG.y)
	for objekt: Node3D in hof.get_children():
		var ort := _xz(objekt.global_position)
		objekt.position.y = Terrain.surface_height(ort)
		if objekt == haus or objekt == speicher:
			_gebaeude_setzen(objekt, Vector2(3.2, 2.4) if objekt == haus else Vector2(2.2, 2.15))
		for teil: MeshInstance3D in objekt.find_children("*", "MeshInstance3D", true, false):
			teil.create_trimesh_collision()
			teil.visibility_range_end = 145.0
	$Umland.aufbauen(ABZWEIG, haus)
	for teil: MeshInstance3D in $Sackware.find_children("*", "MeshInstance3D", true, false):
		teil.create_trimesh_collision()
		teil.visibility_range_end = 48.0
	Ton.ensure_layout()
	var wald: Vector2 = ABZWEIG + $Umland.WALDRAND
	wind.position = Vector3(wald.x, Terrain.surface_height(wald) + 2.4, wald.y)
	wind.bus = Ton.AMBIENCE
	$Gast/Schrittklang.bus = Ton.SFX
	var start := einstieg()
	gast.position = Vector3(start.x, Terrain.surface_height(start) + 0.04, start.y)
	terrain.follow(gast.position, "low")
	gast.look_at(Vector3(ABZWEIG.x, gast.position.y, ABZWEIG.y))
	$Anzeige/Blick.look_changed.connect(_blick)
	$Anzeige/Schritte.visible = DisplayServer.is_touchscreen_available()
	$Anzeige/Rast.pressed.connect(rasten)
	modell.new_game("italia", true, true, false, true)
	_tagesbild()
	_hinweis()

func _tagesbild() -> void:
	var uhr: Dictionary = modell.data.calendar.clock
	var stunde := float(uhr.second) / 3600.0
	var marktzeit := _marktzeit(uhr.second)
	Licht.apply_solar_time(stunde, Kalender.season_index(uhr.jdn), $Sonne, $Himmel.environment, null)
	var saecke: Node3D = $Sackware
	if marktzeit:
		var platz := ABZWEIG + Vector2(10.4, 16)
		saecke.position = Vector3(platz.x, Terrain.surface_height(platz) - 0.76, platz.y)
	else:
		saecke.position = speicher.to_global(Vector3(1.1, 0.24, -0.75)) - Vector3.UP * 0.76
	wind.volume_db = -4.0 if marktzeit else -13.0
	$Anzeige/Rast.text = "Bis zum Abend rasten" if marktzeit else "Bis zum Morgen rasten"
	_phase = "%02d:%02d · %s" % [floori(stunde), floori(fmod(stunde, 1.0) * 60),
		"Marktzeit" if marktzeit else "Abendruhe"]

func _an_bank() -> bool:
	var lokal := haus.to_local(gast.global_position)
	return absf(lokal.x) < 2.7 and absf(lokal.z) < 1.9 and absf(lokal.y - 0.24) < 0.55

func _marktzeit(sekunde: int) -> bool:
	return sekunde >= 7 * 3600 and sekunde < FEIERABEND

func rasten() -> void:
	if not _an_bank():
		return
	var jetzt: int = modell.data.calendar.clock.second
	var ziel := FEIERABEND if _marktzeit(jetzt) else MORGEN
	var buchung := modell.advance_city_visit(posmod(ziel - jetzt, 86400))
	if not buchung.ok:
		status.text = str(buchung.message)
		push_error(status.text)
		return
	_tagesbild()
	_hinweis()

func _hinweis() -> void:
	var innen := _an_bank()
	$Anzeige/Rast.visible = innen
	var p := _xz(gast.position)
	var ort := "Kalkhof · Straßenmarkt" if p.distance_to(ABZWEIG + Vector2(13, 12)) < 22.0 else "Steinbruchstraße · Zum Kalkhof"
	var tipp := "Herberge · E oder Schaltfläche: Rasten" if innen else "WASD / Pfeile: Gehen · Umschalt: Laufen · Rechts ziehen: Blick"
	if p.distance_to(ABZWEIG) > RADIUS - 1.0:
		tipp = "Ende des Vorschauabschnitts · Zurück zur Straßenkehre"
	elif p.distance_to(_xz($Hof/Schreibpult.global_position)) < 3.2:
		tipp = "Ladetafel · Sackware tagsüber am Stand, über Nacht unter Dach"
	elif DisplayServer.is_touchscreen_available() and not innen:
		tipp = "Links gehen · Rechts den Blick drehen"
	status.text = "%s · %s\n%s" % [ort, _phase, tipp]

func einstieg() -> Vector2:
	return ABZWEIG.move_toward(Weg.WAYPOINTS[2], 54.0)

func _gebaeude_setzen(gebaeude: Node3D, halbmass: Vector2) -> void:
	# Die Originale teilen sich eine 24 cm hohe Bodenplatte und eine Tür nach +Z.
	var boden := -INF
	for x: float in [-halbmass.x, halbmass.x]:
		for z: float in [-halbmass.y, halbmass.y]:
			var ecke := _xz(gebaeude.to_global(Vector3(x, 0, z)))
			boden = maxf(boden, Terrain.surface_height(ecke))
	gebaeude.position.y = boden + 0.02 - 0.24 * gebaeude.scale.y
	var flaeche := SurfaceTool.new()
	flaeche.begin(Mesh.PRIMITIVE_TRIANGLES)
	var punkte := PackedVector3Array()
	for z: float in [halbmass.y - 0.12, halbmass.y + 2.25]:
		for x: float in [-0.69, 0.69]:
			var p := gebaeude.to_global(Vector3(x, 0.246, z))
			if z > halbmass.y:
				p.y = Terrain.surface_height(_xz(p)) + 0.015
			punkte.append(p)
	for i: int in [0, 1, 2, 1, 3, 2]:
		flaeche.add_vertex(punkte[i])
	flaeche.generate_normals()
	var schwelle := MeshInstance3D.new()
	schwelle.name = str(gebaeude.name) + "schwelle"
	schwelle.mesh = flaeche.commit()
	var kalk := StandardMaterial3D.new()
	kalk.albedo_color = Color("ad9e81")
	schwelle.material_override = kalk
	add_child(schwelle)
	schwelle.create_trimesh_collision()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_blick(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		rasten()

func _blick(delta: Vector2) -> void:
	gast.rotate_y(-delta.x * 0.004)
	augen.rotation.x = clampf(augen.rotation.x - delta.y * 0.004, -1.3, 1.3)

func _physics_process(delta: float) -> void:
	var achse: Vector2 = $Anzeige/Schritte.axis + Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	achse += Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	var richtung := gast.basis * Vector3(achse.x, 0, achse.y)
	gehen(Vector2(richtung.x, richtung.z), Input.is_physical_key_pressed(KEY_SHIFT), delta)

func gehen(richtung: Vector2, laufen: bool, delta: float) -> void:
	var tempo := richtung.limit_length(1.0) * (LAUFTEMPO if laufen else GEHTEMPO)
	var ort := _xz(gast.position)
	if (ort + tempo * delta).distance_to(ABZWEIG) > RADIUS and tempo.dot(ort - ABZWEIG) > 0.0:
		tempo = tempo.slide((ort - ABZWEIG).normalized())
	terrain.follow(gast.position, "low", gast.velocity)
	gast.velocity = Vector3(tempo.x, -0.3 if gast.is_on_floor() else gast.velocity.y - 19.6 * delta, tempo.y)
	gast.move_and_slide()
	if gast.position.distance_squared_to(wind.position) < wind.max_distance * wind.max_distance:
		if not wind.playing:
			wind.play()
	elif wind.playing:
		wind.stop()
	if gast.is_on_floor():
		_schrittweg += ort.distance_to(_xz(gast.position))
		if _schrittweg >= (1.05 if laufen else 0.72):
			_schrittweg = 0.0
			_linker_fuss = not _linker_fuss
			var ton: AudioStreamPlayer3D = $Gast/Schrittklang
			ton.stream = Schritte[(2 if _an_bank() else 0) + int(_linker_fuss)]
			ton.play()
	_hinweis()

func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)
