class_name RiderVisuals
extends Node3D

## Builds and animates the stylized low-poly motocross rider.

const TORSO_BASE_PITCH: float = -0.34
const TORSO_BASE_POS: Vector3 = Vector3(0.0, 0.06, 0.0)
const BODY_BASE_Y: float = 0.0

var _body_pivot: Node3D
var _torso_pivot: Node3D
var _head_pivot: Node3D
var _left_arm_pivot: Node3D
var _right_arm_pivot: Node3D


func _ready() -> void:
	var jersey := _mat(Color(0.859, 0.161, 0.141), 0.78)
	var pants := _mat(Color(0.12, 0.16, 0.26), 0.85)
	var boot := _mat(Color(0.09, 0.09, 0.11), 0.62)
	var buckle := _mat(Color(0.72, 0.75, 0.78), 0.35, 0.6)
	var helmet := _mat(Color(0.95, 0.96, 0.98), 0.32)
	var dark := _mat(Color(0.10, 0.11, 0.13), 0.45)
	var skin := _mat(Color(0.87, 0.69, 0.56), 0.75)
	var white := _mat(Color(0.97, 0.97, 0.98), 0.55)

	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	add_child(_body_pivot)

	_build_legs(pants, boot, buckle)
	_build_torso_and_number(jersey, white)
	_build_helmet(helmet, dark)
	_build_arms(jersey, skin, dark)


func update_rider(
	delta: float,
	steer: float,
	lean: float,
	throttle: float,
	braking: bool,
	drift: float,
	rear_comp: float
) -> void:
	var t := clampf(delta * 10.0, 0.0, 1.0)
	var brake_pitch := -0.18 if braking else 0.0
	var throttle_pitch := clampf(throttle, 0.0, 1.0) * 0.13
	var target_pitch := TORSO_BASE_PITCH + brake_pitch + throttle_pitch
	var turn_lean := clampf(steer * 0.22 + drift * 0.18 + lean * 0.25, -0.45, 0.45)
	var brake_shift_z := -0.045 if braking else clampf(throttle, 0.0, 1.0) * 0.03

	if _body_pivot:
		var bob_y := BODY_BASE_Y + clampf(rear_comp, 0.0, 0.45) * 0.14
		_body_pivot.position.y = lerpf(_body_pivot.position.y, bob_y, clampf(delta * 14.0, 0.0, 1.0))

	if _torso_pivot:
		_torso_pivot.rotation.x = lerpf(_torso_pivot.rotation.x, target_pitch, t)
		_torso_pivot.rotation.z = lerpf(_torso_pivot.rotation.z, turn_lean, t)
		_torso_pivot.position.z = lerpf(_torso_pivot.position.z, TORSO_BASE_POS.z + brake_shift_z, t)
		_torso_pivot.position.x = lerpf(_torso_pivot.position.x, -turn_lean * 0.12, t)

	if _head_pivot:
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, clampf(steer, -1.0, 1.0) * 0.35, t)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -target_pitch * 0.55, t)

	var arm_steer := clampf(steer, -1.0, 1.0) * 0.16
	if _left_arm_pivot:
		_left_arm_pivot.rotation.x = lerpf(_left_arm_pivot.rotation.x, 0.92 + arm_steer, t)
	if _right_arm_pivot:
		_right_arm_pivot.rotation.x = lerpf(_right_arm_pivot.rotation.x, 0.92 - arm_steer, t)


func _build_torso_and_number(jersey: StandardMaterial3D, white: StandardMaterial3D) -> void:
	_torso_pivot = Node3D.new()
	_torso_pivot.name = "TorsoPivot"
	_torso_pivot.position = TORSO_BASE_POS
	_torso_pivot.rotation.x = TORSO_BASE_PITCH
	_body_pivot.add_child(_torso_pivot)

	_add_box("Waist", Vector3(0.28, 0.16, 0.18), Vector3(0.0, 0.08, 0.0), jersey, Vector3.ZERO, _torso_pivot)
	_add_box("Chest", Vector3(0.34, 0.30, 0.20), Vector3(0.0, 0.28, -0.01), jersey, Vector3.ZERO, _torso_pivot)
	_add_box("Shoulders", Vector3(0.42, 0.11, 0.18), Vector3(0.0, 0.40, -0.01), jersey, Vector3.ZERO, _torso_pivot)

	var num_x: Array[float] = [-0.072, 0.0, 0.072]
	for i in range(num_x.size()):
		var x_pos := num_x[i]
		_add_box("BackNumStem_%d" % i, Vector3(0.026, 0.155, 0.012), Vector3(x_pos, 0.28, 0.095), white, Vector3.ZERO, _torso_pivot)
		_add_box("BackNumSerif_%d" % i, Vector3(0.032, 0.022, 0.012), Vector3(x_pos - 0.012, 0.342, 0.095), white, Vector3(0.0, 0.0, 0.45), _torso_pivot)


func _build_helmet(helmet: StandardMaterial3D, dark: StandardMaterial3D) -> void:
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.49, -0.02)
	_torso_pivot.add_child(_head_pivot)

	_add_box("Neck", Vector3(0.11, 0.09, 0.11), Vector3(0.0, 0.02, 0.0), dark, Vector3.ZERO, _head_pivot)
	_add_sphere("HelmetShell", 0.145, Vector3(0.0, 0.16, 0.0), helmet, _head_pivot)
	_add_box("ChinBar", Vector3(0.18, 0.10, 0.15), Vector3(0.0, 0.09, -0.10), helmet, Vector3(-0.18, 0.0, 0.0), _head_pivot)
	_add_box("PeakVisor", Vector3(0.20, 0.024, 0.16), Vector3(0.0, 0.27, -0.13), helmet, Vector3(0.18, 0.0, 0.0), _head_pivot)
	_add_box("Goggles", Vector3(0.21, 0.075, 0.05), Vector3(0.0, 0.17, -0.145), dark, Vector3.ZERO, _head_pivot)
	_add_box("GoggleStrapBack", Vector3(0.295, 0.048, 0.26), Vector3(0.0, 0.17, 0.01), dark, Vector3.ZERO, _head_pivot)


func _build_arms(jersey: StandardMaterial3D, skin: StandardMaterial3D, glove: StandardMaterial3D) -> void:
	var sides: Array[float] = [-1.0, 1.0]
	for s in sides:
		var side_name := "Left" if s < 0.0 else "Right"
		var pivot := Node3D.new()
		pivot.name = "%sArmPivot" % side_name
		pivot.position = Vector3(s * 0.22, 0.39, -0.02)
		pivot.rotation = Vector3(0.92, 0.0, s * 0.16)
		_torso_pivot.add_child(pivot)

		_add_box("%sSleeve" % side_name, Vector3(0.105, 0.18, 0.105), Vector3(0.0, -0.09, 0.0), jersey, Vector3.ZERO, pivot)
		_add_box("%sForearm" % side_name, Vector3(0.082, 0.24, 0.082), Vector3(s * 0.02, -0.27, -0.04), skin, Vector3(0.32, 0.0, -s * 0.12), pivot)
		_add_box("%sGlove" % side_name, Vector3(0.09, 0.095, 0.095), Vector3(s * 0.045, -0.40, -0.09), glove, Vector3(0.32, 0.0, 0.0), pivot)

		if s < 0.0:
			_left_arm_pivot = pivot
		else:
			_right_arm_pivot = pivot


func _build_legs(pants: StandardMaterial3D, boot: StandardMaterial3D, buckle: StandardMaterial3D) -> void:
	_add_box("Pelvis", Vector3(0.30, 0.13, 0.22), Vector3(0.0, -0.01, 0.0), pants, Vector3.ZERO, _body_pivot)
	var sides: Array[float] = [-1.0, 1.0]
	for s in sides:
		var side_name := "Left" if s < 0.0 else "Right"
		_add_box("%sThigh" % side_name, Vector3(0.125, 0.30, 0.14), Vector3(s * 0.15, -0.11, -0.10), pants, Vector3(0.88, 0.0, s * 0.10), _body_pivot)
		_add_box("%sShin" % side_name, Vector3(0.11, 0.28, 0.12), Vector3(s * 0.18, -0.32, -0.17), pants, Vector3(-0.34, 0.0, 0.0), _body_pivot)
		_add_box("%sBoot" % side_name, Vector3(0.125, 0.17, 0.145), Vector3(s * 0.18, -0.45, -0.14), boot, Vector3(-0.12, 0.0, 0.0), _body_pivot)
		_add_box("%sFoot" % side_name, Vector3(0.12, 0.08, 0.21), Vector3(s * 0.18, -0.52, -0.20), boot, Vector3.ZERO, _body_pivot)
		_add_box("%sBuckle" % side_name, Vector3(0.132, 0.03, 0.05), Vector3(s * 0.18, -0.44, -0.16), buckle, Vector3.ZERO, _body_pivot)


func _add_box(
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: StandardMaterial3D,
	rot: Vector3,
	parent_node: Node3D
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent_node.add_child(mi)
	return mi


func _add_sphere(node_name: String, radius: float, pos: Vector3, mat: StandardMaterial3D, parent_node: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 12
	sphere.rings = 8
	mi.mesh = sphere
	mi.material_override = mat
	mi.position = pos
	parent_node.add_child(mi)
	return mi


func _mat(color: Color, roughness_val: float = 0.72, metallic_val: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness_val
	m.metallic = metallic_val
	return m
