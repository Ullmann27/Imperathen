extends SceneTree
## Every Meshy story figure has a face that moves: both lids, the jaw, the
## mouth corners and the brows as shapes of its own surface
## (tools/characters/add_face_shapes.py), driven by the game's face motion.
##
## Checked per figure in its nearest tier: the five shapes exist; each moves
## vertices, and only near the head; a lid travels far enough to close an eye
## and nothing travels further than a face allows; the game's face motion
## blinks and parts the lips while talking, and leaves a distant face still.
##
## Needs the private figures. A missing figure is a failure, not a pass. This
## measures the shapes, it does not judge how a face looks.

const FacialMotion = preload("res://scripts/visuals/facial_motion.gd")
const FIGURES := ["story_julia", "story_silvanus", "story_cassia", "story_aurelia", "story_severus", "story_decimus",
	"story_gaius", "story_octavia", "story_marcus", "story_titus", "story_felix",
	"story_town_freedman", "story_town_servant", "story_town_farmer", "story_town_greying_man",
	"story_town_cloth_merchant", "story_town_townsman", "story_town_woman"]
## A shape may move nothing further from the head joint than this.
const HEAD_REACH_M := 0.22
const LID_TRAVEL_MIN_M := 0.003
const TRAVEL_MAX_M := 0.02

var checks := 0
var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)


func _run() -> void:
	for asset: String in FIGURES:
		_figure(asset)
	print("FACE_SHAPES_RESULT checks=%d failures=%d figures=%d" % [checks, failures.size(), FIGURES.size()])
	if failures.is_empty():
		print("FACE_SHAPES_PASS")
	quit(0 if failures.is_empty() else 1)


func _figure(asset: String) -> void:
	var path := "res://assets/meshy/characters/%s_0.glb" % asset
	_check(ResourceLoader.exists(path), "%s: the figure is installed" % asset)
	if not ResourceLoader.exists(path):
		return
	var figure: Node3D = (load(path) as PackedScene).instantiate()
	root.add_child(figure)
	var skeleton := figure.find_child("Skeleton3D", true, false) as Skeleton3D
	var body: MeshInstance3D
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if mesh.find_blend_shape_by_name("JawOpen") >= 0:
			body = mesh
	_check(body != null and skeleton != null, "%s: the nearest tier has face shapes" % asset)
	if body == null or skeleton == null:
		figure.free()
		return
	var head := skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin
	var travel := {}
	for shape: String in FacialMotion.SHAPES:
		var slot := body.find_blend_shape_by_name(shape)
		_check(slot >= 0, "%s: shape %s exists" % [asset, shape])
		if slot < 0:
			continue
		var moved := 0
		var furthest := 0.0
		var stray := 0.0
		for surface in body.mesh.get_surface_count():
			var rest: PackedVector3Array = body.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			var shaped: PackedVector3Array = body.mesh.surface_get_blend_shape_arrays(surface)[slot][Mesh.ARRAY_VERTEX]
			for index in rest.size():
				var offset := shaped[index].distance_to(rest[index])
				if offset > 0.00002:
					moved += 1
					furthest = maxf(furthest, offset)
					stray = maxf(stray, rest[index].distance_to(head))
		travel[shape] = furthest
		_check(moved >= 20, "%s: %s moves %d vertices" % [asset, shape, moved])
		_check(stray <= HEAD_REACH_M, "%s: %s moves nothing beyond the head (%.0f mm from the head joint)" % [asset, shape, stray * 1000.0])
		_check(furthest <= TRAVEL_MAX_M, "%s: %s travels %.1f mm at most" % [asset, shape, furthest * 1000.0])
	for lid: String in ["Blink_L", "Blink_R"]:
		_check(float(travel.get(lid, 0.0)) >= LID_TRAVEL_MIN_M, "%s: %s closes the eye (%.1f mm)" % [asset, lid, float(travel.get(lid, 0.0)) * 1000.0])

	# The game's own face motion on this figure: eight seconds of talking.
	var face := FacialMotion.new()
	face.bind(figure, asset)
	var lid := body.find_blend_shape_by_name("Blink_L")
	var jaw := body.find_blend_shape_by_name("JawOpen")
	var lid_peak := 0.0
	var jaw_peak := 0.0
	var jaw_low := 1.0
	for frame in 480:
		face.advance(1.0 / 60.0, "talk", 0)
		lid_peak = maxf(lid_peak, body.get_blend_shape_value(lid))
		jaw_peak = maxf(jaw_peak, body.get_blend_shape_value(jaw))
		if frame > 30:
			jaw_low = minf(jaw_low, body.get_blend_shape_value(jaw))
	_check(lid_peak > 0.9, "%s: the lids close within eight seconds (peak %.2f)" % [asset, lid_peak])
	_check(jaw_peak > 0.15 and jaw_peak < 0.4 and jaw_peak - jaw_low > 0.08, "%s: talking parts and closes the lips (%.2f to %.2f)" % [asset, jaw_low, jaw_peak])
	face.advance(1.0 / 60.0, "talk", 2)
	_check(is_zero_approx(body.get_blend_shape_value(jaw)) and is_zero_approx(body.get_blend_shape_value(lid)), "%s: a distant face is left still" % asset)
	figure.free()
