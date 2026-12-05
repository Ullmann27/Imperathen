extends RefCounted

const Relief := preload("res://scripts/world/land/regional_relief.gd")
const Art := preload("res://scripts/world/village_art.gd")
static var water: ShaderMaterial
static var timber: StandardMaterial3D

static func add_cell(cell: Node3D, size_m: float, grid: int, heights: PackedFloat32Array) -> void:
	var origin := Vector2(cell.position.x, cell.position.z)
	var center := origin + Vector2.ONE * size_m * .5
	# River distance is horizontal (not normal to the meander).
	if Relief.shore(center).x > 2.5 * size_m:
		return
	var step := size_m / grid
	var side := grid + 1
	var levels := PackedVector2Array()
	for z in side:
		for x in side:
			var hydro := Relief.shore(origin + Vector2(x, z) * step)
			var ground := heights[(z + 1) * (grid + 3) + x + 1] - .06
			levels.append(Vector2(hydro.y, minf(-hydro.x, hydro.y - ground)))
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var drawn := false
	for z in grid:
		for x in grid:
			var a := z * side + x
			for tri: Array in [[a, a + 1, a + side], [a + 1, a + side + 1, a + side]]:
				if maxf(levels[tri[0]].y, maxf(levels[tri[1]].y, levels[tri[2]].y)) <= 0:
					continue
				drawn = true
				for i: int in tri:
					mesh.set_normal(Vector3.UP)
					mesh.set_tangent(Plane(1, 0, 0, 1))
					mesh.set_uv(Vector2(1.0 - clampf(levels[i].y * 2.0, 0, 1), 0))
					mesh.set_color(Color(clampf(levels[i].y / 3.8, 0, 1), 0, 0))
					mesh.add_vertex(Vector3((i % side) * step, levels[i].x, floori(float(i) / side) * step))
	if drawn:
		if water == null:
			water = ShaderMaterial.new()
			water.shader = preload("res://scripts/world/village/water.gdshader")
			water.set_shader_parameter("ripple", preload("res://assets/landscape/water_ripple.png"))
			water.set_shader_parameter("deep_color", Color("375957"))
			water.set_shader_parameter("broad_surface", true)
		var sheet := MeshInstance3D.new()
		sheet.name = "RegionalWater"
		sheet.mesh = mesh.commit()
		sheet.material_override = water
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cell.add_child(sheet)
	if Rect2(origin, Vector2.ONE * size_m).has_point(Relief.BRIDGE):
		_bridge(cell, origin)

static func _bridge(cell: Node3D, origin: Vector2) -> void:
	var span := Node3D.new()
	span.name = "PileBridge"
	var at := Relief.BRIDGE - origin
	span.position = Vector3(at.x, Relief.shore(Relief.BRIDGE).y + 3.0, at.y)
	cell.add_child(span)
	if timber == null:
		timber = StandardMaterial3D.new()
		timber.albedo_texture = preload("res://assets/roman_material_lab/oak_worked_basecolor.png")
		timber.normal_enabled = true
		timber.normal_texture = preload("res://assets/roman_material_lab/oak_worked_normal.png")
		timber.roughness = .88
	var parts := SurfaceTool.new()
	parts.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank := BoxMesh.new()
	plank.size = Vector3(.49, .24, 4.2)
	for i in 208:
		parts.append_from(plank, 0, Transform3D(Basis.IDENTITY, Vector3(-51.75 + i * .5, -.12, 0)))
	Art.box_collider(span, Vector3(104, .24, 4.2), Vector3(0, -.12, 0))
	var post := BoxMesh.new()
	post.size = Vector3(.30, 8.6, .30)
	var beam := BoxMesh.new()
	beam.size = Vector3(104, .20, .20)
	for side: int in [-1, 1]:
		for x in range(-48, 49, 6):
			parts.append_from(post, 0, Transform3D(Basis.IDENTITY, Vector3(x, -3.30, side * 2.0)))
		for y: float in [-.42, .94]:
			parts.append_from(beam, 0, Transform3D(Basis.IDENTITY, Vector3(0, y, side * 2.0)))
		Art.box_collider(span, Vector3(104, 1.0, .20), Vector3(0, .5, side * 2.0))
	var wood := MeshInstance3D.new()
	wood.mesh = parts.commit()
	wood.material_override = timber
	span.add_child(wood)
