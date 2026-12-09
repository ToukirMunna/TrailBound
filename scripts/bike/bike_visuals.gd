extends Node3D

## Builds and animates the Tier 1 stylized low-poly dirt bike and rider placeholder.

var _front_wheel_pivot: Node3D
var _front_wheel: MeshInstance3D
var _rear_wheel: MeshInstance3D
var _handlebar_pivot: Node3D
var _rider_pivot: Node3D
var _wheel_spin: float = 0.0


func _ready() -> void:
	_build_bike_meshes()
	_build_rider_meshes()


func update_visuals(delta: float, speed_mps: float, steer_input: float, lean_angle: float) -> void:
	rotation.z = lerpf(rotation.z, lean_angle, clampf(delta * 10.0, 0.0, 1.0))

	if _front_wheel_pivot:
		_front_wheel_pivot.rotation.y = lerpf(_front_wheel_pivot.rotation.y, steer_input * 0.42, clampf(delta * 12.0, 0.0, 1.0))
	if _handlebar_pivot:
		_handlebar_pivot.rotation.y = lerpf(_handlebar_pivot.rotation.y, steer_input * 0.42, clampf(delta * 12.0, 0.0, 1.0))

	_wheel_spin -= (speed_mps / 0.34) * delta
	if _front_wheel:
		_front_wheel.rotation.x = _wheel_spin
	if _rear_wheel:
		_rear_wheel.rotation.x = _wheel_spin


func _build_bike_meshes() -> void:
	var yellow := _mat(Color(0.95, 0.72, 0.14))
	var dark_metal := _mat(Color(0.18, 0.2, 0.23))
	var silver := _mat(Color(0.76, 0.79, 0.82))
	var tire := _mat(Color(0.1, 0.1, 0.12))

	_add_box("Chassis", Vector3(0.24, 0.28, 1.15), Vector3(0, 0.56, 0.0), dark_metal)
	_add_box("Seat", Vector3(0.22, 0.12, 0.68), Vector3(0, 0.74, 0.18), dark_metal)
	_add_box("Tank", Vector3(0.26, 0.18, 0.42), Vector3(0, 0.76, -0.22), yellow)
	_add_box("RearFender", Vector3(0.18, 0.06, 0.45), Vector3(0, 0.74, 0.68), yellow, Vector3(0.25, 0, 0))
	_add_box("Exhaust", Vector3(0.08, 0.09, 0.62), Vector3(0.14, 0.62, 0.42), silver)

	_rear_wheel = _add_wheel("RearWheel", Vector3(0, 0.34, 0.68), tire, silver)

	_front_wheel_pivot = Node3D.new()
	_front_wheel_pivot.position = Vector3(0, 0.34, -0.68)
	add_child(_front_wheel_pivot)
	_front_wheel = _add_wheel("FrontWheel", Vector3.ZERO, tire, silver, _front_wheel_pivot)

	_handlebar_pivot = Node3D.new()
	_handlebar_pivot.position = Vector3(0, 0.92, -0.42)
	add_child(_handlebar_pivot)
	_add_box("Fork", Vector3(0.16, 0.55, 0.08), Vector3(0, -0.24, -0.1), silver, Vector3(0.32, 0, 0), _handlebar_pivot)
	_add_box("Bars", Vector3(0.68, 0.05, 0.06), Vector3(0, 0.05, 0.0), dark_metal, Vector3.ZERO, _handlebar_pivot)
	_add_box("FrontFender", Vector3(0.16, 0.05, 0.38), Vector3(0, -0.18, -0.22), yellow, Vector3(-0.15, 0, 0), _handlebar_pivot)


func _build_rider_meshes() -> void:
	var red_jersey := _mat(Color(0.86, 0.16, 0.14))
	var jeans := _mat(Color(0.16, 0.2, 0.3))
	var helmet := _mat(Color(0.95, 0.96, 0.98))
	var visor := _mat(Color(0.12, 0.14, 0.16))

	_rider_pivot = Node3D.new()
	_rider_pivot.position = Vector3(0, 0.82, 0.16)
	add_child(_rider_pivot)

	_add_box("Torso", Vector3(0.34, 0.46, 0.22), Vector3(0, 0.28, -0.05), red_jersey, Vector3(0.32, 0, 0), _rider_pivot)
	_add_box("LeftLeg", Vector3(0.12, 0.44, 0.14), Vector3(-0.16, -0.08, -0.06), jeans, Vector3(-0.35, 0, 0.1), _rider_pivot)
	_add_box("RightLeg", Vector3(0.12, 0.44, 0.14), Vector3(0.16, -0.08, -0.06), jeans, Vector3(-0.35, 0, -0.1), _rider_pivot)
	_add_box("LeftArm", Vector3(0.1, 0.42, 0.1), Vector3(-0.22, 0.34, -0.26), red_jersey, Vector3(1.05, 0, -0.15), _rider_pivot)
	_add_box("RightArm", Vector3(0.1, 0.42, 0.1), Vector3(0.22, 0.34, -0.26), red_jersey, Vector3(1.05, 0, 0.15), _rider_pivot)
	_add_box("Helmet", Vector3(0.26, 0.26, 0.3), Vector3(0, 0.62, -0.16), helmet, Vector3(0.12, 0, 0), _rider_pivot)
	_add_box("Goggles", Vector3(0.24, 0.08, 0.06), Vector3(0, 0.61, -0.31), visor, Vector3.ZERO, _rider_pivot)


func _add_box(
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: StandardMaterial3D,
	rot: Vector3 = Vector3.ZERO,
	parent_node: Node3D = self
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


func _add_wheel(
	node_name: String,
	pos: Vector3,
	tire_mat: StandardMaterial3D,
	rim_mat: StandardMaterial3D,
	parent_node: Node3D = self
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.34
	cyl.height = 0.14
	cyl.radial_segments = 14
	mi.mesh = cyl
	mi.material_override = tire_mat
	mi.position = pos
	mi.rotation_degrees = Vector3(0, 0, 90)
	parent_node.add_child(mi)

	var rim := MeshInstance3D.new()
	var rim_cyl := CylinderMesh.new()
	rim_cyl.top_radius = 0.21
	rim_cyl.bottom_radius = 0.21
	rim_cyl.height = 0.15
	rim_cyl.radial_segments = 10
	rim.mesh = rim_cyl
	rim.material_override = rim_mat
	mi.add_child(rim)
	return mi


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.72
	return m
