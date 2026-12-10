extends Node3D
## I-01 props: the three named family cups and the family jug. Presentation
## only – every position is derived from the saved I-01 state (shelf, hand,
## table) and never changes it. The jug follows the live wrist with a
## bounded procedural pickup/pour/setdown transition; saves settle directly.

signal jug_action_finished(action: String, completed: bool)
signal transfer_contact(world_id: String)

var handoff := preload("res://scripts/world/village/market_jug_handoff.gd").new()
var _world_id := ""
var _father_holds := false

const Objects := preload("res://scripts/story/mission_documents.gd")
const I01 = preload("res://scripts/story/i01_three_cups.gd")
const Art = preload("res://scripts/world/village_art.gd")
const WaterMotion := preload("res://scripts/world/village/i01_water_motion.gd")
const FLOOR := 0.3925
## Family home baker_home sits at (-13, 0, 11) with yaw 0; room-local offsets.
const ROOM := Vector3(-13.0, FLOOR, 11.0)
const SHELF_SLOTS := {"julia":Vector3(-2.32, 1.08, -0.27), "silvanus":Vector3(-2.32, 1.08, 0.03), "player":Vector3(-2.32, 1.08, 0.33)}
const SHELF_ORIGIN := Vector3(0.0, 0.0, 1.05)
## Set the three individual cups along the serving edge of the real table.
## The bed and both parents block access to its north and east sides.
const TABLE_SLOTS := {"julia":Vector3(-1.42, 0.865, -0.17), "silvanus":Vector3(-0.62, 0.865, -0.17), "player":Vector3(-1.0, 0.865, -0.17)}
const JUG_TABLE := Vector3(-1.69, 0.865, -0.23)
## The empty family jug waits on a flat stone at the foot of the wall bench
## (bench front at x 1.68), where the boy picks it up (TAKE_CLIP). The stone
## lifts the handle's carry point (JUG_GRIP) to the height of his finger
## crook in the unchanged Meshy clip (TAKE_CROOK_Y), so the hand closes in
## the handle instead of resting on top of it (owner decision 10.12.2026).
const JUG_BENCH := Vector3(1.49, 0.06, 0.18)
## Flat stone under the jug: its top is JUG_BENCH.y; a slightly irregular
## round slab, textured with the interior stone of the house.
const JUG_STONE_RADIUS := .17
const JUG_STONE_SIDES := 9
const JUG_HAND := Vector3(0.0, -0.34, 0.06)
# Measured from water_pitcher.glb: handle is on +X; rim is 0.389 m high.
const JUG_GRIP := Vector3(.168,.28,0)
# The bearing landmark is behind the skin. In this open right hand it must
# lie 13 mm outside the clay belly, whose radius here is 149 mm.
const JUG_SUPPORT := Vector3(-.162,.173,0)
## Finger closure, -1 flat open, 0 hanging loose, 1 closed: reaching, loose,
## bearing a load on the open palm, sliding along a handle, closed around it.
const HAND_OPEN := -.7
const HAND_LOOSE := .1
const HAND_BEARING := -.9
const HAND_CLOSED := 1.0
const JUG_MOUTH := Vector3(0,.389,0)
const JUG_POUR_LIP := Vector3(0,.389,.046)
# Actual imported mouth vertices (min radii: jug .04596 m; cups >= .07819 m
# as authored, .0352 m at CUP_SCALE). Keep the presentation ring within the
# receiver opening, not on the table.
const JUG_RIPPLE_RADIUS := .040
const CUP_RIPPLE_RADIUS := .031
## The family cup GLBs are authored about 2.5 times a Roman beaker
## (0.21 x 0.15 x 0.21 m, a flowerpot next to the candle). Their mesh children
## are scaled once to 9.5 cm across and 9 cm tall; the root stays unscaled
## because _place and _follow_hand own its transform.
const CUP_SCALE := Vector3(.45, .60, .45)
## Authored cup mouth (centre of the rim plane); the player's cup has its bowl
## off-centre towards +X, away from its handle.
const CUP_MOUTH_AUTHORED := Vector3(0.0, .147, 0.0)
const PLAYER_CUP_MOUTH_AUTHORED := Vector3(.033, .147, 0.0)
## Filled and empty water surface heights in the authored cup.
const CUP_WATER_FULL := .118
const CUP_WATER_EMPTY := .024
const CUP_WATER_RADIUS := .084
const WELL_DURATION := 15.2
## The crank is on the well's +X side. Reach it around the stone ring; the
## player controller remains the only owner of collision and translation.
## He fetches and pours the bucket from in front of the windlass post, not
## from behind it: the bucket station, the jug on the rim and the pour are
## turned by WELL_STAGE about the well's axis, so no arm reaches through the
## post. At the crank he stands clear of the circle its handle sweeps.
const WELL_STAGE := -PI/6.0
## Arm weight of a hand that reaches for, or lets go of, something it does not
## touch: full weight is reserved for contact.
const HAND_REACHING := .98
const WELL_OPERATOR := Vector3(.575, 0.0, .644)
const WELL_CRANK_OPERATOR := Vector3(1.15, 0.0, .16)
const WELL_STATION_CHANGES := [1.1, 5.9, 11.5, 13.4]
const WELL_APPROACH_RADIUS := .92
const WELL_APPROACH_SPEED := 1.25
const WELL_APPROACH_TIMEOUT := 18.0
const POUR_DURATION := 6.6
const POUR_START := 0.45
const POUR_CUP_SPAN := 1.75
## Taking the family jug is one Meshy clip on the boy, Meshy's "Collect
## Object" from the motion library (picking up an item): he crouches, his
## left hand closes on the jug standing on the floor at the foot of the wall
## bench, and he rises with it at his side. The library has no standing
## left-hand take at bench height for the Meshy boy (measured 10.12.2026, all
## 656 clips), so the jug waits on the floor, where a clay water jug stands in
## a farmhouse anyway. Measured on the Meshy boy: at clip second TAKE_CONTACT,
## when the crouched hand starts to rise, his left finger crook lies
## TAKE_REACH from his origin (x right, -z ahead) and TAKE_CROOK_Y above his
## floor. Standing on its stone, the jug's carry point in the handle
## (TAKE_GRIP = JUG_GRIP) is at that height. Until then the jug stands; from then on
## it hangs upright from the crook; at TAKE_REST he stands upright again and
## the carry takes the jug over. No arm is posed by code during the pickup.
const TAKE_CLIP := "collect_object"
const TAKE_FROM := .45
const TAKE_CONTACT := 3.50
const TAKE_REST := 4.60
const TAKE_REACH := Vector3(-.2015, 0.0, -.3938)
const TAKE_CROOK_Y := .34
const TAKE_GRIP := JUG_GRIP
## The jug joins the closing hand over TAKE_CATCH; the carry eases in over
## TAKE_SETTLE while the clip crossfades into the stance.
const TAKE_CATCH := .15
const TAKE_SETTLE := .30
const TAKE_BLEND := .30
const TAKE_APPROACH_SPEED := .9
const TAKE_APPROACH_TIMEOUT := 5.0
## The boy faces the wall bench (room +X) to take the jug.
const TAKE_FACING := Vector3.RIGHT
## Fallback without jointed hands: offsets in the rest-corrected Hand_R frame.
const HAND_CUPS := {"julia":Vector3(0.0, -0.02, 0.05), "silvanus":Vector3(0.0, 0.10, 0.05), "player":Vector3(0.0, 0.22, 0.05)}
## Carried cups stand upright (like the carried jug) as one nested stack: the
## boy's own crooked cup on top lies in his right hand, its axis through the
## hand's measured grip centre for an object of its outer diameter at the grip
## height (hand_crook with that span), so palm and fingers lie on its outside
## wall. Silvanus's and Julia's cups hang nested below it, each HAND_CUP_NEST
## lower: the scaled cups taper from 6.8 cm at the base to 7.4 cm inside the
## rim, so a nested base clears the wall around it, and the stack never rises
## through a hand that holds it from above.
const HAND_CUP_SPAN := .085
const HAND_CUP_GRIP_HEIGHT := .062
const HAND_CUP_NEST := .05
const HAND_CUP_STACK := {"julia":0, "silvanus":1, "player":2}

var _cups: Dictionary = {}
var _water: Dictionary = {}
var _jug: Node3D
var _skeleton: Skeleton3D
var _right_bone := -1
var _left_bone := -1
var _right_rest := Basis.IDENTITY
var _left_rest := Basis.IDENTITY
var _figure_body: Node3D
var _bench_jug: Node3D
var _carrier: Node3D
var _held_cups: Array[String] = []
var _holding_jug := false
var _full_jug := false
var _family_carry := false
var _water_motion := WaterMotion.new()
var _solving_grip := false
var _film_pour := false
var _serving_clock := 0.0
var _serving_distance := 0.0
var _jug_mode := ""
var _jug_pending := ""
var _jug_action := ""
var _jug_clock := 0.0
var _jug_duration := .32
var _jug_from := Transform3D.IDENTITY
var _jug_goal := Transform3D.IDENTITY
var _world_active := true
var _well_ready := false
var _well_approach_clock := 0.0
var _well_arrival_time := 0.0
var _well_started := false
## "approach", "reach" or "settle" while the bench pickup runs; empty otherwise.
var _take_phase := ""
var _take_clock := 0.0
var _take_length := 0.0
var _take_caught := -1.0
var _take_from := Transform3D.IDENTITY


func _well_operator_at(seconds: float) -> Vector3:
	return WELL_CRANK_OPERATOR if (seconds >= 1.1 and seconds < 5.9) or (seconds >= 11.5 and seconds < 13.4) else WELL_OPERATOR


func set_world_active(active: bool) -> void:
	_world_active = active
	if not active:
		cancel_father_handoff()
	_sync_water_fx_clock()


## Water particles and ripples use their own process clocks. Hold them with
## the gameplay timeline, but keep the explicitly film-driven pour alive.
## This changes presentation only; the action and save owners stay intact.
func _sync_water_fx_clock() -> void:
	var splash: Node3D = _water_motion.splash
	if not is_instance_valid(splash):
		return
	var running := _world_active or _film_pour
	splash.process_mode = Node.PROCESS_MODE_INHERIT if running else Node.PROCESS_MODE_DISABLED
	var particles := splash.get_node_or_null("Droplets") as CPUParticles3D
	if is_instance_valid(particles):
		particles.speed_scale = 1.0 if running else 0.0


## Loading another save or leaving the scene cancels presentation only.
## The saved mission state is authoritative and sync_state settles its prop.
func cancel_water_presentation() -> void:
	cancel_father_handoff()
	var action := _jug_action if not _jug_action.is_empty() else _jug_pending
	_water_motion.finish()
	_jug_action = ""
	_jug_pending = ""
	_film_pour = false
	_sync_water_fx_clock()
	_well_ready = false
	_well_approach_clock = 0.0
	_well_arrival_time = 0.0
	_well_started = false
	_take_phase = ""
	_take_caught = -1.0
	if is_instance_valid(_jug):
		_jug.global_transform = _jug_goal
		_jug.visible = visible and _jug_mode != "away"
	if not action.is_empty():
		jug_action_finished.emit(action, false)


## A request to GameWorld's existing movement authority, never a teleport or
## a second move_and_slide. The arc stays outside the imported stone ring.
func water_approach_motion(from: Vector3, delta: float) -> Dictionary:
	if _jug_action == "i01_take_jug" and _take_phase == "approach" and _world_active:
		return _take_approach(from, delta)
	if _jug_action != "i01_well" or _well_ready or not _world_active:
		return {}
	if not _water_motion.bind_well() or not from.is_finite():
		set_meta("well_approach_failure", "missing_well")
		cancel_water_presentation()
		return {}
	_well_approach_clock += maxf(delta, 0.0)
	if _well_approach_clock >= WELL_APPROACH_TIMEOUT:
		# An obstructed operator station must not trap the player forever.
		# Report cancellation; Main must not book water for an unfinished action.
		set_meta("well_approach_failure", "blocked_operator_station")
		cancel_water_presentation()
		return {}
	var well: Node3D = _water_motion.well
	var local := well.to_local(from)
	local.y = 0.0
	var operator := _well_operator_at(_jug_clock)
	var target := operator
	var radius := maxf(WELL_APPROACH_RADIUS, operator.length())
	var angle := atan2(local.z, local.x) if local.length() > .001 else 0.0
	var target_angle := atan2(operator.z, operator.x)
	var turn := angle_difference(angle, target_angle)
	if local.length() < radius - .08:
		target = Vector3(cos(angle), 0.0, sin(angle)) * radius
	elif absf(turn) > .16:
		var next_angle := angle + clampf(turn, -.28, .28)
		target = Vector3(cos(next_angle), 0.0, sin(next_angle)) * radius
	var to := well.to_global(target) - from
	to.y = 0.0
	var remaining := (Vector2(local.x, local.z) - Vector2(operator.x, operator.z)).length()
	var facing := well.global_basis * (Vector3.LEFT if operator == WELL_CRANK_OPERATOR else Basis(Vector3.UP,WELL_STAGE)*Vector3.LEFT)
	facing.y = 0.0
	facing = facing.normalized()
	if remaining < .006:
		to = Vector3.ZERO
		var forward := -_carrier.global_basis.z.normalized() if is_instance_valid(_carrier) else facing
		_well_arrival_time = _well_arrival_time + maxf(delta, 0.0) if forward.dot(facing) > .997 else 0.0
		if _well_arrival_time >= .12:
			_well_ready = true
			if not _well_started:
				_jug_from = _jug_goal
				_well_started = true
			set_meta("well_approach_failure", "")
	else:
		_well_arrival_time = 0.0
	return {"direction":to.normalized(), "speed":minf(WELL_APPROACH_SPEED, to.length() * 3.0),
		"facing":facing if remaining < .007 else to.normalized()}

func begin_jug_action(action: String) -> void:
	if action in ["i01_take_jug","i01_well","i01_park_jug","i01_pour","fill_water","i07_water_fetch","i07_water_bring"]:
		_jug_pending = action

func jug_in_hand() -> bool:
	# Taken in the saved state, but in the hand only once the pickup releases it.
	return visible and _holding_jug and _take_phase not in ["approach", "reach"]

func full_jug_carried() -> bool:
	return jug_in_hand() and _full_jug

func jug_animating() -> bool:
	return not _jug_action.is_empty()

func water_interaction_active() -> bool:
	return _jug_action in ["i01_well","i01_pour","i01_take_jug"]

## While the boy reaches for the jug on the bench the clip clock here owns his
## pose: the world must not drive his figure back towards a stance meanwhile.
func owns_figure_pose() -> bool:
	return _take_phase == "reach"

func begin_film_pour() -> void:
	_film_pour = _jug_action == "i01_pour"
	_serving_clock = 0.0
	_serving_distance = 0.0
	_sync_water_fx_clock()

func sample_film_pour(seconds: float) -> void:
	if _film_pour and _jug_action == "i01_pour":
		_jug_clock = clampf(seconds,0.0,_jug_duration)
		_sample_water_action()

## World-space centre of the physical pour, shared with the film camera.
## Presentation only; use the same timeline and actual imported props.
func cinematic_pour_focus() -> Vector3:
	if not _film_pour or _jug_action != "i01_pour" or not is_instance_valid(_jug):
		return Vector3.INF
	var index := clampi(floori((_jug_clock - POUR_START) / POUR_CUP_SPAN), 0, I01.CUPS.size() - 1)
	var owner: String = I01.CUPS[index]
	var cup: Node3D = _cups.get(owner)
	if not is_instance_valid(cup):
		return Vector3.INF
	var mouth := _cup_mouth(owner)
	# Blend between actual receivers while the jug travels to the next cup.
	# During the active stream both endpoints are the same as the water FX.
	if index > 0:
		var local := clampf((_jug_clock - POUR_START - float(index) * POUR_CUP_SPAN) / POUR_CUP_SPAN, 0.0, 1.0)
		mouth = _cup_mouth(I01.CUPS[index - 1]).lerp(mouth, smoothstep(0.0, 0.25, local))
	var lip := _jug.to_global(JUG_POUR_LIP)
	return mouth.lerp(lip, 0.5) if mouth.is_finite() and lip.is_finite() else Vector3.INF


func settle_film_pour() -> void:
	if _film_pour and _jug_action == "i01_pour":
		_jug_clock = _jug_duration
		_sample_water_action()
	_film_pour = false
	_sync_water_fx_clock()



func _init() -> void:
	name = "I01FamilyProps"
	handoff.wait_for_facing = true
	# Follow the hands after VillagePerson updates the skeleton for this frame.
	process_priority = 10
	set_process(false)


static func world_point(local: Vector3) -> Vector3:
	return ROOM + local


static func anchor(key: String) -> Vector3:
	match key:
		"i01_table": return world_point(Vector3(-1.1, 0.865, -0.61))
		"i01_shelf": return world_point(SHELF_ORIGIN + Vector3(-2.32, 1.08, 0.0))
		# The loaf on the table (household_designs.gd baker_home "table_bread").
		"i01_bread": return world_point(Vector3(-1.55, 0.90, -0.42))
		# Centre of the open family door (south wall, clear width 1.12 m).
		"i01_door": return world_point(Vector3(0.0, 1.0, 2.15))
		# Just in front of the cooking hearth (household_designs.gd HEARTH, SE corner).
		"i01_hearth": return world_point(Vector3(1.40, 0.55, 1.30))
		"i01_bed": return Vector3(I01.POINTS.home_bed.x, FLOOR, I01.POINTS.home_bed.y)
		"i01_well": return Vector3(I01.POINTS.well.x, 0.0, I01.POINTS.well.y)
		"i01_julia": return Vector3(I01.POINTS.julia_table.x, FLOOR, I01.POINTS.julia_table.y)
		"i01_silvanus": return Vector3(I01.POINTS.silvanus_table.x, FLOOR, I01.POINTS.silvanus_table.y)
		"i01_player_table": return Vector3(I01.POINTS.player_table.x, FLOOR, I01.POINTS.player_table.y)
	return Vector3.INF


func _build() -> void:
	if not _cups.is_empty():
		return
	var water := Art.material(Color("4f6a66"), .12)
	for owner: String in I01.CUPS:
		var scene := load(Objects.ENTRIES["cup_"+owner].model) as PackedScene
		var cup := scene.instantiate() as Node3D
		cup.name = "FamilyCup_" + owner
		cup.set_meta("i01_cup", owner)
		add_child(cup)
		_cups[owner] = cup
		# Scale the imported parts about the cup's base centre (its origin).
		for part: Node in cup.get_children():
			if part is Node3D:
				(part as Node3D).transform = Transform3D(Basis.from_scale(CUP_SCALE), Vector3.ZERO) * (part as Node3D).transform
		var surface := MeshInstance3D.new()
		surface.name = "Water"
		var disc := CylinderMesh.new()
		disc.top_radius = CUP_WATER_RADIUS * CUP_SCALE.x
		disc.bottom_radius = CUP_WATER_RADIUS * CUP_SCALE.x
		disc.height = .004
		disc.radial_segments = 12
		surface.mesh = disc
		surface.material_override = water
		surface.position = _cup_mouth_local(owner) * Vector3(1, 0, 1) + Vector3.UP * CUP_WATER_FULL * CUP_SCALE.y
		cup.add_child(surface)
		_water[owner] = surface
	_jug = (load(Objects.ENTRIES.water_jug.model) as PackedScene).instantiate() as Node3D
	_jug.name = "FamilyJug"
	add_child(_jug)
	_build_jug_stone()
	_water_motion.setup(self)
	_sync_water_fx_clock()


## The flat stone the empty jug stands on at the bench (JUG_BENCH).
func _build_jug_stone() -> void:
	var slab := CylinderMesh.new()
	slab.top_radius = JUG_STONE_RADIUS * .93
	slab.bottom_radius = JUG_STONE_RADIUS
	slab.height = JUG_BENCH.y
	slab.radial_segments = JUG_STONE_SIDES
	slab.rings = 1
	var paint := ORMMaterial3D.new()
	paint.albedo_texture = load("res://assets/interiors/textures/stone_albedo.png") as Texture2D
	paint.normal_enabled = true
	paint.normal_texture = load("res://assets/interiors/textures/stone_normal.png") as Texture2D
	paint.orm_texture = load("res://assets/interiors/textures/stone_orm.png") as Texture2D
	paint.uv1_scale = Vector3(.5, .5, .5)
	var stone := MeshInstance3D.new()
	stone.name = "JugStone"
	stone.mesh = slab
	stone.material_override = paint
	# Its own small turn, so the polygon edge does not line up with the bench.
	stone.transform = Transform3D(Basis(Vector3.UP, .4), world_point(Vector3(JUG_BENCH.x, JUG_BENCH.y * .5, JUG_BENCH.z)))
	add_child(stone)


## Called from GameWorld.sync_state with the authoritative state.
func begin_handoff() -> bool:
	return _holding_jug and visible and (_jug_action.is_empty() or _jug_action == "fill_water") and handoff.start()


func cancel_father_handoff() -> void:
	if handoff.phase in ["approach", "offer", "contact"]:
		handoff.clear()
		if _holding_jug:
			_sync_hands()


func sync_state(state: Dictionary, figure: Node3D, father: Node3D = null) -> void:
	_build()
	var session := str(state.get("world_id", ""))
	if _world_id != session:
		handoff.clear()
	_world_id = session
	handoff.bind(figure, father)
	var prior := _jug.global_transform
	var prior_visible := _jug.visible
	var enabled: bool = state.get("village", {}).has("childhood")
	visible = enabled
	_find_bench_jug()
	_carrier = figure
	_held_cups.clear()
	_holding_jug = false
	_full_jug = false
	_family_carry = false
	if not enabled:
		_father_holds = false
		handoff.clear()
		cancel_water_presentation()
		_jug_mode = ""
		_jug.hide()
		set_process(false)
		if is_instance_valid(_bench_jug):
			_bench_jug.visible = true
		return
	var view := I01.presentation(state)
	_full_jug = str(view.water) == "jug"
	_family_carry = str(view.water) in ["empty_jug","jug"]
	var cup_state: Dictionary = view.cups
	var filled: bool = str(view.water) in ["poured", "silvanus"] or str(view.status) == "legacy"
	for owner: String in I01.CUPS:
		var cup: Node3D = _cups[owner]
		var where := str(cup_state.get(owner, "shelf"))
		if where == "hand":
			_held_cups.append(owner)
		elif where == "table":
			_place(cup, world_point(TABLE_SLOTS[owner]), Basis(Vector3.UP, 0.35 * I01.CUPS.find(owner)))
		else:
			_place(cup, world_point(SHELF_ORIGIN + SHELF_SLOTS[owner]), Basis.IDENTITY)
		if _jug_action != "i01_pour" and _jug_pending != "i01_pour":
			_water[owner].visible = filled and where == "table"
			_water[owner].position.y = .118
	var next_mode := str(view.jug)
	# The same family vessel also supplies the later supervised gate watch.
	# Do not inject a second inventory item or keep the I-01 carry flag alive.
	var child: Dictionary = state.village.childhood
	var watch_water := str(child.screenplay.get("i07_water","locked"))
	if watch_water == "carry":
		next_mode = "hand"
	elif watch_water == "complete" and child.get("gear","") == "loaned":
		next_mode = "gate"
	var steps: Array = child.get("completed", [])
	_father_holds = next_mode == "away" and not steps.is_empty() and steps.back() == "father_morning" and handoff.receiver_available()
	if _father_holds:
		handoff.received(_jug)
	elif handoff.phase in ["received", "hold"] or (not child.get("carried", []).has("water_jug") and handoff.active()):
		handoff.clear()
	if next_mode != _jug_mode and _jug_pending.is_empty():
		cancel_water_presentation()
	_jug_mode = next_mode
	_holding_jug = next_mode == "hand"
	if _holding_jug:
		_ensure_hands()
		if _left_bone >= 0:
			_jug_goal = _carry_transform()
	elif next_mode == "away":
		_jug_goal = prior
	elif next_mode == "gate":
		# Next to, rather than in the middle of, the authored gate route.
		_jug_goal = global_transform*Transform3D(Basis.IDENTITY,Vector3(1.0,.04,-46.0))
	else:
		var destination := JUG_TABLE if next_mode == "table" else JUG_BENCH
		var orientation := Basis(Vector3.UP,PI) if next_mode == "table" else _bench_basis()
		_jug_goal = global_transform*Transform3D(orientation,world_point(destination))
	if not _jug_pending.is_empty():
		_jug_action = _jug_pending
		_jug_pending = ""
		_jug_clock = 0.0
		_well_ready = false
		_well_approach_clock = 0.0
		_well_arrival_time = 0.0
		_well_started = false
		if _jug_action == "i01_well":
			set_meta("well_approach_failure", "")
			set_meta("well_phase", "")
		_jug_duration = POUR_DURATION if _jug_action == "i01_pour" else WELL_DURATION if _jug_action == "i01_well" else .32
		_jug_from = prior
		if _jug_action == "i01_take_jug" and _begin_take(prior if prior_visible else global_transform*Transform3D(_bench_basis(),world_point(JUG_BENCH))):
			pass
		elif _holding_jug and (_jug_action == "i07_water_fetch" or not prior_visible or prior.origin.distance_to(_jug_goal.origin) > 1.25):
			# The well action starts locally, never flies from the family bench.
			_jug_from = _jug_goal
			_jug_from.origin.y -= .24
		if not _holding_jug and _jug_action != "i01_pour" and next_mode in ["table","gate"] and prior.origin.distance_to(_jug_goal.origin) > .85:
			# Interaction range exceeds arm reach: use a local tabletop
			# approach rather than stretching the model or flying a prop.
			_jug_from = _jug_goal
			_jug_from.origin.y += .18
		_jug.global_transform = _jug_from
		_jug.show()
		if _jug_action == "i01_pour":
			for owner: String in I01.CUPS:
				_set_water_level(owner,0.0)
	elif _jug_action.is_empty():
		_jug.global_transform = _jug_goal
		_jug.visible = next_mode != "away" and (not _holding_jug or _left_bone >= 0)
	else:
		_jug.global_transform = prior
		_jug.visible = prior_visible
	if _father_holds:
		_jug.show()
		if handoff.phase == "hold":
			handoff.sample(0.0, _jug)
	var carrying := not _held_cups.is_empty() or _holding_jug or jug_animating() or _father_holds
	set_process(carrying)
	if carrying:
		_sync_hands()
	# The original bench jug stands for the same object; never show two.
	if is_instance_valid(_bench_jug):
		_bench_jug.visible = false


func cup_location(owner: String) -> String:
	if not _cups.has(owner):
		return ""
	var cup: Node3D = _cups[owner]
	if owner in _held_cups:
		return "hand" if cup.visible and _right_bone >= 0 else "elsewhere"
	var at := cup.global_position
	for slot: String in ["table", "shelf"]:
		var expected: Vector3 = world_point(TABLE_SLOTS[owner]) if slot == "table" else world_point(SHELF_ORIGIN + SHELF_SLOTS[owner])
		if at.distance_to(expected) < 0.02:
			return slot
	return "elsewhere"


func cup_node(owner: String) -> Node3D:
	return _cups.get(owner)


func jug_node() -> Node3D:
	return _jug


func _place(item: Node3D, at: Vector3, basis: Basis) -> void:
	item.transform = Transform3D(basis, at)
	item.visible = true


func _process(delta: float) -> void:
	_sync_hands()
	if not handoff.phase.is_empty() and not jug_animating():
		var outcome := handoff.sample(delta, _jug)
		if outcome == "contact":
			transfer_contact.emit(_world_id)
			cancel_father_handoff()
		elif outcome == "cancel":
			handoff.clear()
			if _father_holds:
				_jug.hide()
			elif _holding_jug:
				_sync_hands()
		return
	if jug_animating():
		if not _take_phase.is_empty():
			if _world_active and _take_phase != "approach":
				_sample_take(delta)
			return
		if _jug_action == "i01_well" and not _well_ready:
			# During the collision-driven approach the empty vessel stays in
			# the live hand; neither the bucket nor the timeline runs ahead.
			if not _well_started:
				_jug.global_transform = _jug_goal
				_grip(_jug.global_transform, false)
			else:
				_sample_well(_jug_clock)
			return
		if not _film_pour and _world_active:
			var next := _jug_clock+maxf(delta,0.0)
			if _jug_action == "i01_well":
				for boundary: float in WELL_STATION_CHANGES:
					if _jug_clock < boundary and next >= boundary:
						next = boundary
						_well_ready = false
						_well_arrival_time = 0.0
						break
			_jug_clock = next
		_sample_water_action()
	elif _family_carry and _holding_jug:
		_grip(_jug.global_transform,_full_jug)


func _sample_water_action() -> void:
	var action := _jug_action
	if action.is_empty():
		return
	var t := clampf(_jug_clock/_jug_duration,0.0,1.0)
	match _jug_action:
		"i01_well": _sample_well(_jug_clock)
		"i01_pour": _sample_pour(_jug_clock)
		_:
			_jug.global_transform = _jug_from.interpolate_with(_jug_goal,smoothstep(0,1,t))
			if _jug_action == "i01_take_jug":
				_grip(_jug.global_transform,false)
	# Binding can fail and cancel inside the sample, including the last frame.
	# Such an abort must never be followed by a successful completion signal.
	if _jug_action != action:
		return
	if t >= 1.0:
		if _jug_action == "i01_pour":
			for owner: String in I01.CUPS:
				_set_water_level(owner,1.0)
		_water_motion.finish()
		_jug_action = ""
		_film_pour = false
		_sync_water_fx_clock()
		_jug.global_transform = _jug_goal
		_jug.visible = _jug_mode != "away"
		set_process(_holding_jug or not _held_cups.is_empty())
		jug_action_finished.emit(action, true)


func _set_water_level(owner: String, amount: float) -> void:
	var surface: MeshInstance3D = _water[owner]
	surface.visible = amount > .001
	surface.position.y = lerpf(CUP_WATER_EMPTY,CUP_WATER_FULL,clampf(amount,0,1)) * CUP_SCALE.y


func _carry_transform() -> Transform3D:
	# All carry states use the measured handle, including the later father
	# delivery, legacy saves and supervised gate watch. Only the family
	# sequence owns the additional two-hand IK/pour choreography.
	var wrist := _skeleton.to_global(_skeleton.get_bone_global_pose(_left_bone).origin)
	var basis := _carry_basis()
	if is_instance_valid(_carrier) and _carrier.has_method("hand_joints") and _carrier.hand_joints():
		# The handle hangs in the crook of the fingers that closed on it.
		return Transform3D(basis,_carrier.hand_crook("L")-basis*JUG_GRIP)
	return Transform3D(basis,wrist+basis*Vector3(0,0,.035)-basis*JUG_GRIP)


## Upright carry frame of the jug: the mesh handle (+X) on the left side of
## the actual rig.
func _carry_basis() -> Basis:
	var basis := _skeleton.global_basis.orthonormalized()
	if _skeleton.get_bone_global_rest(_left_bone).origin.x < 0.0:
		basis *= Basis(Vector3.UP,PI)
	return basis


## The jug stands at the bench as the boy's left hand will carry it, turned
## toward the place from which he takes it (see TAKE_FACING).
func _bench_basis() -> Basis:
	var facing := (global_basis*TAKE_FACING).slide(Vector3.UP).normalized()
	# Carry frame in the carrier's own frame; the measured youth rig as default.
	var relative := Basis(Vector3.UP,PI)
	_ensure_hands()
	if is_instance_valid(_skeleton) and _left_bone >= 0 and is_instance_valid(_carrier):
		relative = (_carrier.global_basis.orthonormalized().inverse()*_carry_basis()).orthonormalized()
	return Basis(Vector3.UP,atan2(-facing.x,-facing.z))*relative


## Stages the pickup at the bench when the carrier can play the clip; false keeps
## the short presentation of rigs without the motion library.
func _begin_take(bench: Transform3D) -> bool:
	_take_phase = ""
	_take_caught = -1.0
	_ensure_hands()
	if not is_instance_valid(_carrier) or not _carrier.has_method("library_clip_length") or not is_instance_valid(_skeleton) or _left_bone < 0 or not _carrier.has_method("hand_joints") or not _carrier.hand_joints():
		return false
	_take_length = _carrier.library_clip_length(TAKE_CLIP)
	if _take_length < TAKE_REST:
		return false
	_take_phase = "approach"
	_take_clock = 0.0
	_jug_from = bench
	_jug.global_transform = bench
	set_meta("take_approach_failure", "")
	set_meta("take_contact_m", -1.0)
	return true


func _take_facing() -> Vector3:
	return (global_basis*TAKE_FACING).slide(Vector3.UP).normalized()


## Where the boy stands so that his crook meets the handle top at contact.
func _take_stand(facing: Vector3) -> Vector3:
	var handle := _jug_from*TAKE_GRIP
	var stand := handle-Basis(Vector3.UP,atan2(-facing.x,-facing.z))*TAKE_REACH
	stand.y = handle.y
	return stand


## A request to GameWorld's movement authority, like the well approach.
func _take_approach(from: Vector3, delta: float) -> Dictionary:
	_take_clock += maxf(delta, 0.0)
	var facing := _take_facing()
	var to := _take_stand(facing)-from
	to.y = 0.0
	var forward := (-_carrier.global_basis.z).slide(Vector3.UP).normalized() if is_instance_valid(_carrier) else facing
	if to.length() < .012 or _take_clock >= TAKE_APPROACH_TIMEOUT:
		if _take_clock >= TAKE_APPROACH_TIMEOUT:
			set_meta("take_approach_failure", "blocked_stand")
		elif forward.dot(facing) < .998:
			return {"direction":Vector3.ZERO, "speed":0.0, "facing":facing}
		_take_phase = "reach"
		_take_clock = 0.0
		return {}
	return {"direction":to.normalized(), "speed":minf(TAKE_APPROACH_SPEED, to.length()*3.0),
		"facing":to.normalized() if to.length() > .30 else facing}


func _sample_take(delta: float) -> void:
	_take_clock += maxf(delta, 0.0)
	if _take_phase == "reach":
		var seconds := minf(TAKE_FROM+_take_clock, TAKE_REST)
		# The same blend on every sample keeps the opening crossfade running.
		_carrier.sample_pose(TAKE_CLIP, seconds/_take_length, TAKE_BLEND)
		if _take_caught < 0.0 and seconds >= TAKE_CONTACT:
			_take_caught = 0.0
			_take_from = _jug.global_transform
			set_meta("take_contact_m", _carrier.hand_crook("L").distance_to(_jug.global_transform*TAKE_GRIP))
		if _take_caught >= 0.0:
			_take_caught += maxf(delta, 0.0)
			var hung := Transform3D(_carry_basis(), _carrier.hand_crook("L")-_carry_basis()*TAKE_GRIP)
			_jug.global_transform = _take_from.interpolate_with(hung, smoothstep(0.0, 1.0, _take_caught/TAKE_CATCH))
		if seconds >= TAKE_REST:
			_take_phase = "settle"
			_take_clock = 0.0
			_take_from = _jug.global_transform
			_carrier.cue("idle", "", TAKE_SETTLE)
			if _carrier.has_method("set_handle_carry"):
				_carrier.set_handle_carry(true, false)
		return
	var weight := smoothstep(0.0, 1.0, clampf(_take_clock/TAKE_SETTLE, 0.0, 1.0))
	var hung := Transform3D(_carry_basis(), _carrier.hand_crook("L")-_carry_basis()*TAKE_GRIP)
	_jug.global_transform = hung.interpolate_with(_carry_transform(), weight)
	_grip(_jug.global_transform, false, weight)
	if _take_clock >= TAKE_SETTLE:
		_take_phase = ""
		_take_caught = -1.0
		_jug_action = ""
		_jug_goal = _carry_transform()
		_jug.global_transform = _jug_goal
		set_process(true)
		jug_action_finished.emit("i01_take_jug", true)


func _grip(pose: Transform3D, support: bool, weight: float = 1.0) -> void:
	if not is_instance_valid(_carrier) or not _carrier.has_method("apply_water_wrists"):
		return
	_wrists(pose*JUG_GRIP,pose*JUG_SUPPORT if support else Vector3.INF,pose.basis,Vector2.ONE*weight,0.0,
		Vector2(HAND_CLOSED,HAND_BEARING if support else HAND_LOOSE),
		[_on_jug(pose,false),_on_jug(pose,true) if support else {}])


## How a hand lies on what it holds: the bar its fingers close across (none
## for a bearing palm), the way its palm faces, and whether it bears.
func _on_jug(pose: Transform3D, bearing: bool) -> Dictionary:
	var across := pose.basis.x.normalized()
	if bearing:
		return {"palm":across,"bearing":1.0,"jug":true}
	return {"axis":pose.basis.y,"palm":-across,"jug":true}


## Level direction toward the middle of the carrier's body from one of its
## hands; zero for a carrier without finger joints.
func _medial(side: String) -> Vector3:
	if not is_instance_valid(_carrier) or not _carrier.has_method("hand_medial") or not _carrier.hand_joints():
		return Vector3.ZERO
	var medial: Vector3 = _carrier.hand_medial(side)
	medial.y = 0.0
	return medial.normalized() if medial.length() > .01 else Vector3.ZERO


## taken: the pose in which the hand took the bar. A rigid bail is tipped by
## the wrist: from there on the hand turns with the bar instead of letting it
## turn inside the fist, and the wrist stays above the rim.
func _on_bail(bucket: Transform3D, side: String, taken := Transform3D(), at := Vector3.ZERO) -> Dictionary:
	# Hooked over the bar from above while it hangs below the shoulder; the
	# palm meets the bar from the body's side.
	var palm := _medial(side)
	if is_instance_valid(_carrier):
		var home := _carrier.global_position-bucket.origin
		home.y = 0.0
		if home.length() > .01:
			palm += home.normalized()
	if palm.length() < .01:
		palm = -bucket.basis.z
	var grasp := {"axis":bucket.basis.x,"hooked":true,"palm":palm.normalized()}
	if at != Vector3.ZERO:
		grasp.turned = (bucket.basis*taken.basis.inverse()).orthonormalized()
		grasp.taken_at = taken*at
	return grasp


## Way of a hand between the bail and the staves' outer side, in the bucket's
## own space: out over the rim first, never through the staves.
func _around_rim(from: Vector3, to: Vector3, blend: float) -> Vector3:
	# The wrist travels outside the upper hoop while the fingers open.
	var over := Vector3(maxf(from.x,to.x)+.13,maxf(from.y,to.y)+.02,(from.z+to.z)*.5)
	return from.lerp(over,blend).lerp(over.lerp(to,blend),blend)


## The near leg of the bail slants from the bar's corner out to the rim: the
## fist closes around it like a pole, palm from the carrier's side.
func _on_leg(bucket: Transform3D) -> Dictionary:
	var grasp := _on_bail(bucket,"R")
	grasp.erase("hooked")
	grasp.axis = bucket.basis*Vector3(.06,-.15,0).normalized()
	return grasp


## The bearing palm lies flat on the staves at `at`, a place in the bucket's
## own space, and faces the bucket's axis.
func _under_bucket(bucket: Transform3D, at: Vector3) -> Dictionary:
	return {"palm":-(bucket.basis*Vector3(at.x,0,at.z)).normalized(),"bearing":1.0}


func _on_crank(well_basis: Basis, at: Vector3) -> Dictionary:
	# The handle turns inside a hand that keeps its own orientation: fingers up
	# over the bar, palm toward the middle of the body. A hand that follows the
	# shoulder flips where the handle passes the shoulder's own height.
	var palm := _medial("R")
	if palm == Vector3.ZERO:
		palm = well_basis.x.cross(Vector3.UP).normalized()
		if is_instance_valid(_carrier) and (_carrier.global_position-at).dot(palm) < 0.0:
			palm = -palm
	return {"axis":well_basis.x,"along":Vector3.UP,"palm":palm,"span":WaterMotion.CRANK_HANDLE_SPAN}


## A hand that changes from one hold to another on the same object.
func _between(from: Dictionary, to: Dictionary, blend: float) -> Dictionary:
	var result := from.duplicate()
	result.to_axis = to.get("axis",Vector3.ZERO)
	result.to_palm = to.palm
	result.to_along = to.get("along",Vector3.ZERO)
	result.to_hooked = to.get("hooked",false)
	result.blend = blend
	result.bearing = lerpf(float(from.get("bearing",0.0)),float(to.get("bearing",0.0)),blend)
	return result


## left, right: the handle or surface each hand meets (INF: none).
## hold: closure of the left and right hand around it. on: how each hand lies
## on it, see _on_jug. The fifteen-joint body has no fingers to close and
## keeps its measured wrist places.
func _wrists(left: Vector3, right: Vector3, basis: Basis, weights: Vector2 = Vector2.ONE, lean_degrees: float = 0.0, hold: Vector2 = Vector2(HAND_CLOSED,HAND_CLOSED), on: Array = [{},{}]) -> void:
	if not is_instance_valid(_carrier) or not _carrier.has_method("apply_water_wrists"):
		return
	set_meta("hand_contacts",{"left":left,"right":right,"hold":hold,"spans":Vector2(float((on[0] as Dictionary).get("span",0.0)),float((on[1] as Dictionary).get("span",0.0))),
		"bars":[(on[0] as Dictionary).get("axis",Vector3.ZERO),(on[1] as Dictionary).get("axis",Vector3.ZERO)]})
	_solving_grip = true
	if _carrier.has_method("hand_joints") and _carrier.hand_joints():
		var grasps: Array = []
		for index in 2:
			var grasp: Dictionary = (on[index] as Dictionary).duplicate()
			var at := left if index == 0 else right
			grasp.hold = hold.x if index == 0 else hold.y
			if at.is_finite() and grasp.has("palm"):
				grasp.at = at
				grasp.weight = weights.x if index == 0 else weights.y
			grasps.append(grasp)
		_carrier.apply_hand_grasps(grasps[0],grasps[1],lean_degrees)
		set_meta("well_wrist_targets",_carrier.get_meta("hand_wrist_targets",{"left":left,"right":right}))
	else:
		var palm := basis*Vector3(0,0,.035)
		if left.is_finite() and (on[0] as Dictionary).get("jug",false):
			left -= palm
		if right.is_finite() and (on[1] as Dictionary).get("jug",false):
			right -= palm
		_carrier.apply_water_wrists(left,right,basis,weights,lean_degrees,hold)
		set_meta("well_wrist_targets",{"left":left,"right":right})
	_solving_grip = false


## Fingers close over the last stretch of a reach, as the hand arrives.
func _closing(from: float, to: float, seconds: float) -> float:
	return lerpf(HAND_OPEN,HAND_CLOSED,smoothstep(lerpf(from,to,.62),to,seconds))


## Fingers open first; the hand leaves only afterwards.
func _opening(from: float, to: float, seconds: float) -> float:
	return lerpf(HAND_CLOSED,HAND_OPEN,smoothstep(from,lerpf(from,to,.34),seconds))


## Withdrawal of a hand whose fingers have opened: 0 at the handle, 1 away.
func _leaving(from: float, to: float, seconds: float) -> float:
	return smoothstep(lerpf(from,to,.3),to,seconds)


func _sample_well(seconds: float) -> void:
	if not _water_motion.bind_well():
		set_meta("well_visual_bound",false)
		cancel_water_presentation()
		return
	set_meta("well_visual_bound",true)
	var well: Node3D = _water_motion.well
	var basis := well.global_basis.orthonormalized()
	var stage := Basis(Vector3.UP,WELL_STAGE)
	var hand_basis := basis*stage*Basis(Vector3.UP,-PI*.5)
	# The jug stands on the rim beside the windlass with its handle to the
	# carrier, clear of post and axle, so the bucket can be tipped over it
	# from the well side without touching either.
	var jar_pose := Transform3D(basis*stage,well.to_global(stage*Vector3(.24,WaterMotion.RIM_HEIGHT,.44)))
	var base := _water_motion.bucket_base()
	var lowered := base
	# The real imported water surface is at 0.085 m. Immerse the bucket lip,
	# wait for filling, then lift. A bucket above the water cannot fill itself.
	lowered.origin = well.to_global(Vector3(WaterMotion.BASE.x,-.24,WaterMotion.BASE.z))
	var pickup := base
	pickup.origin = well.to_global(Vector3(WaterMotion.BASE.x,.635,WaterMotion.BASE.z))
	var bucket := base
	var amount := 0.0
	var tilt := 0.0
	var lean := 0.0
	var left := Vector3.INF
	var right := Vector3.INF
	var weights := Vector2.ONE
	var grip_basis := hand_basis
	# Left hand arrives holding the jug; the right one hangs loose.
	var hold := Vector2(HAND_CLOSED,HAND_LOOSE)
	var phase := "place_jug"
	var jug_left := jar_pose*JUG_GRIP
	# How each hand (left, right) lies on what it holds.
	var on: Array = [{},{}]
	# The bail is a trapezoid: a level bar .24 m long with the rope in its
	# middle, on two legs that slant out to the rim. The left hand has room on
	# the carrier's half of the bar; the right one draws the hanging bucket in
	# by the near leg and then steadies the staves (their outer faces are .187
	# to .194 m from the bucket's axis).
	var bucket_grip := Vector3(.143,.37,0)
	var bucket_second := Vector3(.085,.4275,0)
	# The skinned heel of the open palm lies inside its solver landmark.
	var bucket_support := Vector3(.2055,.10,0)
	# The bucket is drawn toward the carrier with its lip to the jug and is
	# tipped sideways over it while it is raised: it stays in front of him,
	# never in his chest, the jug, the post or the axle above.
	var ready_at := well.to_global(stage*Vector3(.30,.70,.08))
	var toward := (jar_pose.origin-ready_at).slide(basis.y).normalized()
	var ready_pose := Transform3D(Basis(basis.y.cross(toward),basis.y,toward),ready_at)
	var ready_lean := 37.0
	var pour_lean := 25.0
	# The active pour branch updates the stream itself. Stopping every frame
	# restarted the ripple and emitter continuously instead of advancing them.
	if seconds < 7.9 or seconds >= 9.7:
		_water_motion.clear_stream()
	_jug.global_transform = jar_pose
	if seconds < .8:
		var t := smoothstep(0,.8,seconds)
		_jug.global_transform = _jug_from.interpolate_with(jar_pose,t)
		left = _jug.global_transform*JUG_GRIP
		on[0] = _on_jug(_jug.global_transform,false)
		lean = 20.0*t
	elif seconds < 1.1:
		phase = "release_jug"
		var t := _leaving(.8,1.1,seconds)
		left = jug_left
		on[0] = _on_jug(jar_pose,false)
		weights.x = 1.0-t
		lean = 20.0*(1.0-t)
		hold.x = _opening(.8,1.1,seconds)
	elif seconds < 1.5:
		phase = "reach_crank"
		weights.y = smoothstep(1.1,1.5,seconds)
		hold = Vector2(HAND_LOOSE,_closing(1.1,1.5,seconds))
	elif seconds < 2.5:
		phase = "lower_bucket"
		bucket = base.interpolate_with(lowered,smoothstep(1.5,2.5,seconds))
		hold = Vector2(HAND_LOOSE,HAND_CLOSED)
	elif seconds < 3.2:
		phase = "fill_bucket"
		bucket = lowered
		amount = smoothstep(2.5,3.2,seconds)
		hold = Vector2(HAND_LOOSE,HAND_CLOSED)
	elif seconds < 5.3:
		phase = "raise_bucket"
		bucket = lowered.interpolate_with(pickup,smoothstep(3.2,5.3,seconds))
		amount = 1.0
		hold = Vector2(HAND_LOOSE,HAND_CLOSED)
	elif seconds < 5.9:
		phase = "release_crank"
		bucket = pickup
		amount = 1.0
		weights.y = 1.0-_leaving(5.3,5.9,seconds)
		hold = Vector2(HAND_LOOSE,_opening(5.3,5.9,seconds))
	elif seconds < 6.7:
		phase = "reach_bucket"
		bucket = pickup
		amount = 1.0
		var t := smoothstep(5.9,6.7,seconds)
		lean = 55.0*t
		right = bucket*bucket_grip
		weights.y = t
		grip_basis = basis
		hold = Vector2(HAND_LOOSE,_closing(5.9,6.7,seconds))
		on[1] = _on_leg(bucket)
	elif seconds < 7.5:
		phase = "recover_bucket"
		var t := smoothstep(6.7,7.5,seconds)
		bucket = pickup.interpolate_with(ready_pose,t)
		amount = 1.0
		lean = lerpf(55.0,ready_lean,t)
		right = bucket*bucket_grip
		# The left hand is stretched out toward the bar early and the bucket
		# comes to it: it meets the bar over the rim, not through the staves.
		left = bucket*bucket_second
		# Full weight claims contact: the reaching hand stays just short of it
		# until the bar has arrived.
		weights.x = minf(smoothstep(0.0,.35,t),lerpf(HAND_REACHING,1.0,smoothstep(.8,1.0,t)))
		grip_basis = hand_basis
		hold = Vector2(_closing(6.7,7.5,seconds),HAND_CLOSED)
		on = [_on_bail(bucket,"L"),_on_leg(bucket)]
	elif seconds < 7.9:
		phase = "support_bucket"
		var t := smoothstep(7.5,7.9,seconds)
		bucket = ready_pose
		amount = 1.0
		lean = ready_lean
		left = bucket*bucket_second
		right = bucket*_around_rim(bucket_grip,bucket_support,t)
		grip_basis = hand_basis
		# The left hand keeps the bail while the right one lets go and moves
		# to the bucket's side to bear it.
		hold = Vector2(HAND_CLOSED,lerpf(HAND_CLOSED,HAND_BEARING,smoothstep(0,.34,t)))
		on = [_on_bail(bucket,"L"),_between(_on_leg(bucket),_under_bucket(bucket,bucket_support),t)]
	elif seconds < 9.7:
		phase = "pour_into_jug"
		var t := (seconds-7.9)/1.8
		# A full bucket is raised and tipped in a good half second, not snatched.
		var turn := smoothstep(0,.33,t)*(1.0-smoothstep(.69,1.0,t))
		tilt = turn*.96
		var tilted := ready_pose.basis*Basis(Vector3.RIGHT,tilt)
		# The lip stops short of the mouth's middle and above its rim.
		var lip := jar_pose*JUG_MOUTH-toward*.03+Vector3.UP*.04
		var aimed := Transform3D(tilted,lip-tilted*WaterMotion.BUCKET_LIP)
		bucket = ready_pose.interpolate_with(aimed,turn)
		# He straightens early in the lift, before the bail's near end is at his head.
		lean = lerpf(ready_lean,pour_lean,smoothstep(0.0,.5,turn))
		amount = 1.0-smoothstep(.34,.68,t)
		var flow := smoothstep(.33,.39,t)*(1.0-smoothstep(.63,.69,t))
		_water_motion.water_between(bucket*WaterMotion.BUCKET_LIP,jar_pose*JUG_MOUTH,flow,JUG_RIPPLE_RADIUS)
		left = bucket*bucket_second
		right = bucket*bucket_support
		grip_basis = hand_basis
		hold = Vector2(HAND_CLOSED,HAND_BEARING)
		on = [_on_bail(bucket,"L",ready_pose,bucket_second),_under_bucket(bucket,bucket_support)]
	elif seconds < 10.1:
		phase = "return_grip"
		var t := smoothstep(9.7,10.1,seconds)
		bucket = ready_pose
		lean = ready_lean
		left = bucket*bucket_second
		right = bucket*_around_rim(bucket_support,bucket_grip,t)
		grip_basis = hand_basis
		hold = Vector2(HAND_CLOSED,lerpf(HAND_BEARING,HAND_CLOSED,smoothstep(.62,1,t)))
		on = [_on_bail(bucket,"L"),_between(_under_bucket(bucket,bucket_support),_on_leg(bucket),t)]
	elif seconds < 10.9:
		phase = "return_bucket"
		var t := smoothstep(10.1,10.9,seconds)
		bucket = ready_pose.interpolate_with(pickup,t)
		lean = lerpf(ready_lean,55.0,t)
		right = bucket*bucket_grip
		# Once the fingers open, lift away from the near stave.
		left = bucket*bucket_second + Vector3.UP*(0.10*_leaving(10.1,10.6,seconds))
		weights.x = minf(1.0-smoothstep(.68,1.0,t),lerpf(1.0,HAND_REACHING,smoothstep(0.0,.1,t)))
		grip_basis = hand_basis
		hold = Vector2(_opening(10.1,10.9,seconds),HAND_CLOSED)
		on = [_on_bail(bucket,"L"),_on_leg(bucket)]
	elif seconds < 11.5:
		phase = "release_bucket"
		bucket = pickup
		var t := _leaving(10.9,11.5,seconds)
		lean = 55.0*(1.0-t)
		right = bucket*bucket_grip
		weights.y = 1.0-t
		grip_basis = basis
		hold = Vector2(HAND_LOOSE,_opening(10.9,11.5,seconds))
		on[1] = _on_leg(bucket)
	elif seconds < 11.9:
		phase = "reach_crank"
		bucket = pickup
		weights.y = smoothstep(11.5,11.9,seconds)
		hold = Vector2(HAND_LOOSE,_closing(11.5,11.9,seconds))
	elif seconds < 12.8:
		phase = "secure_bucket"
		bucket = pickup.interpolate_with(base,smoothstep(11.9,12.8,seconds))
		hold = Vector2(HAND_LOOSE,HAND_CLOSED)
	elif seconds < 13.4:
		phase = "release_crank"
		weights.y = 1.0-_leaving(12.8,13.4,seconds)
		hold = Vector2(HAND_LOOSE,_opening(12.8,13.4,seconds))
	elif seconds < 14.0:
		phase = "grasp_full_jug"
		var t := smoothstep(13.4,14.0,seconds)
		left = jug_left
		on[0] = _on_jug(jar_pose,false)
		weights.x = t
		lean = 24.0*t
		hold = Vector2(_closing(13.4,14.0,seconds),HAND_LOOSE)
	else:
		phase = "lift_full_jug"
		var t := smoothstep(14.0,WELL_DURATION,seconds)
		_jug.global_transform = jar_pose.interpolate_with(_jug_goal,t)
		var held := _jug.global_transform
		left = held*JUG_GRIP
		right = held*JUG_SUPPORT
		on = [_on_jug(held,false),_on_jug(held,true)]
		weights.y = t
		grip_basis = held.basis
		lean = 24.0*(1.0-t)
		hold = Vector2(HAND_CLOSED,lerpf(HAND_LOOSE,HAND_BEARING,t))
	var crank := _water_motion.windlass_for_bucket(bucket)
	if phase in ["reach_crank","lower_bucket","fill_bucket","raise_bucket","secure_bucket","release_crank"]:
		# Grip near the projecting end of the 15.9 cm peg. The thumb and
		# fingers can then surround its two faces clear of the lever.
		right = crank + basis.x * 0.054
		if phase == "reach_crank":
			var start := 1.1 if seconds < 6.0 else 11.5
			var gather := smoothstep(start,start + 0.32,seconds)
			right += basis.x * (0.12 * (1.0 - gather))
			weights.y = smoothstep(start,start + 0.12,seconds)
		elif phase == "release_crank":
			var start := 5.3 if seconds < 6.0 else 12.8
			right += basis.x * (0.14 * _leaving(start,start + 0.55,seconds))
			weights.y = 1.0 - smoothstep(start + 0.38,start + 0.6,seconds)
		grip_basis = basis
		on[1] = _on_crank(basis,crank)
	_wrists(left,right,grip_basis,weights,lean,hold,on)
	# He watches what his hands do: the jug while he handles or fills it, the
	# bucket while he lowers, raises and fetches it.
	if is_instance_valid(_carrier) and _carrier.has_method("set_work_gaze"):
		var jug_work := phase in ["place_jug","release_jug","pour_into_jug","grasp_full_jug","lift_full_jug"]
		_carrier.set_work_gaze(_jug.global_transform*JUG_MOUTH if jug_work else bucket*WaterMotion.BUCKET_HANDLE)
		set_meta("well_work_point",_jug.global_transform*JUG_MOUTH if jug_work else bucket*WaterMotion.BUCKET_HANDLE)
	_water_motion.bucket_at(bucket,amount,tilt)
	set_meta("well_phase",phase)
	var wrists: Dictionary = get_meta("well_wrist_targets",{"left":left,"right":right})
	set_meta("well_contact_targets",{"left":wrists.left,"right":wrists.right,"weights":weights,"lean":lean})


func _cup_mouth(owner: String) -> Vector3:
	var cup: Node3D = _cups[owner]
	return cup.to_global(_cup_mouth_local(owner))


## Centre of the cup's rim plane in the unscaled cup root, after CUP_SCALE.
static func _cup_mouth_local(owner: String) -> Vector3:
	return (PLAYER_CUP_MOUTH_AUTHORED if owner == "player" else CUP_MOUTH_AUTHORED) * CUP_SCALE


func _pour_pose(owner: String, tilt: float) -> Transform3D:
	var mouth := _cup_mouth(owner)
	var direction := mouth-_carrier.global_position if is_instance_valid(_carrier) else Vector3.FORWARD
	direction.y = 0.0
	direction = direction.normalized() if direction.length()>.01 else Vector3.FORWARD
	var basis := Basis(Vector3.UP,atan2(direction.x,direction.z))*Basis(Vector3.RIGHT,tilt*1.08)
	# Lead from the downhill ceramic rim, 25 mm clear of the receiver while
	# flowing. Lift the upright vessel clear of the cups on its way across.
	var lip := mouth+Vector3.UP*lerpf(.295,.025,tilt)-direction*.04*(1.0-tilt)
	return Transform3D(basis,lip-basis*JUG_POUR_LIP)


func _sample_pour(seconds: float) -> void:
	var start := POUR_START
	var span := POUR_CUP_SPAN
	var receiving := ""
	var flow := 0.0
	_approach_pour_station(seconds)
	if seconds < start or seconds >= start+span*I01.CUPS.size():
		_water_motion.clear_stream()
	for i in I01.CUPS.size():
		var owner: String = I01.CUPS[i]
		var local := clampf((seconds-start-float(i)*span)/span,0,1)
		_set_water_level(owner,smoothstep(.48,.79,local))
	if seconds < start:
		_jug.global_transform = _jug_from.interpolate_with(_pour_pose(I01.CUPS[0],0),smoothstep(0,start,seconds))
	elif seconds < start+span*I01.CUPS.size():
		var index := mini(int((seconds-start)/span),I01.CUPS.size()-1)
		var owner: String = I01.CUPS[index]
		var phase := fposmod(seconds-start,span)/span
		var tilt := smoothstep(.25,.48,phase)*(1.0-smoothstep(.79,1,phase))
		var previous := _pour_pose(I01.CUPS[maxi(index-1,0)],0)
		var pose := previous.interpolate_with(_pour_pose(owner,tilt),smoothstep(0,.25,phase))
		_jug.global_transform = pose
		receiving = owner
		flow = smoothstep(.48,.53,phase)*(1.0-smoothstep(.74,.79,phase))
	else:
		var end_pose := _pour_pose(I01.CUPS[-1],0)
		_jug.global_transform = end_pose.interpolate_with(_jug_goal,smoothstep(start+span*I01.CUPS.size(),POUR_DURATION-.36,seconds))
	if seconds < POUR_DURATION-.36:
		_grip(_jug.global_transform,true)
		if _film_pour and is_instance_valid(_carrier) and _carrier.hand_joints():
			_fit_carried_pour()
	else:
		# The vessel rests on its base before the fingers open and withdraw.
		var pose := _jug.global_transform
		var withdrawal := _leaving(POUR_DURATION-.36,POUR_DURATION,seconds)
		var retreat := (_carrier.global_position-pose.origin).slide(Vector3.UP).normalized()*.12+Vector3.UP*.05 if is_instance_valid(_carrier) else Vector3.UP*.12
		var opening := _opening(POUR_DURATION-.36,POUR_DURATION,seconds)
		_wrists(pose*JUG_GRIP+retreat*withdrawal,pose*JUG_SUPPORT+retreat*withdrawal,pose.basis,
			Vector2.ONE,0.0,Vector2(opening,HAND_OPEN),[_on_jug(pose,false),_on_jug(pose,true)])
	if not receiving.is_empty():
		_water_motion.water_between(_jug.to_global(JUG_POUR_LIP),_cup_mouth(receiving),flow,CUP_RIPPLE_RADIUS)


## While stepping, keep the full jug in both hands even when the predicted
## tabletop path briefly exceeds either arm's reach. In a reachable pose
## the existing solve already meets both targets and the jug stays put.
func _fit_carried_pour() -> void:
	var skeleton := _skeleton
	if not is_instance_valid(skeleton):
		return
	for attempt in 3:
		var residual: Vector2 = _carrier.get_meta("water_wrist_residual_m",Vector2.ZERO)
		if maxf(residual.x,residual.y) < .0005:
			return
		var targets: Dictionary = _carrier.get_meta("hand_wrist_targets",{})
		if targets.is_empty():
			return
		var is_left := residual.x > residual.y
		var bone := _left_bone if is_left else _right_bone
		var desired: Vector3 = targets.left if is_left else targets.right
		var offset := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)-desired
		_jug.global_position += offset
		_grip(_jug.global_transform,true)


## The film temporarily owns a collision-checked step along the table. The
## normal world mover is paused; both hands and the camera sample this root.
func _approach_pour_station(seconds: float) -> void:
	if not _film_pour or not is_instance_valid(_carrier):
		return
	var body := _carrier.get_parent() as CharacterBody3D
	if not is_instance_valid(body):
		return
	var dt := maxf(0.0,seconds-_serving_clock)
	_serving_clock = seconds
	var index := clampi(floori((seconds-POUR_START)/POUR_CUP_SPAN),0,I01.CUPS.size()-1)
	var receiver := _cup_mouth(I01.CUPS[index])
	var setting_down := seconds >= POUR_START+POUR_CUP_SPAN*I01.CUPS.size()
	if setting_down:
		receiver = _jug_goal.origin
	var station := Vector3(receiver.x,body.global_position.y,to_global(world_point(Vector3(0,0,.25))).z)
	var previous := body.global_position
	var step := (station-previous).limit_length(1.45*dt)
	if step.length_squared() > .0000001:
		body.move_and_collide(step)
	var walked := body.global_position.distance_to(previous)
	_serving_distance += walked
	if walked > .0001:
		_carrier.sample_pose("march",fposmod(_serving_distance/_carrier.locomotion_stride("march"),1.0))
	elif dt > 0.0:
		_carrier.sample_pose("idle",seconds*.14)
	var heading := (receiver-body.global_position).slide(Vector3.UP)
	if heading.length_squared() > .0001:
		_carrier.rotation.y = rotate_toward(_carrier.rotation.y,atan2(-heading.x,-heading.z),dt*6.0)


func _sync_hands() -> void:
	_ensure_hands()
	_move_held_props()


func _move_held_props() -> void:
	if _solving_grip:
		return
	for owner in _held_cups:
		if _hand_grips():
			_cups[owner].visible = _right_bone >= 0
			if _cups[owner].visible:
				_cups[owner].global_transform = held_cup_transform(owner)
		else:
			_follow_hand(_cups[owner], _right_bone, _right_rest, HAND_CUPS[owner], 1.0)
	if _holding_jug and is_instance_valid(_skeleton) and _left_bone >= 0:
		_jug_goal = _carry_transform()
		if not jug_animating() and handoff.phase not in ["offer","contact"]:
			_jug.global_transform = _jug_goal
			_jug.show()


func _hand_grips() -> bool:
	return is_instance_valid(_skeleton) and is_instance_valid(_carrier) and _carrier.has_method("hand_joints") and _carrier.hand_joints()


## Upright carried cup in the boy's right hand; see HAND_CUP_SPAN. Each cup's
## rim centre lies on the stack axis (the crooked cup's bowl is off its origin).
func held_cup_transform(owner: String) -> Transform3D:
	var basis := _skeleton.global_basis.orthonormalized()
	var axis: Vector3 = _carrier.hand_crook("R", HAND_CUP_SPAN)
	var level := -HAND_CUP_GRIP_HEIGHT - HAND_CUP_NEST * float(HAND_CUP_STACK.player - HAND_CUP_STACK.get(owner, 0))
	var bowl := _cup_mouth_local(owner) * Vector3(1, 0, 1)
	return Transform3D(basis, axis + basis * (Vector3.UP * level - bowl))


func _hand_transform(bone: int,correction: Basis,at: Vector3,size: float) -> Transform3D:
	var pose := _skeleton.global_transform*_skeleton.get_bone_global_pose(bone)
	var orientation := (pose.basis*correction).orthonormalized().scaled(Vector3.ONE*size)
	return Transform3D(orientation,pose*(correction*at))


func _follow_hand(item: Node3D, bone: int, correction: Basis, at: Vector3, size: float) -> void:
	# Props stay under I01FamilyProps when a character model is replaced.
	item.visible = is_instance_valid(_skeleton) and bone >= 0
	if item.visible:
		var pose := _skeleton.global_transform * _skeleton.get_bone_global_pose(bone)
		var orientation := (pose.basis * correction).orthonormalized().scaled(Vector3.ONE * size)
		item.global_transform = Transform3D(orientation, pose * (correction * at))


func _ensure_hands() -> void:
	var body: Variant = _carrier.get("body") if is_instance_valid(_carrier) else null
	if is_instance_valid(_figure_body) and body == _figure_body:
		return
	if is_instance_valid(_skeleton):
		_skeleton.skeleton_updated.disconnect(_move_held_props)
	_skeleton = null
	_figure_body = null
	_right_bone = -1
	_left_bone = -1
	if not is_instance_valid(body) or not body is Node3D:
		return
	_figure_body = body
	var rigs := (body as Node3D).find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		return
	_skeleton = rigs[0] as Skeleton3D
	_right_bone = _skeleton.find_bone("Hand_R")
	_left_bone = _skeleton.find_bone("Hand_L")
	if _right_bone >= 0:
		_right_rest = _skeleton.get_bone_global_rest(_right_bone).basis.inverse()
	if _left_bone >= 0:
		_left_rest = _skeleton.get_bone_global_rest(_left_bone).basis.inverse()
	# AnimationMixer can finish a pose after the regular node process.
	_skeleton.skeleton_updated.connect(_move_held_props)


func _find_bench_jug() -> void:
	if is_instance_valid(_bench_jug):
		return
	var world := get_parent()
	if world == null:
		return
	var home := world.find_child("FamilyHome", true, false)
	if home != null:
		_bench_jug = home.get_node_or_null("DrinkingJug") as Node3D
