extends Node3D
## Scene/geometry projection only. Existing VillagePopulation and WorldModel
## continue to own resident identity, activity, physical observations and saves.

const Catalog = preload("res://scripts/world/village/authored_workplace_catalog.gd")
const VertexColors = preload("res://scripts/visuals/gltf_vertex_colors.gd")
var sites: Dictionary = {}
var build_errors: Array[String] = []
var build_succeeded: bool = false
var quality: String = "balanced"
var entry_apron: StaticBody3D


func build() -> bool:
	if build_succeeded:
		return true
	build_errors.clear()
	var prepared: Array[Node3D] = []
	for item: Dictionary in Catalog.SITES:
		var id: String = item["id"]
		var path: String = Catalog.scene_path(id)
		if not ResourceLoader.exists(path):
			build_errors.append("Missing offline workplace bake: " + path)
			continue
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			build_errors.append("Workplace scene is not a PackedScene: " + path)
			continue
		var instance: Node3D = packed.instantiate() as Node3D
		if instance == null:
			build_errors.append("Workplace scene root is not Node3D: " + id)
			continue
		prepared.append(instance)
		if instance.get_meta("source_sha256","")!=item["source_sha256"] or int(instance.get_meta("source_triangles",0))!=int(item["triangles"]) or int(instance.get_meta("layout_transform_count",-1))!=Catalog.layout_translations(id).size():
			build_errors.append("Baked workplace source/layout contract differs: "+id)
		instance.name = id
		instance.position = item["at"]
		instance.rotation.y = float(item["yaw"])
		instance.set_meta("workplace_id", id)
		instance.set_meta("source_model", Catalog.source_path(id))
		instance.set_meta("source_sha256", item["source_sha256"])
		instance.set_meta("resident_id", item["resident"])
		var bodies: Array[Node] = instance.find_children("*", "StaticBody3D", true, false)
		if bodies.size() != 1:
			build_errors.append("Workplace must have one exact static collision body: " + id)
		else:
			var body: StaticBody3D = bodies[0] as StaticBody3D
			var shape: CollisionShape3D = body.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if body.collision_layer != 1 or shape == null or not shape.shape is ConcavePolygonShape3D:
				build_errors.append("Invalid authored workplace collision: " + id)
			elif (shape.shape as ConcavePolygonShape3D).get_faces().size()!=int(item["triangles"])*3:
				build_errors.append("Authored workplace collision lost source triangles: "+id)
		var colors: Dictionary = VertexColors.apply_to_scene(instance)
		if not bool(colors.get("passed", false)):
			build_errors.append("Original glTF color binding failed: " + id + " " + str(colors.get("errors", [])))
	if not build_errors.is_empty() or prepared.size() != Catalog.SITES.size():
		for instance: Node3D in prepared:
			instance.free()
		for error: String in build_errors:
			push_error(error)
		return false
	entry_apron = _make_entry_apron(prepared[0])
	if entry_apron == null:
		for instance: Node3D in prepared:
			instance.free()
		return false
	for instance: Node3D in prepared:
		add_child(instance)
		sites[String(instance.name)] = instance
	add_child(entry_apron)
	build_succeeded = true
	set_quality(quality)
	return true


func site_node(id: String) -> Node3D:
	return sites.get(id) as Node3D


func set_quality(profile: String) -> void:
	if profile not in ["low", "balanced", "high", "very_high"]:
		return
	quality = profile
	for child: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if profile == "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _make_entry_apron(taberna: Node3D) -> StaticBody3D:
	# One visible board ramp joins the original 15-cm stone threshold. Original
	# building triangles remain untouched; mesh and collision share a transform.
	var wood_source: MeshInstance3D = taberna.get_node("OriginalVisuals").find_child("TAB_Table_00",true,false) as MeshInstance3D
	if wood_source == null or wood_source.get_active_material(0)==null:
		build_errors.append("Original Taberna timber material is missing for its entrance apron")
		push_error(build_errors[-1])
		return null
	var rise: float = 0.15
	var run: float = 1.10
	var thickness: float = 0.06
	var pitch: float = atan2(rise,run)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TabernaEntryApron"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Catalog.TABERNA_ORIGIN+Vector3(0.0,rise*0.5-thickness*0.5*cos(pitch),5.15-thickness*0.5*sin(pitch))
	body.rotation.x = pitch
	var size: Vector3 = Vector3(1.50,thickness,Vector2(run,rise).length())
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.name = "TimberBoards"
	visual.mesh = mesh
	visual.material_override = wood_source.get_active_material(0)
	body.add_child(visual)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body
