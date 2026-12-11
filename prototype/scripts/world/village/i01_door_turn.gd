extends RefCounted
## VID-A v4, shot E5 (docs/16_opening/I01_BECHER_EINSTIEG_REGIE_20261210.md:
## „Silvanus dreht sich halb zum Raum, wartet 1,5 s, wendet sich ab
## (Meshy-Wendeclip …)“). Nobody laughed at his joke. From the hinge post he
## turns half toward the room and to Julia, waits for an answer that does not
## come and turns back to his work. Both turns are purchased Meshy library
## clips, judged on his render (tests/meshy_clip_review.gd) and measured on his
## rig (11.12.2026): idle_turn_right brings his pelvis about 100° to his right,
## idle_turn_left about 116° to his left, each within 12 cm of its place.
## Code only chooses the clip, its second and where the second turn starts.

const BEAT := "i01_a_wait"
## Clip and start second on the beat clock. Before the first turn he stands a
## held second at the post (tests/i01_family_eyeline_test.gd sees him working
## there at 1.0 s); the second turn ends with the beat, on the cut to the cups.
const TURNS := [["idle_turn_right", 1.1], ["idle_turn_left", 3.58]]
## Crossfade from his standing pose into the first turn. The second turn
## starts on the heading the first one reached, so it needs none.
const BLEND := 0.25


## The father's body at a beat second: empty before the first turn and in
## every other beat, otherwise the clip, its second and which turn it is.
static func body(beat_id: String, seconds: float) -> Dictionary:
	if beat_id != BEAT or seconds < float(TURNS[0][1]):
		return {}
	var index := 1 if seconds >= float(TURNS[1][1]) else 0
	return {"clip": str(TURNS[index][0]), "seconds": seconds - float(TURNS[index][1]), "turn": index}


## Normalized clip time: a turn holds its last frame until the beat ends.
static func normalized(pose: Dictionary, length: float) -> float:
	if length <= 0.0:
		return 0.0
	return clampf(float(pose.get("seconds", 0.0)) / length, 0.0, 1.0)
