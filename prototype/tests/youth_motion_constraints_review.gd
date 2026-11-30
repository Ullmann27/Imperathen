extends "res://tests/motion_quality_review.gd"
## Scoped capture using the existing production presentation and stage.


func _build_segments() -> void:
	_append("run", 2.0, "Tunika beim Lauf")
	_append("unarmed", 1.35, "Tunika beim Frontkick", "front_kick")
	_append("unarmed", 1.5, "Tunika beim Sidekick", "side_kick")
	_append("death", 1.6, "Beidseitiger Bodenkontakt beim Fallen")
