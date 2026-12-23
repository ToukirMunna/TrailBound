extends Node3D

const RiderVisuals = preload("res://scripts/bike/rider_visuals.gd")

## Builds and animates the stylized low-poly dirt bike, suspension, lights, and rider.

const WHEEL_RADIUS: float = 0.34
const FORK_RAKE: float = 0.44
const FRONT_SLIDER_REST_Y: float = -0.59

var _steer_pivot: Node3D
var _front_slider_pivot: Node3D
var _front_wheel_spin: Node3D
var _swingarm_pivot: Node3D
var _rear_wheel_spin: Node3D
var _rider: RiderVisuals
var _headlight_spot: SpotLight3D
var _headlight_halo: MeshInstance3D
var _headlight_lens_mat: StandardMaterial3D
var _brake_light_mat: StandardMaterial3D
var _wheel_spin: float = 0.0


func _ready() -> void:
	var m := _create_materials()
	_build_frame_and_engine(m)
	_build_bodywork_and_exhaust(m)
	_build_front_assembly(m)
	_build_rear_assembly(m)
	_build_lights(m)
	_rider = RiderVisuals.new()
	_rider.name = "RiderVisuals"
	_rider.position = Vector3(0.0, 0.80, 0.16)
	add_child(_rider)
	set_headlight(false)


func update_visuals(delta: float, speed_mps: float, steer_input: float, lean_angle: float) -> void:
	update_bike_pose(delta, speed_mps, steer_input, lean_angle, 0.0, 0.0, 0.0, false, 0.0)


func update_bike_pose(delta: float, speed_mps: float, steer: float, lean: float, front_comp: float, rear_comp: float, throttle: float, braking: bool, drift: float) -> void:
	var t_lean := clampf(delta * 10.0, 0.0, 1.0)
	var t_fast := clampf(delta * 14.0, 0.0, 1.0)
	rotation.z = lerpf(rotation.z, lean, t_lean)
	if _steer_pivot:
		_steer_pivot.rotation.y = lerpf(_steer_pivot.rotation.y, clampf(steer, -1.0, 1.0) * 0.42, clampf(delta * 12.0, 0.0, 1.0))
	if _front_slider_pivot:
		_front_slider_pivot.position.y = lerpf(_front_slider_pivot.position.y, FRONT_SLIDER_REST_Y + clampf(front_comp, 0.0, 0.45) * 0.48, t_fast)
	if _swingarm_pivot:
		_swingarm_pivot.rotation.x = lerpf(_swingarm_pivot.rotation.x, -clampf(rear_comp, 0.0, 0.45) * 0.62, t_fast)
	_wheel_spin -= (speed_mps / WHEEL_RADIUS) * delta
	if _front_wheel_spin:
		_front_wheel_spin.rotation.x = _wheel_spin
	if _rear_wheel_spin:
		_rear_wheel_spin.rotation.x = _wheel_spin
	if _brake_light_mat:
		_brake_light_mat.emission_energy_multiplier = lerpf(_brake_light_mat.emission_energy_multiplier, 4.4 if braking else 0.35, t_fast)
	if _rider:
		_rider.update_rider(delta, steer, lean, throttle, braking, drift, rear_comp)


func set_headlight(enabled: bool) -> void:
	if _headlight_spot:
		_headlight_spot.visible = enabled
	if _headlight_halo:
		_headlight_halo.visible = enabled
	if _headlight_lens_mat:
		_headlight_lens_mat.emission_energy_multiplier = 3.8 if enabled else 0.15


func _create_materials() -> Dictionary:
	return {
		"yellow": _mat(Color(0.949, 0.722, 0.141), 0.42),
		"frame": _mat(Color(0.15, 0.16, 0.18), 0.84),
		"seat": _mat(Color(0.11, 0.12, 0.14), 0.90),
		"silver": _mat(Color(0.76, 0.79, 0.82), 0.32, 0.72),
		"gold": _mat(Color(0.86, 0.66, 0.18), 0.28, 0.78),
		"white": _mat(Color(0.95, 0.96, 0.97), 0.48),
		"tire": _mat(Color(0.09, 0.09, 0.11), 0.92),
		"shock": _mat(Color(0.86, 0.16, 0.14), 0.45, 0.15),
		"dark_metal": _mat(Color(0.20, 0.22, 0.25), 0.55, 0.45),
	}


func _build_frame_and_engine(m: Dictionary) -> void:
	_add_box("FrameBackbone", Vector3(0.12, 0.08, 0.78), Vector3(0.0, 0.68, -0.05), m["frame"], Vector3(0.22, 0.0, 0.0))
	_add_box("FrameDownTube", Vector3(0.10, 0.48, 0.09), Vector3(0.0, 0.50, -0.28), m["frame"], Vector3(-0.36, 0.0, 0.0))
	_add_box("FrameCradle", Vector3(0.18, 0.06, 0.54), Vector3(0.0, 0.30, -0.02), m["frame"])
	_add_box("Subframe", Vector3(0.16, 0.06, 0.52), Vector3(0.0, 0.64, 0.38), m["frame"], Vector3(0.14, 0.0, 0.0))
	_add_box("SkidPlate", Vector3(0.20, 0.04, 0.42), Vector3(0.0, 0.27, -0.06), m["silver"], Vector3(-0.18, 0.0, 0.0))
	_add_box("Crankcase", Vector3(0.23, 0.22, 0.30), Vector3(0.0, 0.41, -0.02), m["dark_metal"])
	_add_box("Cylinder", Vector3(0.16, 0.22, 0.16), Vector3(0.0, 0.55, -0.08), m["silver"], Vector3(-0.18, 0.0, 0.0))
	for i in range(3):
		_add_box("CoolingFin_%d" % i, Vector3(0.19, 0.018, 0.19), Vector3(0.0, 0.50 + i * 0.045, -0.08), m["silver"], Vector3(-0.18, 0.0, 0.0))
	for s in [-1.0, 1.0]:
		_add_box("Footpeg_%d" % int(s), Vector3(0.12, 0.03, 0.055), Vector3(s * 0.18, 0.31, 0.05), m["silver"])
	_add_box("GearLever", Vector3(0.03, 0.025, 0.13), Vector3(-0.14, 0.34, -0.04), m["silver"])
	_add_box("KickLever", Vector3(0.03, 0.16, 0.03), Vector3(0.15, 0.42, 0.08), m["silver"], Vector3(0.35, 0.0, 0.0))


func _build_bodywork_and_exhaust(m: Dictionary) -> void:
	_add_box("FuelTank", Vector3(0.24, 0.19, 0.38), Vector3(0.0, 0.77, -0.22), m["yellow"], Vector3(0.18, 0.0, 0.0))
	_add_box("TankCap", Vector3(0.07, 0.04, 0.07), Vector3(0.0, 0.87, -0.28), m["seat"])
	_add_box("SeatMain", Vector3(0.21, 0.11, 0.56), Vector3(0.0, 0.75, 0.14), m["seat"], Vector3(0.06, 0.0, 0.0))
	_add_box("SeatFront", Vector3(0.19, 0.09, 0.18), Vector3(0.0, 0.79, -0.14), m["seat"], Vector3(-0.28, 0.0, 0.0))
	for s in [-1.0, 1.0]:
		_add_box("Shroud_%d" % int(s), Vector3(0.05, 0.22, 0.32), Vector3(s * 0.15, 0.69, -0.28), m["yellow"], Vector3(0.28, -s * 0.14, s * 0.12))
		_add_box("SidePlate_%d" % int(s), Vector3(0.035, 0.16, 0.36), Vector3(s * 0.13, 0.66, 0.36), m["white"], Vector3(0.16, 0.0, s * 0.08))
	_add_box("RearFender", Vector3(0.18, 0.05, 0.48), Vector3(0.0, 0.76, 0.62), m["yellow"], Vector3(0.28, 0.0, 0.0))
	_add_box("RearFenderTip", Vector3(0.15, 0.04, 0.20), Vector3(0.0, 0.83, 0.88), m["yellow"], Vector3(0.42, 0.0, 0.0))
	_add_cyl("ExhaustHeader", 0.026, 0.36, Vector3(0.11, 0.52, -0.12), m["silver"], Vector3(1.25, 0.22, 0.0))
	_add_cyl("ExhaustMid", 0.028, 0.42, Vector3(0.14, 0.56, 0.20), m["silver"], Vector3(1.32, 0.0, 0.0))
	_add_cyl("MufflerBody", 0.052, 0.40, Vector3(0.145, 0.66, 0.56), m["silver"], Vector3(1.24, 0.0, 0.0))
	_add_cyl("MufflerTip", 0.034, 0.08, Vector3(0.145, 0.73, 0.76), m["seat"], Vector3(1.24, 0.0, 0.0))


func _build_front_assembly(m: Dictionary) -> void:
	_steer_pivot = Node3D.new()
	_steer_pivot.name = "SteerPivot"
	_steer_pivot.position = Vector3(0.0, 0.88, -0.42)
	add_child(_steer_pivot)
	_add_box("TripleClamp", Vector3(0.26, 0.045, 0.09), Vector3(0.0, 0.0, -0.02), m["dark_metal"], Vector3.ZERO, _steer_pivot)
	_add_cyl("Handlebar", 0.02, 0.68, Vector3(0.0, 0.08, 0.02), m["dark_metal"], Vector3(0.0, 0.0, PI * 0.5), _steer_pivot)
	for s in [-1.0, 1.0]:
		_add_cyl("Grip_%d" % int(s), 0.027, 0.13, Vector3(s * 0.30, 0.08, 0.02), m["seat"], Vector3(0.0, 0.0, PI * 0.5), _steer_pivot)
	_add_box("FrontNumPlate", Vector3(0.20, 0.22, 0.04), Vector3(0.0, -0.02, -0.10), m["white"], Vector3(-0.24, 0.0, 0.0), _steer_pivot)
	_add_box("FrontFenderBase", Vector3(0.15, 0.04, 0.28), Vector3(0.0, -0.15, -0.22), m["yellow"], Vector3(0.14, 0.0, 0.0), _steer_pivot)
	_add_box("FrontFenderTip", Vector3(0.13, 0.035, 0.26), Vector3(0.0, -0.19, -0.44), m["yellow"], Vector3(-0.26, 0.0, 0.0), _steer_pivot)
	var fork_frame := Node3D.new()
	fork_frame.name = "ForkRakeFrame"
	fork_frame.rotation.x = FORK_RAKE
	_steer_pivot.add_child(fork_frame)
	_front_slider_pivot = Node3D.new()
	_front_slider_pivot.name = "FrontSliderPivot"
	_front_slider_pivot.position = Vector3(0.0, FRONT_SLIDER_REST_Y, 0.0)
	fork_frame.add_child(_front_slider_pivot)
	for s in [-1.0, 1.0]:
		_add_cyl("UpperFork_%d" % int(s), 0.028, 0.42, Vector3(s * 0.105, -0.19, 0.0), m["gold"], Vector3.ZERO, fork_frame)
		_add_cyl("LowerFork_%d" % int(s), 0.021, 0.34, Vector3(s * 0.105, 0.16, 0.0), m["silver"], Vector3.ZERO, _front_slider_pivot)
	_front_wheel_spin = _build_wheel("FrontWheel", Vector3.ZERO, m, _front_slider_pivot)


func _build_rear_assembly(m: Dictionary) -> void:
	_swingarm_pivot = Node3D.new()
	_swingarm_pivot.name = "SwingarmPivot"
	_swingarm_pivot.position = Vector3(0.0, 0.42, 0.14)
	add_child(_swingarm_pivot)
	for s in [-1.0, 1.0]:
		_add_box("Swingarm_%d" % int(s), Vector3(0.045, 0.075, 0.56), Vector3(s * 0.115, -0.04, 0.27), m["silver"], Vector3(-0.14, 0.0, 0.0), _swingarm_pivot)
	_add_cyl("RearShockCore", 0.022, 0.32, Vector3(0.0, 0.11, 0.14), m["silver"], Vector3(0.45, 0.0, 0.0), _swingarm_pivot)
	_add_cyl("RearShockSpring", 0.044, 0.21, Vector3(0.0, 0.11, 0.14), m["shock"], Vector3(0.45, 0.0, 0.0), _swingarm_pivot)
	_rear_wheel_spin = _build_wheel("RearWheel", Vector3(0.0, -0.08, 0.54), m, _swingarm_pivot)


func _build_lights(m: Dictionary) -> void:
	_add_box("HeadlightHousing", Vector3(0.14, 0.12, 0.09), Vector3(0.0, -0.01, -0.14), m["frame"], Vector3(-0.18, 0.0, 0.0), _steer_pivot)
	_headlight_lens_mat = _mat(Color(1.0, 0.97, 0.88), 0.2)
	_headlight_lens_mat.emission_enabled = true
	_headlight_lens_mat.emission = Color(1.0, 0.96, 0.85)
	_headlight_lens_mat.emission_energy_multiplier = 0.15
	_add_box("HeadlightLens", Vector3(0.11, 0.085, 0.02), Vector3(0.0, -0.01, -0.185), _headlight_lens_mat, Vector3(-0.18, 0.0, 0.0), _steer_pivot)
	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(1.0, 0.95, 0.78, 0.26)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 0.14
	halo_mesh.height = 0.28
	halo_mesh.radial_segments = 10
	halo_mesh.rings = 6
	_headlight_halo = _add_mesh("HeadlightHalo", halo_mesh, Vector3(0.0, -0.01, -0.22), halo_mat, Vector3.ZERO, _steer_pivot)
	_headlight_halo.scale = Vector3(1.1, 0.9, 0.45)
	_headlight_spot = SpotLight3D.new()
	_headlight_spot.name = "HeadlightSpot"
	_headlight_spot.position = Vector3(0.0, -0.01, -0.22)
	_headlight_spot.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
	_headlight_spot.spot_range = 42.0
	_headlight_spot.spot_angle = 36.0
	_headlight_spot.light_color = Color(1.0, 0.96, 0.85)
	_headlight_spot.light_energy = 4.5
	_headlight_spot.shadow_enabled = false
	_steer_pivot.add_child(_headlight_spot)
	_brake_light_mat = _mat(Color(0.85, 0.08, 0.06), 0.3)
	_brake_light_mat.emission_enabled = true
	_brake_light_mat.emission = Color(1.0, 0.12, 0.08)
	_brake_light_mat.emission_energy_multiplier = 0.35
	_add_box("BrakeTaillight", Vector3(0.10, 0.04, 0.045), Vector3(0.0, 0.77, 0.84), _brake_light_mat, Vector3(0.32, 0.0, 0.0))


func _build_wheel(node_name: String, pos: Vector3, m: Dictionary, parent_node: Node3D) -> Node3D:
	var spin_node := Node3D.new()
	spin_node.name = node_name
	spin_node.position = pos
	parent_node.add_child(spin_node)
	_add_cyl("Tire", 0.325, 0.13, Vector3.ZERO, m["tire"], Vector3(0.0, 0.0, PI * 0.5), spin_node, 14)
	_add_cyl("Rim", 0.225, 0.138, Vector3.ZERO, m["silver"], Vector3(0.0, 0.0, PI * 0.5), spin_node, 12)
	_add_cyl("Hub", 0.085, 0.155, Vector3.ZERO, m["dark_metal"], Vector3(0.0, 0.0, PI * 0.5), spin_node, 10)
	_add_cyl("BrakeDisc", 0.145, 0.015, Vector3(-0.072, 0.0, 0.0), m["silver"], Vector3(0.0, 0.0, PI * 0.5), spin_node, 10)
	for i in range(4):
		_add_box("Spoke_%d" % i, Vector3(0.025, 0.42, 0.022), Vector3.ZERO, m["silver"], Vector3((PI * 0.25) * float(i), 0.0, 0.0), spin_node)
	for i in range(10):
		var a := (TAU / 10.0) * float(i)
		_add_box("Lug_%d" % i, Vector3(0.115, 0.042, 0.055), Vector3(0.0, sin(a) * 0.335, cos(a) * 0.335), m["tire"], Vector3(-a, 0.0, 0.0), spin_node)
	return spin_node


func _add_box(node_name: String, size: Vector3, pos: Vector3, mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO, parent_node: Node3D = self) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _add_mesh(node_name, box, pos, mat, rot, parent_node)


func _add_cyl(node_name: String, radius: float, height: float, pos: Vector3, mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO, parent_node: Node3D = self, segs: int = 10) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = segs
	return _add_mesh(node_name, cyl, pos, mat, rot, parent_node)


func _add_mesh(node_name: String, mesh: Mesh, pos: Vector3, mat: StandardMaterial3D, rot: Vector3, parent_node: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent_node.add_child(mi)
	return mi


func _mat(color: Color, roughness_val: float = 0.72, metallic_val: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness_val
	m.metallic = metallic_val
	return m
