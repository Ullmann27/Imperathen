extends SceneTree

const Szene := preload("res://scenes/east_road/kalkhof.tscn")
const Vorschau := preload("res://scripts/world/east_road/kalkhof.gd")
const DT := 1.0 / 60.0
var ort: Vorschau
var meter := 0.0
var bodenfehler := 0
var fehler: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	ort = Szene.instantiate() as Vorschau
	root.add_child(ort)
	ort.set_physics_process(false)
	for i: int in 35:
		await physics_frame
		ort.gehen(Vector2.ZERO, false, DT)
	var start := _hier()
	_pruefe(start.distance_to(ort.einstieg()) < 0.1 and ort.gast.is_on_floor(), "Start auf Ostweg")
	var haus := Vector2(ort.haus.global_position.x, ort.haus.global_position.z)
	var weg := PackedVector2Array([ort.ABZWEIG, ort.ABZWEIG + Vector2(3, 9), haus + Vector2(0, 6), haus])
	for ziel: Vector2 in weg:
		if not await _bis(ziel):
			break
	_pruefe(_hier().distance_to(haus) < 0.15, "Im Innenraum angekommen")
	if fehler.is_empty():
		for i: int in 210:
			await physics_frame
			ort.gehen(Vector2.RIGHT, false, DT)
		var abstand := _hier().x - haus.x
		_pruefe(abstand > 2.5 and abstand < 3.0, "Massive Ostwand stoppt die Kapsel von innen: %.3f" % abstand)
		await _bis(haus)
		for i: int in range(weg.size() - 2, -1, -1):
			if not await _bis(weg[i]):
				break
		await _bis(start)
	_pruefe(_hier().distance_to(start) < 0.15, "Rückweg zum tatsächlichen Startpunkt")
	_pruefe(bodenfehler == 0, "Bodenkontakt auf Weg und Schwelle")
	print("KALKHOF_WALK ", JSON.stringify({"strecke_m": meter, "bodenverluste": bodenfehler,
		"start": str(start), "ende": str(_hier()), "fehler": fehler}))
	ort.free()
	quit(0 if fehler.is_empty() else 1)

func _hier() -> Vector2:
	return Vector2(ort.gast.position.x, ort.gast.position.z)

func _bis(ziel: Vector2) -> bool:
	var schritte := ceili((_hier().distance_to(ziel) + 1.5) / (ort.GEHTEMPO * DT))
	for i: int in schritte:
		await physics_frame
		var alt := _hier()
		ort.gehen(alt.direction_to(ziel), false, DT)
		meter += alt.distance_to(_hier())
		bodenfehler += int(not ort.gast.is_on_floor())
		if _hier().distance_to(ziel) < 0.10:
			return true
	_pruefe(false, "Ziel %s nicht erreicht: %s" % [ziel, ort.gast.position])
	return false

func _pruefe(ok: bool, meldung: String) -> void:
	if not ok:
		fehler.append(meldung)
		push_error(meldung)
