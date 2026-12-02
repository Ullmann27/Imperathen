extends Node3D
## Scene/geometry projection only. Existing VillagePopulation and WorldModel
## continue to own resident identity, activity, physical observations and saves.

const Catalog = preload("res://scripts/world/village/authored_workplace_catalog.gd")
const VertexColors = preload("res://scripts/visuals/gltf_vertex_colors.gd")
const FABRICA_R3_SHA256: String = "2d98af223b3797a6e4e6484161378f4d1de3b884fe80e01f2bf47f3922bac3d3"
const FABRICA_R4_SHA256: String = "3f0693b5186000fc8c326d830f0150415cb83900d537e243ac27a12358188c31"
const BELLOWS_SCENE: String = Catalog.DIRECTORY + "fabrica_r4/fabrica01_double_bellows.glb"
const BELLOWS_SHA256: String = "8504bcfe37d919e3370d5857de9d2de8a90c85a0e819eb84459db8b0da12aac5"
const BELLOWS_ROOT: String = "fabrica01_bellows"
const BELLOWS_CLIP: String = "Fabrica01_Bellows_Pump"
const BELLOWS_MESHES: Array[String] = [
	"fabrica01_bellows_0_base", "fabrica01_bellows_0_top", "fabrica01_bellows_0_leather",
	"fabrica01_bellows_1_base", "fabrica01_bellows_1_top", "fabrica01_bellows_1_leather",
	"fabrica01_bellows_stand", "fabrica01_bellows_tuyeres",
]
var sites: Dictionary = {}
var build_errors: Array[String] = []
var build_succeeded: bool = false
var quality: String = "balanced"
var entry_apron: StaticBody3D
var _active: bool = false
var _bellows_player: AnimationPlayer


func build() -> bool:
	if build_succeeded:
		return true
	build_errors.clear()
	_bellows_player = null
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
		if id == "valdora_fabrica_01":
			_prepare_bellows(instance)
		var colors: Dictionary = VertexColors.apply_to_scene(instance)
		if not bool(colors.get("passed", false)):
			build_errors.append("Original glTF color binding failed: " + id + " " + str(colors.get("errors", [])))
	if not build_errors.is_empty() or prepared.size() != Catalog.SITES.size():
		_bellows_player = null
		for instance: Node3D in prepared:
			instance.free()
		for error: String in build_errors:
			push_error(error)
		return false
	entry_apron = _make_entry_apron(prepared[0])
	if entry_apron == null:
		_bellows_player = null
		for instance: Node3D in prepared:
			instance.free()
		return false
	for instance: Node3D in prepared:
		add_child(instance)
		sites[String(instance.name)] = instance
	add_child(entry_apron)
	build_succeeded = true
	set_quality(quality)
	if is_instance_valid(_bellows_player):
		_bellows_player.play(BELLOWS_CLIP)
		_bellows_player.advance(0.0)
	set_active(_active)
	return true


func site_node(id: String) -> Node3D:
	return sites.get(id) as Node3D


func set_active(enabled: bool) -> void:
	_active = enabled
	if enabled and build_succeeded and is_instance_valid(_bellows_player) and _bellows_player.current_animation.is_empty():
		# The city tour detaches and later reattaches the existing village.
		# Restore the imported visual clock stopped by _exit_tree().
		_bellows_player.play(BELLOWS_CLIP)
		_bellows_player.advance(0.0)
	set_process(enabled and build_succeeded and is_instance_valid(_bellows_player))


func _process(delta: float) -> void:
	if not _active or not is_visible_in_tree() or delta <= 0.0 or not is_instance_valid(_bellows_player):
		return
	# The imported player is the sole visual clock. Sample its unchanged clip;
	# no production, resident intent, quest progress or saved clock is advanced.
	var clip: Animation = _bellows_player.get_animation(BELLOWS_CLIP)
	_bellows_player.seek(fposmod(_bellows_player.current_animation_position + delta, clip.length), true)
	_bellows_player.advance(0.0)


func _exit_tree() -> void:
	set_active(false)
	if is_instance_valid(_bellows_player):
		_bellows_player.stop()


func set_quality(profile: String) -> void:
	if profile not in ["low", "balanced", "high", "very_high"]:
		return
	quality = profile
	for child: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if profile == "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _prepare_bellows(instance: Node3D, scene_path: String = BELLOWS_SCENE) -> bool:
	var source: String = str(instance.get_meta("source_sha256", ""))
	if source == FABRICA_R3_SHA256:
		instance.set_meta("bellows_status", "static_r3")
		return true
	if source != FABRICA_R4_SHA256:
		build_errors.append("Unsupported Fabrica source for the original bellows projection")
		return false
	var visuals: Node3D = instance.get_node_or_null("OriginalVisuals") as Node3D
	var originals: Array[Node] = visuals.find_children(BELLOWS_ROOT, "Node3D", true, false) if visuals != null else []
	if originals.size() != 1 or not ResourceLoader.exists(scene_path):
		build_errors.append("R4 requires its unique embedded bellows and original animated resource: " + scene_path)
		return false
	var original: Node3D = originals[0] as Node3D
	var packed: PackedScene = load(scene_path) as PackedScene
	var raw_root: Node = packed.instantiate() if packed != null else null
	var imported: Node3D = raw_root as Node3D
	if imported == null:
		if raw_root != null:
			raw_root.free()
		build_errors.append("R4 bellows resource is not a Node3D PackedScene")
		return false
	var source_root: Node3D = imported if String(imported.name) == BELLOWS_ROOT else imported.find_child(BELLOWS_ROOT, true, false) as Node3D
	var players: Array[Node] = imported.find_children("*", "AnimationPlayer", true, false)
	var player: AnimationPlayer = players[0] as AnimationPlayer if players.size() == 1 else null
	if source_root == null or imported is CollisionObject3D or not _bellows_geometry_matches(original, source_root) or not _bellows_animation_matches(player, source_root) or not imported.find_children("*", "CollisionObject3D", true, false).is_empty():
		build_errors.append("R4 original bellows geometry, grips, animation or collision contract differs")
		imported.free()
		return false
	var live: Node3D = Node3D.new()
	live.name = "AnimatedBellows"
	# Keep the imported hierarchy intact, including the AnimationPlayer paths.
	live.transform = _relative_transform(original, instance) * (imported.transform * _relative_transform(source_root, imported)).affine_inverse()
	live.add_child(imported)
	live.set_meta("source_model", BELLOWS_SCENE)
	live.set_meta("source_sha256", BELLOWS_SHA256)
	live.set_meta("presentation_only", true)
	instance.add_child(live)
	# The hidden source remains byte-for-byte geometry for the exact baked
	# collision audit. Only this matching subtree stops drawing; no collider,
	# navigation input, unrelated building mesh or authored transform changes.
	original.hide()
	original.set_meta("visual_replaced_by", instance.get_path_to(live))
	instance.set_meta("bellows_status", "animated_r4")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_bellows_player = player
	return true


func _relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var result: Transform3D = Transform3D.IDENTITY
	var current: Node3D = node
	while current != ancestor:
		result = current.transform * result
		current = current.get_parent() as Node3D
	return result


func _bellows_geometry_matches(original: Node3D, replacement: Node3D) -> bool:
	if original.find_children("*", "MeshInstance3D", true, false).size() != BELLOWS_MESHES.size() or replacement.find_children("*", "MeshInstance3D", true, false).size() != BELLOWS_MESHES.size():
		return false
	var triangles: int = 0
	for mesh_name: String in BELLOWS_MESHES:
		var before: MeshInstance3D = original.find_child(mesh_name, true, false) as MeshInstance3D
		var after: MeshInstance3D = replacement.find_child(mesh_name, true, false) as MeshInstance3D
		if before == null or after == null or before.mesh == null or after.mesh == null or before.mesh.get_surface_count() != after.mesh.get_surface_count() or before.get_blend_shape_count() != after.get_blend_shape_count():
			return false
		var before_faces: PackedVector3Array = before.mesh.get_faces()
		var after_faces: PackedVector3Array = after.mesh.get_faces()
		if before_faces.size() != after_faces.size() or before_faces.is_empty():
			return false
		triangles += before_faces.size() / 3
		var before_transform: Transform3D = _relative_transform(before, original)
		var after_transform: Transform3D = _relative_transform(after, replacement)
		for index: int in range(before_faces.size()):
			if (before_transform * before_faces[index]).distance_to(after_transform * after_faces[index]) > 0.00005:
				return false
		for index: int in range(before.get_blend_shape_count()):
			if before.mesh.get_blend_shape_name(index) != after.mesh.get_blend_shape_name(index) or not is_equal_approx(before.get_blend_shape_value(index), after.get_blend_shape_value(index)):
				return false
	for index: int in range(2):
		var grip_name: String = "Handle_Grip" if index == 0 else "Secondary_Grip"
		var before: Node3D = original.find_child("fabrica01_bellows_%d_hinge__%s" % [index, grip_name], true, false) as Node3D
		var after: Node3D = replacement.find_child(grip_name, true, false) as Node3D
		if before == null or after == null or not _relative_transform(before, original).is_equal_approx(_relative_transform(after, replacement)):
			return false
	return triangles == 744


func _bellows_animation_matches(player: AnimationPlayer, source_root: Node3D) -> bool:
	if player == null or not player.has_animation(BELLOWS_CLIP):
		return false
	var clip: Animation = player.get_animation(BELLOWS_CLIP)
	if clip.length <= 0.0 or not is_finite(clip.length) or clip.get_track_count() != 4:
		return false
	var animation_root: Node = player.get_node_or_null(player.root_node)
	if animation_root == null:
		return false
	var rotations: int = 0
	var morphs: int = 0
	for track: int in range(clip.get_track_count()):
		var target: Node = animation_root.get_node_or_null(NodePath(clip.track_get_path(track).get_concatenated_names()))
		if target == null or not source_root.is_ancestor_of(target) or clip.track_get_key_count(track) < 2:
			return false
		match clip.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				rotations += 1
			Animation.TYPE_BLEND_SHAPE:
				morphs += 1
			_:
				return false
	return rotations == 2 and morphs == 2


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
