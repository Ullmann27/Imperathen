extends RefCounted
## Materials of the shared Valdora ground (land_surface.gdshaderinc): village
## ground, streamed terrain, backdrop hills and far relief. One list of these
## materials receives the season and the environment's haze together.

const TERRAIN_SHADER = preload("res://scripts/world/land/terrain.gdshader")
const TRACK_SHADER = preload("res://scripts/world/land/cart_track.gdshader")
const TRACK_COLOR = preload("res://assets/village/track_color.png")
static var _track: ShaderMaterial
const FAR_SHADER = preload("res://scripts/world/land/far_relief.gdshader")
const CC0Materials = preload("res://scripts/rendering/cc0_material_library.gd")
const SHARED := ["road_color", "road_relief", "verge_color", "verge_relief", "verge_uv_scale"]
## Snow line of the far mountains per season (spring, summer, autumn, winter), metres.
const SNOWLINE_M := [1750.0, 2350.0, 2050.0, 700.0]
## Share of the haze that high, distant relief keeps at most: thicker air
## hides more of the mountains (cap = base + density * slope, clamped).
const HAZE_CAP_BASE := 0.46
const HAZE_CAP_PER_DENSITY := 95.0


## Meadow turf of all open land (blades, dry strands, clover; from
## tools/world/village_look_textures.py), the same as the village verge.
const TURF_COLOR = preload("res://assets/village/look/meadow_sod_color.png")
const TURF_RELIEF = preload("res://assets/village/look/meadow_sod_relief.png")
const TURF_UV_SCALE := 0.31
## Mean colour of TURF_COLOR, for ground that no village ground follows.
const TURF_MEAN := Color(0.376, 0.376, 0.227)


static func _dress(material: ShaderMaterial) -> ShaderMaterial:
	material.set_shader_parameter("road_color", preload("res://assets/village/track_color.png"))
	material.set_shader_parameter("verge_color", TURF_COLOR)
	material.set_shader_parameter("road_relief", preload("res://assets/village/track_relief.png"))
	material.set_shader_parameter("verge_relief", TURF_RELIEF)
	material.set_shader_parameter("verge_uv_scale", TURF_UV_SCALE)
	material.set_shader_parameter("verge_mean", TURF_MEAN)
	material.set_shader_parameter("macro_field", preload("res://assets/landscape/terrain_macro.png"))
	return material


## Source selection; the existing terrain/collision owner remains authoritative.
static func material_source() -> String:
	var configured: String = str(ProjectSettings.get_setting("imperathen/art/terrain_material_source", "authored"))
	if OS.get_cmdline_user_args().has("--cc0-terrain-materials"):
		configured = "cc0"
	if OS.get_cmdline_user_args().has("--authored-terrain-materials"):
		configured = "authored"
	if configured == "cc0" and (not CC0Materials.has_resource_set("forest_floor") or not CC0Materials.has_resource_set("rock_01")):
		return "authored"
	return "cc0" if configured == "cc0" else "authored"


## The CC0 forest floor lies under the wooded slopes of the streamed terrain;
## the open land keeps the green meadow turf in both source selections.
static func _apply_source_materials(material: ShaderMaterial) -> void:
	if material_source() != "cc0":
		return
	var sources: Dictionary = CC0Materials.terrain_textures("forest_floor")
	if sources.is_empty():
		push_error("CC0 terrain requested, but source textures unavailable")
		return
	material.set_shader_parameter("litter_color", sources["color"])
	material.set_shader_parameter("litter_relief", sources["relief"])
	var entry: Dictionary = CC0Materials.catalog()["materials"]["forest_floor"]
	material.set_shader_parameter("litter_uv_scale", 1.0 / float(entry["physical_width_m"]))
	material.set_shader_parameter("has_litter", true)


## Streamed terrain and backdrop hills.
static func make_terrain() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TERRAIN_SHADER
	material.set_shader_parameter("scree_color", preload("res://assets/landscape/scree_color.png"))
	if material_source() == "cc0":
		var rock: Dictionary = CC0Materials.terrain_textures("rock_01")
		if not rock.is_empty():
			var entry: Dictionary = CC0Materials.catalog()["materials"]["rock_01"]
			material.set_shader_parameter("scree_color", rock["color"])
			material.set_shader_parameter("scree_relief", rock["relief"])
			material.set_shader_parameter("scree_uv_scale", 1.0 / float(entry["physical_width_m"]))
			material.set_shader_parameter("scree_pbr", true)
	_dress(material)
	_apply_source_materials(material)
	return material


static func make_far() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FAR_SHADER
	return _dress(material)


## Adds the shared inputs to the village ground material.
static func dress_village_ground(material: ShaderMaterial) -> void:
	material.set_shader_parameter("macro_field", preload("res://assets/landscape/terrain_macro.png"))
	material.set_shader_parameter("bed_color", preload("res://assets/landscape/brook_bed.png"))


## The village ground decides the turf and earth textures; the other land
## materials follow it, including the turf's mean colour for the distance.
static func follow_village_ground(ground: ShaderMaterial, others: Array) -> void:
	var verge := ground.get_shader_parameter("verge_color") as Texture2D
	var mean := TURF_MEAN
	if verge != null and verge.get_image() != null:
		var image := verge.get_image()
		if image.is_compressed():
			image.decompress()
		image.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		mean = image.get_pixel(0, 0)
	var all: Array = [ground]
	all.append_array(others)
	for material: ShaderMaterial in all:
		material.set_shader_parameter("verge_mean", mean)
		if material != ground:
			for key: String in SHARED:
				material.set_shader_parameter(key, ground.get_shader_parameter(key))


static func apply_season(materials: Array, season: int, tint: Color) -> void:
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("season_tint", tint)
		material.set_shader_parameter("snowline", SNOWLINE_M[posmod(season, 4)])


## Copies the environment's fog into the shader haze. horizon is the sky
## colour at the horizon (aerial perspective blends the fog towards it).
static func sync_haze(materials: Array, environment: Environment, horizon: Color) -> void:
	var density := 0.0
	var color := Color.BLACK
	var height := 0.0
	var height_density := 0.0
	if environment != null and environment.fog_enabled and environment.fog_mode == Environment.FOG_MODE_EXPONENTIAL:
		density = environment.fog_density
		color = (environment.fog_light_color.srgb_to_linear() * environment.fog_light_energy) \
			.lerp(horizon.srgb_to_linear(), clampf(environment.fog_aerial_perspective, 0.0, 1.0))
		height = environment.fog_height
		height_density = environment.fog_height_density
	var cap := clampf(HAZE_CAP_BASE + density * HAZE_CAP_PER_DENSITY, 0.0, 1.0)
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("haze_color", Vector3(color.r, color.g, color.b))
		material.set_shader_parameter("haze_density", density)
		material.set_shader_parameter("haze_height", height)
		material.set_shader_parameter("haze_height_density", height_density)
		material.set_shader_parameter("haze_cap", cap)


## One shared material for all regional cart-track strips, so weather can
## lay snow on them (cart_track.gdshader).
static func track_material() -> ShaderMaterial:
	if _track == null:
		_track = ShaderMaterial.new()
		_track.shader = TRACK_SHADER
		_track.set_shader_parameter("track_color", TRACK_COLOR)
	return _track


static func set_track_snow(cover: float) -> void:
	track_material().set_shader_parameter("snow_cover", clampf(cover, 0.0, 1.0))
