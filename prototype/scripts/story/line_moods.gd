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
	# I-03: Marcus in the lane, the salt at Cassia's stall, the way back.
	"i03_a_street": ["happy", "neutral"],
	"i03_a_hook_well": ["warm", "happy"],
	"i03_a_worry": ["worried", "worried"],
	"i03_a_react_together": ["happy", "happy"],
	"i03_a_react_later": ["disappointed", "neutral"],
	"i03_a_react_apart": ["disappointed", "neutral"],
	"i03_b_cassia": ["warm", "worried"],
	"i03_b_marcus_watch": ["worried", "neutral"],
	"i03_b_marcus_offer": ["warm", "neutral"],
	"i03_b_marcus_object": ["angry", "neutral"],
	"i03_b_resolve_clarify": ["warm", "neutral"],
	"i03_b_resolve_service": ["warm", "happy"],
	"i03_b_resolve_debt": ["neutral", "worried"],
	"i03_b_resolve_refuse": ["neutral", "disappointed"],
	"i03_c_open_friendly": ["happy", "happy"],
	"i03_c_open_debt": ["worried", "neutral"],
	"i03_c_open_none": ["disappointed", "neutral"],
	"i03_c_open_dispute": ["angry", "worried"],
	"i03_c_together": ["warm", "neutral"],
	"i03_c_together_tense": ["disappointed", "neutral"],
	"i03_c_apart": ["disappointed", "neutral"],
	"i03_c_apology": ["warm", "happy"],
	# I-04: Sextus' forge. Gruff words, a kind man; the father is the open question.
	"i04_a_silvanus": ["happy", "happy"],
	"i04_a_memory": ["amused", "neutral"],
	"i04_a_ask": ["warm", "neutral"],
	"i04_a_react_stack": ["warm", "neutral"],
	"i04_a_react_message": ["warm", "neutral"],
	"i04_a_react_watch": ["amused", "neutral"],
	"i04_b_sextus": ["neutral", "neutral"],
	"i04_b_work_stack": ["warm", "happy"],
	"i04_b_work_message": ["warm", "happy"],
	"i04_b_work_watch": ["amused", "happy"],
	"i04_b_topic_craft": ["warm", "happy"],
	"i04_b_topic_riding": ["warm", "neutral"],
	"i04_b_topic_father": ["warm", "worried"],
	"i04_c_lesson_craft": ["warm", "happy"],
	"i04_c_lesson_riding": ["warm", "happy"],
	"i04_c_lesson_father": ["warm", "neutral"],
}


## The feeling for this side of the line, or "neutral".
static func of(cue: String, speaking: bool) -> String:
	var entry: Array = LINES.get(cue.to_lower(), [])
	if entry.size() != 2:
		return "neutral"
	return str(entry[0 if speaking else 1])
