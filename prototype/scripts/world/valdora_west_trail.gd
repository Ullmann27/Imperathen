extends RefCounted
## First playable westward landscape branch. Metres in the shared XZ frame.
## Pure route and topography, with no simulation, resource loads or map UI.
const Land := preload("res://scripts/world/village/valdora_land.gd")
const EDGE := Vector2(-322, 6)
const GLADE := Vector2(-405, 45)
const OUTLOOK := Vector2(-574, -24)
const RIDGE_CENTER := Vector2(-578, -30)
const RIDGE_RADIUS := Vector2(170, 158)
const RIDGE_HEIGHT := 60.0
const START_CONNECTION_X := -304.0
const ENTRY := Vector2(-23.2, 4.0)
const BRIDGE_EXIT := Vector2(-33.7, 4.0)
const EXTENSION: Array[Vector2] = [
	EDGE, Vector2(-354,20), Vector2(-381,39), GLADE, Vector2(-436,43),
	Vector2(-465,40), Vector2(-501,39), Vector2(-532,33), Vector2(-553,18),
	Vector2(-570,1), Vector2(-580,-13), OUTLOOK,
]
const PLACES := [
	{"id":"west_wood_edge", "name":"Eichenweg", "kind":"wood_edge", "position":[-322.0,0.0,6.0], "content_status":"built_landscape"},
	{"id":"west_wood_glade", "name":"Westliche Lichtung", "kind":"glade", "position":[-405.0,0.0,45.0], "content_status":"built_landscape"},
	{"id":"west_ridge_outlook", "name":"Felsblick über Valdora", "kind":"lookout", "position":[-574.0,0.0,-24.0], "content_status":"built_landscape"},
]


static func landscape_places() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for place: Dictionary in PLACES:
		copy.append(place.duplicate(true))
	return copy


static func route_points() -> PackedVector2Array:
	var points := PackedVector2Array([ENTRY, BRIDGE_EXIT])
	for x: int in range(-39, int(START_CONNECTION_X), -5):
		points.append(Vector2(x, Land.west_track_z(float(x))))
	points.append_array(extension_points())
	return points


static func extension_points() -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(START_CONNECTION_X, Land.west_track_z(START_CONNECTION_X))])
	points.append_array(PackedVector2Array(EXTENSION))
	return points


static func is_near_route(position: Vector2, width: float = 6.0) -> bool:
	if not position.is_finite() or not is_finite(width) or width <= 0.0:
		return false
	if position.x >= START_CONNECTION_X:
		if position.x >= ENTRY.x + width:
			return false
		var z := 4.0 if position.x > BRIDGE_EXIT.x else Land.west_track_z(position.x)
		return absf(position.y-z) < width
	var previous := Vector2(START_CONNECTION_X, Land.west_track_z(START_CONNECTION_X))
	var width_squared := width * width
	for next: Vector2 in EXTENSION:
		var closest := Geometry2D.get_closest_point_to_segment(position, previous, next)
		if closest.distance_squared_to(position) < width_squared:
			return true
		previous = next
	return false


## C1 at the edge, never changes village, quarry, east track or spring heights.
static func ridge_raise(position: Vector2) -> float:
	if absf(position.x - RIDGE_CENTER.x) >= RIDGE_RADIUS.x or absf(position.y - RIDGE_CENTER.y) >= RIDGE_RADIUS.y:
		return 0.0
	var div := ((position - RIDGE_CENTER) / RIDGE_RADIUS).length()
	return RIDGE_HEIGHT * (1.0 - smoothstep(.03, 1.0, div))
