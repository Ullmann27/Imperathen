extends "res://tests/motion_quality_measurement.gd"
## Diagnostic subset of the unchanged production producers and numerical gate.
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=3:
		quit(2)
		return
	_output_path=args[0]
	_source_fingerprint=args[2]
	var contract: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var family: Dictionary = {}
	for item: Dictionary in contract.families:
		if item.id=="meshy_people":
			family=item.duplicate(true)
			family.resources=family.resources.filter(func(path: String) -> bool:
				return not CoreSources.describe(path).is_empty())
	if family.is_empty() or family.resources.size()!=20:
		printerr("Expected twenty exact registered owner/core models")
		quit(2)
		return
	for path: String in family.resources:
		_raw_asset(path,"human")
	await _person_family(family)
	_checkpoint(false)
	print("ADDITIONAL_RIG_PRODUCERS_RECORDED ",records.size()," sources; fatal=",fatal.size(),"; numerical acceptance remains separate")
	quit(0 if fatal.is_empty() else 1)
