extends SceneTree
## I-00 must stay presentation-only while exposing deterministic cinematic anchors.

const Stage = preload("res://scripts/cinematic/i00_stage.gd")
const Vexillum = preload("res://scripts/cinematic/i00_vexillum.gd")
const Camp = preload("res://scripts/cinematic/i00_camp_scenery.gd")
const Terrain = preload("res://scripts/world/regional_terrain.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	# SceneTree._initialize runs before the root enters the tree. Defer the
	# real integration test instead of weakening the global anchor assertion.
	call_deferred("_run")


func _run() -> void:
	var stage := Stage.new()
	root.add_child(stage)
	_check(stage.is_inside_tree(), "I-00 integration is mounted before global-space queries")
	stage.ensure_built()
	var camp := stage.get_node_or_null("CampScenery") as Node3D
	_check(camp != null and int(camp.get_meta("tent_count", 0)) == 6, "Six authored campaign tents replace the six red boxes")
	var mud := camp.get_node_or_null("MudSurface") as MeshInstance3D
	# Actual generated geometry, not only a stage-height metadata flag.
	var min_clearance := INF
	var buried_at_old_height := 0
	if mud != null and mud.mesh is ArrayMesh:
		var verts: PackedVector3Array = mud.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in verts:
			var world := mud.to_global(vertex)
			var ground := Terrain.surface_height(Vector2(world.x, world.z))
			min_clearance = minf(min_clearance, world.y - ground)
			if world.y - stage.position.y + Stage.OFFSET.y < ground:
				buried_at_old_height += 1
	_check(buried_at_old_height > 0, "Negative control: former y=0 terrain would cover the camp mesh")
	_check(is_finite(min_clearance) and min_clearance >= Camp.TERRAIN_CLEARANCE - 0.01, "Every actual mud vertex clears the regional surface")
	_check(is_equal_approx(stage.position.x, Stage.OFFSET.x) and is_equal_approx(stage.position.z, Stage.OFFSET.z), "Only the presentation elevation changes")
	var apron := camp.get_node_or_null("TerrainApron") as MeshInstance3D
	_check(apron != null and apron.mesh is ArrayMesh and apron.mesh.surface_get_array_len(0) == 6 * Camp.APRON_RINGS * (2 * Camp.GRID_X + 2 * Camp.GRID_Z), "One bounded sloped terrain transition mesh")
	if apron != null and apron.mesh is ArrayMesh:
		var apron_min := INF
		var verts: PackedVector3Array = apron.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in verts:
			var world := apron.to_global(vertex)
			apron_min = minf(apron_min, world.y - Terrain.surface_height(Vector2(world.x, world.z)))
		_check(is_finite(apron_min) and apron_min >= 0.025, "Apron vertices follow the streamed surface without being buried")
	print("I00_TERRAIN_CLEARANCE ", JSON.stringify({"stage_y":stage.position.y,"min_mud_clearance_m":min_clearance,"old_buried_vertices":buried_at_old_height}))
	var puddles := camp.get_node_or_null("RainPuddles") as MeshInstance3D
	_check(mud != null and mud.mesh is ArrayMesh and mud.mesh.surface_get_array_len(0) > 10000, "Textured-by-vertex muddy platform is actual geometry")
	_check(puddles != null and int(puddles.get_meta("puddle_count", 0)) == 12 and puddles.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Rain puddles are one bounded shadow-free scenery batch")
	for i in 6:
		var tent := camp.get_node_or_null("CampaignTent_%02d" % i) as Node3D
		_check(tent != null and int(tent.get_meta("guy_count", 0)) == 4, "Tent has four authored guy ropes")
		if tent:
			var canvas := tent.get_node_or_null("Canvas") as MeshInstance3D
			_check(canvas != null and canvas.mesh is ArrayMesh and canvas.mesh.surface_get_array_len(0) > 700, "Tent owns subdivided, sagging fabric with an open entrance")
	stage.ensure_built()
	_check(stage.find_children("CampScenery", "Node3D", false, false).size() == 1, "Repeated setup does not duplicate scenery")
	var ranks: Node3D = stage.get_node_or_null("LegionBlocks")
	_check(ranks != null and ranks.get_child_count() == 54, "All 54 authored formation slots own actual figures")
	_check(stage._formation.size() == 54 and stage._foreground.size() == 9, "54 animated figures retain the nine authored front-row slots")
	var seen := {}
	var signifers := 0
	for figure: Node3D in stage._formation:
		var source: String = figure.active_model_path
		var row: int = int(figure.get_meta("i00_row", -1))
		_check(row >= 0 and row < Stage.RANK_LODS.size(), "Every real figure has an authored formation row")
		_check(figure.detail == Stage.RANK_LODS[clampi(row, 0, 5)] and figure.body != null and figure.animator != null, "Every row owns its intended real animated LOD")
		_check(source.begins_with("res://assets/characters/frontier_legionary_") or source.begins_with("res://assets/meshy/characters/unit_roman_signifer_"), "Every formation figure uses the installed military asset")
		if figure.body != null:
			var rig_nodes: Array[Node] = figure.body.find_children("*", "Skeleton3D", true, false)
			_check(not rig_nodes.is_empty() and (rig_nodes[0] as Skeleton3D).get_bone_count() > 0, "Every figure contains an actual imported skeleton")
			_check(not figure.body.find_children("*", "MeshInstance3D", true, false).is_empty(), "Every figure contains visible model geometry")
			if source.begins_with("res://assets/characters/frontier_legionary_"):
				_check(figure.body.find_child("FrontierRomanKit", true, false) != null, "Legionaries retain their imported Roman equipment")
		var slot: int = figure.get_meta("i00_slot")
		_check(slot >= 0 and slot < 54 and not seen.has(slot), "All 54 formation slots are distinct and in range")
		seen[slot] = true
		if source.contains("unit_roman_signifer"):
			signifers += 1
			_check(figure.body.find_child("MeshyEquipment_gear_roman_signum",true,false) != null, "Meshy signifer has its imported hand-attached signum")
	_check(signifers == 1, "The existing Meshy standard bearer is used once, not as the whole legion")
	_check(seen.size() == 54, "No authored formation slot is missing or duplicated")
	_check(stage._standards.size() == 3, "All three stands use woven cloth rather than a solid slab")
	for banner in stage._standards:
		_check(banner.cloth.mesh is ArrayMesh and banner.cloth.mesh.surface_get_array_len(0) > 500, "Cloth has a tessellated deformation surface")
		_check(banner.cloth.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "The cloth participates in lighting and shadows")
		if OS.get_environment("IMPERATHEN_REQUIRE_I00_VEXILLUM") == "1" or FileAccess.file_exists(Vexillum.ASSET) or ResourceLoader.exists(Vexillum.ASSET, "PackedScene"):
			_check(banner.imported and banner.textile.get_shader_parameter("use_atlas") == true, "Installed/required Blender GLB must bind its real textile atlas")
			_check(Vexillum.has_original_textile(banner.cloth), "Installed cloth has a deformable UV mesh and genuine textile material")
	# The procedural mesh is intentionally available for missing assets, but
	# cannot be counted as an original Blender export.
	var invalid := MeshInstance3D.new()
	invalid.mesh = Vexillum._cloth_mesh()
	_check(not Vexillum.has_original_textile(invalid), "Geometry without a baked textile cannot masquerade as an imported original")
	invalid.free()
	_check(not Vexillum.has_original_textile(null), "Missing cloth is rejected without a runtime error")
	var front = stage._standards[0]
	_check(front.global_position.is_equal_approx(stage.anchor("i00_standard")), "Opening shot is anchored to the real standard")
	var rest := Vector3(0,Vexillum.TOP,Vexillum.FRONT)
	_check(Vexillum.displaced(rest,Vector2(.5,0),1.0).is_equal_approx(rest), "The sewn top edge cannot leave the crossbar")
	var hem := Vector3(0,Vexillum.TOP-Vexillum.HEIGHT,Vexillum.FRONT)
	var fold_a := Vexillum.displaced(hem,Vector2(.5,1),0.0)
	var fold_b := Vexillum.displaced(hem,Vector2(.5,1),.6)
	_check(fold_a.distance_to(fold_b) > .005 and fold_a.distance_to(hem) < .20 and fold_b.distance_to(hem) < .20, "Hem moves in a bounded wind fold")
	var figure := stage._formation[0] as Node3D
	var rig: Skeleton3D = figure._motion.skeleton
	var head: int = rig.find_bone("Head") if rig != null else -1
	_check(head >= 0, "The actual first legionary has a measurable head bone")
	var pose_before := rig.get_bone_global_pose(head) if head >= 0 else Transform3D.IDENTITY
	var before: float = stage._legion_clock
	stage._process(0.5)
	_check(stage._legion_clock > before,"Cinematic formation advances its measured idle phase")
	if head >= 0:
		_check(not rig.get_bone_global_pose(head).is_equal_approx(pose_before), "The actual imported legionary bone changes with presentation time")
	stage.hide()
	before = stage._legion_clock
	stage._process(1.0/60.0)
	_check(stage._legion_clock == before,"Hidden cinematic formations stop their presentation clock")
	stage.show()
	stage.set_presentation_paused(true)
	var wind_before: float = front.textile.get_shader_parameter("wind_seconds")
	stage._process(.5)
	_check(is_equal_approx(float(front.textile.get_shader_parameter("wind_seconds")),wind_before), "Pause freezes cloth animation")
	stage.set_presentation_paused(false)
	stage._process(.5)
	_check(not is_equal_approx(float(front.textile.get_shader_parameter("wind_seconds")),wind_before), "Resume continues the wind clock")
	var rain := stage.get_node_or_null("Rain") as GPUParticles3D
	_check(rain != null and rain.amount >= 700 and rain.lifetime > 1.0, "The Aquileia cold open owns a real rain layer")
	_check(stage.find_child("Caesar", true, false) == null and stage.find_child("Labienus", true, false) == null, "Both historical voices remain uncast")
	var actual_figures := 0
	var officer_figures := 0
	for node: Node in stage.find_children("*", "Node3D", true, false):
		if node.has_method("sample_pose"):
			actual_figures += 1
			if str(node.get("active_model_path")).contains("frontier_officer_"):
				officer_figures += 1
	_check(actual_figures == 54, "The only character bodies in I-00 are the real authored formation")
	_check(officer_figures == 0, "The rejected frontier officer family is not instantiated, even hidden")
	var anchors := ["i00_standard","i00_legions","i00_caesar","i00_labienus","i00_road","i00_listening_ranks","i00_standard_bearer_ranks"]
	var positions: Array[Vector3] = []
	for key: String in anchors:
		var at: Vector3 = stage.anchor(key)
		_check(at.is_finite(), "Cinematic anchor is finite: " + key)
		positions.append(at)
	_check(positions[1] != positions[2] and positions[2] != positions[3], "Legion and commander compositions use distinct anchors")
	var authority_nodes := stage.find_children("*", "CollisionObject3D", true, false)
	_check(authority_nodes.is_empty(), "I-00 contains no collision, combat or gameplay authority")
	stage.queue_free()
	print("I00_STAGE_RESULT checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + failure)
	print("I00_STAGE_PASS" if failures.is_empty() else "I00_STAGE_FAIL")
	quit(0 if failures.is_empty() else 1)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
