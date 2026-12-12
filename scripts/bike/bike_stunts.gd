class_name BikeStunts
extends RefCounted

## Tracks motocross air time, drift streaks, and wheelies and emits stunt events.

const BIG_AIR_MIN: float = 0.75
const MEGA_AIR_MIN: float = 1.5
const DRIFT_MIN_INTENSITY: float = 0.45
const DRIFT_MIN_SPEED: float = 24.0
const DRIFT_MIN_TIME: float = 0.9
const WHEELIE_MIN_SPEED: float = 18.0
const WHEELIE_MIN_TIME: float = 0.85

var _air_time: float = 0.0
var _drift_time: float = 0.0
var _wheelie_time: float = 0.0


func reset() -> void:
	_air_time = 0.0
	_drift_time = 0.0
	_wheelie_time = 0.0


func step(
	delta: float,
	front_grounded: bool,
	rear_grounded: bool,
	speed_kmh: float,
	drift_intensity: float,
	is_wiped_out: bool
) -> void:
	if is_wiped_out:
		reset()
		return

	var grounded: bool = front_grounded or rear_grounded
	_step_air(delta, grounded)
	_step_drift(delta, grounded, speed_kmh, drift_intensity)
	_step_wheelie(delta, front_grounded, rear_grounded, speed_kmh)


func _step_air(delta: float, grounded: bool) -> void:
	if not grounded:
		_air_time += delta
		return
	if _air_time >= BIG_AIR_MIN:
		var is_mega: bool = _air_time >= MEGA_AIR_MIN
		var label: String = "MEGA AIR" if is_mega else "BIG AIR"
		var rate: float = 240.0 if is_mega else 160.0
		var points: int = int(roundf(_air_time * rate))
		GameEvents.stunt_recorded.emit(label, "%.1fs" % _air_time, points)
	_air_time = 0.0


func _step_drift(delta: float, grounded: bool, speed_kmh: float, drift_intensity: float) -> void:
	var active: bool = grounded and drift_intensity > DRIFT_MIN_INTENSITY and speed_kmh > DRIFT_MIN_SPEED
	if active:
		_drift_time += delta
		return
	if _drift_time >= DRIFT_MIN_TIME:
		var points: int = int(roundf(_drift_time * 140.0))
		GameEvents.stunt_recorded.emit("DRIFT", "%.1fs" % _drift_time, points)
	_drift_time = 0.0


func _step_wheelie(delta: float, front_grounded: bool, rear_grounded: bool, speed_kmh: float) -> void:
	var active: bool = rear_grounded and not front_grounded and speed_kmh > WHEELIE_MIN_SPEED
	if active:
		_wheelie_time += delta
		return
	if front_grounded and _wheelie_time >= WHEELIE_MIN_TIME:
		var points: int = int(roundf(_wheelie_time * 150.0))
		GameEvents.stunt_recorded.emit("WHEELIE", "%.1fs" % _wheelie_time, points)
	_wheelie_time = 0.0
