extends Camera3D

const TerrainData = preload("res://scripts/world/terrain_data.gd")

## Multi-preset chase camera with corner banking, landing dip/shake, and terrain safety clamp.

const PRESETS: Array[Dictionary] = [
	{"name": "Chase", "distance": 5.6, "height": 2.4, "base_fov": 68.0, "max_fov": 84.0},
	{"name": "Close", "distance": 3.9, "height": 1.75, "base_fov": 74.0, "max_fov": 90.0},
	{"name": "Scenic", "distance": 8.2, "height": 3.6, "base_fov": 64.0, "max_fov": 76.0},
]

const MAX_BANK_DEG: float = 2.8
const TERRAIN_CLEARANCE: float = 1.0
const PRESET_LERP_SPEED: float = 6.5
const DIP_STIFFNESS: float = 48.0
const DIP_DAMPING: float = 10.5

@export var target_path: NodePath
@export var look_ahead_height: float = 0.95
@export var position_lerp_speed: float = 8.5

var _target: RigidBody3D
var _preset_idx: int = 0
var _cur_distance: float = 5.6
var _cur_height: float = 2.4
var _cur_base_fov: float = 68.0
var _cur_max_fov: float = 84.0

var _steer: float = 0.0
var _drift: float = 0.0
var _roll_rad: float = 0.0
var _dip_offset: float = 0.0
var _dip_vel: float = 0.0
var _shake_amp: float = 0.0
var _shake_phase: float = 0.0


func _ready() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as RigidBody3D
	_apply_preset_immediate(0)
	if GameEvents.has_signal("bike_dynamics_updated"):
		GameEvents.bike_dynamics_updated.connect(_on_bike_dynamics_updated)
	if GameEvents.has_signal("landing_impact"):
		GameEvents.landing_impact.connect(_on_landing_impact)
	call_deferred("_emit_camera_mode")


func _process(_delta: float) -> void:
	if InputController.camera_just_pressed:
		_preset_idx = (_preset_idx + 1) % PRESETS.size()
		_emit_camera_mode()


func _physics_process(delta: float) -> void:
	if _target == null:
		return
	_update_preset_lerp(delta)
	_update_impact_motion(delta)

	var flat_fwd: Vector3 = _get_flat_forward()
	var drift_pull: float = clampf(_drift, 0.0, 1.0) * 0.45
	var desired_pos: Vector3 = (
		_target.global_position
		- flat_fwd * (_cur_distance + drift_pull)
		+ Vector3.UP * (_cur_height + _dip_offset)
	)
	var next_pos: Vector3 = global_position.lerp(desired_pos, clampf(delta * position_lerp_speed, 0.0, 1.0))
	next_pos += _compute_shake_offset()
	next_pos.y = maxf(next_pos.y, TerrainData.get_height(next_pos.x, next_pos.z) + TERRAIN_CLEARANCE)
	global_position = next_pos

	var look_target: Vector3 = _target.global_position + Vector3.UP * look_ahead_height + flat_fwd * 1.6
	look_at(look_target, Vector3.UP)

	var bank_scale: float = 1.0 + clampf(_drift, 0.0, 1.0) * 0.2
	var target_roll: float = deg_to_rad(clampf(_steer, -1.0, 1.0) * MAX_BANK_DEG * bank_scale)
	_roll_rad = lerpf(_roll_rad, target_roll, clampf(delta * 6.0, 0.0, 1.0))
	rotate_object_local(Vector3.BACK, _roll_rad)

	var speed_kmh: float = _target.linear_velocity.length() * 3.6
	var target_fov: float = lerpf(_cur_base_fov, _cur_max_fov, clampf(speed_kmh / 100.0, 0.0, 1.0))
	fov = lerpf(fov, target_fov, clampf(delta * 5.0, 0.0, 1.0))


func _apply_preset_immediate(idx: int) -> void:
	var p: Dictionary = PRESETS[idx]
	_cur_distance = float(p["distance"])
	_cur_height = float(p["height"])
	_cur_base_fov = float(p["base_fov"])
	_cur_max_fov = float(p["max_fov"])
	fov = _cur_base_fov


func _emit_camera_mode() -> void:
	GameEvents.camera_mode_changed.emit(String(PRESETS[_preset_idx]["name"]))


func _update_preset_lerp(delta: float) -> void:
	var p: Dictionary = PRESETS[_preset_idx]
	var t: float = clampf(delta * PRESET_LERP_SPEED, 0.0, 1.0)
	_cur_distance = lerpf(_cur_distance, float(p["distance"]), t)
	_cur_height = lerpf(_cur_height, float(p["height"]), t)
	_cur_base_fov = lerpf(_cur_base_fov, float(p["base_fov"]), t)
	_cur_max_fov = lerpf(_cur_max_fov, float(p["max_fov"]), t)


func _update_impact_motion(delta: float) -> void:
	var accel: float = -DIP_STIFFNESS * _dip_offset - DIP_DAMPING * _dip_vel
	_dip_vel += accel * delta
	_dip_offset = clampf(_dip_offset + _dip_vel * delta, -0.55, 0.25)
	_shake_amp = maxf(0.0, lerpf(_shake_amp, 0.0, clampf(delta * 9.0, 0.0, 1.0)))
	_shake_phase += delta * 42.0


func _compute_shake_offset() -> Vector3:
	if _shake_amp < 0.002:
		return Vector3.ZERO
	return Vector3(
		sin(_shake_phase * 1.13) * _shake_amp,
		cos(_shake_phase * 1.71) * _shake_amp * 0.75,
		0.0
	)


func _get_flat_forward() -> Vector3:
	var fwd: Vector3 = -_target.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return Vector3.FORWARD
	return fwd.normalized()


func _on_bike_dynamics_updated(
	_front_comp: float, _rear_comp: float, steer: float, _lean: float,
	drift: float, _braking: bool, _world_pos: Vector3, _heading_rad: float
) -> void:
	_steer = steer
	_drift = drift


func _on_landing_impact(intensity: float) -> void:
	var clamped: float = clampf(intensity, 0.1, 1.5)
	_dip_vel -= clamped * 3.8
	_shake_amp = clampf(_shake_amp + clamped * 0.14, 0.0, 0.24)
