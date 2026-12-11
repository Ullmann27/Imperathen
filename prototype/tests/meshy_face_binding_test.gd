extends SceneTree
## The face of the player boy turns with his head (meshy_face_binding.gd,
## owner on the device 06.12.2026: "das Gesicht wird zu lang gezogen").
##
## Checked per tier of story_player_youth against the imported figure itself:
## face_binding.json names exactly this surface; every face vertex (from just
## under the chin upward) that the import binds partly to neck or chest is
## listed and then follows the head alone; nothing in the neck below the
## transition is touched; each listed vertex keeps four influences whose
## weights sum to one and gives the head at least its former share; the data
## is written once per mesh. Whether the renderer takes the bytes is measured
## with a real renderer by tools/characters/bind_meshy_face_to_head.gd verify.
##
## Needs the private figure. A missing figure is a failure, not a pass.

const Binding = preload("res://scripts/visuals/meshy_face_binding.gd")
const FIGURE := "story_player_youth"

var checks := 0
var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)


func _run() -> void:
	for tier in 4:
		_tier(tier)
	print("MESHY_FACE_BINDING_RESULT checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("MESHY_FACE_BINDING_PASS")
	quit(0 if failures.is_empty() else 1)


func _tier(tier: int) -> void:
	var key := "%s_%d" % [FIGURE, tier]
	var path := "res://assets/meshy/characters/%s.glb" % key
	_check(ResourceLoader.exists(path), "%s: the figure is installed" % key)
	if not ResourceLoader.exists(path):
		return
	var figure: Dictionary = Binding.data().get(key, {})
	_check(not figure.is_empty(), "%s: face_binding.json lists the figure" % key)
	if figure.is_empty():
		return
	var low := float(figure.get("low_m", 0.0))
	var high := float(figure.get("high_m", 0.0))
	var body := (load(path) as PackedScene).instantiate() as Node3D
	root.add_child(body)
	_check(Binding.key_of(body) == key, "%s: the instance is recognised by its file" % key)
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var head := skeleton.find_bone("Head")
	var head_y := skeleton.get_bone_global_rest(head).origin.y
	var entries: Array = figure.get("meshes", [])
	_check(not entries.is_empty(), "%s: at least one mesh is listed" % key)
	for entry: Dictionary in entries:
		var view := body.get_node_or_null(NodePath(str(entry.node))) as MeshInstance3D
		_check(view != null, "%s: listed mesh %s exists" % [key, entry.node])
		if view == null:
			continue
		var mesh := view.mesh as ArrayMesh
		if bool(entry.get("shadow", false)):
			mesh = mesh.shadow_mesh
		_check(Binding.matches(mesh, entry), "%s: the data was measured on this import (vertices, bounds)" % key)
		var family := {}
		for bind in view.skin.get_bind_count():
			var bone := skeleton.find_bone(view.skin.get_bind_name(bind))
			var walk := bone
			while walk >= 0:
				if walk == head:
					family[bind] = true
					break
				walk = skeleton.get_bone_parent(walk)
		var arrays := mesh.surface_get_arrays(int(entry.surface))
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var listed := {}
		var bad_sum := 0
		var lost_head := 0
		for run: Array in entry.runs:
			var bytes := Marshalls.base64_to_raw(str(run[1]))
			for i in bytes.size() / Binding.STRIDE:
				var v := int(run[0]) + i
				var sum := 0
				var share := 0
				for k in 4:
					var w := bytes.decode_u16(i * Binding.STRIDE + 8 + k * 2)
					sum += w
					if family.has(bytes.decode_u16(i * Binding.STRIDE + k * 2)):
						share += w
				listed[v] = share / 65535.0
				if sum != 65535:
					bad_sum += 1
				var before := 0.0
				for k in 4:
					if family.has(bones[v * 4 + k]):
						before += weights[v * 4 + k]
				if listed[v] < before - 0.001:
					lost_head += 1
		_check(bad_sum == 0, "%s: every listed vertex keeps weights that sum to one (%d do not)" % [key, bad_sum])
		_check(lost_head == 0, "%s: no listed vertex gives the head less than before (%d do)" % [key, lost_head])
		var missing := 0
		var loose := 0
		var below := 0
		for v in verts.size():
			# The boy's mesh lies in skeleton space (no node offset, identity binds at rest).
			var h := verts[v].y - head_y
			var share := 0.0
			for k in 4:
				if family.has(bones[v * 4 + k]):
					share += weights[v * 4 + k]
			if listed.has(v):
				if h < low - 0.002:
					below += 1
				if h >= high and listed[v] < 0.999:
					loose += 1
			elif h >= high and share < 0.997 and Vector2(verts[v].x, verts[v].z).length() < 0.16:
				# The tool leaves shares within 0.002 of one (under 0.1 mm at 60 degrees).
				missing += 1
		_check(missing == 0, "%s: every face vertex bound partly to neck or chest is listed (%d are not)" % [key, missing])
		_check(loose == 0, "%s: every listed face vertex follows the head alone (%d do not)" % [key, loose])
		_check(below == 0, "%s: nothing below the transition (the neck) is changed (%d are)" % [key, below])
		_check(view.transform.is_equal_approx(Transform3D.IDENTITY), "%s: the mesh lies in skeleton space" % key)
	var first := Binding.apply(body)
	var second := Binding.apply(body)
	_check(first > 0 and second == 0, "%s: written once per mesh (first %d, second %d)" % [key, first, second])
	body.free()
