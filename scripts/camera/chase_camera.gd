extends Camera3D

## Smooth-lagging third-person chase camera with speed-based FOV scaling.

@export var target_path: NodePath
@export var follow_distance: float = 5.4
@export var follow_height: float = 2.35
@export var look_ahead_height: float = 0.95
@export var position_lerp_speed: float = 8.5
@export var base_fov: float = 68.0
@export var max_fov: float = 82.0

var _target: RigidBody3D


func _ready() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as RigidBody3D
	fov = base_fov


func _physics_process(delta: float) -> void:
	if _target == null:
		return

	var flat_forward := -_target.global_transform.basis.z
	flat_forward.y = 0.0
	if flat_forward.length_squared() < 0.001:
		flat_forward = Vector3.FORWARD
	else:
		flat_forward = flat_forward.normalized()

	var desired_pos := _target.global_position - flat_forward * follow_distance + Vector3.UP * follow_height
	global_position = global_position.lerp(desired_pos, clampf(delta * position_lerp_speed, 0.0, 1.0))

	var look_target := _target.global_position + Vector3.UP * look_ahead_height + flat_forward * 1.5
	look_at(look_target, Vector3.UP)

	var speed_kmh := _target.linear_velocity.length() * 3.6
	var target_fov := lerpf(base_fov, max_fov, clampf(speed_kmh / 100.0, 0.0, 1.0))
	fov = lerpf(fov, target_fov, clampf(delta * 5.0, 0.0, 1.0))
