extends SceneTree
## Native Godot policy test, no Runway binaries or gameplay claims required.
const Loader := preload("res://scripts/world/runway3d_quality_loader.gd")
var checks := 0
var failures: Array[String] = []


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("RUNWAY3D_LOD_POLICY_FAIL: " + label)


func _initialize() -> void:
	_check(Loader.IDS.size() == 9, "Nine unique source actors")
	_check(Loader.IDS.size() == Loader.IDS.duplicate().size(), "All sources listed")
	var observed := {}
	for slug: String in Loader.IDS:
		observed[slug] = true
		_check(Loader.path_for(slug, "very_high", 0.0).ends_with(slug + ".glb"),
			"Ultra near uses original mesh: " + slug)
		_check(Loader.path_for(slug, "very_high", 20.0).ends_with(slug + "_lod1.glb"),
			"Ultra middle distance drops the original mesh: " + slug)
		_check(Loader.path_for(slug, "high", 0.0).ends_with(slug + "_lod1.glb"),
			"High saves geometry near the camera: " + slug)
		_check(Loader.path_for(slug, "balanced", 0.0).ends_with(slug + "_lod2.glb"),
			"Balanced retains the model with reduced triangles: " + slug)
		_check(Loader.path_for(slug, "low", 1.0).ends_with(slug + "_lod2.glb"),
			"Low cannot load original high polygon mesh: " + slug)
	_check(observed.size() == 9, "All nine source identifiers distinct")
	_check(Loader.lod_index("very_high", 40.0) == 2, "Distance culls originals")
	_check(Loader.lod_index("high", 40.0) == 2, "High far distance reduced")
	_check(Loader.lod_index("very_high", INF) == 2, "Invalid distance cannot request Ultra")
	_check(Loader.lod_index("very_high", -1.0) == 2, "Negative distance cannot request Ultra")
	_check(Loader.lod_index("unexpected", 0.0) == 2, "Unknown preset defaults conservatively")
	_check(Loader.path_for("unregistered", "very_high", 0.0).is_empty(),
		"Unknown source cannot load any GLB")
	var stage := Node3D.new()
	root.add_child(stage)
	var missing: Node3D = Loader.create_visual(stage, "valdora_well", "balanced", 4.0)
	_check(missing == null and stage.get_child_count() == 0,
		"Missing GLB cannot be silently replaced or overwrite original well")
	Loader.clear_cache()
	stage.free()
	print("RUNWAY3D_LOD_POLICY_RESULT checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("RUNWAY3D_LOD_POLICY_PASS")
		quit(0)
	else:
		quit(1)
