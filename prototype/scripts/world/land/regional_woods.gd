extends RefCounted

const Relief := preload("res://scripts/world/land/regional_relief.gd")
static var _oak: Mesh
static var _trunk: CylinderShape3D

static func add_cell(cell: Node3D, size_m: float, surface: Callable) -> void:
	var origin := Vector2(cell.position.x, cell.position.z)
	if Relief.woodland(origin + Vector2.ONE * size_m * .5) <= .01:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(origin))
	var trees: Array[Transform3D] = []
	for i in 96:
		var at := origin + Vector2(rng.randf(), rng.randf()) * size_m
		if rng.randf() >= Relief.woodland(at) or Relief.shore(at).x < 6.0:
			continue
		var base := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(.85, 1.55))
		trees.append(Transform3D(base, Vector3(at.x - origin.x, surface.call(at), at.y - origin.y)))
	if trees.is_empty():
		return
	if _oak == null:
		var oak := (load("res://assets/landscape/oak_mid.glb") as PackedScene).instantiate()
		_oak = (oak.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		oak.free()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _oak
	batch.instance_count = trees.size()
	for i in trees.size():
		batch.set_instance_transform(i, trees[i])
	var grove := MultiMeshInstance3D.new()
	grove.name = "RegionalGrove"
	grove.multimesh = batch
	cell.add_child(grove)

static func collision(cell: Node3D, enabled: bool) -> void:
	var grove := cell.get_node_or_null("RegionalGrove") as MultiMeshInstance3D
	if grove == null:
		return
	if not enabled:
		var old := grove.get_node_or_null("Trunks")
		if old != null:
			old.free()
		return
	if _trunk == null:
		_trunk = CylinderShape3D.new()
		_trunk.radius = .32
		_trunk.height = 3.0
	var body := StaticBody3D.new()
	body.name = "Trunks"
	body.collision_mask = 0
	for i in grove.multimesh.instance_count:
		var shape := CollisionShape3D.new()
		shape.shape = _trunk
		shape.transform = grove.multimesh.get_instance_transform(i).translated_local(Vector3.UP * 1.5)
		body.add_child(shape)
	grove.add_child(body)
