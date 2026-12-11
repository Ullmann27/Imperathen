extends SceneTree
## The actual civil youth's left hand against the braided handle of Julia's
## basket. The rigid-body transform alone cannot establish that the hand fits.
const Person := preload("res://scripts/visuals/village_person.gd")
const Props := preload("res://scripts/world/village/i02_props.gd")
const Hook := preload("res://scripts/visuals/handle_hook.gd")
const LIMIT_M := 0.002
const AROUND_MIN := 180
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("I02_BASKET_GRIP_FAIL ", label)

func _run() -> void:
	var actor := Person.new()
	root.add_child(actor)
	actor.configure("player", "italia", 12)
	actor.set_process(false)
	var props := Props.new()
	root.add_child(props)
	var state := {"village":{"childhood":{"carried":["neighbor_basket"], "screenplay":{"i02":"pending"}}}}
	var installed := actor.configure_meshy_youth(true, "civil")
	for lod: int in [0, 1]:
		actor._reload(lod)
		var exact := installed and actor.active_model_path == actor.youth_path(lod) and actor.hand_joints()
		_check(exact, "Originaler ziviler Spielerjunge mit Finger-, Hand- und Daumengelenken in LOD %d" % lod)
		if not exact:
			continue
		actor.set_handle_carry(false, true)
		for frame in 30:
			actor._process(1.0/60.0)
		props.sync_state(state, actor)
		for step in range(-1, 8):
			var phase := maxf(0.0, float(step) / 8.0)
			actor.sample_pose("idle" if step < 0 else "march", phase)
			props._process(0.0)
			_measure(actor, props, lod, step)
	actor.free()
	props.free()
	print("I02_BASKET_GRIP_RESULT checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _measure(actor: Node3D, props: Node3D, lod: int, step: int) -> void:
	var label := "LOD %d Phase %d" % [lod, step]
	var basket: Node3D = props.basket_node()
	var rig: Skeleton3D = actor._motion.skeleton
	var line := Hook.handle(basket, "i02_neighbour_basket", 0.285, 0.035)
	var skin := Hook.hand_triangles(actor.body, rig, "L")
	var middle: Vector3 = line.middle
	var to_basket := basket.global_transform.affine_inverse() * rig.global_transform
	for i in skin.size():
		skin[i] = to_basket * skin[i]
	var sectors := {}
	var deepest := 0.0
	var widest := 0.0
	var below := false
	var count := 0
	for point: Vector3 in line.line:
		if absf(point.x - middle.x) > 0.0301:
			continue
		count += 1
		var nearest := INF
		for i in range(0, skin.size(), 3):
			var on := Hook.nearest_on_triangle(point, skin[i], skin[i+1], skin[i+2])
			var away := on - point
			nearest = minf(nearest, away.length())
			if absf(away.x) < 0.004 and away.length() < 0.02:
				sectors[posmod(floori(rad_to_deg(atan2(away.y, away.z) + PI) / 20.0),18)] = true
				below = below or away.y < -0.001
		var gap := nearest - float(line.radius)
		deepest = maxf(deepest, -gap)
		widest = maxf(widest, gap)
	print("I02_SKIN ", label, " sections=", count, " triangles=", skin.size()/3, " inside_mm=", deepest*1000.0, " air_mm=", widest*1000.0, " around_degrees=", sectors.size()*20)
	_check(count >= 5 and not skin.is_empty(), label + " tatsächliche Hand und Henkelquerschnitte")
	_check(deepest <= LIMIT_M and widest <= LIMIT_M, label + " höchstens 2 mm Eindringen und Luft")
	_check(below and sectors.size()*20 >= AROUND_MIN, label + " Finger tragen von unten und umschließen mindestens 180°")
	_check(basket.global_basis.y.normalized().dot(Vector3.UP) >= cos(deg_to_rad(10.0)), label + " Korb hängt lotrecht")
