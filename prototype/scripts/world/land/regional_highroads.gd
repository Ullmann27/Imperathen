extends RefCounted
## Shared survey for the cart tracks and their map lines. The bridge owns its deck.
const Relief := preload("res://scripts/world/land/regional_relief.gd")
const EAST_FORK := Vector2(250,100)
static var _paths := {}
static var _segments: Array = []

static func paths(pois: Array) -> Dictionary:
	if not _paths.is_empty(): return _paths
	var centers := {}
	for place: Dictionary in pois:
		centers[place.id] = Vector2(place.position[0],place.position[2])
	var bridge := Relief.BRIDGE
	var farm: Vector2 = centers.western_farm
	var quarry: Vector2 = centers.eastern_quarries
	var ripa: Vector2 = centers.river_town
	var east := bridge+Vector2(52,0)
	_paths["willow_station__western_farm"] = PackedVector2Array([EAST_FORK,Vector2(290,180),Vector2(260,315),Vector2(-140,405),Vector2(-670,356),farm+Vector2(-1,87),farm+Vector2(-1,43)])
	_paths["willow_station__river_bridge"] = PackedVector2Array([EAST_FORK,Vector2(396,280),Vector2(520,645),Vector2(454,1010),Vector2(592,1400),bridge+Vector2(-138,-78),bridge-Vector2(82,0),bridge-Vector2(52,0),bridge])
	_paths["river_bridge__eastern_quarries"] = PackedVector2Array([bridge,east,bridge+Vector2(125,0),Vector2(1260,1520),Vector2(2380,1540),Vector2(3800,1070),Vector2(5600,1180),Vector2(7050,690),Vector2(8650,760),quarry+Vector2(-180,54),quarry+Vector2(-44,2)])
	var towpath := PackedVector2Array([bridge,east,bridge+Vector2(126,56)])
	for z in range(1950,int(ripa.y)-120,120):
		var setback := 156+39*sin(float(z)*.0019)
		towpath.append(Vector2(Relief.river_x(z)+setback,z))
	towpath.append_array(PackedVector2Array([ripa+Vector2(86,-84),ripa+Vector2(93,56),ripa+Vector2(29,60),ripa+Vector2(29,45)]))
	_paths["river_bridge__river_town"] = towpath
	for path: PackedVector2Array in _paths.values():
		for i in range(1,path.size()):
			if path[i]==bridge or path[i-1]==bridge: continue
			_segments.append([path[i-1],path[i]])
	return _paths

static func segments(pois: Array) -> Array:
	paths(pois)
	return _segments
