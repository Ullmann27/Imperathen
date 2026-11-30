extends RefCounted
## Raw motion requirements follow the actual production rig contract.
## Unregistered animal sources stay blocked until their gait names are defined.

const HORSE_SOURCE: String = "assets/horse/valdora_horse_rig.glb"
const HUMAN_LOOPS: Array[String] = ["idle", "march", "run", "talk", "work", "retreat", "wall", "testudo", "block"]
const HUMAN_MOVING: Array[String] = ["idle", "march", "run", "talk", "work", "gather", "train", "attack", "hit", "death", "shoot", "retreat", "block"]
const HORSE_CLIPS: Array[String] = ["idle", "walk", "trot", "canter"]


static func validation_errors(profile: String, path: String, available: PackedStringArray) -> Array[String]:
	var required: Array[String] = []
	match profile:
		"human": required = ["idle", "march"]
		"animal":
			if path != HORSE_SOURCE:
				return ["Unsupported animal raw clip source: " + path]
			required = HORSE_CLIPS
		_:
			return ["Unsupported raw rig profile: " + profile]
	var errors: Array[String] = []
	for clip: String in required:
		if not available.has(clip):
			errors.append("Required %s clip is absent: %s" % [profile, clip])
	return errors


static func loop_expected(profile: String, path: String, clip: String) -> bool:
	if profile == "animal":
		return path == HORSE_SOURCE and clip in HORSE_CLIPS
	if profile != "human":
		return false
	# The imported youth guard is a captured one-shot. Soldier guards remain
	# looped and retain the existing seam test.
	return clip in HUMAN_LOOPS and not (path.contains("hero_meshy_italia_") and clip == "block")


static func must_move(profile: String, path: String, clip: String) -> bool:
	if profile == "animal":
		return path == HORSE_SOURCE and clip in HORSE_CLIPS
	return profile == "human" and clip in HUMAN_MOVING
