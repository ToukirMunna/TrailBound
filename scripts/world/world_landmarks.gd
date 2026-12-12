extends Node3D

const TerrainData = preload("res://scripts/world/terrain_data.gd")
## World landmarks: wooden bridge, countryside farmstead, misty mountain ranges, and layered clouds.

const WINDOW_GLOW: Color = Color(1.0, 0.84, 0.48)
const LAMP_GLOW: Color = Color(1.0, 0.82, 0.46)
const CLOUD_RAIN: Color = Color(0.52, 0.57, 0.66)
const CLOUD_WRAP: float = 270.0

var _window_mat: StandardMaterial3D
var _lamp_bulb_mat: StandardMaterial3D
var _cloud_mat: StandardMaterial3D
var _streetlamps: Array[OmniLight3D] = []
var _clouds: Array[Node3D] = []
var _cloud_speeds: PackedFloat32Array = PackedFloat32Array()
var _light_factor: float = 0.0
var _target_light: float = 0.0
var _target_cloud: Color = Color.WHITE

func _ready() -> void:
	_window_mat = _make_mat(Color(0.22, 0.29, 0.37), 0.24, WINDOW_GLOW)
	_lamp_bulb_mat = _make_mat(Color(0.90, 0.84, 0.72), 0.28, LAMP_GLOW)
	_cloud_mat = _make_mat(Color.WHITE, 1.0, Color.BLACK, true)
	_build_bridge()
	var farm_base: Vector3 = TerrainData.get_farmstead_pos()
	var farm_root: Node3D = Node3D.new()
	farm_root.name = "CountrysideFarmstead"; farm_root.position = farm_base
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
		lamp.light_energy = _light_factor * 2.2; lamp.visible = lamp_active
	_cloud_mat.albedo_color = _cloud_mat.albedo_color.lerp(_target_cloud, minf(delta * 1.6, 1.0))
	for i: int in range(_clouds.size()):
		var c: Node3D = _clouds[i]
		c.position.x = wrapf(c.position.x + _cloud_speeds[i] * delta, -CLOUD_WRAP, CLOUD_WRAP)
		c.position.z = wrapf(c.position.z + _cloud_speeds[i] * 0.24 * delta, -CLOUD_WRAP, CLOUD_WRAP)

func _on_weather_changed(_preset_name: String, is_dark: bool, is_rain: bool) -> void:
	_target_light = 1.0 if (is_dark or is_rain) else 0.0
	_target_cloud = CLOUD_RAIN if is_rain else Color.WHITE

func _build_bridge() -> void:
	var info: Dictionary = TerrainData.get_bridge_info()
	var fwd: Vector3 = info["forward"]; var length: float = float(info["length"]); var width: float = float(info["width"])
	var root: Node3D = Node3D.new()
	root.name = "WoodenBridge"
	root.transform = Transform3D(Basis(fwd.cross(Vector3.UP).normalized(), Vector3.UP, -fwd), info["center"])
	add_child(root)
	var body: StaticBody3D = StaticBody3D.new(); var col: CollisionShape3D = CollisionShape3D.new(); var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(width, 0.36, length + 0.8); col.shape = box_shape; col.position = Vector3(0.0, -0.18, 0.0)
	body.add_child(col); root.add_child(body)
	var plank_mat: StandardMaterial3D = _make_mat(Color(0.46, 0.29, 0.16), 0.92)
	var beam_mat: StandardMaterial3D = _make_mat(Color(0.30, 0.18, 0.10), 0.92)
	var step: float = length / 16.0
	for i: int in range(16):
		_add_box(root, Vector3(width, 0.14, step * 0.86), Vector3(0.0, -0.07, -length * 0.5 + (float(i) + 0.5) * step), plank_mat)
	var piling: CylinderMesh = _cyl_mesh(0.24, 0.28, 4.6, 8)
	for side: float in [-1.0, 1.0]:
		var rx: float = side * (width * 0.5 - 0.16)
		_add_box(root, Vector3(0.28, 0.32, length + 0.4), Vector3(side * width * 0.34, -0.30, 0.0), beam_mat)
		_add_box(root, Vector3(0.16, 0.14, length), Vector3(rx, 0.96, 0.0), beam_mat)
		_add_box(root, Vector3(0.12, 0.10, length), Vector3(rx, 0.50, 0.0), plank_mat)
		for p: int in range(7):
			_add_box(root, Vector3(0.18, 1.15, 0.18), Vector3(rx, 0.48, lerpf(-length * 0.48, length * 0.48, float(p) / 6.0)), beam_mat)
		for k: int in range(4):
			_add_mesh(root, piling, Vector3(side * width * 0.38, -2.4, lerpf(-length * 0.38, length * 0.38, float(k) / 3.0)), beam_mat)

func _build_farmhouse(root: Node3D) -> void:
	var siding: StandardMaterial3D = _make_mat(Color(0.72, 0.65, 0.54), 0.92)
	var trim: StandardMaterial3D = _make_mat(Color(0.32, 0.25, 0.19), 0.92)
	var roof: StandardMaterial3D = _make_mat(Color(0.18, 0.21, 0.26), 0.92)
	var stone: StandardMaterial3D = _make_mat(Color(0.40, 0.38, 0.35), 0.92)
	var house: Node3D = Node3D.new()
	house.position = Vector3(-2.5, 0.0, -1.5); house.rotation.y = 0.28; root.add_child(house)
	for b: Array in [[Vector3(9.0, 0.7, 7.2), Vector3(0.0, 0.25, 0.0), stone], [Vector3(8.6, 5.2, 6.8), Vector3(0.0, 3.1, 0.0), siding], [Vector3(1.1, 3.0, 1.1), Vector3(2.4, 7.3, -1.1), stone], [Vector3(8.6, 0.24, 2.4), Vector3(0.0, 0.42, 4.5), trim], [Vector3(1.1, 2.1, 0.12), Vector3(0.0, 1.55, 3.42), trim]]:
		_add_box(house, b[0], b[1], b[2])
	_add_mesh(house, _prism_mesh(Vector3(9.4, 2.7, 7.4)), Vector3(0.0, 7.05, 0.0), roof)
	_add_box(house, Vector3(9.0, 0.18, 2.7), Vector3(0.0, 2.95, 4.55), roof, Vector3(0.18, 0.0, 0.0))
	for px: float in [-4.0, -1.4, 1.4, 4.0]:
		_add_box(house, Vector3(0.18, 2.45, 0.18), Vector3(px, 1.65, 5.5), trim)
	for wp: Vector3 in [Vector3(-2.6, 1.9, 3.43), Vector3(2.6, 1.9, 3.43), Vector3(-2.6, 4.3, 3.43), Vector3(0.0, 4.3, 3.43), Vector3(2.6, 4.3, 3.43), Vector3(-2.4, 4.3, -3.43), Vector3(2.4, 4.3, -3.43)]:
		_add_box(house, Vector3(1.15, 1.25, 0.08), wp, _window_mat)
	for sx: float in [-4.33, 4.33]:
		_add_box(house, Vector3(0.08, 1.25, 1.2), Vector3(sx, 1.9, 0.0), _window_mat)
		_add_box(house, Vector3(0.08, 1.25, 1.2), Vector3(sx, 4.3, 0.0), _window_mat)

func _build_barn_and_yard(root: Node3D, base: Vector3) -> void:
	var barn_mat: StandardMaterial3D = _make_mat(Color(0.14, 0.34, 0.31), 0.92)
	var roof_mat: StandardMaterial3D = _make_mat(Color(0.19, 0.21, 0.24), 0.92)
	var wood_mat: StandardMaterial3D = _make_mat(Color(0.42, 0.27, 0.15), 0.92)
	var tire_mat: StandardMaterial3D = _make_mat(Color(0.12, 0.12, 0.13), 0.92)
	var pole_mat: StandardMaterial3D = _make_mat(Color(0.17, 0.19, 0.22), 0.92)
	var barn: Node3D = Node3D.new()
	barn.position = Vector3(9.8, TerrainData.get_height(base.x + 9.8, base.z - 2.6) - base.y, -2.6); barn.rotation.y = -0.22; root.add_child(barn)
	_add_box(barn, Vector3(7.4, 4.2, 6.2), Vector3(0.0, 2.1, 0.0), barn_mat)
	_add_mesh(barn, _prism_mesh(Vector3(8.0, 2.3, 6.8)), Vector3(0.0, 5.35, 0.0), roof_mat)
	_add_box(barn, Vector3(2.8, 2.9, 0.14), Vector3(0.0, 1.45, 3.12), wood_mat)
	_add_box(barn, Vector3(1.1, 0.95, 0.10), Vector3(0.0, 3.5, 3.12), _window_mat)
	for i: int in range(7):
		var fx: float = -10.5 + float(i) * 3.5; var fz: float = 8.4 + sin(float(i) * 0.45) * 0.8
		var fy: float = TerrainData.get_height(base.x + fx, base.z + fz) - base.y
		_add_box(root, Vector3(0.18, 1.35, 0.18), Vector3(fx, fy + 0.62, fz), wood_mat)
		if i < 6:
			var nx: float = fx + 3.5; var nz: float = 8.4 + sin(float(i + 1) * 0.45) * 0.8
			var mid: Vector3 = Vector3((fx + nx) * 0.5, (fy + TerrainData.get_height(base.x + nx, base.z + nz) - base.y) * 0.5, (fz + nz) * 0.5)
			var yaw: float = atan2(fx - nx, fz - nz) + PI * 0.5
			_add_box(root, Vector3(3.55, 0.10, 0.08), mid + Vector3(0.0, 1.02, 0.0), wood_mat, Vector3(0.0, yaw, 0.0))
			_add_box(root, Vector3(3.55, 0.10, 0.08), mid + Vector3(0.0, 0.56, 0.0), wood_mat, Vector3(0.0, yaw, 0.0))
	var tire: TorusMesh = TorusMesh.new()
	tire.inner_radius = 0.32; tire.outer_radius = 0.72; tire.rings = 10; tire.ring_segments = 6
	for spec: Array in [[Vector3(5.2, 0.25, 3.6), Vector3(0.0, 0.2, 0.0)], [Vector3(5.3, 0.68, 3.7), Vector3(0.0, 0.9, 0.0)], [Vector3(6.6, 0.65, 2.5), Vector3(1.32, 0.6, 0.0)]]:
		var tp: Vector3 = spec[0]
		_add_mesh(root, tire, Vector3(tp.x, TerrainData.get_height(base.x + tp.x, base.z + tp.z) - base.y + tp.y, tp.z), tire_mat, spec[1])
	for off: Vector2 in [Vector2(-8.6, 6.2), Vector2(2.6, 7.0), Vector2(11.6, 3.8), Vector2(-7.8, -6.2)]:
		_add_streetlamp(root, Vector3(off.x, TerrainData.get_height(base.x + off.x, base.z + off.y) - base.y, off.y), pole_mat)

func _add_streetlamp(parent: Node3D, pos: Vector3, pole_mat: StandardMaterial3D) -> void:
	_add_mesh(parent, _cyl_mesh(0.08, 0.12, 4.4, 6), pos + Vector3(0.0, 2.2, 0.0), pole_mat)
	_add_box(parent, Vector3(0.62, 0.12, 0.62), pos + Vector3(0.0, 4.45, 0.0), pole_mat)
	var bulb: SphereMesh = SphereMesh.new()
	bulb.radius = 0.22; bulb.height = 0.42; bulb.radial_segments = 8; bulb.rings = 4
	_add_mesh(parent, bulb, pos + Vector3(0.0, 4.2, 0.0), _lamp_bulb_mat, Vector3.ZERO, false)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = LAMP_GLOW; light.light_energy = 0.0; light.omni_range = 15.0
	light.omni_attenuation = 1.4; light.shadow_enabled = false; light.visible = false; light.position = pos + Vector3(0.0, 4.05, 0.0)
	parent.add_child(light); _streetlamps.append(light)

func _build_mountain_ring() -> void:
	var root: Node3D = Node3D.new(); root.name = "DistantMountainRing"; add_child(root)
	var mat: StandardMaterial3D = _make_mat(Color.WHITE, 1.0, Color.BLACK, true)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new(); rng.seed = 4207
	for i: int in range(24):
		var outer: bool = (i >= 12)
		var angle: float = (TAU * float(i % 12) / 12.0) + (TAU / 24.0 if outer else 0.0) + rng.randf_range(-0.10, 0.10)
		var radius: float = rng.randf_range(312.0, 355.0) if outer else rng.randf_range(265.0, 308.0)
		var height: float = rng.randf_range(62.0, 95.0) if outer else rng.randf_range(42.0, 72.0)
		var mesh: ArrayMesh = _make_mountain_mesh(rng.randf_range(68.0, 98.0), rng.randf_range(34.0, 52.0), height, rng)
		var yaw: float = atan2(-cos(angle), -sin(angle)) + rng.randf_range(-0.14, 0.14)
		_add_mesh(root, mesh, Vector3(cos(angle) * radius, -14.0, sin(angle) * radius), mat, Vector3(0.0, yaw, 0.0), false)

func _make_mountain_mesh(hw: float, depth: float, height: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var spine_h: Array[float] = [0.0, rng.randf_range(0.56, 0.76), rng.randf_range(0.38, 0.54), 1.0, rng.randf_range(0.36, 0.52), rng.randf_range(0.54, 0.74), 0.0]
	var row_z: Array[float] = [1.0, 0.44, 0.0, -0.44, -1.0]; var row_y: Array[float] = [0.0, 0.44, 1.0, 0.44, 0.0]
	var grid: Array[PackedVector3Array] = []
	for r: int in range(5):
		var row: PackedVector3Array = PackedVector3Array()
		for c: int in range(7):
			var u: float = (float(c) - 3.0) / 3.0; var inner_c: bool = (c > 0 and c < 6)
			var jx: float = rng.randf_range(-4.5, 4.5) if inner_c else 0.0
			var jz: float = rng.randf_range(-5.5, 5.5) if inner_c else 0.0
			var jy: float = rng.randf_range(-3.5, 3.5) if (inner_c and r > 0 and r < 4) else 0.0
			row.append(Vector3(u * hw + jx, maxf(0.0, spine_h[c] * row_y[r] * height + jy), row_z[r] * depth * (1.0 - absf(u) * 0.72) + jz))
		grid.append(row)
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in range(4):
		for c: int in range(6):
			var a: Vector3 = grid[r + 1][c]; var b: Vector3 = grid[r + 1][c + 1]; var d: Vector3 = grid[r][c + 1]; var e: Vector3 = grid[r][c]
			_add_tri(st, a, b, d, _mtn_col(a.y / height), _mtn_col(b.y / height), _mtn_col(d.y / height))
			_add_tri(st, a, d, e, _mtn_col(a.y / height), _mtn_col(d.y / height), _mtn_col(e.y / height))
	st.generate_normals()
	return st.commit()

func _mtn_col(t: float) -> Color:
	var h: float = clampf(t, 0.0, 1.0)
	return Color(0.28, 0.37, 0.36).lerp(Color(0.42, 0.49, 0.56), h / 0.55) if h < 0.55 else Color(0.42, 0.49, 0.56).lerp(Color(0.62, 0.69, 0.76), (h - 0.55) / 0.45)

func _build_cloud_clusters() -> void:
	var root: Node3D = Node3D.new(); root.name = "DriftingClouds"; add_child(root)
	var puff_mesh: ArrayMesh = _make_cloud_puff_mesh()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new(); rng.seed = 8192
	_cloud_speeds.resize(24)
	for i: int in range(24):
		var cluster: Node3D = Node3D.new()
		cluster.position = Vector3(rng.randf_range(-250.0, 250.0), rng.randf_range(65.0, 95.0), rng.randf_range(-250.0, 250.0))
		cluster.rotation.y = rng.randf_range(0.0, TAU)
		var puffs: int = rng.randi_range(4, 5)
		for p: int in range(puffs):
			var bias: float = 1.0 - absf((float(p) / float(puffs - 1)) * 2.0 - 1.0)
			var ox: float = (float(p) - float(puffs - 1) * 0.5) * rng.randf_range(5.5, 8.0)
			var mi: MeshInstance3D = _add_mesh(cluster, puff_mesh, Vector3(ox, 0.0, rng.randf_range(-3.6, 3.6)), _cloud_mat, Vector3(0.0, rng.randf_range(0.0, TAU), 0.0), false)
			mi.scale = Vector3(rng.randf_range(7.0, 12.0) * (0.75 + bias * 0.45), rng.randf_range(3.2, 6.2) * (0.65 + bias * 0.55), rng.randf_range(6.0, 10.5) * (0.75 + bias * 0.35))
		root.add_child(cluster); _clouds.append(cluster); _cloud_speeds[i] = rng.randf_range(1.4, 3.4)

func _make_cloud_puff_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_bot: Color = Color(0.70, 0.76, 0.84); var c_mid: Color = Color(0.86, 0.89, 0.94); var c_top: Color = Color(0.92, 0.94, 0.97)
	for i: int in range(8):
		var a0: float = TAU * float(i) / 8.0; var a1: float = TAU * float((i + 1) % 8) / 8.0
		var b0: Vector3 = Vector3(cos(a0), 0.0, sin(a0)); var b1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var m0: Vector3 = Vector3(b0.x * 1.06, 0.54, b0.z * 1.06); var m1: Vector3 = Vector3(b1.x * 1.06, 0.54, b1.z * 1.06)
		var t0: Vector3 = Vector3(b0.x * 0.62, 0.94, b0.z * 0.62); var t1: Vector3 = Vector3(b1.x * 0.62, 0.94, b1.z * 0.62)
		_add_tri(st, Vector3.ZERO, b1, b0, c_bot, c_bot, c_bot)
		_add_tri(st, m0, b0, b1, c_mid, c_bot, c_bot); _add_tri(st, m0, b1, m1, c_mid, c_bot, c_mid)
		_add_tri(st, t0, m0, m1, c_top, c_mid, c_mid); _add_tri(st, t0, m1, t1, c_top, c_mid, c_top)
		_add_tri(st, Vector3(0.0, 1.0, 0.0), t0, t1, c_top, c_top, c_top)
	st.generate_normals()
	return st.commit()

func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_smooth_group(-1)
	st.set_color(ca); st.add_vertex(a); st.set_color(cb); st.add_vertex(b); st.set_color(cc); st.add_vertex(c)

func _make_mat(color: Color, rough: float = 0.92, emit: Color = Color.BLACK, vcol_flat: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color; m.roughness = rough
	if vcol_flat:
		m.vertex_color_use_as_albedo = true; m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED; m.metallic_specular = 0.0
	if emit != Color.BLACK:
		m.emission_enabled = true; m.emission = emit; m.emission_energy_multiplier = 0.0
	return m

func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = mat; mi.position = pos; mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> void:
	var bm: BoxMesh = BoxMesh.new(); bm.size = size
	_add_mesh(parent, bm, pos, mat, rot, shadow)

func _prism_mesh(size: Vector3) -> PrismMesh:
	var pm: PrismMesh = PrismMesh.new(); pm.left_to_right = 0.5; pm.size = size
	return pm

func _cyl_mesh(top_r: float, bot_r: float, h: float, segs: int) -> CylinderMesh:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = top_r; cm.bottom_radius = bot_r; cm.height = h; cm.radial_segments = segs; cm.rings = 1
	return cm
