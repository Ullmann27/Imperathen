extends RefCounted
## Only fitted derivatives may replace a live actor; source GLBs never do.
## Four imported tiers are required together so distance cannot swap identity.

const PATH := "res://assets/meshy/characters/%s_%d.glb"
const SUPPORTED := ["unit_roman_signifer", "unit_germanic_axe_fighter", "unit_legacy_blacksmith", "unit_legacy_tunic_villager", "story_julia", "story_silvanus", "story_aurelia", "story_decimus", "story_cassia", "story_severus", "story_marcus", "story_titus",
	"story_gaius", "story_felix", "story_octavia",
	"story_terentia_r2", "story_philon", "story_rutilus", "story_malchio",
	"story_town_freedman", "story_town_servant", "story_town_farmer", "story_town_greying_man",
	"story_town_cloth_merchant", "story_town_townsman", "story_town_woman", "combat_hero", "combat_legionary", "combat_raider",
	"combat_archer", "combat_spearman", "combat_officer", "story_player_youth"]
## A recovered story face belongs to that person, not to a random crowd slot.
## The story_* figures are the owner's individual Meshy originals with Meshy's
## own skeleton and clips (tools/characters/build_story_parent.py).
const OWNER_STORY := {"sextus": "unit_legacy_blacksmith", "vibius": "unit_legacy_tunic_villager", "julia": "story_julia", "silvanus": "story_silvanus",
	"aurelia": "story_aurelia", "decimus": "story_decimus", "cassia": "story_cassia", "severus": "story_severus",
	# The veteran who trains the village boys: no resident slot, he stands at the
	# training yard. He is not the carter Titus of the village.
	"magister_titus": "story_titus",
	# Residents of Valdora with a figure of their own (03.12.2026), each a person
	# with their own face.
	"gaius": "story_gaius", "felix": "story_felix", "octavia": "story_octavia",
	"terentia": "story_terentia_r2", "philon": "story_philon", "rutilus": "story_rutilus", "malchio": "story_malchio",
	# Town pool commissioned on 04.12.2026 (tools/characters/build_story_parent.py):
	# seven Meshy figures cast to the residents whose age and trade they show.
	# The carter Titus is played by the cloth merchant figure.
	"hilarus": "story_town_freedman", "marcellus": "story_town_servant", "leontius": "story_town_farmer",
	"cassian": "story_town_greying_man", "titus": "story_town_cloth_merchant", "naso": "story_town_townsman",
	"livia": "story_town_woman"}
## Unnamed fighters the owner commissioned on 04.12.2026: each combat role is
## one exact Meshy figure with its own skeleton and clips. A role never borrows
## a resident's face, and a resident never fills a combat role.
const COMBAT_CAST := {"player": "combat_hero", "legionary": "combat_legionary", "raider": "combat_raider",
	"axe_fighter": "unit_germanic_axe_fighter", "archer": "combat_archer", "spearman": "combat_spearman", "officer": "combat_officer"}
## The village boy Marcus as a child: his own figure with his own skeleton and
## clips. He is the player's friend, never a resident slot, and he is not the
## separate arena Marcus (marcus_model.gd), who keeps his own files.
const YOUTH_FRIEND := "story_marcus"
## The player as the village boy (05.12.2026): his own Meshy figure, rigged by
## Meshy with finger joints, on Meshy's clips. Only the player wears him.
const PLAYER_YOUTH := "story_player_youth"
## The one appearance each named original may be shown as.
const OWNER_APPEARANCE := {"julia": "civilian_woman", "aurelia": "civilian_woman", "cassia": "civilian_woman", "decimus": "elder", "severus": "legionary",
	"octavia": "civilian_woman", "terentia": "civilian_woman", "leontius": "elder", "livia": "civilian_woman"}

## Metres one cycle of the figure's own walking and running clip covers,
## measured on the feet by tools/characters/build_story_parent.py.
const OWNER_STRIDES := {
	"story_julia": {"march": 1.418, "run": 2.981},
	"story_silvanus": {"march": 1.356, "run": 2.843},
	"story_aurelia": {"march": 1.348, "run": 2.831},
	"story_decimus": {"march": 1.530, "run": 3.245},
	"story_cassia": {"march": 1.474, "run": 3.080},
	"story_severus": {"march": 1.351, "run": 2.812},
	"story_marcus": {"march": 1.174, "run": 2.465},
	"story_titus": {"march": 1.390, "run": 2.868},
	"story_gaius": {"march": 1.337, "run": 2.852},
	"story_octavia": {"march": 1.280, "run": 2.639},
	"story_felix": {"march": 1.356, "run": 2.812},
	"story_terentia_r2": {"march": 1.385, "run": 2.812},
	"story_philon": {"march": 1.414, "run": 2.922},
	"story_rutilus": {"march": 1.503, "run": 3.109},
	"story_malchio": {"march": 1.457, "run": 3.011},
	"story_town_freedman": {"march": 1.264, "run": 2.693},
	"story_town_servant": {"march": 1.326, "run": 2.822},
	"story_town_farmer": {"march": 1.283, "run": 2.746},
	"story_town_greying_man": {"march": 1.325, "run": 2.833},
	"story_town_cloth_merchant": {"march": 1.237, "run": 2.648},
	"story_town_townsman": {"march": 1.34, "run": 2.782},
	"story_town_woman": {"march": 1.338, "run": 2.777},
	"combat_hero": {"march": 1.414, "run": 2.934},
	"combat_legionary": {"march": 1.362, "run": 2.774},
	"combat_raider": {"march": 1.367, "run": 2.778},
	"combat_archer": {"march": 1.385, "run": 2.859},
	"combat_spearman": {"march": 1.254, "run": 2.61},
	"combat_officer": {"march": 1.351, "run": 2.788},
	"story_player_youth": {"march": 1.145, "run": 2.326},
}


static func owner_stride(asset_id: String, action: String) -> float:
	return float((OWNER_STRIDES.get(asset_id, {}) as Dictionary).get(action, 0.0))

static func story_asset(id: String, origin: String, years: int, appearance: String) -> String:
	if origin != "italia" or years < 18 or appearance != str(OWNER_APPEARANCE.get(id, "civilian_man")):
		return ""
	var asset := str(OWNER_STORY.get(id, ""))
	return asset if has_complete_set(asset) else ""


static func owner_asset_allowed(asset: String, named_id: String) -> bool:
	if asset == YOUTH_FRIEND or asset == PLAYER_YOUTH:
		return false
	return asset not in OWNER_STORY.values() or OWNER_STORY.get(named_id, "") == asset


static func is_owner_civilian(asset: String) -> bool:
	return asset in OWNER_STORY.values() or asset == YOUTH_FRIEND or asset == PLAYER_YOUTH


static func youth_friend_installed() -> bool:
	return has_complete_set(YOUTH_FRIEND)


static func has_complete_set(stable_id: String) -> bool:
	if stable_id not in SUPPORTED:
		return false
	for level in 4:
		if not ResourceLoader.exists(PATH % [stable_id, level], "PackedScene"):
			return false
	return true


static func path_for(stable_id: String, age: int, level: int) -> String:
	if age < 18 or not has_complete_set(stable_id):
		return ""
	return PATH % [stable_id, clampi(level, 0, 3)]


static func family_prefix(stable_id: String) -> String:
	return "res://assets/meshy/characters/" + stable_id + "_"
