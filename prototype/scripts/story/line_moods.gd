extends RefCounted
## How a spoken line is meant: the feeling of the one who speaks it and how the
## one who hears it takes it. The face (scripts/visuals/facial_motion.gd) and
## the upper-body gesture layer (scripts/visuals/conversation_performance.gd)
## read it; nothing here moves a body itself.
##
## Owner request of 11.12.2026: disappointed when disappointed, sad when sad,
## happy when happy, angry when angry, each with the matching body gesture.
## Keys are the lower-case line ids the film and dialogue players pass as their
## performance cue (opening_director.gd _performance_cue). A line without an
## entry stays neutral.

const MOODS := ["neutral", "warm", "happy", "amused", "worried", "disappointed", "sad", "angry"]

## line id -> [speaker, listener]. The words decide, not the speaker: Julia's
## answer at the table follows what the boy did that morning (i01_three_cups.gd
## julia_reaction_id).
const LINES := {
	# VID-A: the joke nobody laughs at, the question at the pallet.
	"i01_a_joke": ["amused", "neutral"],
	"i01_a_bed": ["warm", "neutral"],
	"i01_a_react_talk": ["warm", "neutral"],
	"i01_a_react_help": ["warm", "happy"],
	"i01_a_react_yard": ["disappointed", "neutral"],
	"i01_a_marcus_call": ["angry", "neutral"],
	"i01_a_keep": ["worried", "neutral"],
	"i01_w_thumb": ["worried", "worried"],
	"i01_w_lookaway": ["worried", "worried"],
	# VID-B: breakfast. Julia is pleased, or disappointed, or sad that he was away.
	"i01_b_sextus": ["warm", "neutral"],
	"i01_b_julia_full": ["happy", "happy"],
	"i01_b_julia_cups": ["warm", "neutral"],
	"i01_b_julia_water": ["happy", "happy"],
	"i01_b_julia_declined": ["disappointed", "sad"],
	"i01_b_julia_absent": ["sad", "sad"],
	"i01_b_topic_workshop": ["warm", "neutral"],
	"i01_b_topic_fields": ["warm", "neutral"],
	"i01_b_topic_contact_marcus": ["worried", "neutral"],
	"i01_b_topic_contact_cassia": ["amused", "neutral"],
	"i01_b_topic_contact_aelia": ["warm", "neutral"],
	# VID-C: the parents send him off.
	"i01_c_helped": ["happy", "happy"],
	"i01_c_farewell": ["warm", "neutral"],
	"i01_c_marcus": ["warm", "neutral"],
	"i01_c_cassia": ["warm", "neutral"],
}


## The feeling for this side of the line, or "neutral".
static func of(cue: String, speaking: bool) -> String:
	var entry: Array = LINES.get(cue.to_lower(), [])
	if entry.size() != 2:
		return "neutral"
	return str(entry[0 if speaking else 1])
