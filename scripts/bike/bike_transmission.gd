class_name BikeTransmission
extends RefCounted

## 5-gear motocross transmission with powerband torque curve and airborne revving.

const THRESHOLDS: Array[float] = [0.0, 18.0, 38.0, 58.0, 80.0]
const MAX_SPEED_KMH: float = 108.0
const IDLE_RPM: float = 1850.0
const MIN_GEAR_RPM: float = 2900.0
const MAX_RPM: float = 9200.0
const DOWNSHIFT_HYSTERESIS: float = 2.6

var gear: int = 1
var rpm: float = IDLE_RPM
var _shift_dip_timer: float = 0.0


func reset() -> void:
	gear = 1
	rpm = IDLE_RPM
	_shift_dip_timer = 0.0


func step(delta: float, speed_kmh: float, throttle: float, grounded: bool) -> Dictionary:
	var spd: float = clampf(speed_kmh, 0.0, MAX_SPEED_KMH)
	var next_gear: int = _resolve_gear(spd)
	var gear_changed: bool = next_gear != gear
	var is_upshift: bool = next_gear > gear

	if gear_changed:
		gear = next_gear
		if is_upshift:
			_shift_dip_timer = 0.14
			rpm = maxf(MIN_GEAR_RPM, rpm - 1650.0)

	var target_rpm: float = _compute_target_rpm(delta, spd, throttle, grounded)
	var rate: float = 14.0 if target_rpm > rpm else 7.5
	rpm = lerpf(rpm, target_rpm, clampf(delta * rate, 0.0, 1.0))

	return {
		"gear": gear,
		"rpm": rpm,
		"torque_mult": _compute_torque_mult(),
		"gear_changed": gear_changed,
		"is_upshift": is_upshift,
	}


func _resolve_gear(speed_kmh: float) -> int:
	var resolved: int = 1
	for i: int in range(THRESHOLDS.size()):
		var threshold: float = THRESHOLDS[i]
		if i + 1 <= gear:
			threshold = maxf(0.0, threshold - DOWNSHIFT_HYSTERESIS)
		if speed_kmh >= threshold:
			resolved = i + 1
	return resolved


func _compute_target_rpm(delta: float, speed_kmh: float, throttle: float, grounded: bool) -> float:
	var gear_min: float = THRESHOLDS[gear - 1]
	var gear_max: float = MAX_SPEED_KMH if gear == THRESHOLDS.size() else THRESHOLDS[gear]
	var ratio: float = clampf((speed_kmh - gear_min) / maxf(gear_max - gear_min, 1.0), 0.0, 1.0)
	var wheel_rpm: float = lerpf(MIN_GEAR_RPM, MAX_RPM, ratio)
	var target: float = wheel_rpm

	if not grounded:
		target = lerpf(IDLE_RPM + 450.0, MAX_RPM - 250.0, throttle) if throttle > 0.05 else maxf(IDLE_RPM, wheel_rpm * 0.72)
	elif speed_kmh < 2.2 and throttle <= 0.08:
		target = IDLE_RPM
	elif speed_kmh < 8.5 and throttle > 0.2:
		target = maxf(wheel_rpm, lerpf(3600.0, 6200.0, throttle))

	if _shift_dip_timer > 0.0:
		_shift_dip_timer = maxf(0.0, _shift_dip_timer - delta)
		target = maxf(MIN_GEAR_RPM, target - 650.0 * (_shift_dip_timer / 0.14))
	return target


func _compute_torque_mult() -> float:
	var rpm_norm: float = clampf((rpm - IDLE_RPM) / (MAX_RPM - IDLE_RPM), 0.0, 1.0)
	var peak_dist: float = (rpm_norm - 0.68) / 0.42
	var powerband: float = exp(-peak_dist * peak_dist)
	var leverage: float = lerpf(1.16, 0.84, float(gear - 1) / float(THRESHOLDS.size() - 1))
	return clampf((0.76 + 0.34 * powerband) * leverage, 0.68, 1.28)
