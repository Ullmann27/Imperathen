extends SceneTree
const Materials = preload("res://scripts/rendering/cc0_material_library.gd")
const LandSurface = preload("res://scripts/world/land/land_surface.gd")
const VillageGround = preload("res://scripts/world/village/ground.gdshader")
var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	_check(LandSurface.material_source() == "cc0", "normal project default uses source materials")
	var ids: Array[String] = Materials.available_ids()
	_check(ids == ["fine_grained_wood", "forest_floor", "rock_01"], "exact material family")
	_check(Materials.make_material("missing") == null, "unknown asset rejected")
	_check(Materials.make_material("forest_floor", Vector2.ZERO) == null, "invalid UV metric rejected")
	_check(Materials.terrain_textures("missing").is_empty(), "unknown terrain adapter rejected")
	_check(not Materials.has_resource_set("missing"), "missing source family detected")
	for asset_id: String in ids:
		_check(Materials.has_resource_set(asset_id), asset_id + " complete imported set")
		var material: StandardMaterial3D = Materials.make_material(asset_id)
		_check(material != null, asset_id + " real resource")
		if material == null:
			continue
		_check(material.albedo_texture.get_width() == 1024 and material.normal_texture.get_width() == 1024, asset_id + " actual 1K")
		_check(material.normal_enabled and material.normal_scale == 1.0, asset_id + " normal enabled")
		_check(material.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN, asset_id + " roughness G")
		_check(material.metallic_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_BLUE, asset_id + " metallic B")
		_check(material.ao_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED, asset_id + " AO R")
		_check(material.ao_texture == material.roughness_texture and material.roughness_texture == material.metallic_texture, asset_id + " shared ORM")
		_check(material.get_meta("license") == "CC0-1.0", asset_id + " provenance")
		_check(is_equal_approx(material.uv1_scale.x, 1.0 / float(material.get_meta("physical_width_m"))), asset_id + " physical repeat")
		var terrain: Dictionary = Materials.terrain_textures(asset_id)
		_check(terrain.size() == 2, asset_id + " terrain textures")
		var orm: Image = _image(material.roughness_texture)
		var normal: Image = _image(material.normal_texture)
		var relief: Image = _image(terrain["relief"] as Texture2D)
		_check(normal.has_mipmaps() and orm.has_mipmaps() and relief.has_mipmaps(), asset_id + " real mip chains")
		var rough_min: float = 1.0
		var rough_max: float = 0.0
		var packed_valid: bool = true
		var relief_valid: bool = true
		for y: int in range(32, 1024, 96):
			for x: int in range(32, 1024, 96):
				var pixel: Color = orm.get_pixel(x, y)
				var n: Color = normal.get_pixel(x, y)
				var r: Color = relief.get_pixel(x, y)
				rough_min = minf(rough_min, pixel.g)
				rough_max = maxf(rough_max, pixel.g)
				packed_valid = packed_valid and pixel.r > 0.99 and pixel.b < 0.01
				relief_valid = relief_valid and absf(r.r - n.r) < 0.02 and absf(r.g - n.g) < 0.02 and absf(r.b - pixel.g) < 0.02
		_check(packed_valid, asset_id + " genuine AO/metal pixels")
		_check(rough_max - rough_min > 0.04, asset_id + " genuine roughness variation")
		_check(relief_valid, asset_id + " correct terrain RG/B packing")
		var independent: StandardMaterial3D = Materials.make_material(asset_id)
		material.roughness = 0.2
		_check(independent.roughness == 1.0, asset_id + " independent material instance")
	_test_land_owner()
	print("CC0_MATERIALS_RESULT ", JSON.stringify({"checks": checks, "failures": failures, "renderer": RenderingServer.get_current_rendering_method()}))
	quit(0 if failures.is_empty() else 1)


func _test_land_owner() -> void:
	ProjectSettings.set_setting("imperathen/art/terrain_material_source", "authored")
	var authored: ShaderMaterial = LandSurface.make_terrain()
	var turf: Texture2D = authored.get_shader_parameter("verge_color") as Texture2D
	_check(turf.resource_path == "res://assets/village/look/meadow_sod_color.png", "meadow turf is the default open-land source")
	_check(authored.get_shader_parameter("has_litter") != true, "authored source draws no CC0 forest floor")
	ProjectSettings.set_setting("imperathen/art/terrain_material_source", "cc0")
	var candidate: ShaderMaterial = LandSurface.make_terrain()
	var source: Texture2D = candidate.get_shader_parameter("litter_color") as Texture2D
	_check(candidate.shader == authored.shader, "existing terrain shader retained")
	_check(source != null and source.resource_path == "res://assets/cc0_foundation/forest_floor/albedo.png", "real CC0 forest-floor hookup")
	_check(candidate.get_shader_parameter("has_litter") == true, "forest floor enabled under the wood")
	_check(candidate.get_shader_parameter("verge_color") == turf, "open land keeps the meadow turf with CC0 sources")
	_check(candidate.get_shader_parameter("road_color") == authored.get_shader_parameter("road_color"), "authored road retained")
	_check(is_equal_approx(float(candidate.get_shader_parameter("litter_uv_scale")), 1.0 / 2.1), "forest-floor source metres")
	_check(candidate.get_shader_parameter("scree_pbr") == true, "rock PBR enabled")
	var village: ShaderMaterial = ShaderMaterial.new()
	village.shader = VillageGround
	village.set_shader_parameter("verge_color", turf)
	village.set_shader_parameter("verge_uv_scale", LandSurface.TURF_UV_SCALE)
	LandSurface.dress_village_ground(village)
	_check(village.get_shader_parameter("verge_color") == candidate.get_shader_parameter("verge_color"), "village and region same turf")
	_check(is_equal_approx(float(village.get_shader_parameter("verge_uv_scale")), float(candidate.get_shader_parameter("verge_uv_scale"))), "village and region same UV scale")
	ProjectSettings.set_setting("imperathen/art/terrain_material_source", "authored")
	_check(LandSurface.make_terrain().get_shader_parameter("has_litter") != true, "opt-in reversible for new materials")


func _image(texture: Texture2D) -> Image:
	var result: Image = texture.get_image()
	if result.is_compressed():
		result.decompress()
	return result


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)
