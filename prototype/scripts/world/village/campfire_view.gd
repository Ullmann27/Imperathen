extends Node3D
## The player's campfire (player_survival "fire_at"/"fire_hours"). The body is
## the paid Meshy prop world_campfire_cauldron (three detail levels, 1.5 m,
## base at y = 0); flame card and light come from the existing fire shader.
const FLAME := preload("res://scripts/rendering/fire_flame.gdshader")
const LODS := [
	["res://assets/meshy/props/world_campfire_cauldron_0.glb", 0.0, 12.0],
	["res://assets/meshy/props/world_campfire_cauldron_1.glb", 12.0, 35.0],
	["res://assets/meshy/props/world_campfire_cauldron_2.glb", 35.0, 90.0],
]
const FLAME_HEIGHT := 0.22

var _light: OmniLight3D
var _flame: MeshInstance3D
var _built := false
var _strength := 0.0
var _clock := 0.0


func show_fire(at: Vector3, hours_left: float) -> void:
	if not at.is_finite() or hours_left <= 0.0:
		hide_fire()
		return
	if not _built:
		_build()
	global_position = at
	# The last half hour burns down to embers.
	_strength = clampf(hours_left / 0.5, 0.25, 1.0)
	_flame.scale = Vector3(0.55, 0.75, 1.0) * lerpf(0.6, 1.0, _strength)
	visible = true
	set_process(true)


func hide_fire() -> void:
	visible = false
	set_process(false)


func _build() -> void:
	_built = true
	for item: Array in LODS:
		var packed := load(str(item[0])) as PackedScene
		if packed == null:
			push_warning("CAMPFIRE_MODEL_MISSING " + str(item[0]))
			continue
		var body := packed.instantiate()
		body.name = "Campfire_LOD"
		add_child(body)
		for mesh: Node in body.find_children("*", "GeometryInstance3D", true, false):
			var geometry := mesh as GeometryInstance3D
			geometry.visibility_range_begin = float(item[1])
			geometry.visibility_range_end = float(item[2])
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	card.center_offset = Vector3(0.0, 0.5, 0.0)
	_flame = MeshInstance3D.new()
	_flame.name = "CampfireFlame"
	_flame.mesh = card
	_flame.position = Vector3(0.0, FLAME_HEIGHT, 0.0)
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = FLAME
	material.set_shader_parameter("lit", 1.0)
	material.set_shader_parameter("brightness", 2.6)
	_flame.material_override = material
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.name = "CampfireLight"
	_light.light_color = Color("ff9f4f")
	_light.omni_range = 7.5
	_light.omni_attenuation = 1.3
	_light.shadow_enabled = false
	_light.light_specular = 0.2
	_light.position = Vector3(0.0, 0.55, 0.0)
	add_child(_light)


func _process(delta: float) -> void:
	_clock += delta
	if is_instance_valid(_light):
		var flicker := 0.85 + 0.1 * sin(_clock * 9.1) + 0.05 * sin(_clock * 23.7)
		_light.light_energy = 1.6 * _strength * flicker
