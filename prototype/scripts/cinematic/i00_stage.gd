extends Node3D
## Original cinematic staging for I-00 "Drei Legionen im Regen".
##
## This is deliberately presentation-only. Caesar has no visual actor.
## The Labienus figure is used only in Labienus's own camera setup.
## The legion blocks have no collision, AI, inventory, morale or combat authority.

const Person = preload("res://scripts/visuals/village_person.gd")
const Art = preload("res://scripts/world/village_art.gd")
const Vexillum := preload("res://scripts/cinematic/i00_vexillum.gd")
const CampScenery := preload("res://scripts/cinematic/i00_camp_scenery.gd")
const MESHY_SIGNIFER := "unit_roman_signifer"
## The whole formation is inside the film camera's mid-ground. The old far
## silhouettes had neither a real skeleton nor the legionaries' equipment.
## Keep the 54 authored slots, sharing the existing imported LOD resources.
const RANK_LODS := [0, 1, 1, 2, 2, 2]
const RANK_HZ := [30.0, 24.0, 20.0, 15.0, 15.0, 12.0]

const OFFSET := Vector3(180.0, 0.0, 160.0)
const ANCHORS := {
	"i00_standard": Vector3(-9.0, 0.0, -3.0),
	"i00_legions": Vector3(0.0, 0.0, -11.0),
	# Retain the old layout anchor for tooling, but do not place a figure there.
	"i00_caesar": Vector3(-2.4, 0.0, 2.2),
	"i00_listening_ranks": Vector3(0.0, 0.0, -8.0),
	"i00_labienus": Vector3(2.4, 0.0, 2.0),
	"i00_road": Vector3(0.0, 0.0, -24.0),
}

var _built := false
var _speakers: Dictionary = {}
var _iron: StandardMaterial3D
var _shield: StandardMaterial3D
var _wood: StandardMaterial3D
var _legions: Node3D
var _legion_clock := 0.0
var _wind_clock := 0.0
var _presentation_paused := false
var _standards: Array[Node3D] = []
var _foreground: Array[Node3D] = []
var _formation: Array[Node3D] = []


func ensure_built() -> void:
	if _built:
		return
	_built = true
	position = OFFSET
	# The authored camp is above the existing regional ground, not world y=0.
	position.y = CampScenery.grounded_elevation(Vector2(OFFSET.x, OFFSET.z))
	_iron = Art.material(Color("5e625f"), 0.62)
	_iron.metallic = 0.42
	_shield = Art.material(Color("6d3029"), 0.70)
	_shield.metallic = 0.10
	_wood = Art.material(Color("554638"), 0.94)
	_build_ground()
	_build_legions()
	_build_commanders()
	_build_rain()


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


func speaker(id: String) -> Node3D:
	ensure_built()
	return _speakers.get(id) as Node3D


func show_labienus_for_own_cut(visible_in_cut: bool) -> void:
	var figure := speaker("labienus")
	if is_instance_valid(figure):
		(figure.get_parent() as Node3D).visible = visible_in_cut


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


func _build_legions() -> void:
	_legions = Node3D.new()
	_legions.name = "LegionBlocks"
	add_child(_legions)
	for block in 3:
		var center_x := -9.0+float(block)*9.0
		for row in 6:
			for column in 3:
				var at := Vector3(center_x+float(column-1)*.92,0,-8.0-float(row)*1.28)
				var slot: int = block*18+row*3+column
				var phase := fposmod(float(slot+1)*.381966,1.0)
				_rank_soldier(at, slot, row, block == 0 and row == 0 and column == 1, phase)


func _rank_soldier(at: Vector3, slot: int, row: int, signifer: bool, phase: float) -> void:
	var figure := Person.new()
	figure.name = ("FrontRank_" if row == 0 else "Legionary_") + "%02d" % slot
	figure.position = at+Vector3.UP*.90
	# A small fixed stance yaw and individual breathing tempo remove the
	# duplicated-pose look without moving planted roots or adding fake steps.
	figure.rotation.y = PI + deg_to_rad(lerpf(-1.5, 1.5, fposmod(float(slot+1)*.618034,1.0)))
	figure.detail = RANK_LODS[row]
	figure.set_cinematic_detail(row == 0)
	_legions.add_child(figure)
	figure.configure_resident("italia", 29+slot%13, "legionary", slot+31)
	if signifer:
		figure.configure_meshy(MESHY_SIGNIFER)
	figure.set_meta("i00_slot",slot)
	figure.set_meta("i00_phase",phase)
	figure.set_meta("i00_source",figure.active_model_path)
	figure.set_meta("i00_row",row)
	figure.set_meta("i00_tempo",lerpf(.91,1.09,fposmod(float(slot+1)*.754877666,1.0)))
	figure.set_meta("i00_next_pose",(1.0-phase)/RANK_HZ[row])
	figure.set_process(false)
	figure.set_physics_process(false)
	figure.sample_pose("idle",phase)
	_formation.append(figure)
	if row == 0:
		_foreground.append(figure)


func set_presentation_paused(value: bool) -> void:
	_presentation_paused = value
	_sync_rain_clock()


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
	for figure: Node3D in _formation:
		if not rewound and _legion_clock < float(figure.get_meta("i00_next_pose")):
			continue
		var row := int(figure.get_meta("i00_row"))
		figure.set_meta("i00_next_pose",_legion_clock+1.0/RANK_HZ[row])
		var tempo := float(figure.get_meta("i00_tempo"))
		var phase := fposmod(_legion_clock*.5*tempo+float(figure.get_meta("i00_phase")),1.0)
		figure.call("sample_pose","idle",phase)
	for id: String in _speakers:
		var figure := _speakers[id] as Node3D
		figure.call("sample_pose", "idle", fposmod(_legion_clock*.5 + (0.37 if id == "labienus" else 0.0), 1.0))


func _build_commanders() -> void:
	_speakers["labienus"] = _commander("Labienus", ANCHORS.i00_labienus, "officer", 1)
	show_labienus_for_own_cut(false)


func _commander(label: String, at: Vector3, appearance: String, variation: int) -> Node3D:
	var root := Node3D.new()
	root.name = label
	root.position = at
	root.set_meta("historical_visual_status", "placeholder_pending_reference_review")
	add_child(root)
	var figure := Person.new()
	figure.name = "Figure"
	figure.position.y = 0.90
	figure.detail = 0
	figure.set_cinematic_detail(true)
	root.add_child(figure)
	figure.configure_resident("italia", 42, appearance, variation, null)
	figure.set_process(false)
	figure.set_physics_process(false)
	figure.sample_pose("idle", float(variation)*0.37)
	return figure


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
