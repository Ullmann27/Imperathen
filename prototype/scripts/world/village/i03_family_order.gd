extends Node3D
## Cassia's kitchen parcel moves from her counter to the child's hands and
## the family table. Ownership comes exclusively from the existing save.
const I03 := preload("res://scripts/story/i03_shortcut.gd")
const Family := preload("res://scripts/world/village/i01_props.gd")
const Documents := preload("res://scripts/story/mission_documents.gd")
const PACKAGE := "family_parcel"
## Actual points on the cloth underside of kitchen_parcel.glb, one per hand.
const LEFT_SUPPORT := Vector3(0.079791, -0.000428, -0.032552)
const RIGHT_SUPPORT := Vector3(-0.079518, 0.000016, -0.032440)
const BOTTOM_Y := -0.001803
var parcel: Node3D
var place := ""
var carrier: Node3D

func _init() -> void:
	name = "FamilyOrder"
	process_priority = 12
	process_physics_priority = 12
	set_process(false)
	set_physics_process(false)

func sync_state(state: Dictionary, figure: Node3D) -> void:
	var child: Dictionary = state.get("village", {}).get("childhood", {})
	var done: Array = child.get("completed", [])
	var held: Array = child.get("carried", [])
	var next := ""
	if held.has(PACKAGE):
		next = "hands"
	elif done.has("deliver_food") and not done.has("woodcutter_request"):
		next = "table"
	elif done.has("market_meeting") and not done.has("market_purchase"):
		next = "stall"
	carrier = figure
	if not next.is_empty() and not is_instance_valid(parcel):
		var scene := load(str(Documents.ENTRIES[PACKAGE].model)) as PackedScene
		if scene == null:
			return
		parcel = scene.instantiate() as Node3D
		add_child(parcel)
	place = next
	set_process(place == "hands")
	set_physics_process(place == "hands")
	if not is_instance_valid(parcel):
		return
	match place:
		"hands":
			_bear()
		"stall":
			_surface(I03.STALL_TABLE + Vector3(0.28, 0, 0.41))
		"table":
			_surface(Family.anchor("i01_table"))
		_:
			parcel.hide()

func _surface(at: Vector3) -> void:
	parcel.transform = Transform3D(Basis.IDENTITY, at - Vector3.UP * BOTTOM_Y)
	parcel.show()

func _process(_delta: float) -> void:
	_bear()

func _physics_process(_delta: float) -> void:
	_bear()

func _bear() -> void:
	if not is_instance_valid(carrier) or not carrier.is_visible_in_tree() or not carrier.hand_joints():
		parcel.hide()
		return
	var rig: Skeleton3D = carrier._motion.skeleton
	var left := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Arm_L")).origin)
	var right := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Arm_R")).origin)
	var across := (left - right).slide(Vector3.UP).normalized()
	var upright := Basis(across, Vector3.UP, across.cross(Vector3.UP))
	var forward := -carrier.global_basis.z.slide(Vector3.UP).normalized()
	var at := (left + right) * 0.5 + forward * 0.22 + Vector3.DOWN * 0.28
	parcel.global_transform = Transform3D(upright, at)
	carrier.apply_hand_grasps(
		{"at": parcel.to_global(LEFT_SUPPORT), "along": forward, "palm": Vector3.UP, "hold": -0.65, "bearing": 1.0},
		{"at": parcel.to_global(RIGHT_SUPPORT), "along": forward, "palm": Vector3.UP, "hold": -0.65, "bearing": 1.0})
	parcel.show()
