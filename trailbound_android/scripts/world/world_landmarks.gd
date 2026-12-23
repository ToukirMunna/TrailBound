extends Node3D

const TerrainData = preload("res://scripts/world/terrain_data.gd")
## World landmarks: wooden bridge, GLB farmstead with animals, misty mountain ridges, and drifting clouds.

const WINDOW_GLOW: Color = Color(1.0, 0.84, 0.48)
const LAMP_GLOW: Color = Color(1.0, 0.82, 0.46)
const CLOUD_RAIN: Color = Color(0.52, 0.57, 0.66)
const CLOUD_WRAP: float = 270.0
const MODEL_DIR: String = "res://assets/models/"

var _window_mat: StandardMaterial3D
var _lamp_bulb_mat: StandardMaterial3D
var _cloud_mat: StandardMaterial3D
var _farm_lights: Array[OmniLight3D] = []
var _clouds: Array[Node3D] = []
var _cloud_speeds: PackedFloat32Array = PackedFloat32Array()
var _dog_node: Node3D
var _dog_base_scale: Vector3 = Vector3.ONE
var _dog_base_y: float = 0.0
var _anim_time: float = 0.0
var _light_factor: float = 0.0
var _target_light: float = 0.0
var _target_cloud: Color = Color.WHITE

func _ready() -> void:
	_window_mat = _make_mat(Color(0.24, 0.30, 0.38), 0.24, WINDOW_GLOW)
	_lamp_bulb_mat = _make_mat(Color(0.90, 0.84, 0.72), 0.28, LAMP_GLOW)
	_cloud_mat = _make_mat(Color.WHITE, 1.0, Color.BLACK, true)
	_build_bridge()
	var farm_base: Vector3 = TerrainData.get_farmstead_pos()
	var farm_root: Node3D = Node3D.new()
	farm_root.name = "CountrysideFarmstead"; farm_root.position = farm_base; add_child(farm_root)
	_build_farmstead(farm_root, farm_base); _build_farm_animals_and_props(farm_root, farm_base)
	_build_mountain_ring(); _build_cloud_clusters()
	if not GameEvents.weather_changed.is_connected(_on_weather_changed):
		GameEvents.weather_changed.connect(_on_weather_changed)

func _process(delta: float) -> void:
	_anim_time += delta
	_light_factor = lerpf(_light_factor, _target_light, minf(delta * 2.4, 1.0))
	_window_mat.emission_energy_multiplier = _light_factor * 2.6; _lamp_bulb_mat.emission_energy_multiplier = _light_factor * 3.0
	var lamp_active: bool = _light_factor > 0.01
	for lamp: OmniLight3D in _farm_lights:
		lamp.light_energy = _light_factor * 2.2; lamp.visible = lamp_active
	if _dog_node != null:
		var breath: float = sin(_anim_time * 3.0)
		_dog_node.scale = Vector3(_dog_base_scale.x * (1.0 + breath * 0.025), _dog_base_scale.y * (1.0 + breath * 0.03), _dog_base_scale.z)
		_dog_node.rotation.z = sin(_anim_time * 5.2) * 0.045; _dog_node.position.y = _dog_base_y + absf(sin(_anim_time * 2.6)) * 0.02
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
	var root: Node3D = Node3D.new(); root.name = "WoodenBridge"
	root.transform = Transform3D(Basis(fwd.cross(Vector3.UP).normalized(), Vector3.UP, -fwd), info["center"]); add_child(root)
	_add_box_collider(root, Vector3(width, 0.36, length + 0.8), Vector3(0.0, -0.36, 0.0))
	var plank_mat: StandardMaterial3D = _make_mat(Color(0.46, 0.29, 0.16), 0.92); var beam_mat: StandardMaterial3D = _make_mat(Color(0.30, 0.18, 0.10), 0.92)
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

func _build_farmstead(root: Node3D, base: Vector3) -> void:
	var house_pos: Vector3 = Vector3(-3.6, _local_y(base, -3.6, -2.0), -2.0); var house_yaw: float = 0.24
	_spawn_glb(root, MODEL_DIR + "farmhouse.glb", house_pos, house_yaw)
	_add_box_collider(root, Vector3(10.2, 8.0, 8.2), house_pos, house_yaw)
	var porch_pos: Vector3 = house_pos + Vector3(0.0, 2.6, 4.35).rotated(Vector3.UP, house_yaw)
	_add_box(root, Vector3(0.46, 0.10, 0.46), porch_pos + Vector3(0.0, 0.30, 0.0), _make_mat(Color(0.20, 0.18, 0.16), 0.88), Vector3(0.0, house_yaw, 0.0), false)
	_add_box(root, Vector3(0.36, 0.48, 0.36), porch_pos, _window_mat, Vector3(0.0, house_yaw, 0.0), false)
	_add_omni_light(root, porch_pos + Vector3(0.0, -0.15, 0.4).rotated(Vector3.UP, house_yaw), WINDOW_GLOW, 14.0)
	var barn_pos: Vector3 = Vector3(10.2, _local_y(base, 10.2, -2.8), -2.8); var barn_yaw: float = -0.22
	_spawn_glb(root, MODEL_DIR + "barn.glb", barn_pos, barn_yaw)
	_add_box_collider(root, Vector3(10.2, 6.6, 8.2), barn_pos, barn_yaw)
	var pole_mat: StandardMaterial3D = _make_mat(Color(0.17, 0.19, 0.22), 0.92)
	for off: Vector2 in [Vector2(-9.6, 6.2), Vector2(3.6, 7.2), Vector2(13.2, 4.4)]:
		_add_streetlamp(root, Vector3(off.x, _local_y(base, off.x, off.y), off.y), pole_mat)

func _build_farm_animals_and_props(root: Node3D, base: Vector3) -> void:
	for f: Vector3 in [Vector3(-11.4, 8.2, 0.08), Vector3(-7.4, 8.5, 0.05), Vector3(-3.4, 8.7, 0.02), Vector3(3.8, 8.6, -0.06), Vector3(7.8, 8.3, -0.10), Vector3(11.8, 7.8, -0.18), Vector3(-13.4, 5.2, 1.45), Vector3(-13.8, 1.2, 1.54), Vector3(15.2, 5.0, -1.40)]:
		_spawn_glb(root, MODEL_DIR + "fence_kenney.glb", Vector3(f.x, _local_y(base, f.x, f.y), f.y), f.z)
	for ls: Vector3 in [Vector3(4.2, 2.8, 0.35), Vector3(15.4, -0.4, -0.85)]:
		_spawn_glb(root, MODEL_DIR + "log_stack.glb", Vector3(ls.x, _local_y(base, ls.x, ls.y), ls.y), ls.z)
	for st: Vector3 in [Vector3(-10.2, 2.4, 0.4), Vector3(3.0, 4.8, 1.2), Vector3(13.8, 1.6, 2.1)]:
		_spawn_glb(root, MODEL_DIR + "stump.glb", Vector3(st.x, _local_y(base, st.x, st.y), st.y), st.z)
	_dog_node = _spawn_glb(root, MODEL_DIR + "dog.glb", Vector3(-0.6, _local_y(base, -0.6, 7.6), 7.6), 0.14, 0.75)
	if _dog_node != null:
		_dog_base_scale = _dog_node.scale; _dog_base_y = _dog_node.position.y
	for cw: Vector3 in [Vector3(14.6, 6.4, -0.85), Vector3(18.0, 2.4, 1.95)]:
		_spawn_glb(root, MODEL_DIR + "cow.glb", Vector3(cw.x, _local_y(base, cw.x, cw.y), cw.y), cw.z, 1.45)

func _spawn_glb(parent: Node3D, res_path: String, pos: Vector3, rot_y: float, target_height: float = 0.0) -> Node3D:
	var packed: PackedScene = load(res_path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos; inst.rotation.y = rot_y; parent.add_child(inst)
	if target_height > 0.0:
		var bounds: AABB = _calc_global_aabb(inst)
		if bounds.size.y > 0.001:
			var s: float = target_height / bounds.size.y
			inst.scale = Vector3.ONE * s; inst.position.y -= (bounds.position.y - inst.global_position.y) * s
	return inst

func _calc_global_aabb(root: Node3D) -> AABB:
	var has_bounds: bool = false; var merged: AABB = AABB(); var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var ga: AABB = (cur as MeshInstance3D).global_transform * (cur as MeshInstance3D).get_aabb()
			merged = merged.merge(ga) if has_bounds else ga; has_bounds = true
		for child: Node in cur.get_children():
			stack.append(child)
	return merged

func _add_box_collider(parent: Node3D, size: Vector3, pos: Vector3, rot_y: float = 0.0) -> void:
	var body: StaticBody3D = StaticBody3D.new(); body.position = pos + Vector3(0.0, size.y * 0.5, 0.0); body.rotation.y = rot_y
	var col: CollisionShape3D = CollisionShape3D.new(); var box: BoxShape3D = BoxShape3D.new()
	box.size = size; col.shape = box; body.add_child(col); parent.add_child(body)

func _local_y(base: Vector3, ox: float, oz: float) -> float:
	return TerrainData.get_height(base.x + ox, base.z + oz) - base.y

func _add_omni_light(parent: Node3D, pos: Vector3, col: Color, rng_m: float) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = col; light.light_energy = 0.0; light.omni_range = rng_m
	light.omni_attenuation = 1.4; light.shadow_enabled = false; light.visible = false; light.position = pos
	parent.add_child(light); _farm_lights.append(light)

func _add_streetlamp(parent: Node3D, pos: Vector3, pole_mat: StandardMaterial3D) -> void:
	_add_mesh(parent, _cyl_mesh(0.08, 0.12, 4.4, 6), pos + Vector3(0.0, 2.2, 0.0), pole_mat)
	_add_box(parent, Vector3(0.62, 0.12, 0.62), pos + Vector3(0.0, 4.45, 0.0), pole_mat)
	var bulb: SphereMesh = SphereMesh.new(); bulb.radius = 0.22; bulb.height = 0.42; bulb.radial_segments = 8; bulb.rings = 4
	_add_mesh(parent, bulb, pos + Vector3(0.0, 4.2, 0.0), _lamp_bulb_mat, Vector3.ZERO, false)
	_add_omni_light(parent, pos + Vector3(0.0, 4.05, 0.0), LAMP_GLOW, 15.0)

func _build_mountain_ring() -> void:
	var root: Node3D = Node3D.new(); root.name = "DistantMountainRing"; add_child(root)
	var mat: StandardMaterial3D = _make_mat(Color.WHITE, 1.0, Color.BLACK, true)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new(); rng.seed = 4207
	for i: int in range(20):
		var outer: bool = (i >= 10)
		var angle: float = (TAU * float(i % 10) / 10.0) + (TAU / 20.0 if outer else 0.0) + rng.randf_range(-0.10, 0.10)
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
			var u: float = (float(c) - 3.0) / 3.0; var ic: bool = (c > 0 and c < 6)
			var jx: float = rng.randf_range(-4.5, 4.5) if ic else 0.0; var jz: float = rng.randf_range(-5.5, 5.5) if ic else 0.0
			var jy: float = rng.randf_range(-3.5, 3.5) if (ic and r > 0 and r < 4) else 0.0
			row.append(Vector3(u * hw + jx, maxf(0.0, spine_h[c] * row_y[r] * height + jy), row_z[r] * depth * (1.0 - absf(u) * 0.72) + jz))
		grid.append(row)
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in range(4):
		for c: int in range(6):
			var a: Vector3 = grid[r + 1][c]; var b: Vector3 = grid[r + 1][c + 1]; var d: Vector3 = grid[r][c + 1]; var e: Vector3 = grid[r][c]
			_add_tri(st, a, b, d, _mtn_col(a.y / height), _mtn_col(b.y / height), _mtn_col(d.y / height))
			_add_tri(st, a, d, e, _mtn_col(a.y / height), _mtn_col(d.y / height), _mtn_col(e.y / height))
	st.generate_normals(); return st.commit()

func _mtn_col(t: float) -> Color:
	var h: float = clampf(t, 0.0, 1.0)
	return Color(0.28, 0.37, 0.36).lerp(Color(0.42, 0.49, 0.56), h / 0.55) if h < 0.55 else Color(0.42, 0.49, 0.56).lerp(Color(0.62, 0.69, 0.76), (h - 0.55) / 0.45)

func _build_cloud_clusters() -> void:
	var root: Node3D = Node3D.new(); root.name = "DriftingClouds"; add_child(root)
	var puff_mesh: ArrayMesh = _make_cloud_puff_mesh()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new(); rng.seed = 8192; _cloud_speeds.resize(18)
	for i: int in range(18):
		var cluster: Node3D = Node3D.new()
		cluster.position = Vector3(rng.randf_range(-250.0, 250.0), rng.randf_range(65.0, 95.0), rng.randf_range(-250.0, 250.0))
		cluster.rotation.y = rng.randf_range(0.0, TAU); var puffs: int = rng.randi_range(4, 5)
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
	st.generate_normals(); return st.commit()

func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_smooth_group(-1); st.set_color(ca); st.add_vertex(a); st.set_color(cb); st.add_vertex(b); st.set_color(cc); st.add_vertex(c)

func _make_mat(color: Color, rough: float = 0.92, emit: Color = Color.BLACK, vcol_flat: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new(); m.albedo_color = color; m.roughness = rough
	if vcol_flat:
		m.vertex_color_use_as_albedo = true; m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED; m.metallic_specular = 0.0
	if emit != Color.BLACK:
		m.emission_enabled = true; m.emission = emit; m.emission_energy_multiplier = 0.0
	return m

func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = pos; mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi); return mi

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> void:
	var bm: BoxMesh = BoxMesh.new(); bm.size = size; _add_mesh(parent, bm, pos, mat, rot, shadow)

func _cyl_mesh(top_r: float, bot_r: float, h: float, segs: int) -> CylinderMesh:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = top_r; cm.bottom_radius = bot_r; cm.height = h; cm.radial_segments = segs; cm.rings = 1; return cm
