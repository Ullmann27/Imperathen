extends Node3D
## Eine begehbare Vorschau ohne Zugriff auf Kampagnenspeicher oder Valdoras Einstieg.

const Weg := preload("res://scripts/world/regional_footpath.gd")
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const ABZWEIG: Vector2 = Weg.WAYPOINTS[3]
const GEHTEMPO := 1.45
const LAUFTEMPO := 3.8
const RADIUS := 85.0

var terrain := Terrain.new()
@onready var gast: CharacterBody3D = $Gast
@onready var augen: Camera3D = $Gast/Augen
@onready var hof: Node3D = $Hof
@onready var haus: Node3D = $Hof/Herberge
@onready var status: Label = $Anzeige/Status

func _ready() -> void:
	add_child(terrain)
	hof.position = Vector3(ABZWEIG.x, 0.0, ABZWEIG.y)
	for objekt: Node3D in hof.get_children():
		var ort := _xz(objekt.global_position)
		objekt.position.y = Terrain.surface_height(ort)
		if objekt == haus:
			# Die vorhandene steinerne Bodenplatte endet bei +0,24 m im Original.
			var boden := -INF
			for x: float in [-3.2, 3.2]:
				for z: float in [-2.4, 2.4]:
					boden = maxf(boden, Terrain.surface_height(ort + Vector2(x, z)))
			objekt.position.y = boden - 0.22
		for teil: MeshInstance3D in objekt.find_children("*", "MeshInstance3D", true, false):
			teil.create_trimesh_collision()
			teil.visibility_range_end = 145.0
	_rampe()
	var start := einstieg()
	gast.position = Vector3(start.x, Terrain.surface_height(start) + 0.04, start.y)
	terrain.follow(gast.position, "low")
	gast.look_at(Vector3(ABZWEIG.x, gast.position.y, ABZWEIG.y))
	$Anzeige/Blick.look_changed.connect(_blick)
	$Anzeige/Schritte.visible = DisplayServer.is_touchscreen_available()
	$Sonne.rotation_degrees = Vector3(-35, -65, 0)
	$Sonne.light_color = Color("fff0d6")
	status.text = "Ostweg · Kalkhof voraus\nWASD / Pfeile: Gehen · Umschalt: Laufen · Rechts ziehen: Blick"

func einstieg() -> Vector2:
	return ABZWEIG.move_toward(Weg.WAYPOINTS[2], 54.0)

func _rampe() -> void:
	var mitte := _xz(haus.global_position)
	var flaeche := SurfaceTool.new()
	flaeche.begin(Mesh.PRIMITIVE_TRIANGLES)
	var punkte := PackedVector3Array()
	for z: float in [2.28, 4.65]:
		for x: float in [-0.69, 0.69]:
			var p := mitte + Vector2(x, z)
			var h := haus.global_position.y + 0.246 if z < 3.0 else Terrain.surface_height(p) + 0.015
			punkte.append(Vector3(p.x, h, p.y))
	for i: int in [0, 1, 2, 1, 3, 2]:
		flaeche.add_vertex(punkte[i])
	flaeche.generate_normals()
	var schwelle := MeshInstance3D.new()
	schwelle.name = "Kalksteinschwelle"
	schwelle.mesh = flaeche.commit()
	var kalk := StandardMaterial3D.new()
	kalk.albedo_color = Color("ad9e81")
	schwelle.material_override = kalk
	add_child(schwelle)
	schwelle.create_trimesh_collision()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_blick(event.relative)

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
		status.text = "Ende des Vorschauabschnitts · Zurück zur Straßenkehre"
	terrain.follow(gast.position, "low", gast.velocity)
	gast.velocity = Vector3(tempo.x, -0.3 if gast.is_on_floor() else gast.velocity.y - 19.6 * delta, tempo.y)
	gast.move_and_slide()

func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)
