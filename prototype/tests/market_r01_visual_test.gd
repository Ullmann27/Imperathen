extends SceneTree
const Dressing := preload("res://scripts/world/village/settlement_dressing.gd")
const Props := preload("res://scripts/visuals/valdora_market_visuals.gd")
const Art := preload("res://scripts/world/village_art.gd")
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
	var source := AABB(Vector3(-0.4, -0.5, -0.2), Vector3(0.8, 1.0, 0.4))
	var target := AABB(Vector3(2.0, 0.7, -1.0), Vector3(0.6, 0.8, 0.5))
	var exact: AABB = Props.fitted_transform(source, target, true) * source
	check(exact.is_equal_approx(target), "Crate must preserve exact original envelope")
	var uniform: AABB = Props.fitted_transform(source, target, false) * source
	check(is_equal_approx(uniform.position.y, target.position.y), "Jar floor contact")
	check(uniform.size.x <= target.size.x + 0.0001 and uniform.size.y <= target.size.y + 0.0001 and uniform.size.z <= target.size.z + 0.0001, "Jar stays in original envelope")
	check(is_equal_approx(uniform.get_center().x, target.get_center().x) and is_equal_approx(uniform.get_center().z, target.get_center().z), "Jar horizontal centre")
	var dressing := Dressing.new()
	root.add_child(dressing)
	for name in ["wood", "clay", "light_clay", "linen", "straw", "leaf", "red_cloth"]:
		dressing._materials[name] = Art.material(Color.WHITE)
	dressing._jar_mesh = dressing._vessel_mesh([Vector2(0.15, 0), Vector2(0.31, 0.36), Vector2(0.14, 0.81)])
	dressing._make_market_goods()
	var market := dressing.get_node("MarketDeliveries")
	var fallback_only: bool = "--fallback-only" in OS.get_cmdline_user_args()
	var amphora_present: bool = ResourceLoader.exists(Props.PATHS.amphora_storage, "PackedScene")
	var crate_present: bool = ResourceLoader.exists(Props.PATHS.crate_market, "PackedScene")
	if fallback_only:
		check(not amphora_present and not crate_present, "Unstaged fixture must not load either original GLB")
	else:
		check(amphora_present and crate_present, "Stage and import the two pinned source GLBs before running this acceptance test")
	check(dressing._market_variants.size() == 6, "Five amphorae plus one crate; no changes elsewhere")
	for group in dressing._groups:
		Art.batch_static(group, dressing._interactive)
	for profile: String in ["low", "balanced", "high", "very_high", "low", "balanced", "low"]:
		dressing.set_quality(profile)
		var detail_expected: bool = not fallback_only and profile != "low"
		for entry: Dictionary in dressing._market_variants:
			check(is_instance_valid(entry.fallback), "Batching must preserve original visual")
			check(entry.fallback.visible == not detail_expected, "Only the selected variant is visible")
			check(is_instance_valid(entry.detail) == detail_expected, "Low or unstaged asset releases detail node")
			if is_instance_valid(entry.detail):
				check(entry.detail.find_children("*", "CollisionObject3D", true, false).is_empty(), "No imported collision authority")
		check(is_instance_valid(dressing._crate_fill) == detail_expected, "Lower produce layer only exists for open detailed crate")
		for fruit in dressing._crate_produce:
			check(is_equal_approx(fruit.position.y, Props.crate_produce_center_y(1) if detail_expected else 0.36), "Fruit follows selected crate")
		if is_instance_valid(dressing._crate_fill):
			check(dressing._crate_fill.get_child_count() == 6, "Exactly six supporting lower fruits")
			for lower: MeshInstance3D in dressing._crate_fill.get_children():
				check(is_equal_approx(lower.position.y - Props.PRODUCE_HALF_HEIGHT, Props.CRATE_FLOOR_Y), "Lower fruit contacts crate floor")
				check(is_equal_approx(lower.position.y + Props.PRODUCE_HALF_HEIGHT, Props.crate_produce_center_y(1) - Props.PRODUCE_HALF_HEIGHT), "Upper fruit supported")
	check(market.find_children("*", "CollisionObject3D", true, false).is_empty(), "Market collision contract unchanged")
	_check_lifetime(dressing, not fallback_only)
	dressing.free()
	print("MARKET_R01_RESULT checks=%d failures=%d mode=%s" % [checks, failed, "fallback" if fallback_only else "original"])
	if failed == 0:
		print("MARKET_R01_PASS")
	quit(1 if failed else 0)


func _check_lifetime(dressing: Node3D, sources_staged: bool) -> void:
	var entry: Dictionary = dressing._market_variants[0]
	var fallback: MeshInstance3D = entry.fallback
	var dead_detail := Node3D.new()
	fallback.get_parent().add_child(dead_detail)
	entry.detail = dead_detail
	dead_detail.free()
	dressing.set_quality("high")
	check(is_instance_valid(entry.detail) == sources_staged, "Externally freed detail is normalized before variant selection")

	var queued_detail := Node3D.new()
	fallback.get_parent().add_child(queued_detail)
	var current_detail: Variant = entry.detail
	if is_instance_valid(current_detail):
		current_detail.free()
	entry.detail = queued_detail
	var queued_id: int = queued_detail.get_instance_id()
	queued_detail.queue_free()
	dressing.set_quality("high")
	check(not is_instance_id_valid(queued_id), "Queued detail is removed before selecting a replacement")
	check(is_instance_valid(entry.detail) == sources_staged, "Queued detail cannot block variant selection")

	var orphan := Node3D.new()
	fallback.get_parent().add_child(orphan)
	current_detail = entry.detail
	if is_instance_valid(current_detail):
		current_detail.free()
	entry.detail = orphan
	var orphan_id: int = orphan.get_instance_id()
	fallback.free()
	dressing.set_quality("high")
	check(dressing._market_variants.size() == 5, "Externally freed fallback is pruned before typed policy call")
	check(not is_instance_id_valid(orphan_id), "Detail is freed alongside an externally removed fallback")

	var queued_fallback: MeshInstance3D = dressing._market_variants[0].fallback
	queued_fallback.queue_free()
	dressing.set_quality("low")
	check(dressing._market_variants.size() == 4, "Queued fallback is not reused")
	var market: Node3D = dressing.get_node("MarketDeliveries")
	var released: Node3D = dressing.release_site("MarketDeliveries")
	check(released == market and released.get_child_count() == 0, "HouseInteriors receives the unchanged empty site anchor")
	check(dressing._market_variants.is_empty() and dressing._crate_produce.is_empty(), "Site release retires every legacy market binding")
	dressing.set_quality("balanced")
	check(released.get_child_count() == 0 and not is_instance_valid(dressing._crate_fill), "Quality refresh cannot repopulate the site after handoff")
