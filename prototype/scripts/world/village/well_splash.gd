extends Node3D
## Lightweight presentation of water hitting a surface: a few CPU droplets and
## one expanding ripple ring. No physics bodies, lights, shadows or shaders, so
## the GL Compatibility renderer on Android stays inside a 60-FPS budget.
## It never books water, changes inventories or decides mission progress.

const DROPLETS := 14
const RING_SECONDS := .55
const RING_RADIUS := .22
var droplets: CPUParticles3D
var ring: MeshInstance3D
var _ring_clock := -1.0
var _ring_material: StandardMaterial3D
var _flowing := false


func _init() -> void:
	name = "WellSplash"
	var water := StandardMaterial3D.new()
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(.78,.88,.9,.75)
	water.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	water.vertex_color_use_as_albedo = true
	var quad := QuadMesh.new()
	quad.size = Vector2(.018,.03)
	quad.material = water
	droplets = CPUParticles3D.new()
	droplets.name = "Droplets"
	droplets.mesh = quad
	droplets.amount = DROPLETS
	droplets.lifetime = .42
	droplets.one_shot = false
	droplets.emitting = false
	droplets.explosiveness = .15
	droplets.local_coords = false
	droplets.direction = Vector3.UP
	droplets.spread = 70.0
	droplets.initial_velocity_min = .45
	droplets.initial_velocity_max = 1.05
	droplets.gravity = Vector3(0,-9.8,0)
	droplets.scale_amount_min = .6
	droplets.scale_amount_max = 1.2
	droplets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	droplets.visibility_range_end = 22.0
	add_child(droplets)
	_ring_material = StandardMaterial3D.new()
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.albedo_color = Color(.86,.93,.95,0.0)
	_ring_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var torus := TorusMesh.new()
	torus.inner_radius = .9
	torus.outer_radius = 1.0
	torus.rings = 12
	torus.ring_segments = 3
	ring = MeshInstance3D.new()
	ring.name = "Ripple"
	ring.mesh = torus
	ring.material_override = _ring_material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visibility_range_end = 16.0
	ring.hide()
	add_child(ring)
	set_process(false)


## Continuous splash where a poured stream meets a surface. strength 0..1.
func flow_at(point: Vector3, strength: float) -> void:
	if not is_inside_tree() or not point.is_finite() or not is_finite(strength) or strength <= .02:
		stop()
		return
	global_position = point
	droplets.initial_velocity_max = lerpf(.6,1.05,clampf(strength,0.0,1.0))
	if not _flowing:
		_flowing = true
		droplets.emitting = true
		_start_ring()


## A single short burst, e.g. a resident's bucket meeting the well water.
func burst_at(point: Vector3) -> void:
	if not is_inside_tree() or not point.is_finite():
		return
	global_position = point
	droplets.initial_velocity_max = 1.05
	droplets.restart()
	droplets.emitting = true
	_flowing = false
	_start_ring()
	# The emitter stops after one lifetime; restart() keeps the cost bounded.
	get_tree().create_timer(droplets.lifetime).timeout.connect(_end_burst)


func _end_burst() -> void:
	if not _flowing and is_instance_valid(droplets):
		droplets.emitting = false


func stop() -> void:
	if _flowing:
		_flowing = false
		droplets.emitting = false


func active() -> bool:
	return droplets.emitting or ring.visible


func _start_ring() -> void:
	_ring_clock = 0.0
	ring.show()
	set_process(true)


func _process(delta: float) -> void:
	if _ring_clock < 0.0:
		set_process(false)
		return
	_ring_clock += maxf(delta,0.0)
	var t := clampf(_ring_clock/RING_SECONDS,0.0,1.0)
	var radius := lerpf(.03,RING_RADIUS,t)
	ring.scale = Vector3(radius,radius*.15,radius)
	_ring_material.albedo_color.a = .55*(1.0-t)
	if t >= 1.0:
		if _flowing:
			_ring_clock = 0.0
		else:
			_ring_clock = -1.0
			ring.hide()
			set_process(false)
