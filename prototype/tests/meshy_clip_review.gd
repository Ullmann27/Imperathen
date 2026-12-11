extends SceneTree
## Clip acceptance sheet: renders purchased Meshy clips on the production
## figure that is to play them, so a clip is judged on the image before it is
## wired into the game (docs/20_meshy_assets/MESHY_CLIP_LEDGER.md).
##
##   godot --path . -s res://tests/meshy_clip_review.gd -- <out_dir>
##       --figure=player|<named adult> --clips=a,b,c [--frames=6]
##
## Each clip becomes one sheet <figure>_<clip>.png: frames 0..1 left to right,
## a side view on top and a three-quarter view below, on a floor with a 10 cm
## grid. Per frame it prints the lowest and highest joint above the floor, so
## sinking, floating and the lying height can be read as numbers as well.
const Person := preload("res://scripts/visuals/village_person.gd")
const CELL := 360
const VIEWS := [90.0, 35.0]

var out := ""
var figure_id := "player"
var clips: PackedStringArray = []
var frames := 6
var stage := Node3D.new()
var lens := Camera3D.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("meshy_clip_review needs a rendering display and an output folder")
		quit(2)
		return
	out = args[0]
	for arg: String in args.slice(1):
		if arg.begins_with("--figure="):
			figure_id = arg.trim_prefix("--figure=")
		elif arg.begins_with("--clips="):
			clips = arg.trim_prefix("--clips=").split(",", false)
		elif arg.begins_with("--frames="):
			frames = clampi(int(arg.trim_prefix("--frames=")), 2, 12)
	if clips.is_empty():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(CELL, CELL)
	root.content_scale_size = Vector2i.ZERO
	root.add_child(stage)
	var lighting := WorldEnvironment.new()
	lighting.environment = Environment.new()
	lighting.environment.background_mode = Environment.BG_COLOR
	lighting.environment.background_color = Color("59605f")
	lighting.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lighting.environment.ambient_light_color = Color.WHITE
	lighting.environment.ambient_light_energy = .7
	stage.add_child(lighting)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50, 30, 0)
	key.light_energy = .8
	stage.add_child(key)
	stage.add_child(_floor())
	stage.add_child(lens)
	lens.current = true
	lens.fov = 34.0
	var actor := Person.new()
	stage.add_child(actor)
	# A figure's origin is the capsule centre, 0.9 m above its soles.
	actor.position = Vector3(0.0, 0.9, 0.0)
	if figure_id == "player":
		actor.configure("player", "italia", 12)
		actor.configure_meshy_youth(true, "meshy")
	elif not actor.configure_named_adult(figure_id, 38):
		push_error("unknown figure " + figure_id)
		quit(1)
		return
	actor.set_cinematic_detail(true)
	actor.sample_pose("idle", 0.0)
	var skeleton := _skeleton(actor)
	if skeleton == null:
		quit(1)
		return
	var failed := 0
	for clip: String in clips:
		if not actor.can_play(clip):
			print("CLIP_REVIEW_MISSING ", figure_id, " ", clip)
			failed += 1
			continue
		var sheet := Image.create(CELL * frames, CELL * VIEWS.size(), false, Image.FORMAT_RGB8)
		var lows := []
		var heads := []
		for frame in frames:
			var at := float(frame) / float(frames - 1)
			actor.sample_pose(clip, at)
			var span := _joint_span(skeleton)
			lows.append("%.3f/%.3f" % [span.low, span.high])
			heads.append(_landmarks(actor, skeleton))
			for view in VIEWS.size():
				var yaw := deg_to_rad(float(VIEWS[view]))
				var centre: Vector3 = span.centre
				var eye := centre + Vector3(sin(yaw), 0.0, cos(yaw)) * 2.7 + Vector3.UP * 0.45
				lens.look_at_from_position(eye, centre)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(image, Rect2i(0, 0, CELL, CELL), Vector2i(frame * CELL, view * CELL))
		var path := out.path_join("%s_%s.png" % [figure_id, clip])
		sheet.save_png(path)
		print("CLIP_REVIEW ", figure_id, " ", clip, " joints_low/high=", lows, " sheet=", path)
		print("CLIP_REVIEW_LANDMARKS ", figure_id, " ", clip, " ", heads)
	print("CLIP_REVIEW_DONE missing=", failed)
	quit(0 if failed == 0 else 1)


func _floor() -> MeshInstance3D:
	var plane := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(8, 8)
	plane.mesh = mesh
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 cell = abs(fract(world.xz * 10.0 + 0.5) - 0.5);
	vec2 metre = abs(fract(world.xz + 0.5) - 0.5);
	float line = step(min(cell.x, cell.y), 0.03) * 0.25 + step(min(metre.x, metre.y), 0.004) * 0.5;
	ALBEDO = mix(vec3(0.46, 0.43, 0.38), vec3(0.12), line);
	ROUGHNESS = 0.9;
}"""
	material.shader = shader
	plane.material_override = material
	return plane


func _skeleton(actor: Node) -> Skeleton3D:
	var found := actor.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


## Head and hips in the figure's own frame (x right, z back), for placing
## lying and seated clips on furniture.
func _landmarks(actor: Node3D, skeleton: Skeleton3D) -> String:
	var parts := []
	for bone_name: String in ["Head", "Hips"]:
		var bone := skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		var at := actor.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin)
		parts.append("%s(%.2f,%.2f,%.2f)" % [bone_name, at.x, at.y + 0.9, at.z])
	return " ".join(parts)


## Lowest and highest joint above the floor and the centre of all joints.
func _joint_span(skeleton: Skeleton3D) -> Dictionary:
	var low := INF
	var high := -INF
	var box := AABB()
	for bone in skeleton.get_bone_count():
		var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		low = minf(low, at.y)
		high = maxf(high, at.y)
		box = AABB(at, Vector3.ZERO) if bone == 0 else box.expand(at)
	return {"low": low, "high": high, "centre": box.get_center(), "size": box.size.length()}
