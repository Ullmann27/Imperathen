extends RefCounted
## Which outfit of the original youth a game state shows (D-032).
## The same immutable selection binds the displayed rig and its measured
## combat tracks. Reading a save never writes it or grants equipment.
##
## Plugging in a later outfit (an armoured recruit or an adult): build its LOD
## set and retarget report with the youth pipeline, add one entry to
## village_person.gd MESHY_YOUTH_OUTFITS, and return its id here for the state
## that earns it (enlistment, equipment, band or age). Order the rules from the
## most specific to the most general.

const Childhood = preload("res://scripts/story/village_childhood.gd")
const CIVIL := "civil"
const ARMOURED := "armoured"
## The village boy as Meshy made and rigged him (05.12.2026): his own skeleton
## with finger joints and Meshy's clips, no ACCAD capture. Without his private
## files the wool-tunic boy stands in, then the armoured one.
const MESHY := "meshy"
const RESOURCES := {
	ARMOURED: {"path":"res://assets/characters/hero_meshy_italia_%d.glb", "motion":"res://assets/animations/accad_youth_motion.json"},
	CIVIL: {"path":"res://assets/characters/hero_meshy_italia_civil_%d.glb", "motion":"res://assets/animations/accad_youth_civil_motion.json"},
	MESHY: {"path":"res://assets/meshy/characters/story_player_youth_%d.glb", "motion":"", "asset":"story_player_youth"},
}


static func installed(outfit: String) -> bool:
	if not RESOURCES.has(outfit):
		return false
	for level: int in 4:
		if not ResourceLoader.exists(String(RESOURCES[outfit].path) % level, "PackedScene"):
			return false
	return true


static func runtime_outfit(origin: String, years: int, requested: String) -> String:
	if origin != "italia" or years < 12 or years >= 18:
		return ""
	if installed(requested):
		return requested
	if requested == MESHY and installed(CIVIL):
		return CIVIL
	return ARMOURED if installed(ARMOURED) else ""


static func for_state(state: Dictionary) -> String:
	# Band I childhood: 58 BC, Valdora near Aquileia, a twelve-year-old
	# villager in a wool tunic. No armour, no weapon (handbook "Der erste
	# Morgen"; segmented plate armour is anachronistic before about AD 9).
	if Childhood.enabled(state):
		# The Meshy boy (MESHY) is prepared but not yet the default: his melee
		# training still lacks Meshy strike clips, and the game shows no
		# procedural stand-ins. Until then the measured wool-tunic boy plays.
		return CIVIL
	# Older saves without the childhood campaign keep the look they had.
	return ARMOURED
