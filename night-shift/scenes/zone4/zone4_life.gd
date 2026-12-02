extends Node2D
## Zone 4's living systems (part 2 fills this in): the breathing, the heartbeat.

var zone4 = null
var level = null
## The breath (0..1 over BREATH_TIME) and the heartbeat (0..1 per beat).
const BREATH_TIME := 6.0
const BEAT_TIME := 1.0
var breath_t := 0.0
var beat_t := 0.0


func breath() -> float:
	return 0.5 - 0.5 * cos(breath_t / BREATH_TIME * TAU)


func beat() -> float:
	var ph := fmod(beat_t, BEAT_TIME) / BEAT_TIME
	return exp(-ph * ph / 0.004) + 0.6 * exp(-(ph - 0.18) * (ph - 0.18) / 0.004)


func _process(delta: float) -> void:
	breath_t = fmod(breath_t + delta, BREATH_TIME)
	beat_t += delta
