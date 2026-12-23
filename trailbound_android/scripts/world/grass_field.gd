extends Node3D
## Dynamic rider-centered dense grass carpet and meadow wildflowers on a fixed world grid.

const TerrainData = preload("res://scripts/world/terrain_data.gd")

const RADIUS: float = 38.0
const UPDATE_STEP: float = 10.0
const WORLD_LIMIT: float = TerrainData.WORLD_HALF_SIZE - 4.0
const TRAIL_CLEAR: float = TerrainData.TRAIL_HALF_WIDTH + 0.25
const WATER_CLEAR: float = TerrainData.WATER_LEVEL + 0.35
const MIN_NORMAL_Y: float = 0.78

const GRASS_CELL: float = 1.95
const MAX_GRASS: int = 1250
const FLOWER_CELL: float = 5.4
const MAX_FLOWERS: int = 180

const ROOT_COL: Color = Color("#1A3B0E")
const TIP_COL: Color = Color("#4B8A1E")
const FLOWER_COLORS: Array[Color] = [
	Color(0.62, 0.36, 0.88),
	Color(0.92, 0.80, 0.22),
	Color(0.88, 0.90, 0.92),
]

const GRASS_SHADER: String = "shader_type spatial;\nrender_mode cull_disabled, depth_draw_opaque;\nvoid vertex() {\n\tvec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;\n\tfloat phase = TIME * 2.2 + w.x * 0.31 + w.z * 0.27;\n\tfloat sway = sin(phase) * 0.16 * VERTEX.y * VERTEX.y;\n\tVERTEX.x += sway;\n\tVERTEX.z += sway * 0.55;\n}\nvoid fragment() {\n\tALBEDO = COLOR.rgb;\n\tROUGHNESS = 0.9;\n\tSPECULAR = 0.08;\n}\n"

var _grass_mm: MultiMesh
var _flower_mm: MultiMesh
var _last_center_xz: Vector2 = Vector2(INF, INF)

func _ready() -> void:
	var grass_mat: ShaderMaterial = _build_grass_material()
	var flower_mat: StandardMaterial3D = _build_flower_material()
	_grass_mm = _create_layer("GrassCarpet", _build_grass_mesh(), grass_mat, MAX_GRASS, false)
	_flower_mm = _create_layer("MeadowWildflowers", _build_flower_mesh(), flower_mat, MAX_FLOWERS, true)
	if GameEvents.has_signal("bike_dynamics_updated"):
		if not GameEvents.bike_dynamics_updated.is_connected(_on_bike_dynamics_updated):
			GameEvents.bike_dynamics_updated.connect(_on_bike_dynamics_updated)
	var spawn_origin: Vector3 = TerrainData.get_spawn_transform().origin
	_rebuild_around(Vector2(spawn_origin.x, spawn_origin.z))

func _on_bike_dynamics_updated(
	_fc: float, _rc: float, _st: float, _ln: float, _dr: float, _br: bool,
	world_pos: Vector3, _hdg: float
) -> void:
	var rider_xz: Vector2 = Vector2(world_pos.x, world_pos.z)
	if rider_xz.distance_squared_to(_last_center_xz) >= UPDATE_STEP * UPDATE_STEP:
		_rebuild_around(rider_xz)

func _rebuild_around(center_xz: Vector2) -> void:
	_last_center_xz = center_xz
	_populate_grid(_grass_mm, center_xz, GRASS_CELL, MAX_GRASS, 11, false)
	_populate_grid(_flower_mm, center_xz, FLOWER_CELL, MAX_FLOWERS, 97, true)

func _populate_grid(
	mm: MultiMesh, center_xz: Vector2, cell_size: float,
	max_count: int, salt: int, is_flower: bool
) -> void:
	var half_cells: int = int(ceilf(RADIUS / cell_size))
	var cx: int = int(floorf(center_xz.x / cell_size))
	var cz: int = int(floorf(center_xz.y / cell_size))
	var r2: float = RADIUS * RADIUS
	var idx: int = 0
	for gz: int in range(cz - half_cells, cz + half_cells + 1):
		for gx: int in range(cx - half_cells, cx + half_cells + 1):
			if idx >= max_count:
				break
			var jx: float = (_hash01(gx, gz, salt) - 0.5) * cell_size * 0.86
			var jz: float = (_hash01(gx, gz, salt + 1) - 0.5) * cell_size * 0.86
			var wx: float = (float(gx) + 0.5) * cell_size + jx
			var wz: float = (float(gz) + 0.5) * cell_size + jz
			var dx: float = wx - center_xz.x
			var dz: float = wz - center_xz.y
			if dx * dx + dz * dz > r2:
				continue
			if not _is_valid_meadow(wx, wz):
				continue
			var h: float = TerrainData.get_fast_height(wx, wz)
			var n: Vector3 = TerrainData.get_fast_normal(wx, wz)
			if h <= WATER_CLEAR or n.y < MIN_NORMAL_Y:
				continue
			var yaw: float = _hash01(gx, gz, salt + 2) * TAU
			var s_xz: float = lerpf(0.84, 1.32, _hash01(gx, gz, salt + 3)) * (1.0 if is_flower else 1.25)
			var s_y: float = lerpf(0.82, 1.28, _hash01(gx, gz, salt + 4))
			var y_off: float = -0.02 if is_flower else -0.04
			var basis: Basis = _align_to_normal(n, yaw, Vector3(s_xz, s_y, s_xz))
			mm.set_instance_transform(idx, Transform3D(basis, Vector3(wx, h + y_off, wz)))
			if is_flower:
				var c_idx: int = _hash_u32(gx, gz, salt + 5) % FLOWER_COLORS.size()
				mm.set_instance_color(idx, FLOWER_COLORS[c_idx])
			idx += 1
	mm.visible_instance_count = idx

func _is_valid_meadow(x: float, z: float) -> bool:
	if absf(x) > WORLD_LIMIT or absf(z) > WORLD_LIMIT:
		return false
	return TerrainData.get_fast_trail_distance(x, z) > TRAIL_CLEAR

func _create_layer(
	node_name: String, mesh: Mesh, mat: Material, capacity: int, use_colors: bool
) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.mesh = mesh
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.visibility_range_end = 44.0
	inst.custom_aabb = AABB(Vector3(-220.0, -40.0, -220.0), Vector3(440.0, 120.0, 440.0))
	add_child(inst)
	return mm

func _build_grass_material() -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = GRASS_SHADER
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = sh
	return mat

func _build_flower_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.88
	mat.metallic_specular = 0.08
	return mat

func _build_grass_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heights: PackedFloat32Array = PackedFloat32Array([0.74, 0.62, 0.56, 0.68, 0.47])
	var offsets: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.11, 0.05), Vector2(-0.10, 0.07),
		Vector2(0.05, -0.11), Vector2(-0.08, -0.09),
	])
	for i: int in range(5):
		var a: float = float(i) * (TAU / 5.0) + 0.25
		var ca: float = cos(a)
		var sa: float = sin(a)
		var ox: float = offsets[i].x
		var oz: float = offsets[i].y
		var hw: float = 0.095
		var lean: float = 0.16 + float(i % 2) * 0.05
		st.set_smooth_group(-1)
		st.set_color(ROOT_COL)
		st.add_vertex(Vector3(ox - sa * hw, 0.0, oz + ca * hw))
		st.add_vertex(Vector3(ox + sa * hw, 0.0, oz - ca * hw))
		st.set_color(TIP_COL)
		st.add_vertex(Vector3(ox + ca * lean, heights[i], oz + sa * lean))
	st.generate_normals()
	return st.commit()

func _build_flower_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_c: Color = Color(0.56, 0.56, 0.56)
	var tip_c: Color = Color(1.0, 1.0, 1.0)
	var heights: PackedFloat32Array = PackedFloat32Array([0.62, 0.48, 0.54, 0.41, 0.58])
	for i: int in range(5):
		var a: float = float(i) * (TAU / 5.0) + 0.18
		var ca: float = cos(a)
		var sa: float = sin(a)
		var hw: float = 0.085
		var splay: float = 0.22 + float(i % 2) * 0.06
		st.set_smooth_group(-1)
		st.set_color(base_c)
		st.add_vertex(Vector3(-sa * hw, 0.0, ca * hw))
		st.add_vertex(Vector3(sa * hw, 0.0, -ca * hw))
		st.set_color(tip_c)
		st.add_vertex(Vector3(ca * splay, heights[i], sa * splay))
	st.generate_normals()
	return st.commit()

func _hash_u32(gx: int, gz: int, salt: int) -> int:
	var h: int = (gx * 374761393) ^ (gz * 668265263) ^ (salt * 1442695041)
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	return h ^ (h >> 16)

func _hash01(gx: int, gz: int, salt: int) -> float:
	return float(_hash_u32(gx, gz, salt) & 0xFFFF) / 65535.0

func _align_to_normal(normal: Vector3, yaw: float, scale_vec: Vector3) -> Basis:
	var up: Vector3 = normal.normalized()
	var right: Vector3 = up.cross(Vector3(sin(yaw), 0.0, cos(yaw)))
	right = Vector3.RIGHT if right.length_squared() < 0.0001 else right.normalized()
	return Basis(right, up, right.cross(up).normalized()).scaled(scale_vec)
