extends SceneTree
## Offline build. Defaults to exact collision; an explicit profile enables
## conservative proxies. Full-detail validation geometry stays separate.

const CHARACTER: PackedScene = preload("res://scenes/character_core/imperathen_character.tscn")
const CollisionBuilder = preload("res://collision_mesh_builder.gd")
var _errors: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _save(resource: Resource, path: String) -> void:
	var result: Error = ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_CHANGE_PATH)
	if result != OK:
		_errors.append("ResourceSaver failed: %s (%d)" % [path, result])
	else:
		resource.take_over_path(path)


func _run() -> void:
	var packed: PackedScene = load("res://assets/valdora_taberna_01.glb") as PackedScene
	if packed == null:
		push_error("Taberna asset is not an imported PackedScene")
		quit(1)
		return
	var world: Node3D = Node3D.new()
	world.name = "TabernaWorld"
	root.add_child(world)
	var visual: Node3D = packed.instantiate() as Node3D
	visual.name = "Visuals"
	world.add_child(visual)
	visual.owner = world
	var faces: PackedVector3Array = PackedVector3Array()
	var entries: Array[Dictionary] = []
	var meshes: int = 0
	for node: Node in visual.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh == null:
			continue
		meshes += 1
		var mesh_faces: PackedVector3Array = PackedVector3Array()
		for vertex: Vector3 in instance.mesh.get_faces():
			mesh_faces.append(instance.global_transform * vertex)
		faces.append_array(mesh_faces)
		entries.append({"name": String(instance.name), "faces": mesh_faces})
	if meshes != 116 or faces.size() != 75818 * 3:
		_errors.append("Unexpected Taberna geometry: %d meshes, %d triangles" % [meshes, faces.size() / 3])
	var reference: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	reference.set_faces(faces)
	_save(reference, "res://assets/taberna_reference_collision.res")
	var collision_faces: PackedVector3Array = faces
	var reduction: Dictionary = {"mode": "exact", "source_triangles": faces.size() / 3,
		"collision_triangles": faces.size() / 3, "parts": []}
	if FileAccess.file_exists("res://collision_profile.json"):
		var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://collision_profile.json")) as Dictionary
		var builder: CollisionBuilder = CollisionBuilder.new()
		var built: Dictionary = builder.build(entries, profile)
		for error: Variant in built.errors:
			_errors.append(String(error))
		if not _errors.is_empty():
			push_error("Collision profile rejected: " + str(_errors))
			world.free()
			quit(1)
			return
		collision_faces = built.faces as PackedVector3Array
		built.erase("faces")
		reduction = built
		reduction.mode = "conservative"
	var collision: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	collision.set_faces(collision_faces)
	_save(collision, "res://assets/taberna_collision.res")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "BuildingCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	world.add_child(body)
	body.owner = world
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	shape.shape = collision
	body.add_child(shape)
	shape.owner = world
	var ground_mesh: PlaneMesh = PlaneMesh.new()
	ground_mesh.size = Vector2(18.0, 18.0)
	var ground: StaticBody3D = StaticBody3D.new()
	ground.name = "ApproachGround"
	ground.collision_layer = 1
	ground.collision_mask = 0
	world.add_child(ground)
	ground.owner = world
	var ground_shape: CollisionShape3D = CollisionShape3D.new()
	ground_shape.name = "CollisionShape3D"
	ground_shape.shape = ground_mesh.create_trimesh_shape()
	ground.add_child(ground_shape)
	ground_shape.owner = world
	var surface: MeshInstance3D = MeshInstance3D.new()
	surface.name = "Surface"
	surface.mesh = ground_mesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.33, 0.29, 0.22)
	material.roughness = 0.92
	surface.material_override = material
	ground.add_child(surface)
	surface.owner = world
	var actor: CharacterCore = CHARACTER.instantiate() as CharacterCore
	var capsule: CapsuleShape3D = (actor.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	var navigation: NavigationMesh = NavigationMesh.new()
	navigation.cell_size = 0.05
	navigation.cell_height = 0.025
	navigation.agent_radius = capsule.radius
	navigation.agent_height = capsule.height
	navigation.agent_max_climb = actor.step_height
	navigation.agent_max_slope = rad_to_deg(actor.floor_max_angle)
	navigation.filter_ledge_spans = true
	navigation.filter_walkable_low_height_spans = true
	navigation.filter_low_hanging_obstacles = true
	navigation.edge_max_error = 0.5
	navigation.region_min_size = 1.0
	navigation.region_merge_size = 2.0
	actor.free()
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	source.add_faces(collision_faces, Transform3D.IDENTITY)
	source.add_faces(ground_mesh.get_faces(), Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(navigation, source)
	if navigation.get_polygon_count() == 0:
		_errors.append("Navigation bake produced no polygons")
	_save(navigation, "res://assets/taberna_navigation.res")
	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.name = "NavigationRegion3D"
	region.navigation_mesh = navigation
	world.add_child(region)
	region.owner = world
	var scene: PackedScene = PackedScene.new()
	if scene.pack(world) != OK:
		_errors.append("Cannot pack TabernaWorld")
	else:
		_save(scene, "res://assets/taberna_world.tscn")
	var report: Dictionary = {
		"status": "passed" if _errors.is_empty() else "failed", "engine": Engine.get_version_info(),
		"errors": _errors, "mesh_instances": meshes, "building_collision_triangles": collision_faces.size() / 3,
		"reference_triangles": faces.size() / 3, "collision_reduction": reduction,
		"navigation_polygons": navigation.get_polygon_count(), "navigation_cell_size": navigation.cell_size,
		"navigation_cell_height": navigation.cell_height, "agent_radius": navigation.agent_radius,
		"agent_height": navigation.agent_height, "agent_max_climb": navigation.agent_max_climb,
		"collision_resource_path": collision.resource_path, "navigation_resource_path": navigation.resource_path,
		"approach_ground": "18 x 18 m PlaneMesh at y=0, identical visual and triangle collision",
		"scope": "Saved static collision and offline navigation; physical device performance remains unverified"
	}
	var file: FileAccess = FileAccess.open("res://build_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	world.free()
	print("TABERNA_BUILD_PASS" if _errors.is_empty() else "TABERNA_BUILD_FAIL")
	quit(0 if _errors.is_empty() else 1)
