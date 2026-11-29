extends SceneTree

const Controller = preload("res://review_controller.gd")


func _initialize() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame
		await process_frame


func _run() -> void:
	var scene: PackedScene = load("res://taberna_review.tscn") as PackedScene
	var review: Controller = scene.instantiate() as Controller
	root.add_child(review)
	await _frames(90)
	var initial: Dictionary = review.get_review_state()
	var accepted: bool = review.go_to_review_point(&"Halle")
	await _frames(600)
	var final: Dictionary = review.get_review_state()
	var position: Vector3 = final.position as Vector3
	var distance: float = Vector2(position.x, position.z - 0.3).length()
	var passed: bool = (bool(initial.ready) and bool(initial.camera_available) and accepted
		and bool(final.ready) and bool(final.camera_available) and not bool(final.navigating) and distance <= 0.20)
	var report: Dictionary = {"status": "passed" if passed else "failed", "engine": Engine.get_version_info(),
		"initial_ready": initial.ready, "initial_camera_available": initial.camera_available,
		"command_accepted": accepted, "final_ready": final.ready, "final_camera_available": final.camera_available,
		"final_navigating": final.navigating, "target_distance": distance,
		"scope": "Real review PackedScene and controller navigation; headless, no visual or touch-device approval"}
	var file: FileAccess = FileAccess.open("res://review_scene_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	review.free()
	print("TABERNA_REVIEW_SCENE_PASS" if passed else "TABERNA_REVIEW_SCENE_FAIL")
	quit(0 if passed else 1)
