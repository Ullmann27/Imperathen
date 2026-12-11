extends SceneTree
## Runtime proof that Figma graphics settings describe the four actual Godot
## configuration presets, without advertising unmeasured mobile frame rates.

const Summary = preload("res://scripts/ui/roman_hud/quality_summary.gd")
const ORDER := ["low", "balanced", "high", "very_high"]
var checks := 0
var failures: Array[String] = []


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		printerr("QUALITY_SUMMARY_FAIL: " + description)


func _initialize() -> void:
	_check(Summary.ORDER == ORDER, "Four graphics profiles map to the real engine")
	for id: String in ORDER:
		var info := Summary.profile_info(id)
		_check(not info.is_empty(), "Real profile JSON exists: " + id)
		_check(Summary.can_preview(id), "Available profile: " + id)
		_check(int(info.get("max_3d_pixels", -1)) > 0, "3D pixel budget defined: " + id)
		_check(int(info.get("shadow_distance_metres", -1)) > 0, "Real shadow distance defined: " + id)
		var description := Summary.explain(id)
		_check(description.contains("3D-Pixel"), "Actual 3D limit displayed: " + id)
		_check(description.contains("MSAA"), "Actual AA mode displayed: " + id)
		_check(description.contains("keine gemessenen FPS"), "No invented Fold7 benchmark: " + id)
		_check(description.contains(str(info["label"])), "Localized real profile name displayed: " + id)
	_check(not Summary.can_preview("invalid"), "Unknown preset cannot be selected")
	_check(Summary.profile_info("invalid").is_empty(), "Unknown preset has no display metadata")
	_check(Summary.explain("invalid").contains("nicht verfügbar"), "Unknown preset has clear fallback")
	var low := Summary.profile_info("low")
	var high := Summary.profile_info("high")
	var ultra := Summary.profile_info("very_high")
	_check(int(low["max_3d_pixels"]) < int(high["max_3d_pixels"]), "High has greater graphics budget than Low")
	_check(int(high["max_3d_pixels"]) < int(ultra["max_3d_pixels"]), "Ultra is a higher graphics target than High")
	print("QUALITY_SUMMARY_RESULT checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("QUALITY_SUMMARY_PASS")
		quit(0)
	else:
		quit(1)
