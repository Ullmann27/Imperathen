extends SceneTree
## Measures and writes prototype/assets/meshy/characters/face_binding.json:
## the skin weights with which the face of a Meshy figure follows its head
## (scripts/visuals/meshy_face_binding.gd applies them at load).
##
## Run from the repository root with the project's Godot:
##   godot --headless --path prototype -s ../tools/characters/bind_meshy_face_to_head.gd -- write
##   godot --path prototype -s ../tools/characters/bind_meshy_face_to_head.gd -- verify
## "write" needs no renderer (it reads the imported meshes). "verify" needs a
## real renderer (e.g. under xvfb): it applies the data, reads the skin buffer
## back from the renderer and measures how far the face stays behind a turned
## head before and after.
##
## Per vertex, from the figure's own rest skeleton and bind poses: h is the
## height above the Head joint. The share of the head (Head and its child
## bones) becomes max(own share, smoothstep(LOW, HIGH, h)); the other
## influences keep their proportions and give up the difference to Head. Below
## LOW (the neck) nothing changes. LOW and HIGH are set per figure from its
## front profile (FIGURES): the transition ends just under the chin.

const PATH := "res://assets/meshy/characters/%s_%d.glb"
const OUT := "res://assets/meshy/characters/face_binding.json"
## figure -> [LOW, HIGH] in metres relative to the Head joint, measured
## 06.12.2026 from the front profile (max z per 1 cm slice): the boy's chin
## underside starts 2 cm below his Head joint, his neck front lies at 3 cm and
## lower.
const FIGURES := {"story_player_youth": [-0.04, -0.01]}
const TIERS := [0, 1, 2, 3]
## Only points this close to the head axis (x, z) count as head or neck.
const RADIUS := 0.16
const TURN_DEGREES := [35.0, 60.0]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := args[0] if args.size() > 0 else "write"
	if mode == "write":
		_write()
	else:
		_verify()
	quit()


static func _head_family(skeleton: Skeleton3D) -> Dictionary:
	var head := skeleton.find_bone("Head")
	var family := {}
	for bone in skeleton.get_bone_count():
		var walk := bone
		while walk >= 0:
			if walk == head:
				family[bone] = true
				break
			walk = skeleton.get_bone_parent(walk)
	return family


static func _bind_bones(skin: Skin, skeleton: Skeleton3D) -> PackedInt32Array:
	var result := PackedInt32Array()
	for bind in skin.get_bind_count():
		var name := skin.get_bind_name(bind)
		result.append(skeleton.find_bone(name) if name != &"" else skin.get_bind_bone(bind))
	return result


## New [bones, weights] (4 each) for one vertex, or [] when it stays.
static func _rebind(bones: PackedInt32Array, weights: PackedFloat32Array, at: int, binds: PackedInt32Array,
		family: Dictionary, head_bind: int, target: float) -> Array:
	var dense := {}
	var head_share := 0.0
	var total := 0.0
	for k in 4:
		var w := weights[at + k]
		if w <= 0.0:
			continue
		var bind := bones[at + k]
		dense[bind] = float(dense.get(bind, 0.0)) + w
		total += w
		if family.has(binds[bind]):
			head_share += w
	if total <= 0.0:
		return []
	head_share /= total
	if target <= head_share + 0.002 or head_share >= 0.999:
		return []
	var keep := (1.0 - target) / maxf(1.0 - head_share, 1e-6)
	var result := {}
	for bind: int in dense:
		var w := float(dense[bind]) / total
		result[bind] = w if family.has(binds[bind]) else w * keep
	result[head_bind] = float(result.get(head_bind, 0.0)) + (target - head_share)
	var order := result.keys()
	order.sort_custom(func(a, b): return float(result[a]) > float(result[b]))
	order = order.slice(0, 4)
	var sum := 0.0
	for bind: int in order:
		sum += float(result[bind])
	var out_bones := []
	var out_weights := []
	var quantised := 0
	for bind: int in order:
		var q := int(round(float(result[bind]) / sum * 65535.0))
		out_bones.append(bind)
		out_weights.append(q)
		quantised += q
	out_weights[0] += 65535 - quantised
	while out_bones.size() < 4:
		out_bones.append(0)
		out_weights.append(0)
	return [out_bones, out_weights]


static func _pack(bones: Array, weights: Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(16)
	for k in 4:
		bytes.encode_u16(k * 2, int(bones[k]))
		bytes.encode_u16(8 + k * 2, int(weights[k]))
	return bytes


## Entries for one mesh (and its shadow mesh) of a figure.
static func _measure(figure: String, body: Node, skeleton: Skeleton3D, view: MeshInstance3D, low: float, high: float) -> Array:
	var entries := []
	var skin := view.skin
	var binds := _bind_bones(skin, skeleton)
	var family := _head_family(skeleton)
	var head := skeleton.find_bone("Head")
	var head_bind := binds.find(head)
	if head_bind < 0:
		push_error("%s: no skin bind on Head" % figure)
		return entries
	var head_rest := skeleton.get_bone_global_rest(head).origin
	var mesh := view.mesh as ArrayMesh
	for shadow in [false, true]:
		var target_mesh := mesh.shadow_mesh if shadow else mesh
		if target_mesh == null:
			continue
		for surface in target_mesh.get_surface_count():
			var arrays := target_mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if arrays[Mesh.ARRAY_BONES] == null:
				continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if bones.size() != verts.size() * 4:
				push_error("%s: not four influences per vertex" % figure)
				continue
			var changed := {}
			for v in verts.size():
				var at := v * 4
				var rest := Vector3.ZERO
				for k in 4:
					var w := weights[at + k]
					if w > 0.0:
						rest += w * ((skeleton.get_bone_global_rest(binds[bones[at + k]]) * skin.get_bind_pose(bones[at + k])) * verts[v])
				var h := rest.y - head_rest.y
				if h < low or Vector2(rest.x - head_rest.x, rest.z - head_rest.z).length() > RADIUS:
					continue
				var rebound := _rebind(bones, weights, at, binds, family, head_bind, smoothstep(low, high, h))
				if not rebound.is_empty():
					changed[v] = rebound
			if changed.is_empty():
				continue
			var keys := changed.keys()
			keys.sort()
			var runs := []
			var start := -1
			var bytes := PackedByteArray()
			var last := -10
			for v: int in keys:
				if v != last + 1 and start >= 0:
					runs.append([start, Marshalls.raw_to_base64(bytes)])
					start = -1
				if start < 0:
					start = v
					bytes = PackedByteArray()
				bytes.append_array(_pack(changed[v][0], changed[v][1]))
				last = v
			runs.append([start, Marshalls.raw_to_base64(bytes)])
			var aabb := target_mesh.get_aabb()
			entries.append({"node": str(body.get_path_to(view)), "shadow": shadow, "surface": surface,
				"vertices": verts.size(), "changed": keys.size(),
				"aabb": [aabb.position.x, aabb.position.y, aabb.position.z, aabb.size.x, aabb.size.y, aabb.size.z],
				"runs": runs})
	return entries


func _figure(figure: String, tier: int) -> Node3D:
	var path := PATH % [figure, tier]
	if not ResourceLoader.exists(path):
		return null
	var body := (load(path) as PackedScene).instantiate() as Node3D
	root.add_child(body)
	return body


func _write() -> void:
	var figures := {}
	for figure: String in FIGURES:
		for tier: int in TIERS:
			var body := _figure(figure, tier)
			if body == null:
				continue
			var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var entries := []
			for view: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
				if view.skin != null and view.mesh is ArrayMesh:
					entries.append_array(_measure(figure, body, skeleton, view, FIGURES[figure][0], FIGURES[figure][1]))
			var key := "%s_%d" % [figure, tier]
			figures[key] = {"low_m": FIGURES[figure][0], "high_m": FIGURES[figure][1], "meshes": entries}
			for entry: Dictionary in entries:
				print("FACE_BINDING %s %s shadow=%s surface=%d vertices=%d changed=%d runs=%d" % [key, entry.node, entry.shadow, entry.surface, entry.vertices, entry.changed, (entry.runs as Array).size()])
			body.free()
	var document := {"schema": 1,
		"note": "Skin weights with which the face follows the head (scripts/visuals/meshy_face_binding.gd). Written by tools/characters/bind_meshy_face_to_head.gd from the imported figures; runs are [first vertex, base64 of 16 bytes per vertex: 4 x uint16 skin bind, 4 x uint16 weight].",
		"figures": figures}
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(document, " ") + "\n")
	file.close()
	print("FACE_BINDING written ", OUT)


## How far the face (h >= HIGH) stays behind a head turned by `degrees`,
## measured from the skin data the renderer holds: [vertices, max lag m].
func _lag(body: Node3D, degrees: float, high: float) -> Array:
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var view := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var head := skeleton.find_bone("Head")
	# Bone transforms of the rest pose with only the head turned about the
	# vertical axis, composed here from the local rests (a skeleton outside
	# the frame loop does not refresh its global poses reliably).
	var globals := {}
	var turn := Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3.ZERO)
	for bone in skeleton.get_bone_count():
		_compose(skeleton, bone, globals, head, turn)
	var carried: Transform3D = globals[head] * skeleton.get_bone_global_rest(head).affine_inverse()
	var binds := _bind_bones(view.skin, skeleton)
	var arrays := view.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var head_y := skeleton.get_bone_global_rest(head).origin.y
	var count := 0
	var worst := 0.0
	for v in verts.size():
		if verts[v].y - head_y < high:
			continue
		var posed := Vector3.ZERO
		for k in 4:
			var w := weights[v * 4 + k]
			if w > 0.0:
				posed += w * (((globals[binds[bones[v * 4 + k]]] as Transform3D) * view.skin.get_bind_pose(bones[v * 4 + k])) * verts[v])
		count += 1
		worst = maxf(worst, posed.distance_to(carried * verts[v]))
	return [count, worst]


## Global transform of a bone in the rest pose, the head turned in place.
static func _compose(skeleton: Skeleton3D, bone: int, globals: Dictionary, head: int, turn: Transform3D) -> Transform3D:
	if globals.has(bone):
		return globals[bone]
	var parent := skeleton.get_bone_parent(bone)
	var result := skeleton.get_bone_rest(bone)
	if parent >= 0:
		result = _compose(skeleton, parent, globals, head, turn) * result
	if bone == head:
		var pivot := result.origin
		result = Transform3D(turn.basis * result.basis, pivot)
	globals[bone] = result
	return result


func _verify() -> void:
	var Binding: GDScript = load("res://scripts/visuals/meshy_face_binding.gd")
	var failures := 0
	for figure: String in FIGURES:
		for tier: int in TIERS:
			var body := _figure(figure, tier)
			if body == null:
				continue
			var high: float = FIGURES[figure][1]
			var before := []
			for degrees: float in TURN_DEGREES:
				before.append(_lag(body, degrees, high))
			var written: int = Binding.apply(body)
			var after := []
			for degrees: float in TURN_DEGREES:
				after.append(_lag(body, degrees, high))
			var ok := written > 0 and float(after[-1][1]) < 0.003
			failures += 0 if ok else 1
			print("FACE_BINDING_VERIFY %s_%d written=%d before(35deg,60deg)=%s after=%s %s" % [figure, tier, written, before, after, "OK" if ok else "FAIL"])
			body.free()
	print("FACE_BINDING_VERIFY failures=", failures)
