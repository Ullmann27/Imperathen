extends "res://scripts/world/east_road/kalkhof_site.gd"
## Eine begehbare Vorschau ohne Zugriff auf Kampagnenspeicher oder Valdoras Einstieg.

const Modell := preload("res://scripts/domain/world_model.gd")
const Licht := preload("res://scripts/rendering/village_look.gd")
const Kalender := preload("res://scripts/domain/world_calendar.gd")
const Schritte := [
	preload("res://assets/audio/sfx/footstep/dirt_00.wav"),
	preload("res://assets/audio/sfx/footstep/dirt_01.wav"),
	preload("res://assets/audio/sfx/footstep/stone_00.wav"),
	preload("res://assets/audio/sfx/footstep/stone_01.wav")]
const GEHTEMPO := 1.45
const LAUFTEMPO := 3.8
const RADIUS := 85.0

var terrain := Terrain.new()
var modell := Modell.new()
var _schrittweg := 0.0
var _linker_fuss := false
var _phase := ""
@onready var gast: CharacterBody3D = $Gast
@onready var augen: Camera3D = $Gast/Augen
@onready var status: Label = $Anzeige/Status

func _ready() -> void:
	super()
	add_child(terrain)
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
	waren(uhr.second)
	$Anzeige/Rast.text = "Bis zum Abend rasten" if marktzeit else "Bis zum Morgen rasten"
	_phase = "%02d:%02d · %s" % [floori(stunde), floori(fmod(stunde, 1.0) * 60),
		"Marktzeit" if marktzeit else "Abendruhe"]

func _an_bank() -> bool:
	return an_bank(gast.global_position)

func rasten() -> void:
	if not _an_bank():
		return
	var jetzt: int = modell.data.calendar.clock.second
	var buchung := modell.advance_city_visit(rastdauer(jetzt))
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
	waldrand_hoeren(gast.global_position)
	if gast.is_on_floor():
		_schrittweg += ort.distance_to(_xz(gast.position))
		if _schrittweg >= (1.05 if laufen else 0.72):
			_schrittweg = 0.0
			_linker_fuss = not _linker_fuss
			var ton: AudioStreamPlayer3D = $Gast/Schrittklang
			ton.stream = Schritte[(2 if _an_bank() else 0) + int(_linker_fuss)]
			ton.play()
	_hinweis()
