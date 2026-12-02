extends SceneTree
# Isolated actual-engine policy test. CI supplies clearly labelled synthetic
# GLB fixtures, not the production R01 binary. Full market acceptance remains
# market_r01_visual_test.gd with the real privately staged assets.
const Props := preload("res://scripts/visuals/valdora_market_visuals.gd")
var checks := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)

func _run() -> void:
	var parent := Node3D.new()
	root.add_child(parent)
	var original := MeshInstance3D.new()
	original.mesh = BoxMesh.new()
	original.position = Vector3(2.0, 1.0, -3.0)
	parent.add_child(original)
	var detail: Node3D = null
	var source := AABB(Vector3(-0.4,-0.5,-0.2),Vector3(0.8,1.0,0.4))
	var target := AABB(Vector3(2.0,0.7,-1.0),Vector3(0.6,0.8,0.5))
	check((Props.fitted_transform(source,target,true)*source).is_equal_approx(target), "Exact envelope")
	var fitted := Props.fitted_transform(source,target,false)*source
	check(is_equal_approx(fitted.position.y,target.position.y), "Uniform floor")
	check(fitted.size.x <= target.size.x + 0.0001 and fitted.size.y <= target.size.y + 0.0001 and fitted.size.z <= target.size.z + 0.0001, "Uniform fit inside target")
	check(is_equal_approx(Props.crate_produce_center_y(0)-Props.PRODUCE_HALF_HEIGHT,Props.CRATE_FLOOR_Y), "Bottom fruit contacts pinned floor")
	check(is_equal_approx(Props.crate_produce_center_y(0)+Props.PRODUCE_HALF_HEIGHT,Props.crate_produce_center_y(1)-Props.PRODUCE_HALF_HEIGHT), "Upper fruit supported")
	check(ResourceLoader.exists(Props.PATHS.crate_market,"PackedScene"), "Synthetic textured crate imported")
	check(ResourceLoader.exists(Props.PATHS.amphora_storage,"PackedScene"), "Synthetic textured jar imported")
	for asset_id in ["crate_market","amphora_storage"]:
		detail = Props.sync_variant(asset_id,original,detail,"low")
		check(detail == null and original.visible and parent.get_child_count() == 1, "Low does not attach detail")
		detail = Props.sync_variant(asset_id,original,detail,"high")
		check(is_instance_valid(detail) and not original.visible and parent.get_child_count() == 2, "High attaches one validated detail")
		if is_instance_valid(detail):
			check(detail.find_children("*","MeshInstance3D",true,false).size() == 1, "Real imported fixture mesh")
			check(detail.find_children("*","CollisionObject3D",true,false).is_empty(), "No imported physics")
			var first_id := detail.get_instance_id()
			detail = Props.sync_variant(asset_id,original,detail,"very_high")
			check(is_instance_valid(detail) and detail.get_instance_id() == first_id and parent.get_child_count() == 2, "No repeated instantiation")
			detail = Props.sync_variant(asset_id,original,detail,"low")
			check(detail == null and original.visible and parent.get_child_count() == 1 and not is_instance_id_valid(first_id), "Downgrade frees old detail node")
	detail = Props.sync_variant("unknown",original,detail,"high")
	check(detail == null and original.visible, "Missing asset restores original")
	var invalid := Node3D.new()
	invalid.add_child(StaticBody3D.new())
	check(not Props._inspect(invalid,Transform3D.IDENTITY,{"count":0,"bounds":AABB()}), "Reject imported body")
	invalid.free()
	var plain := MeshInstance3D.new()
	plain.mesh = BoxMesh.new()
	check(not Props._inspect(plain,Transform3D.IDENTITY,{"count":0,"bounds":AABB()}), "Reject untextured mesh")
	plain.free()
	parent.free()
	print("MARKET_POLICY_RESULT checks=%d failures=%d" % [checks,failed])
	if failed == 0:
		print("MARKET_POLICY_PASS")
	quit(1 if failed else 0)
