extends RefCounted
## Opt-in 3D source selector for a VERIFIED Runway asset pack.
## Never auto-replaces Valdora mission objects, colliders or authored residents.
## Caller must supply the actual camera distance and preserve physical placement.

const IDS := [
	"valdora_farmhouse_a", "valdora_forge", "valdora_taberna",
	"valdora_granary", "valdora_domus", "valdora_well",
	"valdora_market_stall", "legion_tent", "supply_cart"
]
const PROFILE_FLOOR := {"very_high": 0, "high": 1, "balanced": 2, "low": 2}
const SUFFIXES := ["", "_lod1", "_lod2"]
static var _scenes: Dictionary = {}


static func lod_index(profile: String, distance_m: float) -> int:
	# Malformed camera distances may not request full original high-poly data.
	if not is_finite(distance_m) or distance_m < 0.0:
		return 2
	var base: int = int(PROFILE_FLOOR.get(profile, 2))
	# Keep the original close-up only for Ultra and only within 14 m.
	# Distant originals must be cheaper regardless of the phone's preset.
	if distance_m > 36.0:
		return 2
	if distance_m > 14.0:
		return maxi(base, 1)
	return base


static func path_for(slug: String, profile: String, distance_m: float) -> String:
	if not slug in IDS:
		return ""
	return "res://assets/runway3d/" + slug + SUFFIXES[lod_index(profile, distance_m)] + ".glb"


static func create_visual(parent: Node3D, slug: String, profile: String, distance_m: float) -> Node3D:
	# Missing source assets are an explicit blocked import, never fabricated
	# substitutes. In particular the existing well animation remains in charge.
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var path := path_for(slug, profile, distance_m)
	if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"):
		return null
	var packed: PackedScene = _scenes.get(path) as PackedScene
	if packed == null:
		packed = load(path) as PackedScene
		if packed == null:
			return null
		_scenes[path] = packed
	var visual := packed.instantiate() as Node3D
	if visual == null:
		return null
	visual.name = "RunwayVisual_" + slug
	visual.set_meta("runway_source", slug)
	visual.set_meta("runway_imported_lod", lod_index(profile, distance_m))
	visual.set_meta("gameplay_authority", "visual_only_until_explicit_collider_and_mission_qa")
	parent.add_child(visual)
	return visual


static func clear_cache() -> void:
	_scenes.clear()
