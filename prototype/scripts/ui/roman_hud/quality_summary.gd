extends RefCounted
## Human-readable graphics explanations derived from the exact game profiles.
## No GPU performance, temperature, or Fold7 FPS values are invented here.

const PROFILE_PATH := "res://assets/quality_profiles.json"
const ORDER := ["low", "balanced", "high", "very_high"]
static var _cache: Dictionary = {}


static func profile_info(id: String) -> Dictionary:
	if id not in ORDER:
		return {}
	if _cache.is_empty() and FileAccess.file_exists(PROFILE_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
		if parsed is Dictionary:
			_cache = parsed
	if _cache.is_empty():
		return {}
	var profiles: Variant = _cache.get("profiles", {})
	if not profiles is Dictionary:
		return {}
	var entry: Variant = profiles.get(id, {})
	return entry if entry is Dictionary else {}


static func explain(id: String) -> String:
	var data := profile_info(id)
	if data.is_empty():
		return "Grafikprofil nicht verfügbar. Bestehende Einstellungen bleiben erhalten."
	var name := str(data.get("label", id))
	var pixels: int = int(data.get("max_3d_pixels", 0))
	var aa: int = int(data.get("msaa_samples", 0))
	var shadow: int = int(data.get("shadow_distance_metres", 0))
	var anti_alias := "ohne MSAA" if aa == 0 else "%d× MSAA" % aa
	var megapixels := "%.2f Mio." % (float(pixels) / 1000000.0)
	return "%s · maximal %s 3D-Pixel · %s · Schatten bis %d m. Profilvorgaben, keine gemessenen FPS." % [name, megapixels, anti_alias, shadow]


static func can_preview(id: String) -> bool:
	return not profile_info(id).is_empty()
