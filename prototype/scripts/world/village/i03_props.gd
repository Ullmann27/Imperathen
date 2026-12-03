extends Node3D
## I-03 props on Cassia's stall, the table of the village trading shelter:
## the two salt measures, Marcus' clay pot, his two asses, the tally stick and
## the water jug of the alternative service. Presentation only – everything
## is derived from the saved I-03 state and never changes it.

signal transfer_contact(world_id: String)

const I03 = preload("res://scripts/story/i03_shortcut.gd")
const Art = preload("res://scripts/world/village_art.gd")
## Free front strip of the existing table (its own goods stand further back).
const COINS := Vector3(-1.02, 0.004, 0.46)
const POT := Vector3(-1.32, 0.0, 0.36)
const SMALL_MEASURE := Vector3(-0.72, 0.0, 0.42)
const LARGE_MEASURE := Vector3(-0.50, 0.0, 0.42)
const TALLY := Vector3(-0.24, 0.011, 0.47)
# Same water_pitcher.glb and measured handle contact as I01FamilyProps.
const JUG_GRIP := Vector3(0.168, 0.28, 0.0)
const PALM_OFFSET := Vector3(0.0, 0.0, 0.035)

var order := preload("res://scripts/world/village/i03_family_order.gd").new()
var _built := false
var _coins: Node3D
var _pot: MeshInstance3D
var _salt: MeshInstance3D
var _notch: MeshInstance3D
var _jug: Node3D
var _carrier: Node3D
var _skeleton: Skeleton3D
var _left_bone := -1
var _figure_body: Node3D
var _carrying := false
var _received := false
var _delivered := false
var _world_id := ""
var handoff := preload("res://scripts/world/village/market_jug_handoff.gd").new()
var _stall: Node3D
# One visual representation per location: carried by the actual Marcus
# before the market stance, then on Cassia's existing table.
var _lane_carrying: bool = false
var _lane_coins: Node3D
var _lane_pot: MeshInstance3D


func _init() -> void:
	name = "I03MarketProps"
	add_child(order)
	process_priority = 10
	# The carrier root also moves in the physics phase, before idle animation.
	# Reconcile the world-space prop after the default-priority player motion.
	process_physics_priority = 10
	set_process(false)
	set_physics_process(false)


## Cinematic anchors in this node's space (the world root).
func anchor(key: String) -> Vector3:
	match key:
		"i03_hand_coins":
			_sync_lane_props()
			return to_local(_lane_coins.global_position) if is_instance_valid(_lane_coins) and _lane_coins.is_visible_in_tree() else Vector3.INF
		"i03_stall": return I03.STALL_TABLE
		"i03_coins": return I03.STALL_TABLE + COINS
		"i03_pot": return I03.STALL_TABLE + POT + Vector3(0.0, 0.12, 0.0)
		"i03_lane": return Vector3(I03.POINTS.lane.x, 0.0, I03.POINTS.lane.y)
	return Vector3.INF


## Middle of a child's palm from the wrist joint: along the fingers, and off
## the joint line to the skin of the palm (metres).
const FINGER_PALM := Vector2(0.050, 0.014)
var _lane_holder: Node3D


func _box(parent: Node3D, label: String, size: Vector3, at: Vector3, material: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	node.rotation = turn
	node.material_override = material
	parent.add_child(node)
	return node


func _build() -> void:
	if _built:
		return
	_built = true
	var clay := Art.material(Color("a9643f"), 0.78)
	var salt := Art.material(Color("e9e4d8"), 0.97)
	var bronze := Art.material(Color("9a6b3a"), 0.42)
	bronze.metallic = 0.35
	var stall := Node3D.new()
	stall.name = "StallGoods"
	stall.position = I03.STALL_TABLE
	add_child(stall)
	_stall = stall
	for entry: Array in [["SmallMeasure", SMALL_MEASURE, 0.72], ["LargeMeasure", LARGE_MEASURE, 1.0]]:
		var measure := MeshInstance3D.new()
		measure.name = entry[0]
		measure.mesh = _lathe([Vector2(0.0, 0.0), Vector2(0.055, 0.0), Vector2(0.062, 0.012), Vector2(0.066, 0.11), Vector2(0.071, 0.118), Vector2(0.058, 0.118), Vector2(0.054, 0.02), Vector2(0.0, 0.016)])
		measure.material_override = bronze
		measure.position = entry[1]
		measure.scale = Vector3.ONE * float(entry[2])
		stall.add_child(measure)
	_pot = MeshInstance3D.new()
	_pot.name = "MarcusPot"
	_pot.mesh = _lathe([Vector2(0.0, 0.0), Vector2(0.06, 0.0), Vector2(0.105, 0.05), Vector2(0.12, 0.12), Vector2(0.10, 0.19), Vector2(0.078, 0.215), Vector2(0.092, 0.235), Vector2(0.074, 0.236), Vector2(0.066, 0.21), Vector2(0.088, 0.185), Vector2(0.105, 0.12), Vector2(0.09, 0.055), Vector2(0.0, 0.02)])
	_pot.material_override = clay
	_pot.position = POT
	stall.add_child(_pot)
	_salt = MeshInstance3D.new()
	_salt.name = "PotSalt"
	_salt.mesh = _lathe([Vector2(0.086, 0.0), Vector2(0.05, 0.012), Vector2(0.0, 0.02)])
	_salt.material_override = salt
	_pot.add_child(_salt)
	_coins = Node3D.new()
	_coins.name = "MarcusAsses"
	_coins.position = COINS
	stall.add_child(_coins)
	for index in 2:
		var coin := MeshInstance3D.new()
		coin.name = "As%d" % (index + 1)
		var disc := CylinderMesh.new()
		disc.top_radius = 0.0135
		disc.bottom_radius = 0.014
		disc.height = 0.0035
		disc.radial_segments = 20
		coin.mesh = disc
		coin.material_override = bronze
		coin.position = Vector3(index * 0.034, 0.0, index * 0.011)
		coin.rotation = Vector3(0.0, 0.7 * index, 0.04 * index)
		_coins.add_child(coin)
	# Share the exact existing mesh and bronze/clay materials. These are
	# presentation instances, never extra money or another quest object.
	_lane_coins = Node3D.new()
	_lane_coins.name = "MarcusHeldAsses"
	add_child(_lane_coins)
	for source: Node in _coins.get_children():
		var coin_source := source as MeshInstance3D
		if coin_source == null:
			continue
		var carried_coin := MeshInstance3D.new()
		carried_coin.name = coin_source.name
		carried_coin.mesh = coin_source.mesh
		carried_coin.material_override = coin_source.material_override
		carried_coin.position = coin_source.position - Vector3(0.017, 0.0, 0.0055)
		carried_coin.rotation = coin_source.rotation
		_lane_coins.add_child(carried_coin)
	_lane_pot = MeshInstance3D.new()
	_lane_pot.name = "MarcusHeldPot"
	_lane_pot.mesh = _pot.mesh
	_lane_pot.material_override = _pot.material_override
	add_child(_lane_pot)
	_lane_coins.hide()
	_lane_pot.hide()
	var tally := _box(stall, "TallyStick", Vector3(0.20, 0.016, 0.022), TALLY, Art.material(Color("c9b68a"), 0.9), Vector3(0.0, 0.5, 0.0))
	_notch = _box(tally, "FreshNotch", Vector3(0.006, 0.006, 0.024), Vector3(0.05, 0.007, 0.0), Art.material(Color("f1e6c8"), 0.9))
	_jug = _make_jug()
	add_child(_jug)


func _make_jug() -> Node3D:
	var jug := (preload("res://assets/legio/water_pitcher.glb") as PackedScene).instantiate() as Node3D
	jug.name = "StallWaterJug"
	jug.visible = false
	return jug


## Called from GameWorld.sync_state with the authoritative state.
func sync_state(state: Dictionary, figure: Node3D, cassia: Node3D = null) -> void:
	order.sync_state(state, figure)
	var session := str(state.get("world_id", ""))
	if session != _world_id:
		handoff.clear()
	_world_id = session
	handoff.bind(figure, cassia)
	var enabled: bool = state.get("village", {}).has("childhood")
	visible = enabled
	_carrier = figure
	if not enabled:
		_carrying = false
		_received = false
		_delivered = false
		handoff.clear()
		_lane_carrying = false
		_hide_lane_props()
		set_process(false)
		set_physics_process(false)
		if is_instance_valid(_jug):
			_jug.hide()
		return
	_build()
	var s: Dictionary = state.village.childhood.screenplay
	var stance := str(s.get("i03_stance", ""))
	var salt := str(s.get("i03_salt", ""))
	var open: bool = str(s.get("i03s", "")) == "pending"
	var at_stall: bool = open and stance in ["watch", "offer", "object"]
	# Marcus' asses lie on the stall until the matter is settled either way.
	_coins.visible = at_stall and salt.is_empty()
	_pot.visible = at_stall
	_salt.visible = at_stall and salt in ["small", "large", "debt"]
	_salt.position = Vector3(0.0, 0.085 if salt == "small" else 0.165, 0.0)
	_salt.scale = Vector3.ONE * (0.92 if salt == "small" else 1.0)
	_notch.visible = salt == "debt" and open
	_carrying = state.village.childhood.get("carried", []).has("stall_water")
	_delivered = s.get("i03_events", []).has("I-03.service.done") and not _carrying
	_received = open and _delivered and handoff.receiver_available()
	if _carrying and handoff.phase in ["received", "hold"]:
		handoff.clear()
	if _received:
		handoff.received(_jug)
	elif not _carrying:
		handoff.clear()
	_lane_carrying = I03.errand_open(state) and stance.is_empty()
	# When the stance is committed, the same objects belong to the stall.
	# Nothing is awarded to either player or NPC by this visual transition.
	set_process(_carrying or _lane_carrying or _received)
	set_physics_process(_carrying or _lane_carrying)
	_sync_lane_props()
	if _carrying:
		_ensure_hand()
		_place_in_hand()
	elif _received:
		if handoff.phase == "hold":
			handoff.sample(0.0, _jug)
		_jug.show()
	elif _delivered:
		_place_on_stall()
	else:
		_jug.hide()


func coins_visible() -> bool:
	return _built and _coins.visible and visible


func pot_fill() -> String:
	if not _built or not _pot.visible:
		return "absent"
	if not _salt.visible:
		return "empty"
	return "small" if _salt.position.y < 0.1 else "large"


func jug_in_hand() -> bool:
	return _built and _carrying and is_instance_valid(_jug) and _jug.visible


func begin_handoff() -> bool:
	return _carrying and handoff.start()


func cancel_handoff() -> void:
	handoff.clear()
	if _received and handoff.receiver_available():
		handoff.received(_jug)
	elif _delivered:
		_place_on_stall()
	elif _carrying:
		_sync_held_jug()


func _place_on_stall() -> void:
	# Ownership persists when Cassia leaves or the family finishes its market errand.
	_jug.transform = Transform3D(Basis.IDENTITY, I03.STALL_TABLE + Vector3(0.80, 0.0, 0.38))
	_jug.show()


func _process(delta: float) -> void:
	_sync_held_jug()
	if not handoff.phase.is_empty():
		var outcome := handoff.sample(delta, _jug)
		if outcome == "contact":
			transfer_contact.emit(_world_id)
			if handoff.phase == "contact":
				cancel_handoff()
		elif outcome == "cancel":
			cancel_handoff()


func _physics_process(_delta: float) -> void:
	_sync_held_jug()


func _sync_held_jug() -> void:
	if _carrying:
		_ensure_hand()
		_place_in_hand()
	_sync_lane_props()


func _hide_lane_props() -> void:
	if is_instance_valid(_lane_holder) and "presenting_hands" in _lane_holder:
		_lane_holder.set("presenting_hands", 0.0)
	_lane_holder = null
	if is_instance_valid(_lane_coins):
		_lane_coins.hide()
	if is_instance_valid(_lane_pot):
		_lane_pot.hide()


func _sync_lane_props() -> void:
	# The world owns Marcus' identity and presence. Never show a detached
	# object when the real companion or his current imported rig is absent.
	if not _lane_carrying or not is_instance_valid(_lane_coins) or not is_instance_valid(_lane_pot):
		_hide_lane_props()
		return
	var world := get_parent()
	if not is_instance_valid(world) or not world.has_method("get_cinematic_figure"):
		_hide_lane_props()
		return
	var marcus := world.call("get_cinematic_figure", "marcus") as Node3D
	if not is_instance_valid(marcus) or not marcus.is_visible_in_tree():
		_hide_lane_props()
		return
	var model := marcus.get_node_or_null("Model")
	if not is_instance_valid(model):
		_hide_lane_props()
		return
	var rigs: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1:
		_hide_lane_props()
		return
	var rig := rigs[0] as Skeleton3D
	var right: int = rig.find_bone("Hand_R")
	var left: int = rig.find_bone("Hand_L")
	if right < 0 or left < 0:
		_hide_lane_props()
		return
	# A friend with real fingers shows the coins on his open right hand and
	# bears the pot on his left; both lie on the measured palm of the live pose.
	var right_hand: Dictionary = marcus.call("finger_hand", "R") if marcus.has_method("finger_hand") else {}
	var left_hand: Dictionary = marcus.call("finger_hand", "L") if marcus.has_method("finger_hand") else {}
	if not right_hand.is_empty() and not left_hand.is_empty():
		_lane_holder = marcus
		if marcus.has_method("present_hands"):
			marcus.call("present_hands", 1.0)
		else:
			marcus.set("presenting_hands", 1.0)
		right_hand = marcus.call("finger_hand", "R")
		left_hand = marcus.call("finger_hand", "L")
		var to_world: Transform3D = rig.global_transform
		var up_r: Vector3 = (to_world.basis * (right_hand.palm as Vector3)).normalized()
		var along_r: Vector3 = (to_world.basis * (right_hand.fingers as Vector3)).normalized()
		var across_r: Vector3 = up_r.cross(along_r).normalized()
		var palm_r: Vector3 = to_world * (right_hand.wrist as Vector3) + along_r * FINGER_PALM.x + up_r * FINGER_PALM.y
		_lane_coins.global_transform = Transform3D(Basis(across_r, up_r, along_r), palm_r)
		var up_l: Vector3 = (to_world.basis * (left_hand.palm as Vector3)).normalized()
		var along_l: Vector3 = (to_world.basis * (left_hand.fingers as Vector3)).normalized()
		var palm_l: Vector3 = to_world * (left_hand.wrist as Vector3) + along_l * FINGER_PALM.x + up_l * FINGER_PALM.y
		_lane_pot.global_transform = Transform3D(Basis.IDENTITY, palm_l)
		_lane_coins.show()
		_lane_pot.show()
		return
	# The existing authored bones point from wrist towards the fingers.
	# Map the authored rest-space palm direction into the sampled hand pose;
	# keep coin size in world metres rather than scaling a second time.
	var right_pose: Transform3D = rig.global_transform * rig.get_bone_global_pose(right)
	var left_pose: Transform3D = rig.global_transform * rig.get_bone_global_pose(left)
	if not right_pose.is_finite() or not left_pose.is_finite():
		_hide_lane_props()
		return
	var hand_basis: Basis = right_pose.basis.orthonormalized()
	var rest_basis: Basis = rig.get_bone_global_rest(right).basis.orthonormalized()
	var fingers: Vector3 = hand_basis.y.normalized()
	var normal: Vector3 = hand_basis * rest_basis.inverse() * Vector3.BACK
	normal = normal - fingers * normal.dot(fingers)
	if normal.length_squared() < 0.0001:
		normal = hand_basis.z
	normal = normal.normalized()
	var across: Vector3 = normal.cross(fingers).normalized()
	var along: Vector3 = across.cross(normal).normalized()
	# Authored placement candidate, not a certified skin contact: real
	# rendered palm and pot contact still need independent visual review.
	var palm: Vector3 = right_pose.origin + fingers * 0.040 + normal * 0.012
	_lane_coins.global_transform = Transform3D(Basis(across, normal, along), palm)
	# Support the upright pot from the opposite hand; keep it independent
	# of the child's wrist rotation, as for the existing carried pitcher.
	var outward: Vector3 = left_pose.origin - marcus.global_position
	outward.y = 0.0
	outward = outward.normalized() if outward.length_squared() > 0.0001 else marcus.global_basis.x.normalized()
	_lane_pot.global_transform = Transform3D(Basis.IDENTITY, left_pose.origin + Vector3.UP * 0.012 + outward * 0.025)
	_lane_coins.show()
	_lane_pot.show()


func _place_in_hand() -> void:
	# The actual jug remains owned by the market props, not a disposable LOD.
	if not _carrying or handoff.phase not in ["", "approach"]:
		return
	if not is_instance_valid(_skeleton) or _left_bone < 0:
		_jug.hide()
		return
	# Carry the pitcher upright with the actual handle at the palm, rather
	# than placing its origin beneath the wrist (which can put fingers in the rim).
	var wrist := _skeleton.to_global(_skeleton.get_bone_global_pose(_left_bone).origin)
	var basis := _skeleton.global_basis.orthonormalized()
	if _skeleton.get_bone_global_rest(_left_bone).origin.x < 0.0:
		basis *= Basis(Vector3.UP, PI)
	_jug.global_transform = Transform3D(basis, wrist + basis * PALM_OFFSET - basis * JUG_GRIP)
	_jug.show()


func _ensure_hand() -> void:
	var body: Variant = _carrier.get("body") if is_instance_valid(_carrier) else null
	if is_instance_valid(_figure_body) and body == _figure_body:
		return
	if is_instance_valid(_skeleton) and _skeleton.skeleton_updated.is_connected(_place_in_hand):
		_skeleton.skeleton_updated.disconnect(_place_in_hand)
	_skeleton = null
	_figure_body = null
	_left_bone = -1
	if not is_instance_valid(body) or not body is Node3D:
		return
	_figure_body = body
	var skeletons := (body as Node3D).find_children("*","Skeleton3D",true,false)
	if skeletons.is_empty():
		return
	_skeleton = skeletons[0] as Skeleton3D
	_left_bone = _skeleton.find_bone("Hand_L")
	if _left_bone >= 0:
		_skeleton.skeleton_updated.connect(_place_in_hand)


## Smooth lathe: shared vertices per ring, so normals interpolate around the
## vessel; the profile supplies the hard edges at rims.
func _lathe(profile: Array[Vector2]) -> ArrayMesh:
	const SEGMENTS := 28
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for row in profile.size():
		for index in SEGMENTS + 1:
			var angle := TAU * index / SEGMENTS
			tool.set_uv(Vector2(float(index) / SEGMENTS, float(row) / maxf(1.0, profile.size() - 1.0)))
			tool.add_vertex(Vector3(cos(angle) * profile[row].x, profile[row].y, sin(angle) * profile[row].x))
	for row in profile.size() - 1:
		for index in SEGMENTS:
			var a := row * (SEGMENTS + 1) + index
			var b := a + 1
			var c := a + SEGMENTS + 1
			var d := c + 1
			for corner: int in [a, c, b, b, c, d]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()
