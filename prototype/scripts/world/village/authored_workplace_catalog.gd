extends RefCounted
## Immutable layout for the two original, offline-baked workplaces. These are
## presentation coordinates, not a second economy, population or save ledger.

const DIRECTORY: String = "res://assets/architecture/workplaces/"
const MANIFEST: String = DIRECTORY + "build_manifest.json"
const TABERNA_ORIGIN: Vector3 = Vector3(-43.0, 0.0, -6.0)
const FABRICA_ORIGIN: Vector3 = Vector3(-43.0, 0.0, -26.0)
const OCTAVIA_WORK: Vector3 = TABERNA_ORIGIN + Vector3(-3.15, 0.05, 0.30)
const NERVA_WORK: Vector3 = FABRICA_ORIGIN + Vector3(-1.10, 0.0, 0.30)
# Both routines use the existing west bridge. The old family homes, teaching
# forge, economic work slots and childhood interaction points remain intact.
const OCTAVIA_ROUTE: Array[Vector3] = [
	TABERNA_ORIGIN + Vector3(0.0, 0.05, 0.30),
	TABERNA_ORIGIN + Vector3(0.0, 0.0, 5.40),
	# Clear the original porch posts before turning towards the west bridge.
	TABERNA_ORIGIN + Vector3(0.0, 0.0, 6.40),
	Vector3(-36.0, 0.0, 0.40), Vector3(-36.0, 0.0, 4.0),
	Vector3(-20.0, 0.0, 4.0), Vector3(-16.0, 0.0, 4.0),
]
const NERVA_ROUTE: Array[Vector3] = [
	FABRICA_ORIGIN + Vector3(0.0, 0.0, 0.30),
	FABRICA_ORIGIN + Vector3(0.0, 0.0, 5.40),
	Vector3(-36.0, 0.0, -20.60), Vector3(-36.0, 0.0, 4.0),
	Vector3(-20.0, 0.0, 4.0), Vector3(-16.0, 0.0, 4.0),
]
const SITES: Array[Dictionary] = [
	{
		"id": "valdora_taberna_01", "title": "Taberna", "resident": "octavia",
		"meshes": 116, "triangles": 75818, "at": TABERNA_ORIGIN, "yaw": 0.0, "footprint": Vector2(10.70, 8.70), "navigation_cell": 0.125,
		"source_sha256": "7eeaf093535b5b2bd783a4f50f849af3fab1328ec9b2e755aaad451d8b360376",
		"entry": Vector3(0.0, 0.0, 5.40), "work": Vector3(-3.15, 0.05, 0.30),
		"interior": Vector3(0.0, 0.0, 1.50),
		"wall_from": Vector3(1.45, 0.0, 4.95), "wall_to": Vector3(1.45, 0.0, 3.65),
		"rooms": [Vector3(0.0, 0.0, 1.50), Vector3(-3.15, 0.0, 0.30),
			Vector3(-3.25, 0.0, -3.40), Vector3(1.10, 0.0, -2.30), Vector3(4.55, 0.0, -2.35)],
	},
	{
		"id": "valdora_fabrica_01", "title": "Fabrica", "resident": "nerva",
		"meshes": 82, "triangles": 67267, "at": FABRICA_ORIGIN, "yaw": 0.0, "footprint": Vector2(9.20, 8.80), "navigation_cell": 0.125,
		"source_sha256": "3f0693b5186000fc8c326d830f0150415cb83900d537e243ac27a12358188c31",
		"entry": Vector3(0.0, 0.0, 5.40), "work": Vector3(-1.10, 0.0, 0.30),
		"interior": Vector3(0.0, 0.0, 0.30),
		"wall_from": Vector3(-2.0, 0.0, 3.42), "wall_to": Vector3(-2.0, 0.0, 4.72),
		"rooms": [Vector3(0.0, 0.0, 0.30), Vector3(-1.10, 0.0, 0.30),
			Vector3(-1.25, 0.0, -2.05), Vector3(-2.05, 0.0, 2.45),
			Vector3(2.60, 0.0, 0.20), Vector3(1.55, 0.0, -2.65)],
	},
]


# Reuse the complete-table offsets documented in traversal_layout.json. That
# earlier profile has a different source hash; this bake independently pins and
# verifies the current 7eeaf... source and records every applied node transform.
const TABERNA_LAYOUT_TRANSLATIONS: Dictionary = {
	"TAB_Table_02": Vector3(-0.80,0.0,0.0),
	"TAB_Table_02_carving": Vector3(-0.80,0.0,0.0),
	"TAB_Table_02_dishes": Vector3(-0.80,0.0,0.0),
	"TAB_Table_02_food": Vector3(-0.80,0.0,0.0),
	"TAB_Table_02_jug": Vector3(-0.80,0.0,0.0),
	"TAB_Table_02_jug_painted_band": Vector3(-0.80,0.0,0.0),
	"TAB_Table_02_olives": Vector3(-0.80,0.0,0.0),
	"TAB_Bench_02_1": Vector3(-0.80,0.0,0.0),
	"TAB_Bench_02_-1": Vector3(-0.80,0.0,0.0),
	"TAB_Table_01": Vector3(0.65,0.0,-0.85),
	"TAB_Table_01_carving": Vector3(0.65,0.0,-0.85),
	"TAB_Table_01_dishes": Vector3(0.65,0.0,-0.85),
	"TAB_Table_01_food": Vector3(0.65,0.0,-0.85),
	"TAB_Table_01_jug": Vector3(0.65,0.0,-0.85),
	"TAB_Table_01_jug_painted_band": Vector3(0.65,0.0,-0.85),
	"TAB_Table_01_olives": Vector3(0.65,0.0,-0.85),
	"TAB_Bench_01_1": Vector3(0.65,0.0,-0.85),
	"TAB_Bench_01_-1": Vector3(0.65,0.0,-0.85),
	"TAB_Bread_dough": Vector3(0.10,0.0,0.0),
	"TAB_Kitchen_pottery": Vector3(0.10,0.0,0.0),
	"TAB_Kitchen_pottery_painted_band": Vector3(0.10,0.0,0.0),
	"TAB_Preparation_table": Vector3(0.10,0.0,0.0),
	"TAB_Preparation_table_carving": Vector3(0.10,0.0,0.0),
}


static func layout_translations(id: String) -> Dictionary:
	return TABERNA_LAYOUT_TRANSLATIONS.duplicate(true) if id=="valdora_taberna_01" else {}


static func site(id: String) -> Dictionary:
	for item: Dictionary in SITES:
		if String(item["id"]) == id:
			return item.duplicate(true)
	return {}


static func source_path(id: String) -> String:
	return DIRECTORY + id + ".glb" if not site(id).is_empty() else ""


static func scene_path(id: String) -> String:
	return DIRECTORY + id + ".tscn" if not site(id).is_empty() else ""


static func collision_path(id: String) -> String:
	return DIRECTORY + id + "_collision.tres" if not site(id).is_empty() else ""


static func resident_site(id: String) -> String:
	for item: Dictionary in SITES:
		if String(item["resident"]) == id:
			return String(item["id"])
	return ""


static func world_point(item: Dictionary, local_point: Vector3) -> Vector3:
	return (item["at"] as Vector3) + local_point.rotated(Vector3.UP, float(item["yaw"]))


static func reserved(point: Vector2, margin: float = 0.0) -> bool:
	for item: Dictionary in SITES:
		var at: Vector3 = item["at"]
		var size: Vector2 = item["footprint"]
		if Rect2(Vector2(at.x, at.z) - size * 0.5, size).grow(margin + 0.5).has_point(point):
			return true
	return road(point, margin)


static func road(point: Vector2, margin: float = 0.0) -> bool:
	# Reserve the shared dry-bank access and both door approaches so terrain
	# dressing cannot grow trees or place rocks across these authored routes.
	for strip: Rect2 in [Rect2(-37.4, -22.0, 2.8, 27.4),
		Rect2(-44.4, -2.0, 9.8, 3.8), Rect2(-44.4, -22.0, 9.8, 2.8),
		Rect2(-37.4, 2.6, 18.8, 2.8)]:
		if strip.grow(margin).has_point(point):
			return true
	return false
