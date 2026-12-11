extends RefCounted
## Lets the face of a Meshy figure turn with its head.
##
## Found 06.12.2026 on the player boy (story_player_youth), owner on the
## device: "das Gesicht wird zu lang gezogen ... seine Kontur vom Gesicht geht
## nicht mit seiner Bewegung des Kopfs mit". Meshy's auto-rigger spread the
## change from neck to head over the whole lower face: the chin follows the
## Head joint only to 30-50 %, the mouth to 67-80 %, nose and eyes to 87-93 %;
## the rest of that skin hangs on Neck, UpperChest and the clavicles. The
## figure's own clips turn the head at most 6 degrees against the chest, so
## this stayed hidden in them; when the head turns toward a speaker (up to 60
## degrees, head_gaze.gd), chin and jaw stay behind by up to 2 cm.
##
## Nothing is animated here and no clip, bone or bind pose changes. Only the
## skin weights of the face, measured once by
## tools/characters/bind_meshy_face_to_head.gd from the imported figure, are
## written into the mesh's skin buffer: from just below the chin upward the
## face follows the head, the change from body to head lies in the neck. The
## rest pose of the mesh is unchanged (weights do not move a vertex at rest).
## The data names the exact surface (vertex count and bounds); a figure whose
## import differs is left as it is.

const DATA_PATH := "res://assets/meshy/characters/face_binding.json"
const MARK := "imperathen_meshy_face_binding"
## Godot's skin buffer per vertex with four influences: 4 x uint16 bone
## (skin bind index), then 4 x uint16 normalised weight.
const STRIDE := 16
static var _data: Dictionary = {}
static var _loaded := false


static func data() -> Dictionary:
	if not _loaded:
		_loaded = true
		if FileAccess.file_exists(DATA_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
			if parsed is Dictionary:
				_data = (parsed as Dictionary).get("figures", {})
	return _data


## Key of an instantiated figure: the file name of its scene without extension.
static func key_of(body: Node) -> String:
	if body == null:
		return ""
	return body.scene_file_path.get_file().get_basename()


## Whether this surface is the one the data was measured on.
static func matches(mesh: ArrayMesh, entry: Dictionary) -> bool:
	var surface := int(entry.get("surface", 0))
	if mesh == null or surface >= mesh.get_surface_count():
		return false
	if mesh.surface_get_array_len(surface) != int(entry.get("vertices", -1)):
		return false
	if mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS:
		return false
	var box: Array = entry.get("aabb", [])
	if box.size() != 6:
		return false
	var aabb := mesh.get_aabb()
	var stored := AABB(Vector3(box[0], box[1], box[2]), Vector3(box[3], box[4], box[5]))
	return aabb.position.distance_to(stored.position) < 0.002 and aabb.size.distance_to(stored.size) < 0.002


## Writes the measured face weights of this figure into its meshes. Meshes are
## shared by every instance of a file, so the work happens once per loaded
## mesh; returns the number of vertices written (0 when nothing is listed or
## the mesh was already done).
static func apply(body: Node) -> int:
	var figure: Dictionary = data().get(key_of(body), {})
	if figure.is_empty():
		return 0
	var written := 0
	for entry: Dictionary in figure.get("meshes", []):
		var node := body.get_node_or_null(NodePath(str(entry.get("node", ""))))
		if not node is MeshInstance3D:
			continue
		var mesh := (node as MeshInstance3D).mesh as ArrayMesh
		if bool(entry.get("shadow", false)) and mesh != null:
			mesh = mesh.shadow_mesh
		if mesh == null or mesh.has_meta(MARK) or not matches(mesh, entry):
			continue
		var surface := int(entry.get("surface", 0))
		var limit := mesh.surface_get_array_len(surface) * STRIDE
		for run: Array in entry.get("runs", []):
			var bytes := Marshalls.base64_to_raw(str(run[1]))
			var offset := int(run[0]) * STRIDE
			if bytes.is_empty() or bytes.size() % STRIDE != 0 or offset + bytes.size() > limit:
				continue
			RenderingServer.mesh_surface_update_skin_region(mesh.get_rid(), surface, offset, bytes)
			written += bytes.size() / STRIDE
		mesh.set_meta(MARK, true)
	return written
