extends SceneTree
## Actual imported well plus isolated presentation checks. No mission booking.
const Water = preload("res://scripts/world/village/i01_water_motion.gd")
const Splash = preload("res://scripts/world/village/well_splash.gd")
const ASSET = "res://assets/architecture/village_well.glb"

class RegionFixture extends Node3D:
	var water_well: Node3D

class WorldFixture extends Node3D:
	var regional: Node3D

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("WELL_ROPE_SPLASH_FAIL: "+message)

func _run() -> void:
	var packed := load(ASSET) as PackedScene
	check(packed != null,"Real source GLB loads")
	if packed == null:
		quit(1)
		return
	var world := WorldFixture.new()
	root.add_child(world)
	var region := RegionFixture.new()
	world.add_child(region)
	world.regional = region
	var model := packed.instantiate() as Node3D
	region.add_child(model)
	model.position = Vector3(12,0,-9)
	model.rotation.y = .73
	region.water_well = model
	var holder := Node3D.new()
	world.add_child(holder)
	var motion := Water.new()
	motion.setup(holder)
	check(motion.bind_well(),"Original winding and bucket binding")
	if not motion.bind_well():
		world.free()
		quit(1)
		return
	var base := motion.bucket_base()
	var rest_handle := Water.BASE+Water.BUCKET_HANDLE
	var rest_contact := Water.spool_contact(rest_handle)
	check(absf(Water.winding_lift(rest_handle)) < .000001,"Zero winding at rest")
	var static_ends: Array[Vector3] = [motion.hanging.to_global(Vector3(0,-.5,0)),motion.hanging.to_global(Vector3(0,.5,0))]
	check(static_ends[0].distance_to(model.to_global(rest_contact))<.0001 and static_ends[1].distance_to(model.to_global(rest_handle))<.0001,"Rest GLB rope meets spool and handle")
	for i in 41:
		var local_handle := rest_handle+Vector3(0,lerpf(-.61,.26,float(i)/40.0),0)
		var contact := Water.spool_contact(local_handle)
		var radial := contact-Water.SPOOL_CENTRE
		check(absf(radial.length()-Water.SPOOL_RADIUS)<.00001,"Contact is on winding radius")
		check(absf(radial.dot(local_handle-contact))<.00001,"Free segment is tangent to the spool")
		var pose := base
		pose.origin = model.to_global(local_handle-Water.BUCKET_HANDLE)
		var lift := Water.winding_lift(local_handle)
		var grip := motion.windlass_for_bucket(pose)
		var expected_grip := model.to_global(Water.CRANK_CENTRE+Basis(Vector3.RIGHT,-lift/Water.SPOOL_RADIUS)*Vector3(0,-Water.CRANK_RADIUS,0))
		check(grip.distance_to(expected_grip)<.0001,"Crank and actual payout agree")
		motion.bucket_at(pose,.7)
		check(motion.rope.visible and not motion.hanging.visible,"One visible rope")
		check(motion.rope.to_global(Vector3(0,-.5,0)).distance_to(model.to_global(contact))<.0001,"Animated rope begins at tangent")
		check(motion.rope.to_global(Vector3(0,.5,0)).distance_to(pose*Water.BUCKET_HANDLE)<.0001,"Animated rope ends at handle")
	check(Water.winding_lift(rest_handle+Vector3(0,.2,0))>0,"Raising winds in")
	check(Water.winding_lift(rest_handle-Vector3(0,.2,0))<0,"Lowering winds out")
	for point: Vector3 in [Water.SPOOL_CENTRE,Water.SPOOL_CENTRE+Vector3(.4,.02,.03),Water.SPOOL_CENTRE+Vector3(0,Water.SPOOL_RADIUS,0)]:
		check(Water.spool_contact(point).is_finite() and is_finite(Water.winding_lift(point)),"Interior diagnostic fallback stays finite")
	check(not Water.spool_contact(Vector3.INF).is_finite(),"Invalid input rejected")
	motion.finish()
	check(motion.hanging.visible and not motion.rope.visible,"Original rope restored")
	var s := motion.splash as Node3D
	s.set_process(false)
	var start := Vector3(1,1.2,2)
	var end := Vector3(1,.5,2)
	for i in 12:
		motion.water_between(start,end,.8)
		s.set_process(false)
		s._process(.02)
	check(s._ring_clock>.20 and s.ring.visible and s.droplets.emitting,"Continuous flow advances ripple instead of resetting every sample")
	motion.clear_stream()
	check(not s.droplets.emitting and s.ring.visible,"Stopping flow allows natural ripple decay")
	s._process(.6)
	check(not s.ring.visible,"Ripple ends after flow")
	s.burst_at(end)
	s.set_process(false)
	s._process(.30)
	s.burst_at(end)
	s.set_process(false)
	s._process(.20)
	check(s.droplets.emitting,"Previous burst cannot stop newer burst")
	s._process(.23)
	check(not s.droplets.emitting,"Current burst ends after its lifetime")
	motion.water_between(start,end,.8)
	check(s.active(),"Splash before cancellation")
	motion.finish()
	check(not s.active() and not s.droplets.visible and not s.is_processing(),"Action cancellation removes ring and residual droplets")
	motion.water_between(start,end,.8)
	check(s.active() and s.droplets.visible,"Next action restarts normally")
	motion.finish()
	world.free()
	print("WELL_ROPE_SPLASH_RESULT checks=%d failures=%d" % [checks,failures])
	if failures==0:
		print("WELL_ROPE_SPLASH_PASS")
	quit(1 if failures else 0)
