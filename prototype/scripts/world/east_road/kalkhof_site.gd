extends Node3D
## The same PR 261 courtyard in the campaign and standalone preview.
const Weg := preload("res://scripts/world/regional_footpath.gd")
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const Ton := preload("res://scripts/audio/audio_buses.gd")
const ABZWEIG: Vector2 = Weg.WAYPOINTS[3]
const MORGEN := 9 * 3600
const FEIERABEND := 18 * 3600
var _marktphase := -1
@onready var hof: Node3D = $Hof
@onready var haus: Node3D = $Hof/Herberge
@onready var speicher: Node3D = $Hof/Speicher
@onready var wind: AudioStreamPlayer3D = $Waldrand

func _ready() -> void:
	hof.position = Vector3(ABZWEIG.x,0,ABZWEIG.y)
	for objekt: Node3D in hof.get_children():
		objekt.position.y = Terrain.surface_height(_xz(objekt.global_position))
		if objekt == haus or objekt == speicher:
			_gebaeude_setzen(objekt,Vector2(3.2,2.4) if objekt == haus else Vector2(2.2,2.15))
		for teil: MeshInstance3D in objekt.find_children("*","MeshInstance3D",true,false):
			teil.create_trimesh_collision()
			teil.visibility_range_end = 145.0
	$Umland.aufbauen(ABZWEIG,haus)
	for teil: MeshInstance3D in $Sackware.find_children("*","MeshInstance3D",true,false):
		teil.create_trimesh_collision()
		teil.visibility_range_end = 48.0
	Ton.ensure_layout()
	var wald: Vector2 = ABZWEIG+$Umland.WALDRAND
	wind.position = Vector3(wald.x,Terrain.surface_height(wald)+2.4,wald.y)
	wind.bus = Ton.AMBIENCE

func waren(sekunde: int) -> void:
	var marktzeit := _marktzeit(sekunde)
	if _marktphase == int(marktzeit): return
	_marktphase = int(marktzeit)
	if marktzeit:
		var platz := ABZWEIG+Vector2(10.4,16)
		$Sackware.position = Vector3(platz.x,Terrain.surface_height(platz)-.76,platz.y)
	else:
		$Sackware.global_position = speicher.to_global(Vector3(1.1,.24,-.75))-Vector3.UP*.76
	wind.volume_db = -4.0 if marktzeit else -13.0

func waldrand_hoeren(ort: Vector3) -> void:
	if ort.distance_squared_to(wind.global_position) < wind.max_distance*wind.max_distance:
		if not wind.playing: wind.play()
	elif wind.playing: wind.stop()

func an_bank(fuss: Vector3) -> bool:
	var lokal := haus.to_local(fuss)
	return absf(lokal.x)<2.7 and absf(lokal.z)<1.9 and absf(lokal.y-.24)<.55

static func _marktzeit(sekunde: int) -> bool:
	return sekunde>=7*3600 and sekunde<FEIERABEND

static func rastdauer(sekunde: int) -> int:
	return posmod((FEIERABEND if _marktzeit(sekunde) else MORGEN)-sekunde,86400)

func _gebaeude_setzen(gebaeude: Node3D, halbmass: Vector2) -> void:
	var boden := -INF
	for x: float in [-halbmass.x,halbmass.x]:
		for z: float in [-halbmass.y,halbmass.y]:
			boden = maxf(boden,Terrain.surface_height(_xz(gebaeude.to_global(Vector3(x,0,z)))))
	gebaeude.position.y = boden+.02-.24*gebaeude.scale.y
	var flaeche := SurfaceTool.new()
	flaeche.begin(Mesh.PRIMITIVE_TRIANGLES)
	var punkte := PackedVector3Array()
	for z: float in [halbmass.y-.12,halbmass.y+2.25]:
		for x: float in [-.69,.69]:
			var p := gebaeude.to_global(Vector3(x,.246,z))
			if z>halbmass.y: p.y = Terrain.surface_height(_xz(p))+.015
			punkte.append(to_local(p))
	for i: int in [0,1,2,1,3,2]: flaeche.add_vertex(punkte[i])
	flaeche.generate_normals()
	var schwelle := MeshInstance3D.new()
	schwelle.name = str(gebaeude.name)+"schwelle"
	schwelle.mesh = flaeche.commit()
	var kalk := StandardMaterial3D.new()
	kalk.albedo_color = Color("ad9e81")
	schwelle.material_override = kalk
	add_child(schwelle)
	schwelle.create_trimesh_collision()

static func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)
