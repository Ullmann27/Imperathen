extends RefCounted
## Real CC0 surfaces using the existing AO/Roughness/Metallic contract.
const ROOT: String = "res://assets/cc0_foundation/"


static func catalog() -> Dictionary:
	if not FileAccess.file_exists(ROOT + "catalog.json"):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "catalog.json"))
	if not parsed is Dictionary:
		return {}
	var result: Dictionary = parsed
	return result if result.get("schema_version") == 1 and result.get("license") == "CC0-1.0" else {}


static func available_ids() -> Array[String]:
	var result: Array[String] = []
	var entries: Dictionary = catalog().get("materials", {})
	for asset_id: String in entries:
		result.append(asset_id)
	result.sort()
	return result


static func has_resource_set(asset_id: String) -> bool:
	var entries: Dictionary = catalog().get("materials", {})
	if not entries.has(asset_id):
		return false
	for file_name: String in ["albedo.png", "normal.png", "orm.png", "terrain_relief.png"]:
		if not ResourceLoader.exists(ROOT + asset_id + "/" + file_name):
			return false
	return true


## surface_size_m is the metric span of UV 0..1. Metre UVs use Vector2.ONE.
static func make_material(asset_id: String, surface_size_m: Vector2 = Vector2.ONE) -> StandardMaterial3D:
	var entries: Dictionary = catalog().get("materials", {})
	if not entries.has(asset_id) or not surface_size_m.is_finite() or surface_size_m.x <= 0.0 or surface_size_m.y <= 0.0:
		return null
	var entry: Dictionary = entries[asset_id]
	var width_m: float = float(entry.get("physical_width_m", 0.0))
	if not is_finite(width_m) or width_m <= 0.0:
		return null
	var folder: String = ROOT + asset_id + "/"
	var albedo: Texture2D = load(folder + "albedo.png") as Texture2D
	var normal: Texture2D = load(folder + "normal.png") as Texture2D
	var orm: Texture2D = load(folder + "orm.png") as Texture2D
	if albedo == null or normal == null or orm == null:
		return null
	var result: StandardMaterial3D = StandardMaterial3D.new()
	result.resource_name = "CC0_" + asset_id
	result.albedo_texture = albedo
	result.normal_enabled = true
	result.normal_texture = normal
	result.normal_scale = 1.0
	result.roughness = 1.0
	result.roughness_texture = orm
	result.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	result.metallic = 1.0
	result.metallic_texture = orm
	result.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	result.ao_enabled = true
	result.ao_texture = orm
	result.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	result.uv1_scale = Vector3(surface_size_m.x / width_m, surface_size_m.y / width_m, 1.0)
	result.set_meta("source_page", entry.get("source_page", ""))
	result.set_meta("license", "CC0-1.0")
	result.set_meta("physical_width_m", width_m)
	return result


## Existing land shaders require normal RG plus roughness B, not ORM.
static func terrain_textures(asset_id: String) -> Dictionary:
	var entries: Dictionary = catalog().get("materials", {})
	if not entries.has(asset_id):
		return {}
	var folder: String = ROOT + asset_id + "/"
	var albedo: Texture2D = load(folder + "albedo.png") as Texture2D
	var relief: Texture2D = load(folder + "terrain_relief.png") as Texture2D
	return {"color": albedo, "relief": relief} if albedo != null and relief != null else {}
