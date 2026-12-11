extends Node3D
## Geometric tactical markers only. This node owns no soldiers, motion, action
## authority, save or advancement. ValleyScene supplies real solver samples.

const Rules := preload("res://scripts/battle/battle_model.gd")
const Catalog := preload("res://scripts/battle/troop_catalog.gd")
const LABELS := {"heavy":"L", "swordsman":"SW", "archer":"B", "slinger":"SL",
	"auxiliary":"A", "spearman":"SP", "officer":"O", "cavalry":"R"}
const OVERVIEW_LABEL := "Formationsübersicht · Taktische Marken · Keine Figurendarstellung"
const OVERVIEW_ROLES := "L Legionär  ·  SW Schwert  ·  B Bogen  ·  SL Schleuder  ·  A Leicht  ·  SP Speer  ·  O Offizier  ·  R Reiter"
const COLOUR := {"ally":Color("#65d9c6"), "enemy":Color("#f0987f")}
const OVERVIEW_HEIGHT := 0.18
var _nodes: Dictionary = {}
var _samples: Dictionary = {}
var _mesh: ArrayMesh
var _materials: Dictionary = {}


static func practice_scenario() -> Dictionary:
	# Local exercise only. Existing valid troop archetypes and command
	# appointments, no claim of historical attachment or story recruitment.
	var plan := Rules.Muster.scenario(Rules.VALLEY_SCENARIO, ["aux_eques_gallicus"])
	if plan.is_empty():
		return {}
	plan.id = "formation_overview_58bc"
	plan.erase("contracts")
	var troop := Catalog.troop(Catalog.load_default(), "aux_funditor_balearicus")
	if troop.is_empty() or not Catalog.valid_at(troop, int(plan.year)):
		return {}
	plan.companies.append({"id":"overview_slingers", "title":"Schleuderer · Übung", "side":"ally",
		"kind":troop.battle_kind, "shape":"loose", "at":Vector2(14, 14), "count":6,
		"troop_id":troop.troop_id, "origin":"baleares", "commandable_by":["legatus_valdora"]})
	return plan


func attach_key() -> void:
	var layer := CanvasLayer.new()
	layer.name = "OverviewLegend"
	layer.layer = 20
	add_child(layer)
	var block := VBoxContainer.new()
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.position = Vector2(18, 54)
	layer.add_child(block)
	for i in 2:
		var text := Label.new()
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.text = OVERVIEW_LABEL if i == 0 else OVERVIEW_ROLES
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 280
		text.add_theme_font_size_override("font_size", 17 if i == 0 else 13)
		text.add_theme_color_override("font_outline_color", Color("#151b19"))
		text.add_theme_constant_override("outline_size", 5)
		block.add_child(text)


func present(samples: Dictionary) -> void:
	for uid: String in _nodes.keys():
		if not samples.has(uid):
			(_nodes[uid] as Node3D).free()
			_nodes.erase(uid)
	for uid: String in samples:
		var row: Dictionary = samples[uid]
		var marker: Node3D = _nodes.get(uid)
		if marker == null:
			marker = _add_marker(uid, row)
		marker.position = Vector3(row.position) + Vector3.UP * OVERVIEW_HEIGHT
		marker.rotation.y = float(row.yaw)
		marker.set_meta("roster_uid", uid)
		marker.set_meta("formation_motion_profile", str(row.motion_profile))
		marker.set_meta("formation_presentation_cue", str(row.formation_cue))
		(marker.get_node("RoleLabel") as Label3D).text = str(LABELS.get(row.motion_profile, "?"))
	_samples = samples


func states() -> Dictionary:
	var result := {}
	for uid: String in _nodes:
		var node: Node3D = _nodes[uid]
		var row: Dictionary = _samples[uid].duplicate()
		row["position"] = node.position - Vector3.UP * OVERVIEW_HEIGHT
		row["yaw"] = node.rotation.y
		row["marker_visible"] = node.is_visible_in_tree()
		row["source"] = "tactical_marker"
		result[uid] = row
	return result


func _add_marker(uid: String, row: Dictionary) -> Node3D:
	var marker := Node3D.new()
	marker.name = "Marker_" + uid
	var arrow := MeshInstance3D.new()
	arrow.name = "Direction"
	if _mesh == null:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		# Tip points to +Z, the original soldier mesh's presented heading.
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
			Vector3(-0.25, 0, -0.23), Vector3(0, 0, 0.49), Vector3(0.25, 0, -0.23),
			Vector3(-0.13, 0, -0.48), Vector3(-0.13, 0, -0.22), Vector3(0.13, 0, -0.22),
			Vector3(-0.13, 0, -0.48), Vector3(0.13, 0, -0.22), Vector3(0.13, 0, -0.48)])
		_mesh = ArrayMesh.new()
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	arrow.mesh = _mesh
	if not _materials.has(row.side):
		var pigment := StandardMaterial3D.new()
		pigment.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pigment.cull_mode = BaseMaterial3D.CULL_DISABLED
		pigment.albedo_color = COLOUR.get(row.side, Color.WHITE)
		_materials[row.side] = pigment
	arrow.material_override = _materials[row.side]
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(arrow)
	var label := Label3D.new()
	label.name = "RoleLabel"
	label.position.y = 0.27
	label.modulate = Color("#ffffea")
	label.outline_size = 6
	label.font_size = 24
	label.pixel_size = 0.013
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.add_child(label)
	add_child(marker)
	_nodes[uid] = marker
	return marker
