extends RigidBody3D

## Raycast-suspension arcade dirt bike controller with 5-gear RPM simulation and wipeouts.

@export var max_speed_kmh: float = 100.0
@export var engine_force: float = 2800.0
@export var brake_force: float = 2400.0
@export var suspension_rest: float = 0.58
@export var suspension_stiffness: float = 4200.0
@export var suspension_damping: float = 420.0
@export var steer_torque: float = 235.0
@export var upright_stiffness: float = 680.0
@export var upright_damping: float = 130.0
@export var yaw_damping: float = 32.0
@export var air_pitch_torque: float = 260.0

@onready var _front_ray: RayCast3D = $FrontRay
@onready var _rear_ray: RayCast3D = $RearRay
@onready var _visuals: Node3D = $VisualPivot
@onready var _dust: CPUParticles3D = $DustParticles

var _prev_front_comp: float = 0.0
var _prev_rear_comp: float = 0.0
var _is_wiped_out: bool = false
var _wipeout_timer: float = 0.0
var _last_safe_transform: Transform3D
var _safe_record_timer: float = 0.0
var _gear: int = 1
var _rpm: float = 1800.0
var _smooth_steer: float = 0.0


func _ready() -> void:
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.15, 0.0)
	_last_safe_transform = global_transform
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if InputController.respawn_just_pressed:
		_respawn()
		return

	if _is_wiped_out:
		_step_wipeout(delta)
		return

	var front_hit := _apply_wheel_suspension(_front_ray, delta, true)
	var rear_hit := _apply_wheel_suspension(_rear_ray, delta, false)
	var grounded := front_hit or rear_hit

	_apply_drive_and_steering(delta, grounded, rear_hit)
	_apply_stabilization(delta, grounded)
	_update_transmission_and_telemetry(delta, grounded)
	_check_wipeout_angle()
	_record_safe_transform(delta, grounded)


func _apply_wheel_suspension(ray: RayCast3D, delta: float, is_front: bool) -> bool:
	if not ray.is_colliding():
		if is_front:
			_prev_front_comp = 0.0
		else:
			_prev_rear_comp = 0.0
		return false

	var hit_point := ray.get_collision_point()
	var dist := ray.global_position.distance_to(hit_point)
	var compression := clampf(suspension_rest - dist, 0.0, suspension_rest)
	var prev_comp := _prev_front_comp if is_front else _prev_rear_comp
	var spring_vel := (compression - prev_comp) / maxf(delta, 0.001)

	if is_front:
		_prev_front_comp = compression
	else:
		_prev_rear_comp = compression

	var force_mag := maxf(0.0, compression * suspension_stiffness + spring_vel * suspension_damping)
	var hit_normal := ray.get_collision_normal()
	var offset := ray.global_position - global_position
	apply_force(hit_normal * force_mag, offset)
	return true


func _apply_drive_and_steering(delta: float, grounded: bool, rear_grounded: bool) -> void:
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var forward_speed := linear_velocity.dot(forward)
	var speed_kmh := absf(forward_speed) * 3.6

	if rear_grounded:
		if InputController.throttle > 0.05 and speed_kmh < max_speed_kmh:
			var speed_factor := clampf(1.0 - (speed_kmh / max_speed_kmh) * 0.55, 0.35, 1.0)
			apply_central_force(forward * InputController.throttle * engine_force * speed_factor)
		if InputController.brake > 0.05:
			if forward_speed > 1.0:
				apply_central_force(-forward * InputController.brake * brake_force)
			elif forward_speed > -6.0:
				apply_central_force(-forward * InputController.brake * engine_force * 0.45)

	_smooth_steer = lerpf(_smooth_steer, InputController.steer, clampf(delta * 6.5, 0.0, 1.0))

	if grounded:
		var lateral_vel := linear_velocity.dot(right)
		apply_central_force(-right * lateral_vel * mass * 5.0)

		var low_speed_scale := clampf(absf(forward_speed) / 4.0, 0.22, 1.0)
		var high_speed_scale := lerpf(1.0, 0.56, clampf(speed_kmh / max_speed_kmh, 0.0, 1.0))
		var dir_sign := 1.0 if forward_speed >= -0.5 else -1.0
		apply_torque(global_transform.basis.y * _smooth_steer * steer_torque * low_speed_scale * high_speed_scale * dir_sign)
	else:
		apply_torque(right * InputController.lean * air_pitch_torque)
		apply_torque(global_transform.basis.y * _smooth_steer * steer_torque * 0.22)

	var lean_target := _smooth_steer * clampf(absf(forward_speed) / 14.0, 0.0, 0.38)
	_visuals.update_visuals(delta, forward_speed, _smooth_steer, lean_target)
	_dust.emitting = rear_grounded and absf(forward_speed) > 2.5


func _apply_stabilization(_delta: float, grounded: bool) -> void:
	var up := global_transform.basis.y
	var target_up := Vector3.UP
	var tilt_axis := up.cross(target_up)
	var stiffness := upright_stiffness if grounded else upright_stiffness * 0.28
	apply_torque(tilt_axis * stiffness - angular_velocity * Vector3(upright_damping, yaw_damping, upright_damping))


func _update_transmission_and_telemetry(_delta: float, grounded: bool) -> void:
	var forward_speed := absf(linear_velocity.dot(-global_transform.basis.z))
	var speed_kmh := clampf(forward_speed * 3.6, 0.0, 120.0)

	var thresholds: Array[float] = [0.0, 18.0, 36.0, 56.0, 76.0]
	var next_gear := 1
	for i in range(thresholds.size()):
		if speed_kmh >= thresholds[i]:
			next_gear = i + 1
	_gear = next_gear

	var gear_min: float = thresholds[_gear - 1]
	var gear_max: float = 100.0 if _gear == 5 else thresholds[_gear]
	var ratio := clampf((speed_kmh - gear_min) / maxf(gear_max - gear_min, 1.0), 0.0, 1.0)
	var target_rpm := lerpf(2400.0, 8600.0, ratio)
	if InputController.throttle > 0.1 and not grounded:
		target_rpm = maxf(target_rpm, 7400.0)
	elif speed_kmh < 2.0 and InputController.throttle < 0.1:
		target_rpm = 1800.0

	_rpm = lerpf(_rpm, target_rpm, 0.18)
	GameEvents.telemetry_updated.emit(speed_kmh, _rpm, _gear, not grounded)


func _check_wipeout_angle() -> void:
	var up_dot := global_transform.basis.y.dot(Vector3.UP)
	if up_dot < 0.22:
		_trigger_wipeout("Rollover")


func _on_body_entered(body: Node) -> void:
	if _is_wiped_out:
		return
	if body.is_in_group("hazard") and linear_velocity.length() > 7.5:
		_trigger_wipeout("Obstacle Impact")


func _trigger_wipeout(reason: String) -> void:
	if _is_wiped_out:
		return
	_is_wiped_out = true
	_wipeout_timer = 2.0
	_dust.emitting = false
	GameEvents.wiped_out.emit(reason)


func _step_wipeout(delta: float) -> void:
	_wipeout_timer -= delta
	if _wipeout_timer <= 0.0:
		_respawn()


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
	var safe := _last_safe_transform
	safe.origin.y += 0.65
	global_transform = safe
	_visuals.rotation.z = 0.0
	GameEvents.respawned.emit()
