extends SceneTree

const Szene := preload("res://scenes/east_road/kalkhof.tscn")
const Vorschau := preload("res://scripts/world/east_road/kalkhof.gd")
const DT := 1.0 / 60.0
var ort: Vorschau
var meter := 0.0
var wandgrenze := 0.0
var tiefpunkt := INF
var hochpunkt := -INF
var bodenfehler := 0
var fehler: Array[String] = []
var bilder := ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		if args.size()!=1 or DisplayServer.get_name()=="headless" or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0]):
			quit(2)
			return
		bilder = args[0]
		RenderingServer.render_loop_enabled = false
	ort = Szene.instantiate() as Vorschau
	root.add_child(ort)
	ort.set_physics_process(false)
	for i: int in 35:
		await physics_frame
		ort.gehen(Vector2.ZERO, false, DT)
	var start := _hier()
	await _bild("01-ostweg",ort.ABZWEIG)
	_pruefe(start.distance_to(ort.einstieg()) < 0.1 and ort.gast.is_on_floor(), "Start auf Ostweg")
	_messen(start)
	ort.set_physics_process(true)
	Input.action_press("ui_up")
	for i: int in 60:
		var alt := _hier()
		await physics_frame
		_messen(alt)
	Input.action_release("ui_up")
	ort.set_physics_process(false)
	_pruefe(_hier().distance_to(ort.ABZWEIG) < start.distance_to(ort.ABZWEIG) - 1.3, "Vorwärtseingabe führt auf der Steinbruchstraße zum Hof")
	var vormittag := ort.modell.data.calendar.clock.duplicate() as Dictionary
	ort.rasten()
	_pruefe(ort.modell.data.calendar.clock == vormittag and not ort.get_node("Anzeige/Rast").visible, "Keine Fernrast auf der Straße")
	var saecke := ort.get_node("Sackware") as Node3D
	var markt := saecke.position
	var tageslicht: Transform3D = ort.get_node("Sonne").transform
	var haus := Vector2(ort.haus.global_position.x, ort.haus.global_position.z)
	var weg := PackedVector2Array([ort.ABZWEIG, ort.ABZWEIG + Vector2(3, 9), haus + Vector2(0, 6), haus])
	for ziel: Vector2 in weg:
		if not await _bis(ziel):
			break
		if ziel==weg[1]: await _bild("02-hof",haus)
	_pruefe(_hier().distance_to(haus) < 0.15, "Im Innenraum angekommen")
	await _bild("03-herberge",haus+Vector2(-2,-.7))
	if fehler.is_empty():
		for i: int in 210:
			await physics_frame
			var alt := _hier()
			ort.gehen(Vector2.RIGHT, false, DT)
			_messen(alt)
		wandgrenze = _hier().x - haus.x
		_pruefe(wandgrenze > 2.5 and wandgrenze < 3.0, "Massive Ostwand stoppt die Kapsel von innen: %.3f" % wandgrenze)
		await _bis(haus)
		_pruefe(ort.get_node("Anzeige/Rast").visible, "Rastpunkt über die Tür erreichbar")
		ort.rasten()
		_pruefe(ort.modell.data.calendar.clock.second == 64800 and saecke.position.distance_to(ort.speicher.global_position) < 2.5
			and ort.get_node("Sonne").transform != tageslicht, "Abendlicht und Sackware im Speicher nach der Rast")
		var vor_tuer := haus + Vector2(0, 6)
		var speicher := Vector2(ort.speicher.global_position.x, ort.speicher.global_position.z)
		for ziel: Vector2 in [vor_tuer, speicher + Vector2(-6, 0), speicher, speicher + Vector2(-6, 0), vor_tuer, haus]:
			if not await _bis(ziel):
				break
		ort.rasten()
		_pruefe(ort.modell.data.calendar.clock.jdn == vormittag.jdn + 1 and ort.modell.data.calendar.clock.second == vormittag.second
			and saecke.position == markt and ort.get_node("Sonne").transform == tageslicht, "Am Folgemorgen wird der Markt wieder bestückt")
		for i: int in range(weg.size() - 2, -1, -1):
			if not await _bis(weg[i]):
				break
		await _bis(start)
		await _bild("04-rueckweg",ort.ABZWEIG)
	_pruefe(_hier().distance_to(start) < 0.15, "Rückweg zum tatsächlichen Startpunkt")
	_pruefe(bodenfehler == 0, "Bodenkontakt auf Weg und Schwelle")
	var budget := _budget()
	_pruefe(budget.pflanzen > 20 and budget.pflanzen <= 72 and budget.multimeshes == 3 and budget.dreiecke < 220000,
		"Waldrand und geladener Abschnitt im Vorschau-Budget")
	print("KALKHOF_WALK ", JSON.stringify({"horizontale_strecke_m": meter, "bodenverluste": bodenfehler,
		"wandanschlag_x_lokal_m": wandgrenze, "hoehe_min_m": tiefpunkt, "hoehe_max_m": hochpunkt,
		"start": str(start), "ende": str(_hier()), "budget": budget, "fehler": fehler}))
	ort.free()
	# Der Dummy-Mixer läuft auch bei --fixed-fps in echter Zeit aus.
	OS.delay_msec(180)
	for i: int in 3:
		await process_frame
	quit(0 if fehler.is_empty() else 1)

func _bild(id: String,ziel: Vector2) -> void:
	if bilder.is_empty(): return
	ort.gast.look_at(Vector3(ziel.x,ort.gast.position.y,ziel.y))
	ort.augen.rotation.x = -.12 if id!="03-herberge" else -.45
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	var bild := root.get_texture().get_image()
	_pruefe(root.get_camera_3d()==ort.augen and bild!=null and not bild.is_empty() and bild.save_png(bilder.path_join(id+".png"))==OK,"Reales Wegbild "+id)
	RenderingServer.render_loop_enabled = false

func _budget() -> Dictionary:
	var dreiecke := 0
	var pflanzen := 0
	var gruppen := 0
	var meshes := ort.find_children("*", "MeshInstance3D", true, false)
	for teil: MeshInstance3D in meshes:
		dreiecke += int(teil.mesh.get_faces().size() / 3.0)
	for gruppe: MultiMeshInstance3D in ort.get_node("Umland").find_children("*", "MultiMeshInstance3D", true, false):
		pflanzen += gruppe.multimesh.instance_count
		gruppen += 1
		dreiecke += int(gruppe.multimesh.mesh.get_faces().size() / 3.0) * gruppe.multimesh.instance_count
	return {"dreiecke": dreiecke, "mesh_nodes": meshes.size(), "pflanzen": pflanzen, "multimeshes": gruppen,
		"wald_sichtweite_m": ort.get_node("Umland/quercus_robur").visibility_range_end, "kamera_fern_m": ort.augen.far,
		"kollisionsformen": ort.find_children("*", "CollisionShape3D", true, false).size(), "terrain": ort.terrain.report()}

func _hier() -> Vector2:
	return Vector2(ort.gast.position.x, ort.gast.position.z)

func _messen(alt: Vector2) -> void:
	meter += alt.distance_to(_hier())
	tiefpunkt = minf(tiefpunkt, ort.gast.position.y)
	hochpunkt = maxf(hochpunkt, ort.gast.position.y)
	bodenfehler += int(not ort.gast.is_on_floor())

func _bis(ziel: Vector2) -> bool:
	var schritte := ceili((_hier().distance_to(ziel) + 1.5) / (ort.GEHTEMPO * DT))
	for i: int in schritte:
		await physics_frame
		var alt := _hier()
		ort.gehen(alt.direction_to(ziel), false, DT)
		_messen(alt)
		if _hier().distance_to(ziel) < 0.10:
			return true
	_pruefe(false, "Ziel %s nicht erreicht: %s" % [ziel, ort.gast.position])
	return false

func _pruefe(ok: bool, meldung: String) -> void:
	if not ok:
		fehler.append(meldung)
		push_error(meldung)
