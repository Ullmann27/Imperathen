extends Node3D
## A looked-at place (cup shelf, door post) for a film gaze cue. SocialFocus
## accepts only nodes that expose gaze_anchor(); the place itself is the anchor.


func gaze_anchor() -> Vector3:
	return global_position
