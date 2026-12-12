extends RigidBody3D

const BikeTransmission = preload("res://scripts/bike/bike_transmission.gd")
const BikeStunts = preload("res://scripts/bike/bike_stunts.gd")
const TerrainData = preload("res://scripts/world/terrain_data.gd")

## Raycast-suspension motocross controller with transmission, stunts, and surface traction.

const SURFACE_PROFILES: Dictionary = {
	"grass": Vector3(3.8, 0.14, 0.90),
	"rock": Vector3(6.0, 0.05, 1.04),
	"wood": Vector3(5.0, 0.03, 1.00),
	"dirt": Vector3(5.2, 0.04, 1.00),
}

@export var max_speed_kmh: float = 108.0
@export var engine_force: float = 3050.0
@export var brake_force: float = 2500.0
@export var suspension_rest: float = 0.58
@export var suspension_stiffness: float = 4200.0
@export var suspension_damping: float = 430.0
@export var steer_torque: float = 240.0
@export var upright_stiffness: float = 680.0
@export var upright_damping: float = 130.0
@export var yaw_damping: float = 32.0
@export var air_pitch_torque: float = 260.0
@export var wheelie_torque: float = 420.0

@onready var _front_ray: RayCast3D = $FrontRay
@onready var _rear_ray: RayCast3D = $RearRay
@onready var _visuals: Node3D = $VisualPivot
@onready var _dust: CPUParticles3D = get_node_or_null("DustParticles") as CPUParticles3D

var _transmission: BikeTransmission = BikeTransmission.new()
var _stunts: BikeStunts = BikeStunts.new()
var _prev_front_comp: float = 0.0
var _prev_rear_comp: float = 0.0
var _front_comp_ratio: float = 0.0
var _rear_comp_ratio: float = 0.0
var _ground_normal: Vector3 = Vector3.UP
var _current_surface: String = ""
var _torque_mult: float = 1.0
var _smooth_steer: float = 0.0
var _drift_intensity: float = 0.0
var _peak_fall_speed: float = 0.0
var _was_grounded: bool = true
var _headlight_on: bool = false
var _headlight_manual_off: bool = false
var _is_wiped_out: bool = false
var _wipeout_timer: float = 0.0
var _last_safe_transform: Transform3D
var _safe_record_timer: float = 0.0

func _ready() -> void:
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.15, 0.0)
	global_transform = TerrainData.get_spawn_transform()
	_last_safe_transform = global_transform
	body_entered.connect(_on_body_entered)
	GameEvents.weather_changed.connect(_on_weather_changed)

func _physics_process(delta: float) -> void:
	if InputController.headlight_just_pressed:
		_headlight_on = not _headlight_on
		_headlight_manual_off = not _headlight_on
		_apply_headlight_state()
	if InputController.respawn_just_pressed:
		_respawn()
		return
	if _is_wiped_out:
		_wipeout_timer -= delta
		if _wipeout_timer <= 0.0:
			_respawn()
		return

	var front_hit: bool = _apply_wheel_suspension(_front_ray, delta, true)
	var rear_hit: bool = _apply_wheel_suspension(_rear_ray, delta, false)
	var grounded: bool = front_hit or rear_hit
	_update_ground_state(front_hit, rear_hit, grounded)

	var surf: Vector3 = _update_surface_traction()
	var forward_speed: float = _apply_drive_and_steering(delta, grounded, rear_hit, surf)
	_apply_stabilization(grounded)
	_step_systems_and_emit(delta, front_hit, rear_hit, grounded, forward_speed)
	if global_transform.basis.y.dot(Vector3.UP) < 0.22:
		_trigger_wipeout("Rollover")
	_record_safe_transform(delta, grounded)

func _apply_wheel_suspension(ray: RayCast3D, delta: float, is_front: bool) -> bool:
	var hit: bool = ray.is_colliding()
	var comp: float = clampf(suspension_rest - ray.global_position.distance_to(ray.get_collision_point()), 0.0, suspension_rest) if hit else 0.0
	var ratio: float = clampf(comp / maxf(suspension_rest, 0.01), 0.0, 1.0)
	var prev_comp: float = _prev_front_comp if is_front else _prev_rear_comp
	if is_front:
		_prev_front_comp = comp
		_front_comp_ratio = ratio
	else:
		_prev_rear_comp = comp
		_rear_comp_ratio = ratio
	if not hit:
		return false

	var spring_vel: float = (comp - prev_comp) / maxf(delta, 0.001)
	var bump_excess: float = maxf(0.0, ratio - 0.72) / 0.28
	var bump_stop: float = bump_excess * bump_excess * suspension_stiffness * 0.65
	var force_mag: float = maxf(0.0, comp * suspension_stiffness + spring_vel * suspension_damping + bump_stop)
	apply_force(ray.get_collision_normal() * force_mag, ray.global_position - global_position)
	return true

func _update_ground_state(front_hit: bool, rear_hit: bool, grounded: bool) -> void:
	if front_hit and rear_hit:
		_ground_normal = (_front_ray.get_collision_normal() + _rear_ray.get_collision_normal()).normalized()
	elif front_hit:
		_ground_normal = _front_ray.get_collision_normal()
	elif rear_hit:
		_ground_normal = _rear_ray.get_collision_normal()
	else:
		_ground_normal = Vector3.UP

	if not grounded:
		_peak_fall_speed = maxf(_peak_fall_speed, -linear_velocity.y)
	elif not _was_grounded:
		if _peak_fall_speed > 2.2:
			GameEvents.landing_impact.emit(clampf(_peak_fall_speed / 12.0, 0.15, 1.0))
		_peak_fall_speed = 0.0
	_was_grounded = grounded

func _update_surface_traction() -> Vector3:
	var surface: String = TerrainData.get_surface_type(global_position.x, global_position.z)
	if surface != _current_surface:
		_current_surface = surface
		GameEvents.surface_changed.emit(surface)
	return SURFACE_PROFILES.get(surface, Vector3(5.2, 0.04, 1.00))

func _apply_drive_and_steering(delta: float, grounded: bool, rear_hit: bool, surf: Vector3) -> float:
	var forward: Vector3 = -global_transform.basis.z
	var right: Vector3 = global_transform.basis.x
	var forward_speed: float = linear_velocity.dot(forward)
	var speed_kmh: float = absf(forward_speed) * 3.6
	var slope_fwd: Vector3 = forward.slide(_ground_normal)
	slope_fwd = slope_fwd.normalized() if slope_fwd.length_squared() > 0.001 else forward

	var target_drift: float = InputController.drift if (grounded and InputController.drift > 0.1 and speed_kmh > 12.0) else 0.0
	_drift_intensity = lerpf(_drift_intensity, target_drift, clampf(delta * 8.0, 0.0, 1.0))
	_smooth_steer = lerpf(_smooth_steer, InputController.steer, clampf(delta * 6.5, 0.0, 1.0))

	if rear_hit:
		if InputController.throttle > 0.05 and speed_kmh < max_speed_kmh:
			var spd_fac: float = clampf(1.0 - (speed_kmh / max_speed_kmh) * 0.45, 0.40, 1.0)
			apply_central_force(slope_fwd * InputController.throttle * engine_force * _torque_mult * surf.z * spd_fac)
		if InputController.brake > 0.05:
			var b_force: float = brake_force if forward_speed > 1.0 else (engine_force * 0.45 if forward_speed > -6.0 else 0.0)
			apply_central_force(-slope_fwd * InputController.brake * b_force)
		if InputController.throttle > 0.15 and InputController.lean < -0.1 and forward.y < 0.46:
			apply_torque(right * (-InputController.lean) * InputController.throttle * wheelie_torque)

	if grounded:
		var lat_grip: float = surf.x * lerpf(1.0, 0.34, _drift_intensity)
		apply_central_force(-right * linear_velocity.dot(right) * mass * lat_grip)
		apply_central_force(-slope_fwd * forward_speed * mass * (surf.y + _drift_intensity * 0.22))
		var low_s: float = clampf(absf(forward_speed) / 4.0, 0.22, 1.0)
		var high_s: float = lerpf(1.0, 0.58, clampf(speed_kmh / max_speed_kmh, 0.0, 1.0))
		var yaw_mult: float = lerpf(1.0, 1.55, _drift_intensity)
		var dir_sign: float = 1.0 if forward_speed >= -0.5 else -1.0
		apply_torque(global_transform.basis.y * _smooth_steer * steer_torque * low_s * high_s * yaw_mult * dir_sign)
	else:
		apply_torque(right * InputController.lean * air_pitch_torque)
		apply_torque(global_transform.basis.y * _smooth_steer * steer_torque * 0.22)
	return forward_speed

func _apply_stabilization(grounded: bool) -> void:
	var tilt_axis: Vector3 = global_transform.basis.y.cross(Vector3.UP)
	var stiffness: float = upright_stiffness if grounded else upright_stiffness * 0.28
	apply_torque(tilt_axis * stiffness - angular_velocity * Vector3(upright_damping, yaw_damping, upright_damping))

func _step_systems_and_emit(delta: float, front_hit: bool, rear_hit: bool, grounded: bool, forward_speed: float) -> void:
	var speed_kmh: float = clampf(absf(forward_speed) * 3.6, 0.0, 125.0)
	var tx: Dictionary = _transmission.step(delta, speed_kmh, InputController.throttle, grounded)
	_torque_mult = float(tx["torque_mult"])
	if bool(tx["gear_changed"]):
		GameEvents.gear_changed.emit(int(tx["gear"]), bool(tx["is_upshift"]))

	_stunts.step(delta, front_hit, rear_hit, speed_kmh, _drift_intensity, _is_wiped_out)
	var lean_target: float = _smooth_steer * clampf(absf(forward_speed) / 14.0, 0.0, 0.38)
	var is_braking: bool = InputController.brake > 0.08 or _drift_intensity > 0.25
	var fwd: Vector3 = -global_transform.basis.z
	var heading_rad: float = atan2(-fwd.x, -fwd.z)

	GameEvents.telemetry_updated.emit(speed_kmh, float(tx["rpm"]), int(tx["gear"]), not grounded)
	GameEvents.bike_dynamics_updated.emit(_front_comp_ratio, _rear_comp_ratio, _smooth_steer, lean_target, _drift_intensity, is_braking, global_position, heading_rad)
	if _visuals.has_method("update_bike_pose"):
		_visuals.call("update_bike_pose", delta, forward_speed, _smooth_steer, lean_target, _front_comp_ratio, _rear_comp_ratio, InputController.throttle, is_braking, _drift_intensity)
	elif _visuals.has_method("update_visuals"):
		_visuals.call("update_visuals", delta, forward_speed, _smooth_steer, lean_target)
	if _dust:
		_dust.emitting = rear_hit and (absf(forward_speed) > 2.5 or _drift_intensity > 0.2)

func _on_weather_changed(_preset_name: String, is_dark: bool, is_rain: bool) -> void:
	if (is_dark or is_rain) and not _headlight_manual_off and not _headlight_on:
		_headlight_on = true
		_apply_headlight_state()

func _apply_headlight_state() -> void:
	if _visuals.has_method("set_headlight"):
		_visuals.call("set_headlight", _headlight_on)
	GameEvents.headlight_toggled.emit(_headlight_on)

func _on_body_entered(body: Node) -> void:
	if not _is_wiped_out and body.is_in_group("hazard") and linear_velocity.length() > 7.5:
		_trigger_wipeout("Obstacle Impact")

func _trigger_wipeout(reason: String) -> void:
	if _is_wiped_out:
		return
	_is_wiped_out = true
	_wipeout_timer = 2.0
	_stunts.reset()
	if _dust:
		_dust.emitting = false
	GameEvents.wiped_out.emit(reason)

func _record_safe_transform(delta: float, grounded: bool) -> void:
	if not grounded or global_transform.basis.y.dot(Vector3.UP) < 0.85:
		return
	_safe_record_timer += delta
	if _safe_record_timer >= 0.75:
		_safe_record_timer = 0.0
		_last_safe_transform = global_transform

func _respawn() -> void:
	_is_wiped_out = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_peak_fall_speed = 0.0
	_drift_intensity = 0.0
	_smooth_steer = 0.0
	_transmission.reset()
	_stunts.reset()
	var fwd: Vector3 = -_last_safe_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	var origin: Vector3 = _last_safe_transform.origin
	origin.y = maxf(origin.y + 0.4, TerrainData.get_height(origin.x, origin.z) + 0.75)
	global_transform = Transform3D(Basis(right, Vector3.UP, -fwd), origin)
	_visuals.rotation.z = 0.0
	GameEvents.respawned.emit()
