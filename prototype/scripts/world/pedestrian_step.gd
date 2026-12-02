extends RefCounted
## A short step in the facing node's parent coordinates. The caller sweeps it
## and supplies actual travel speed on the next tick, including after a block.
const ACCELERATION := 4.0
const BRAKING := 5.0
const DEFAULT_SETTLE_SECONDS := 0.10

static func toward(facing: Node3D, wish: Vector3, actual_speed: float, delta: float, turn_rate: float, remaining := INF, turning_pace := 0.0, settle_seconds := DEFAULT_SETTLE_SECONDS) -> Vector3:
	var distance := Vector2(wish.x, wish.z).length()
	if distance < 0.000001 or delta <= 0.0:
		return Vector3.ZERO
	var heading := atan2(-wish.x, -wish.z)
	facing.rotation.y = rotate_toward(facing.rotation.y, heading, turn_rate * minf(delta, 0.1))
	var alignment := maxf(0.0, cos(angle_difference(facing.rotation.y, heading)))
	var pace := distance / delta
	if is_finite(remaining):
		# Budget a fraction of a step for the last footfall at the destination.
		var settle := BRAKING * settle_seconds
		pace = minf(pace, sqrt(settle * settle + 2.0 * BRAKING * maxf(remaining, 0.0)) - settle)
	pace = minf(pace, actual_speed + ACCELERATION * delta)
	pace = lerpf(minf(pace, turning_pace), pace, alignment * alignment)
	return wish * minf(1.0, pace * delta / distance)
