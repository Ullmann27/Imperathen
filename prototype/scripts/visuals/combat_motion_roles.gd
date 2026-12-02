extends RefCounted
## Presentation contracts only. Battle and player data remain authoritative.
## Rokoko identifiers locate drafts. They are never AnimationPlayer clip names.

const ROLE_CLIPS := {
	"marcus": ["MARCUS_01", "MARCUS_02", "MARCUS_03", "MARCUS_04", "MARCUS_05", "MARCUS_06", "MARCUS_07", "MARCUS_08"],
	"heavy": ["LEGIO_01", "LEGIO_02", "LEGIO_03"],
	"swordsman": ["GLADIUS_01", "GLADIUS_02"],
	"archer": ["ARCUS_01", "ARCUS_02"],
	"slinger": ["FUNDA_01"],
	"auxiliary": ["AUXILIA_01"],
	"spearman": ["AUXILIA_01", "FORMATION_02"],
	"officer": ["SIGNUM_01"],
	"cavalry": ["EQUES_01"],
	"crossbow_optional": ["ARCUBALLISTA_01"],
}
const FORMATION_CUES := {
	"column": "FORMATION_01", "line": "FORMATION_02", "shield_wall": "FORMATION_02",
	"testudo": "FORMATION_02", "phalanx": "FORMATION_02", "loose": "FORMATION_03",
	"orbis": "FORMATION_04", "wedge": "FORMATION_04"
}
const PHASE_LABELS := {
	"ready": "Bereit", "prepare": "Ansatz", "active": "Bewegung", "recover": "Fängt die Bewegung ab",
	"guard": "In Deckung", "dodge": "Weicht aus", "winded": "Holt Luft",
}
const SETTLE_BLEND := {
	"heavy": 0.18, "swordsman": 0.10, "archer": 0.09, "slinger": 0.07, "auxiliary": 0.11,
	"spearman": 0.14, "officer": 0.14,
}
const SETTLE_FROM := ["march", "run", "retreat"]


static func troop_profile(kind: String, visual_role: String, troop_id: String) -> String:
	# A catalog archetype can differ from its current shared visual mesh.
	if kind == "cavalry":
		return "cavalry"
	if visual_role == "officer":
		return "officer"
	if troop_id == "aux_funditor_balearicus":
		return "slinger"
	if troop_id == "germanic_retainer":
		return "swordsman"
	match kind:
		"archer": return "archer"
		"skirmisher": return "auxiliary"
		"spear": return "spearman"
		"infantry": return "swordsman" if visual_role == "swordsman" else "heavy"
	return visual_role if SETTLE_BLEND.has(visual_role) else "heavy"


static func settling_blend(profile: String, previous: String, next: String, paired: bool) -> float:
	if not paired:
		return 0.0
	# Never stretch a contact, action, death or stance transition.
	if next != "idle" or previous not in SETTLE_FROM:
		return 0.12
	return float(SETTLE_BLEND.get(profile, 0.12))


static func formation_cue(shape: String) -> String:
	return str(FORMATION_CUES.get(shape, ""))


static func player_phase(combat: Dictionary, measured: Dictionary, selected_cost: float) -> String:
	var technique := str(combat.get("technique", ""))
	if not technique.is_empty():
		var at := float(combat.get("elapsed", 0.0))
		var start := float(measured.get("start_s", -1.0))
		var end := float(measured.get("end_s", -1.0))
		if not is_finite(at) or start < 0.0 or end < start or not is_finite(end):
			return "active"
		if at < start:
			return "prepare"
		return "active" if at <= end else "recover"
	if float(combat.get("guard_remaining", 0.0)) > 0.0:
		return "guard"
	if float(combat.get("dodge_remaining", 0.0)) > 0.0:
		return "dodge"
	if float(combat.get("stamina", 100.0)) < selected_cost:
		return "winded"
	return "ready"
