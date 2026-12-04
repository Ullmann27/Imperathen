extends Node3D

const Terrain := preload("res://scripts/world/regional_terrain.gd")
const Wald := preload("res://scripts/vegetation/vegetation_library.gd")
const Sicher := preload("res://scripts/vegetation/vegetation_safe.gd")
const Weg := preload("res://scripts/world/regional_footpath.gd")
const WALDRAND := Vector2(30, 27)
const BAUMWEITE := 115.0
const HOLZ := Color("69513b")
var _holz := StandardMaterial3D.new()

func aufbauen(kehre: Vector2, haus: Node3D) -> void:
	position = Vector3(kehre.x, 0, kehre.y)
	_holz.albedo_color = HOLZ
	_holz.roughness = 0.96
	_hofboden()
	_wegweiser(Vector2(4, 2), "Kalkhof  ·  Herberge →\n← Steinbruchstraße", -0.65)
	_wegweiser(Vector2(2, 14), "← Weidenhof  ·  Valdora", 1.0)
	var bank := StaticBody3D.new()
	bank.name = "Rastbank"
	haus.add_child(bank)
	bank.position = Vector3(-2, 0.24, -0.7)
	_balken(bank, Vector3(1.55, 0.12, 0.48), Vector3(0, 0.4, 0))
	for x: float in [-0.56, 0.56]:
		_balken(bank, Vector3(0.13, 0.4, 0.44), Vector3(x, 0.20, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 58430149
	for art: String in ["quercus_robur", "corylus_avellana", "crataegus_monogyna"]:
		_pflanzen(art, kehre, rng)

func _grund(p: Vector2) -> Vector3:
	return Vector3(p.x, Terrain.surface_height(Vector2(position.x, position.z) + p), p.y)

func _pflanzen(art: String, kehre: Vector2, rng: RandomNumberGenerator) -> void:
	var asset := Wald.asset(art)
	if asset.lods.size() != Wald.LODS:
		push_error("Kalkhof: unvollständiger Vegetationsimport " + art)
		return
	var gruppe := MultiMeshInstance3D.new()
	gruppe.name = art
	gruppe.visibility_range_end = BAUMWEITE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not Sicher.active()
	mm.mesh = asset.lods[1]
	var wurzeln: StaticBody3D
	var stamm := CylinderShape3D.new()
	stamm.radius = 0.37
	stamm.height = 3.2
	var ist_baum := art == "quercus_robur"
	if ist_baum:
		wurzeln = StaticBody3D.new()
		wurzeln.name = "Eichenstaemme"
		add_child(wurzeln)
	var punkte: Array[Vector2] = []
	for i: int in 24:
		var p := WALDRAND + Vector2(rng.randf_range(-54, 41), rng.randf_range(-3, 38))
		if i % 3 == 0:
			p = Vector2(rng.randf_range(31, 65), rng.randf_range(-18, 19))
		var bleibt_frei := p.distance_to(Vector2(13, 12)) > 18.0 and p.distance_to(Vector2(26, 16)) > 9.0
		for j: int in range(2, 5):
			var nah := Geometry2D.get_closest_point_to_segment(kehre + p, Weg.WAYPOINTS[j-1], Weg.WAYPOINTS[j])
			if (kehre + p).distance_to(nah) < 9.0:
				bleibt_frei = false
		for nachbar: Vector2 in punkte:
			if p.distance_to(nachbar) < (7.5 if ist_baum else 4.0):
				bleibt_frei = false
		if bleibt_frei:
			punkte.append(p)
	mm.instance_count = punkte.size()
	for i: int in punkte.size():
		var groesse := rng.randf_range(0.72, 1.08)
		var t := Transform3D(Basis(Vector3.UP, rng.randf_range(-PI, PI)).scaled(Vector3.ONE * groesse), _grund(punkte[i]))
		mm.set_instance_transform(i, t)
		if mm.use_custom_data:
			mm.set_instance_custom_data(i, Color(fposmod(punkte[i].x * 0.19, 1.0), 1, 0, 0))
		if ist_baum:
			var form := CollisionShape3D.new()
			form.shape = stamm
			form.position = t.origin + Vector3.UP * stamm.height * 0.5
			wurzeln.add_child(form)
	gruppe.multimesh = mm
	add_child(gruppe)

func _wegweiser(p: Vector2, text: String, winkel: float) -> void:
	var pfahl := StaticBody3D.new()
	add_child(pfahl)
	pfahl.position = _grund(p)
	pfahl.rotation.y = winkel
	_balken(pfahl, Vector3(0.14, 1.9, 0.14), Vector3.UP * 0.9)
	_balken(pfahl, Vector3(1.6, 0.44, 0.08), Vector3(0, 1.68, 0.08))
	var tafel := Label3D.new()
	tafel.text = text
	tafel.font_size = 34
	tafel.pixel_size = 0.003
	tafel.outline_size = 0
	tafel.modulate = Color("f5e8cb")
	tafel.position = Vector3(0, 1.68, 0.123)
	tafel.visibility_range_end = 27.0
	pfahl.add_child(tafel)

func _balken(eltern: StaticBody3D, masse: Vector3, mitte: Vector3) -> void:
	var brett := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = masse
	brett.mesh = mesh
	brett.material_override = _holz
	brett.position = mitte
	eltern.add_child(brett)
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = masse
	hit.shape = box
	hit.position = mitte
	eltern.add_child(hit)

func _hofboden() -> void:
	# Verdichtete Erde vom Rand der vorhandenen Straße bis zum Speicherpult.
	# Nur eine Deckschicht: Kollisionsautorität bleibt das regionale Gelände.
	var band := SurfaceTool.new()
	band.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: int in range(24):
		for spalte: int in range(-6, 6):
			for rand: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]:
				var tiefe := z + rand.y
				var quer := (spalte + rand.x) / 6.0
				var breite := minf(1.4 + tiefe * 0.83, 13.0) + 0.38 * sin(tiefe * 1.2)
				var ecke := Vector2(minf(tiefe * 0.72, 13.0) + quer * breite, tiefe)
				var deckung := (1.0 - smoothstep(0.7, 1.0, absf(quer))) * (1.0 - smoothstep(19.0, 24.0, tiefe))
				band.set_color(Color(0.78, 0.72, 0.61, deckung))
				band.set_uv(ecke * 0.38)
				band.set_normal(Vector3.UP)
				band.add_vertex(_grund(ecke) + Vector3.UP * 0.04)
	var pflaster := MeshInstance3D.new()
	pflaster.name = "GestampfterHof"
	pflaster.mesh = band.commit()
	var erde := StandardMaterial3D.new()
	erde.albedo_texture = preload("res://assets/village/track_color.png")
	erde.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	erde.vertex_color_use_as_albedo = true
	erde.roughness = 0.98
	pflaster.material_override = erde
	pflaster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pflaster)
