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
## Named people of the port and school journeys, commissioned on 03.12.2026
## for exactly these roles (tools/characters/build_story_parent.py,
## docs/44_integration/HAFEN_UND_SCHULFIGUREN_20261203.md). Their figure is
## theirs alone: Terentia Prima, warehouse keeper in Aquileia, is not Terentia,
## the potter's helper of Valdora, who has no figure of her own. A village
## roster entry that shares the key never receives the port figure.
const PORT_CAST := {"terentia": "aquileia", "philon": "ostia", "rutilus": "capua", "malchio": "capua"}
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
	# Walk on its closed loop (OWNER_LOOP_GAPS), measured in the game by the
	# rule of ground_stride: 1.158 open, 1.196 closed (10.12.2026).
	"story_marcus": {"march": 1.196, "run": 2.465},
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
	# The boy's own march and run with their loop closed (OWNER_LOOP_GAPS):
	# measured in the game on the closed clips by the same rule as
	# ground_stride (median speed of a planted ankle x cycle length, 05.12.2026).
	# Before closing: 1.145 / 2.326 (build tool), 1.133 / 2.316 (same rule).
	"story_player_youth": {"march": 1.168, "run": 2.423},
}

## Meshy's own walk and run of the boy end one key before their first key, so
## a looping clip jumps a whole key interval at the wrap in no time (Foot_L
## 8 cm in the walk, 12 cm in the run). Seconds of playback between the last
## key and the first one, measured on the clips: the wrap step against the
## speed around it (least squares over all joints: walk 0.035 s; run 0.063 s,
## where one key interval already brings the wrap below the cycle's own
## largest change of speed). Timing only: Godot interpolates between two of
## Meshy's keys. Marcus' own walk ends the same way (wrap 0.0355 s by the same
## least squares; Foot_L 8.3 cm at the wrap against 6.8 cm for one key); his
## run wraps in 0.0096 s, under one key interval, and stays as it is
## (10.12.2026). Other figures' clips are not closed here.
const OWNER_LOOP_GAPS := {"story_player_youth": {"march": 1.0 / 30.0, "run": 1.0 / 30.0}, "story_marcus": {"march": 1.0 / 30.0}}

## Where each figure's own walk and run put the feet on the ground, measured on
## its clips (ankle within 2.5 cm of its lowest, the rule of ground_stride; the
## boy on his closed loops, 05.12.2026; Marcus' walk on its closed loop,
## 10.12.2026): [second of the right heel strike,
## share of one cycle a sole is held, second of the left heel strike]. The
## game's foot lock assumed the right heel strikes at phase 0 and the left half
## a cycle later; Meshy's walks strike a quarter cycle later and their runs put
## the left foot down 0.44-0.48 of a cycle after the right. The held share is
## the shorter of the two measured windows, so no swinging foot is ever held.
## story_town_servant walks on the ball of his left foot (its ankle stays
## 3-4 cm above its lowest through stance): his right window gives the share.
## The boy's walk (11.12.2026): the ankle rule struck 0.07-0.08 s before his
## soles come down, and the lock held each foot where it caught it, 3.8-5.3 cm
## over the floor in the game. His walk strikes where the lowest vertex of his
## own skinned sole first comes within 1 cm of the floor (right 0.827 s, left
## 0.319 s); the share ends at the ankle rule's lift-off, the shorter side:
## left, 0.7482 s (measured at 1 ms; right 0.2691 s), 0.4292 s after his left
## strike (0.415). The first value, 0.442, held the left foot 28 ms into his
## heel rise. Held sole in the game: right 0.6-1.0 cm, left 0.9-1.1 cm; his
## clip itself carries the left sole 0.7-2.0 cm high through its stance.
const OWNER_CONTACTS := {
	"story_player_youth": {"march": [0.827, 0.415, 0.319], "run": [0.367, 0.146, 0.690]},
	"story_marcus": {"march": [0.711, 0.427, 0.234], "run": [0.499, 0.163, 0.150]},
	"story_julia": {"march": [0.748, 0.513, 0.254], "run": [0.511, 0.173, 0.182]},
	"story_silvanus": {"march": [0.727, 0.504, 0.246], "run": [0.506, 0.175, 0.173]},
	"story_aurelia": {"march": [0.735, 0.519, 0.252], "run": [0.508, 0.179, 0.181]},
	"story_decimus": {"march": [0.738, 0.467, 0.250], "run": [0.506, 0.150, 0.173]},
	"story_cassia": {"march": [0.752, 0.485, 0.256], "run": [0.511, 0.175, 0.174]},
	"story_severus": {"march": [0.731, 0.506, 0.246], "run": [0.506, 0.169, 0.173]},
	"story_titus": {"march": [0.740, 0.513, 0.254], "run": [0.509, 0.173, 0.184]},
	"story_gaius": {"march": [0.733, 0.515, 0.254], "run": [0.509, 0.169, 0.186]},
	"story_felix": {"march": [0.731, 0.513, 0.248], "run": [0.506, 0.173, 0.176]},
	"story_octavia": {"march": [0.733, 0.481, 0.240], "run": [0.509, 0.179, 0.159]},
	"story_town_freedman": {"march": [0.744, 0.517, 0.258], "run": [0.512, 0.171, 0.188]},
	"story_town_servant": {"march": [0.771, 0.488, 0.258], "run": [0.513, 0.152, 0.168]},
	"story_town_farmer": {"march": [0.733, 0.510, 0.250], "run": [0.509, 0.179, 0.176]},
	"story_town_greying_man": {"march": [0.733, 0.506, 0.250], "run": [0.508, 0.179, 0.174]},
	"story_town_cloth_merchant": {"march": [0.731, 0.525, 0.250], "run": [0.508, 0.177, 0.184]},
	"story_town_townsman": {"march": [0.731, 0.477, 0.258], "run": [0.506, 0.173, 0.173]},
	"story_town_woman": {"march": [0.735, 0.515, 0.248], "run": [0.506, 0.171, 0.177]},
	# The fighters who walk and run on their own clips in the game, measured by
	# the same rule in Godot on their tier 0 (11.12.2026; the rule gives Julia
	# and Silvanus their values above within 0.002 s). Their walks strike like
	# the boy's by the sole rule, on their grounded clips: the ankle rule caught
	# the legionary's right sole 2.6-3.2 cm over the floor and held it there
	# (ankle rule: legionary [0.729, 0.375, 0.246], raider [0.733, 0.479,
	# 0.250]). So does the legionary's run: the ankle rule (left at 0.167 s)
	# held his left sole 2.0-2.3 cm over the floor (ankle rule: [0.508, 0.160,
	# 0.167]). The raider's run keeps the ankle rule: his left sole never comes
	# within 1 cm of the floor in his run (1.8 cm at its lowest). The grown
	# player on combat_hero walks and runs on his own clips by the sole rule.
	"combat_hero": {"march": [0.796, 0.460, 0.281], "run": [0.508, 0.133, 0.206]},
	"combat_legionary": {"march": [0.796, 0.348, 0.273], "run": [0.505, 0.150, 0.186]},
	"combat_raider": {"march": [0.812, 0.425, 0.304], "run": [0.508, 0.173, 0.171]},
}


static func owner_stride(asset_id: String, action: String) -> float:
	return float((OWNER_STRIDES.get(asset_id, {}) as Dictionary).get(action, 0.0))


static func owner_loop_gap(asset_id: String, action: String) -> float:
	return float((OWNER_LOOP_GAPS.get(asset_id, {}) as Dictionary).get(action, 0.0))


## [second of the right heel strike, held share of the cycle, second of the
## left heel strike], or [] where the figure's clips follow the game's own
## convention.
static func owner_contact(asset_id: String, action: String) -> Array:
	return (OWNER_CONTACTS.get(asset_id, {}) as Dictionary).get(action, []) as Array

static func story_asset(id: String, origin: String, years: int, appearance: String) -> String:
	# Only roster residents reach this; a port or school figure is never theirs.
	if PORT_CAST.has(id) or origin != "italia" or years < 18 or appearance != str(OWNER_APPEARANCE.get(id, "civilian_man")):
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
	return tier_path(stable_id, level)


## Detail levels whose exported body is not the figure it stands for. The far
## level of the legionary (combat_legionary_3.glb) is another body: a dark
## hooded shape behind a shield with a spiked helmet, shown on the Fold7 as the
## broken back ranks of the I-00 legion (owner's screenshot, 09.12.2026;
## lineup render of all four levels, 10.12.2026). Such a level shows the next
## nearer level of the same figure instead, so distance never swaps identity.
const DEFECTIVE_LEVELS := {"combat_legionary": {3: 2}}


static func tier_level(stable_id: String, level: int) -> int:
	var clamped := clampi(level, 0, 3)
	return int(DEFECTIVE_LEVELS.get(stable_id, {}).get(clamped, clamped))


static func tier_path(stable_id: String, level: int) -> String:
	return PATH % [stable_id, tier_level(stable_id, level)]


static func family_prefix(stable_id: String) -> String:
	return "res://assets/meshy/characters/" + stable_id + "_"
