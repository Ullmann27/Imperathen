extends Node3D
## Optional staged performance inside the dated arena. Each cue follows an
## actual AnimationTree completion. Both original cores retain their foot IK.
const Adapter := preload("res://scripts/character_core/meshy_core_adapter.gd")
const LEAD := "unit_legacy_gladiator"
const PARTNER := "unit_legacy_mail_soldier"
const RANGE := 9.0

var phase: StringName = &"idle"
var lead: CharacterCore
var partner: CharacterCore
var _originals_available := false


func _ready() -> void:
	_originals_available = Adapter.has_family(LEAD) and Adapter.has_family(PARTNER)


func reachable(visitor: Node3D) -> bool:
	if not _originals_available or not is_instance_valid(visitor) or get_parent().arena_open:
		return false
	var point := to_local(visitor.global_position)
	return absf(point.y) < 2.5 and Vector2(point.x, point.z).length() <= RANGE


func interact(visitor: Node3D) -> bool:
	if not reachable(visitor):
		return false
	if phase != &"idle":
		cancel()
		return true
	if not is_instance_valid(lead):
		lead = _spawn(LEAD, 0, -1.1)
		partner = _spawn(PARTNER, 1, 1.1)
	if not is_instance_valid(lead) or not is_instance_valid(partner):
		cancel()
		return false
	phase = &"ready"
	if not lead.set_upper_body_clip(&"block", 1.0) or not partner.set_upper_body_clip(&"block", 1.0):
		cancel()
		return false
	return true


func _spawn(family: String, detail: int, offset: float) -> CharacterCore:
	var actor := Adapter.instantiate_family(family, detail)
	if actor == null:
		return null
	actor.position = Vector3(0, 0.06, offset)
	actor.rotation.y = PI if offset < 0.0 else 0.0
	actor.collision_layer = 0
	actor.collision_mask = 1
	add_child(actor)
	if not actor.is_character_ready():
		actor.queue_free()
		return null
	actor.set_movement_enabled(false)
	actor.get_animation_tree().animation_finished.connect(_finished.bind(actor))
	return actor


func _finished(clip: StringName, actor: CharacterCore) -> void:
	if phase == &"ready" and actor == lead and clip == &"block":
		phase = &"action"
		lead.set_upper_body_clip(&"attack", 1.0)
	elif phase == &"action" and actor == lead and clip == &"attack":
		phase = &"reaction"
		lead.clear_upper_body()
		partner.set_upper_body_clip(&"hit", 1.0)
	elif phase == &"reaction" and actor == partner and clip == &"hit":
		phase = &"return"
		partner.set_upper_body_clip(&"idle", 1.0)
	elif phase == &"return" and actor == partner and clip == &"idle":
		phase = &"idle"
		partner.clear_upper_body()


func cancel() -> void:
	phase = &"idle"
	for actor: CharacterCore in [lead, partner]:
		if is_instance_valid(actor):
			actor.clear_upper_body()
			actor.queue_free()
	lead = null
	partner = null
