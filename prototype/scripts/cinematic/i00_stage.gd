extends Node3D
## Original cinematic staging for I-00 "Drei Legionen im Regen".
##
## Caesar and Labienus remain offscreen. The legion is the owner's own Meshy
## fighters, admitted for this scene (i00_legion.gd); without their files the
## camp and its standards stand empty and no stand-in is posed.

const Art = preload("res://scripts/world/village_art.gd")
const Vexillum := preload("res://scripts/cinematic/i00_vexillum.gd")
const CampScenery := preload("res://scripts/cinematic/i00_camp_scenery.gd")
const Legion := preload("res://scripts/cinematic/i00_legion.gd")
const Host := preload("res://scripts/cinematic/i00_host.gd")
const RenderProfile := preload("res://scripts/rendering/render_profile.gd")
const OFFSET := Vector3(180.0, 0.0, 160.0)
const PRIVATE_REVIEW_ASSET := "IMPERATHEN_PRIVATE_I00_MESHY_REVIEW_GLB"
const MAIL_SOLDIER_REVIEW_SHA := "08c2a0c4da2d5e07442290f29a2153057cf45edc61fc462faf63085ac8ad8543"
const ANCHORS := {
	"i00_standard": Vector3(-9.0, 0.0, -3.0),
	"i00_legions": Vector3(0.0, 0.0, -11.0),
	# Retain the old layout anchor for tooling, but do not place a figure there.
	"i00_caesar": Vector3(-2.4, 0.0, 2.2),
	"i00_centre_standard": Vector3(0.0, 0.0, -3.0),
	"i00_labienus": Vector3(2.4, 0.0, 2.0),
	"i00_road": Vector3(0.0, 0.0, -24.0),
}

var _built := false
var _wood: StandardMaterial3D
var _legion_clock := 0.0
var _wind_clock := 0.0
var _presentation_paused := false
var _standards: Array[Node3D] = []
var _review_player: AnimationPlayer
var legion: Node3D
var host: Node3D


func ensure_built() -> void:
	if _built:
		return
	_built = true
	position = OFFSET
	# The authored camp is above the existing regional ground, not world y=0.
	position.y = CampScenery.grounded_elevation(Vector2(OFFSET.x, OFFSET.z))
	_wood = Art.material(Color("554638"), 0.94)
	_build_ground()
	_build_rain()
	_build_legion()
	_mount_private_mail_review()


func _build_legion() -> void:
	if not Legion.cast_complete():
		return
	legion = Legion.new()
	add_child(legion)
	legion.build(RenderProfile.current_profile())
	# Behind and beside the acting legion: the host, cohort after cohort.
	host = Host.new()
	add_child(host)
	host.build(RenderProfile.current_profile())


func anchor(key: String) -> Vector3:
	ensure_built()
	var local_anchor: Vector3 = ANCHORS.get(key, Vector3.ZERO)
	# Tests and editor tooling may query the deterministic authored anchors before
	# this presentation-only stage is attached to the SceneTree. Avoid emitting
	# an engine error there; production still respects the complete parent/global
	# transform once the stage is actually mounted.
	if not is_inside_tree():
		return position + local_anchor
	return to_global(local_anchor)


func _build_ground() -> void:
	CampScenery.build(self)
	for x in [-9.0, 0.0, 9.0]:
		_standard(Vector3(x, 0.0, -3.0))


func _standard(at: Vector3) -> void:
	var node := Vexillum.new()
	node.name = "CommandVexillum_%d" % _standards.size()
	node.position = at
	add_child(node)
	var bronze := Art.material(Color("89744d"), .52, false)
	bronze.metallic = .62
	node.build(_wood, bronze, float(_standards.size())*1.37)
	_standards.append(node)


func _mount_private_mail_review() -> void:
	# Explicit native review only. Never spawn the previously rejected cast,
	# read a save, or treat this technical scene as a campaign admission.
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		return
	var candidate := OS.get_environment(PRIVATE_REVIEW_ASSET)
	if candidate.is_empty() or not candidate.ends_with(".glb") or not FileAccess.file_exists(candidate):
		return
	if FileAccess.get_sha256(candidate) != MAIL_SOLDIER_REVIEW_SHA:
		return
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(candidate,state) != OK:
		return
	var actor := doc.generate_scene(state,60,false,false) as Node3D
	if actor == null:
		return
	var rigs := actor.find_children("*","Skeleton3D",true,false)
	var players := actor.find_children("*","AnimationPlayer",true,false)
	if rigs.size() != 1 or players.size() != 1:
		actor.free()
		return
	var rig := rigs[0] as Skeleton3D
	var playback := players[0] as AnimationPlayer
	if rig.get_bone_count() != 15 or rig.find_bone("Head") < 0 or not playback.has_animation("idle"):
		actor.free()
		return
	actor.name = "MeshyMailSoldierReview"
	var mark := Vector3(-1.70,0.0,-3.70)
	mark.y = CampScenery.grounded_elevation(Vector2(position.x+mark.x,position.z+mark.z))-position.y
	actor.position = mark
	add_child(actor)
	playback.play("idle")
	playback.advance(0.0)
	playback.pause()
	_review_player = playback


func set_presentation_paused(value: bool) -> void:
	_presentation_paused = value
	_sync_rain_clock()
	if is_instance_valid(legion):
		legion.process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	if is_instance_valid(host):
		host.process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_rain_clock()


func _sync_rain_clock() -> void:
	var rain := get_node_or_null("Rain") as GPUParticles3D
	if rain:
		rain.speed_scale = 0.0 if _presentation_paused or not is_visible_in_tree() else 1.0


func _process(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	sample_presentation(_legion_clock + delta)


## The director supplies its film time explicitly. Standalone stages keep
## the same process clock; camera-owned stages disable that autonomous tick.
func sample_presentation(seconds: float) -> void:
	if not _built or not is_visible_in_tree() or _presentation_paused or not is_finite(seconds) or seconds < 0.0:
		return
	var rewound := seconds < _legion_clock
	_legion_clock = seconds
	if rewound:
		# Skip/restore moved the film clock back: restart the rain so it does
		# not carry drops from a later moment into the replayed shot.
		var rain := get_node_or_null("Rain") as GPUParticles3D
		if rain:
			rain.restart()
	_wind_clock = fposmod(seconds,40.0)
	for standard: Node3D in _standards:
		standard.call("sample_wind",_wind_clock)
	if is_instance_valid(legion):
		legion.sample_film(seconds)
	if is_instance_valid(_review_player):
		var length := _review_player.get_animation("idle").length
		if length > .001:
			_review_player.seek(fposmod(seconds,length),true)



func _build_rain() -> void:
	var rain := GPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 700
	rain.lifetime = 1.35
	# SHOT 01 opens in running rain: no empty first second after a cut or load.
	rain.preprocess = 1.35
	rain.randomness = 0.35
	rain.position = Vector3(0.0, 11.0, -8.0)
	rain.visibility_aabb = AABB(Vector3(-28,-12,-34), Vector3(56,26,68))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(25.0, 1.0, 29.0)
	process.direction = Vector3(0.08, -1.0, 0.04)
	process.spread = 4.0
	process.initial_velocity_min = 16.0
	process.initial_velocity_max = 21.0
	process.gravity = Vector3(0.0, -4.0, 0.0)
	rain.process_material = process
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.36, 0.012)
	rain.draw_pass_1 = drop
	var rain_material := Art.transparent_material(Color(0.68, 0.76, 0.82, 0.38))
	rain.material_override = rain_material
	add_child(rain)
	_sync_rain_clock()
