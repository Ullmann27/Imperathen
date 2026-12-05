extends SceneTree
## Before the costly I-01 render: is the cast of the first family morning there?
##
## New Life only opens I-00 when Julia and Silvanus have their own figures in
## all four detail levels (main.gd, _start_cast_problem). This looks at exactly
## those eight files and says, per level, what is there: the file imported as
## a scene, accepted as that person's own figure, and holding a skinned body.
## Nothing stands in for a missing level; a missing level is a failure here,
## so the render does not start and fail later for a reason it cannot name.
##
## It reads the imported files only. It does not judge how a figure looks.

const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
const Characters := preload("res://scripts/visuals/meshy_character_registry.gd")
const CAST := ["julia", "silvanus"]

var checks := 0
var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("I01_CAST_PREFLIGHT_FAIL: " + label)
	return ok


func _run() -> void:
	for actor: String in CAST:
		var asset := str(Characters.OWNER_STORY.get(actor, ""))
		_check(asset.begins_with("story_"), "%s has a figure of their own assigned (%s)" % [actor, asset])
		for level in 4:
			var path := Characters.PATH % [asset, level]
			var imported := ResourceLoader.exists(path, "PackedScene")
			var own := AdultCast.accepts(actor, path)
			var skinned := false
			if imported:
				var scene := load(path) as PackedScene
				var figure: Node = scene.instantiate() if scene != null else null
				if figure != null:
					skinned = figure.find_child("Skeleton3D", true, false) != null and not figure.find_children("*", "MeshInstance3D", true, false).is_empty()
					figure.free()
			print("I01_CAST_LEVEL actor=%s level=%d path=%s imported=%s own=%s skinned=%s" % [actor, level, path, imported, own, skinned])
			_check(imported, "%s level %d is imported: %s" % [actor, level, path])
			_check(own, "%s level %d is this person's own figure: %s" % [actor, level, path])
			if imported:
				_check(skinned, "%s level %d holds a skinned body: %s" % [actor, level, path])
		_check(AdultCast.complete(actor), "%s is admitted to the first family morning" % actor)
	print("I01_CAST_PREFLIGHT_RESULT checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("I01_CAST_PREFLIGHT_PASS")
	else:
		print("I01_CAST_PREFLIGHT_BLOCKED The first family morning cannot start: %d checks on the required figure levels failed. No other figure is used in their place." % failures.size())
	quit(0 if failures.is_empty() else 1)
