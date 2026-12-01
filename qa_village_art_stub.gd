extends RefCounted
## ISOLATED TEST ONLY. The production water module uses just these two helpers.
## Material wear and unrelated villagers are deliberately not imported here.
static func material(color: Color, roughness: float = .88) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	return result

static func box_collider(parent: Node3D, size: Vector3, location: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = location
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var geometry := BoxShape3D.new()
	geometry.size = size
	shape.shape = geometry
	body.add_child(shape)
	parent.add_child(body)
	return body
