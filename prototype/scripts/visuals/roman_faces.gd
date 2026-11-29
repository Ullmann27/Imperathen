extends RefCounted
## Close-up shape controls baked on the existing frontier models in Blender.
## Each mesh stays shared. Only instance weights change, once per materialization.
const ResidentLook := preload("res://scripts/visuals/resident_look.gd")
const PARENTS := ["julia", "silvanus"]
const FEATURES := [&"CastJaw",&"CastBridge",&"CastCheeks",&"CastHair"]

# The original photographic atlas and its roughness/normal maps stay attached.
const COMPLEXIONS := [Color(1.00,.99,.97),Color(.96,.92,.89),Color(.91,.86,.80),
	Color(.85,.76,.68),Color(.78,.68,.59),Color(.71,.59,.51),Color(.65,.53,.46)]


static func apply(model: Node3D, seed_value: int, look: Dictionary = {}) -> void:
	var parent := str(look.get("id", "")) in PARENTS
	# Capability, not story-name, chooses the complete authored layer.
	# Legacy Cast-only families and owner Meshy faces keep their old path.
	if not look.is_empty() and str(look.get("kind","")) in ["civilian_man","civilian_woman","elder"]:
		var body := model.find_child("HeroBody",true,false) as MeshInstance3D
		var full := body != null and body.mesh != null
		if full:
			for key: String in ["ID_NoseWidth","ID_JawWidth","ID_EyeDepth","ID_Age","ID_Heavy"]:
				if body.find_blend_shape_by_name(key)<0:
					full=false
					break
		var identity_piece := "IdentityHairBound" if look.get("kind") == "civilian_woman" else "IdentityBeard"
		if full and model.find_child(identity_piece,true,false) is MeshInstance3D:
			var tier := 0
			var source_path := model.scene_file_path.get_file().get_basename()
			if source_path.get_slice_count("_")>1:
				tier=clampi(int(source_path.get_slice("_",source_path.get_slice_count("_")-1)),0,3)
			ResidentLook.apply(model,look,tier)
			return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var traits := PackedFloat32Array()
	for feature in FEATURES:
		traits.append(rng.randf_range(-0.92, 0.98))
	var complexion := rng.randi_range(0,COMPLEXIONS.size()-1)
	var skin_tint: Color = COMPLEXIONS[complexion]
	if not look.is_empty():
		# Map only the catalog values supported by the currently shipped GLBs.
		# The full ID_* shape set requires a separate verified model export.
		var authored: Dictionary = look.get("face", {})
		var hair: Dictionary = look.get("hair", {}).get("keys", {})
		traits[0] = clampf(float(authored.get("ID_JawWidth", traits[0])), -0.92, 0.98)
		traits[1] = clampf(float(authored.get("ID_NoseBridge", traits[1])), -0.92, 0.98)
		traits[2] = clampf(float(authored.get("ID_Cheeks", traits[2])), -0.92, 0.98)
		# The legacy CastHair key sweeps and raises the crest; a negative
		# random weight moves the authored hair into the scalp. A named
		# identity without an explicit volume request keeps the base shape.
		traits[3] = clampf(float(hair.get("HAIR_Volume", 0.0)), 0.0, 0.98)
		skin_tint = look.get("skin", {}).get("tone", skin_tint)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		if part.name == &"HeroBody" and part.mesh.get_surface_count() > 0:
			# Imported body meshes may carry several material surfaces. A
			# node-wide override would replace their clothing/eyes/details
			# with the first skin material and its unrelated UV atlas.
			var skin_indices: Array[int] = []
			for surface_index: int in range(part.mesh.get_surface_count()):
				var source := part.mesh.surface_get_material(surface_index) as StandardMaterial3D
				if source != null and source.resource_name in ["FrontierSkin", "HeroSkin"]:
					skin_indices.append(surface_index)
			# Preserve the original single-surface CastJaw legacy contract.
			if skin_indices.is_empty() and part.mesh.get_surface_count() == 1 and part.find_blend_shape_by_name(&"CastJaw") >= 0:
				skin_indices.append(0)
			for surface_index: int in skin_indices:
				var surface := part.mesh.surface_get_material(surface_index) as StandardMaterial3D
				if surface == null:
					continue
				var finish: ShaderMaterial = ResidentLook.parent_skin(look, surface) if parent else null
				if finish != null:
					_set_skin_material(part, surface_index, finish)
				else:
					_apply_skin(part, surface_index, skin_tint)
		for index in FEATURES.size():
			var slot := part.find_blend_shape_by_name(FEATURES[index])
			if slot >= 0:
				part.set_blend_shape_value(slot, traits[index])

static func _apply_skin(part: MeshInstance3D, surface_index: int, tint: Color) -> void:
	var source := part.mesh.surface_get_material(surface_index) as StandardMaterial3D
	if source == null:
		return
	var key := "legio_complexion_" + tint.to_html(false)
	var cached: Variant = source.get_meta(key) if source.has_meta(key) else null
	var finish: StandardMaterial3D = cached.get_ref() as StandardMaterial3D if cached is WeakRef else cached as StandardMaterial3D
	if not finish:
		finish = source.duplicate() as StandardMaterial3D
		# A duplicated source can copy its metadata. Never retain earlier
		# material variants through a chain of copied cache entries.
		for entry: StringName in finish.get_meta_list():
			if str(entry).begins_with("legio_complexion_") or str(entry).begins_with("legio_surface_finish_"):
				finish.remove_meta(entry)
		finish.albedo_color *= tint
		source.set_meta(key,weakref(finish))
	_set_skin_material(part, surface_index, finish)


static func _set_skin_material(part: MeshInstance3D, surface_index: int, finish: Material) -> void:
	# Single-surface production skins keep the original safe node override.
	# In particular this replaces the soldier's previous global colour tint,
	# and preserves the original atlas contract and teardown ordering.
	if part.mesh.get_surface_count() == 1:
		part.material_override = finish
		return
	# On genuine multi-surface imports the material is owned by the shared
	# original surface as well as by the instance. This prevents the renderer
	# from seeing a freed material RID during instance destruction. The
	# retention is scoped to the source resource, not a global actor cache.
	var source := part.mesh.surface_get_material(surface_index)
	if source == null:
		return
	var hold_key := "legio_surface_finish_" + str(finish.get_instance_id()).replace("-", "n")
	if not source.has_meta(hold_key):
		source.set_meta(hold_key, finish)
	part.set_surface_override_material(surface_index, finish)
