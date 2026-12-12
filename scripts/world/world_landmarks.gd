extends Node3D

const TerrainData = preload("res://scripts/world/terrain_data.gd")
## World landmarks: wooden bridge, countryside farmstead, distant mountains, and clouds.

const WINDOW_GLOW: Color = Color(1.0, 0.84, 0.48)
const LAMP_GLOW: Color = Color(1.0, 0.82, 0.46)
const CLOUD_DAY: Color = Color(0.95, 0.96, 0.98)
const CLOUD_RAIN: Color = Color(0.55, 0.59, 0.65)
const CLOUD_WRAP: float = 260.0

var _window_mat: StandardMaterial3D
var _lamp_bulb_mat: StandardMaterial3D
var _cloud_mat: StandardMaterial3D
var _streetlamps: Array[OmniLight3D] = []
var _clouds: Array[Node3D] = []
var _cloud_speeds: PackedFloat32Array = PackedFloat32Array()
var _light_factor: float = 0.0
var _target_light: float = 0.0
var _target_cloud: Color = CLOUD_DAY

func _ready() -> void:
	_window_mat = _make_mat(Color(0.24, 0.31, 0.39), 0.22, WINDOW_GLOW)
	_lamp_bulb_mat = _make_mat(Color(0.92, 0.88, 0.78), 0.25, LAMP_GLOW)
	_cloud_mat = _make_mat(CLOUD_DAY, 0.96)
	_build_bridge()
	var farm_base: Vector3 = TerrainData.get_farmstead_pos()
	var farm_root: Node3D = Node3D.new()
	farm_root.name = "CountrysideFarmstead"
	farm_root.position = farm_base
	add_child(farm_root)
	_build_farmhouse(farm_root)
	_build_barn_and_yard(farm_root, farm_base)
	_build_mountain_ring()
	_build_cloud_clusters()
	if not GameEvents.weather_changed.is_connected(_on_weather_changed):
		GameEvents.weather_changed.connect(_on_weather_changed)

func _process(delta: float) -> void:
	_light_factor = lerpf(_light_factor, _target_light, minf(delta * 2.4, 1.0))
	_window_mat.emission_energy_multiplier = _light_factor * 2.4
	_lamp_bulb_mat.emission_energy_multiplier = _light_factor * 3.0
	var lamp_active: bool = _light_factor > 0.01
	for lamp: OmniLight3D in _streetlamps:
		lamp.light_energy = _light_factor * 2.2
		lamp.visible = lamp_active
	_cloud_mat.albedo_color = _cloud_mat.albedo_color.lerp(_target_cloud, minf(delta * 1.6, 1.0))
	for i: int in range(_clouds.size()):
		var cloud: Node3D = _clouds[i]
		var spd: float = _cloud_speeds[i]
		cloud.position.x = wrapf(cloud.position.x + spd * delta, -CLOUD_WRAP, CLOUD_WRAP)
		cloud.position.z = wrapf(cloud.position.z + spd * 0.25 * delta, -CLOUD_WRAP, CLOUD_WRAP)

func _on_weather_changed(_preset_name: String, is_dark: bool, is_rain: bool) -> void:
	_target_light = 1.0 if (is_dark or is_rain) else 0.0
	_target_cloud = CLOUD_RAIN if is_rain else CLOUD_DAY

func _build_bridge() -> void:
	var info: Dictionary = TerrainData.get_bridge_info()
	var fwd: Vector3 = info["forward"]
	var length: float = float(info["length"])
	var width: float = float(info["width"])
	var root: Node3D = Node3D.new()
	root.name = "WoodenBridge"
	root.transform = Transform3D(Basis(fwd.cross(Vector3.UP).normalized(), Vector3.UP, -fwd), info["center"])
	add_child(root)
	var body: StaticBody3D = StaticBody3D.new()
	var col: CollisionShape3D = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(width, 0.36, length + 0.8)
	col.shape = box_shape
	col.position = Vector3(0.0, -0.18, 0.0)
	body.add_child(col)
	root.add_child(body)
	var plank_mat: StandardMaterial3D = _make_mat(Color(0.49, 0.34, 0.20), 0.9)
	var beam_mat: StandardMaterial3D = _make_mat(Color(0.35, 0.23, 0.14), 0.92)
	var step: float = length / 16.0
	for i: int in range(16):
		_add_box(root, Vector3(width, 0.14, step * 0.86), Vector3(0.0, -0.07, -length * 0.5 + (float(i) + 0.5) * step), plank_mat)
	var piling_mesh: CylinderMesh = _cyl_mesh(0.24, 0.28, 4.6, 8)
	for side: float in [-1.0, 1.0]:
		var rx: float = side * (width * 0.5 - 0.16)
		_add_box(root, Vector3(0.28, 0.32, length + 0.4), Vector3(side * width * 0.34, -0.30, 0.0), beam_mat)
		_add_box(root, Vector3(0.16, 0.14, length), Vector3(rx, 0.96, 0.0), beam_mat)
		_add_box(root, Vector3(0.12, 0.10, length), Vector3(rx, 0.50, 0.0), plank_mat)
		for p: int in range(7):
			_add_box(root, Vector3(0.18, 1.15, 0.18), Vector3(rx, 0.48, lerpf(-length * 0.48, length * 0.48, float(p) / 6.0)), beam_mat)
		for k: int in range(4):
			_add_mesh(root, piling_mesh, Vector3(side * width * 0.38, -2.4, lerpf(-length * 0.38, length * 0.38, float(k) / 3.0)), beam_mat)

func _build_farmhouse(root: Node3D) -> void:
	var siding_mat: StandardMaterial3D = _make_mat(Color(0.84, 0.81, 0.74), 0.86)
	var trim_mat: StandardMaterial3D = _make_mat(Color(0.40, 0.36, 0.32), 0.88)
	var roof_mat: StandardMaterial3D = _make_mat(Color(0.21, 0.23, 0.27), 0.84)
	var stone_mat: StandardMaterial3D = _make_mat(Color(0.46, 0.44, 0.41), 0.94)
	var house: Node3D = Node3D.new()
	house.position = Vector3(-2.5, 0.0, -1.5)
	house.rotation.y = 0.28
	root.add_child(house)
	_add_box(house, Vector3(9.0, 0.7, 7.2), Vector3(0.0, 0.25, 0.0), stone_mat)
	_add_box(house, Vector3(8.6, 5.2, 6.8), Vector3(0.0, 3.1, 0.0), siding_mat)
	_add_mesh(house, _prism_mesh(Vector3(9.4, 2.7, 7.4)), Vector3(0.0, 7.05, 0.0), roof_mat)
	_add_box(house, Vector3(1.1, 3.0, 1.1), Vector3(2.4, 7.3, -1.1), stone_mat)
	_add_box(house, Vector3(8.6, 0.24, 2.4), Vector3(0.0, 0.42, 4.5), trim_mat)
	_add_box(house, Vector3(9.0, 0.18, 2.7), Vector3(0.0, 2.95, 4.55), roof_mat, Vector3(0.18, 0.0, 0.0))
	for px: float in [-4.0, -1.4, 1.4, 4.0]:
		_add_box(house, Vector3(0.18, 2.45, 0.18), Vector3(px, 1.65, 5.5), trim_mat)
	_add_box(house, Vector3(1.1, 2.1, 0.12), Vector3(0.0, 1.55, 3.42), trim_mat)
	for wp: Vector3 in [Vector3(-2.6, 1.9, 3.43), Vector3(2.6, 1.9, 3.43), Vector3(-2.6, 4.3, 3.43), Vector3(0.0, 4.3, 3.43), Vector3(2.6, 4.3, 3.43), Vector3(-2.4, 4.3, -3.43), Vector3(2.4, 4.3, -3.43)]:
		_add_box(house, Vector3(1.15, 1.25, 0.08), wp, _window_mat)
	for sx: float in [-4.33, 4.33]:
		_add_box(house, Vector3(0.08, 1.25, 1.2), Vector3(sx, 1.9, 0.0), _window_mat)
		_add_box(house, Vector3(0.08, 1.25, 1.2), Vector3(sx, 4.3, 0.0), _window_mat)

func _build_barn_and_yard(root: Node3D, base: Vector3) -> void:
	var barn_mat: StandardMaterial3D = _make_mat(Color(0.16, 0.34, 0.33), 0.88)
	var roof_mat: StandardMaterial3D = _make_mat(Color(0.22, 0.23, 0.25), 0.86)
	var wood_mat: StandardMaterial3D = _make_mat(Color(0.46, 0.33, 0.21), 0.92)
	var tire_mat: StandardMaterial3D = _make_mat(Color(0.13, 0.13, 0.14), 0.94)
	var pole_mat: StandardMaterial3D = _make_mat(Color(0.20, 0.21, 0.23), 0.78)
	var barn: Node3D = Node3D.new()
	barn.position = Vector3(9.8, TerrainData.get_height(base.x + 9.8, base.z - 2.6) - base.y, -2.6)
	barn.rotation.y = -0.22
	root.add_child(barn)
	_add_box(barn, Vector3(7.4, 4.2, 6.2), Vector3(0.0, 2.1, 0.0), barn_mat)
	_add_mesh(barn, _prism_mesh(Vector3(8.0, 2.3, 6.8)), Vector3(0.0, 5.35, 0.0), roof_mat)
	_add_box(barn, Vector3(2.8, 2.9, 0.14), Vector3(0.0, 1.45, 3.12), wood_mat)
	_add_box(barn, Vector3(1.1, 0.95, 0.10), Vector3(0.0, 3.5, 3.12), _window_mat)
	for i: int in range(7):
		var fx: float = -10.5 + float(i) * 3.5
		var fz: float = 8.4 + sin(float(i) * 0.45) * 0.8
		var fy: float = TerrainData.get_height(base.x + fx, base.z + fz) - base.y
		_add_box(root, Vector3(0.18, 1.35, 0.18), Vector3(fx, fy + 0.62, fz), wood_mat)
		if i < 6:
			var nx: float = fx + 3.5
			var nz: float = 8.4 + sin(float(i + 1) * 0.45) * 0.8
			var ny: float = TerrainData.get_height(base.x + nx, base.z + nz) - base.y
			var mid: Vector3 = Vector3((fx + nx) * 0.5, (fy + ny) * 0.5, (fz + nz) * 0.5)
			var yaw: float = atan2(fx - nx, fz - nz) + PI * 0.5
			_add_box(root, Vector3(3.55, 0.10, 0.08), mid + Vector3(0.0, 1.02, 0.0), wood_mat, Vector3(0.0, yaw, 0.0))
			_add_box(root, Vector3(3.55, 0.10, 0.08), mid + Vector3(0.0, 0.56, 0.0), wood_mat, Vector3(0.0, yaw, 0.0))
	var tire_mesh: TorusMesh = TorusMesh.new()
	tire_mesh.inner_radius = 0.32
	tire_mesh.outer_radius = 0.72
	tire_mesh.rings = 10
	tire_mesh.ring_segments = 6
	for spec: Array in [[Vector3(5.2, 0.25, 3.6), Vector3(0.0, 0.2, 0.0)], [Vector3(5.3, 0.68, 3.7), Vector3(0.0, 0.9, 0.0)], [Vector3(6.6, 0.65, 2.5), Vector3(1.32, 0.6, 0.0)]]:
		var tp: Vector3 = spec[0]
		_add_mesh(root, tire_mesh, Vector3(tp.x, TerrainData.get_height(base.x + tp.x, base.z + tp.z) - base.y + tp.y, tp.z), tire_mat, spec[1])
	for off: Vector2 in [Vector2(-8.6, 6.2), Vector2(2.6, 7.0), Vector2(11.6, 3.8), Vector2(-7.8, -6.2)]:
		_add_streetlamp(root, Vector3(off.x, TerrainData.get_height(base.x + off.x, base.z + off.y) - base.y, off.y), pole_mat)

func _add_streetlamp(parent: Node3D, pos: Vector3, pole_mat: StandardMaterial3D) -> void:
	_add_mesh(parent, _cyl_mesh(0.08, 0.12, 4.4, 6), pos + Vector3(0.0, 2.2, 0.0), pole_mat)
	_add_box(parent, Vector3(0.62, 0.12, 0.62), pos + Vector3(0.0, 4.45, 0.0), pole_mat)
	var bulb: SphereMesh = SphereMesh.new()
	bulb.radius = 0.22
	bulb.height = 0.42
	bulb.radial_segments = 8
	bulb.rings = 4
	_add_mesh(parent, bulb, pos + Vector3(0.0, 4.2, 0.0), _lamp_bulb_mat, Vector3.ZERO, false)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = LAMP_GLOW
	light.light_energy = 0.0
	light.omni_range = 15.0
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	light.visible = false
	light.position = pos + Vector3(0.0, 4.05, 0.0)
	parent.add_child(light)
	_streetlamps.append(light)

func _build_mountain_ring() -> void:
	var root: Node3D = Node3D.new()
	root.name = "DistantMountainRing"
	add_child(root)
	var mats: Array[StandardMaterial3D] = [_make_mat(Color(0.32, 0.40, 0.43), 0.96), _make_mat(Color(0.37, 0.44, 0.47), 0.96), _make_mat(Color(0.28, 0.36, 0.40), 0.96)]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4207
	for i: int in range(18):
		var angle: float = (TAU * float(i) / 18.0) + rng.randf_range(-0.11, 0.11)
		var radius: float = rng.randf_range(240.0, 310.0)
		var height: float = rng.randf_range(64.0, 128.0)
		var cone: CylinderMesh = _cyl_mesh(rng.randf_range(1.5, 5.0), rng.randf_range(48.0, 78.0), height, rng.randi_range(6, 8))
		_add_mesh(root, cone, Vector3(cos(angle) * radius, height * 0.42 - 12.0, sin(angle) * radius), mats[i % mats.size()], Vector3(0.0, rng.randf_range(0.0, TAU), 0.0), false)

func _build_cloud_clusters() -> void:
	var root: Node3D = Node3D.new()
	root.name = "DriftingClouds"
	add_child(root)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 8192
	_cloud_speeds.resize(16)
	for i: int in range(16):
		var cluster: Node3D = Node3D.new()
		cluster.position = Vector3(rng.randf_range(-240.0, 240.0), rng.randf_range(58.0, 82.0), rng.randf_range(-240.0, 240.0))
		cluster.rotation.y = rng.randf_range(0.0, TAU)
		var puffs: int = rng.randi_range(3, 5)
		for p: int in range(puffs):
			var sz: Vector3 = Vector3(rng.randf_range(9.0, 18.0), rng.randf_range(3.2, 6.2), rng.randf_range(7.0, 14.0))
			var ox: float = (float(p) - float(puffs - 1) * 0.5) * rng.randf_range(5.0, 7.5)
			_add_box(cluster, sz, Vector3(ox, sz.y * 0.5, rng.randf_range(-4.0, 4.0)), _cloud_mat, Vector3.ZERO, false)
		root.add_child(cluster)
		_clouds.append(cluster)
		_cloud_speeds[i] = rng.randf_range(1.6, 3.6)

func _make_mat(color: Color, rough: float = 0.88, emit: Color = Color.BLACK) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if emit != Color.BLACK:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = 0.0
	return m

func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> void:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	_add_mesh(parent, bm, pos, mat, rot, shadow)

func _prism_mesh(size: Vector3) -> PrismMesh:
	var pm: PrismMesh = PrismMesh.new()
	pm.left_to_right = 0.5
	pm.size = size
	return pm

func _cyl_mesh(top_r: float, bot_r: float, h: float, segs: int) -> CylinderMesh:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	return cm
