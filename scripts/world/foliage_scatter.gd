extends Node3D

const TerrainData = preload("res://scripts/world/terrain_data.gd")
## Deterministic low-poly trees, wind-swaying grass, wildflowers, and mossy boulders.

const RNG_SEED: int = 42111
const WORLD_LIMIT: float = TerrainData.WORLD_HALF_SIZE - 8.0
const TRAIL_PROP_CLEAR: float = TerrainData.TRAIL_HALF_WIDTH + 4.5
const FARM_CLEAR: float = 16.0
const WATER_PROP_CLEAR: float = TerrainData.WATER_LEVEL + 0.5
const MIN_PROP_NORMAL_Y: float = 0.78
const FLOWER_COLORS: Array[Color] = [Color("#A872F0"), Color("#F2DC4A"), Color("#F4F6FA")]
const GRASS_SHADER: String = "shader_type spatial;\nrender_mode cull_disabled, depth_draw_opaque;\nvoid vertex() {\n\tvec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;\n\tfloat s = sin(TIME * 2.1 + w.x * 0.35 + w.z * 0.28) * 0.14 * VERTEX.y;\n\tVERTEX.x += s;\n\tVERTEX.z += s * 0.6;\n}\nvoid fragment() {\n\tALBEDO = COLOR.rgb;\n\tROUGHNESS = 0.88;\n}\n"

func _ready() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = RNG_SEED
	var fp: Vector3 = TerrainData.get_farmstead_pos()
	var farm_xz: Vector2 = Vector2(fp.x, fp.z)
	var placed: PackedVector2Array = PackedVector2Array()
	var hazard_body: StaticBody3D = StaticBody3D.new()
	hazard_body.name = "TreeTrunkColliders"
	hazard_body.add_to_group("hazard")
	add_child(hazard_body)
	var birch_lobes: PackedVector3Array = PackedVector3Array([Vector3(0.0, 4.7, 0.0), Vector3(1.15, 1.35, 1.15), Vector3(0.55, 4.05, 0.35), Vector3(0.95, 1.0, 0.95), Vector3(-0.5, 4.15, -0.4), Vector3(0.9, 1.05, 0.9)])
	var pine_tiers: PackedVector3Array = PackedVector3Array([Vector3(0.0, 2.9, 0.0), Vector3(1.95, 2.6, 1.95), Vector3(0.0, 4.55, 0.0), Vector3(1.5, 2.3, 1.5), Vector3(0.0, 6.0, 0.0), Vector3(1.0, 2.0, 1.0)])
	var oak_lobes: PackedVector3Array = PackedVector3Array([Vector3(0.0, 4.4, 0.0), Vector3(1.55, 1.25, 1.55), Vector3(1.05, 3.85, 0.45), Vector3(1.25, 1.05, 1.25), Vector3(-0.95, 3.9, 0.55), Vector3(1.2, 1.0, 1.2), Vector3(0.1, 3.95, -1.0), Vector3(1.2, 1.05, 1.2)])
	_scatter_trees(rng, farm_xz, placed, hazard_body, "Birch", 55, _build_trunk(0.10, 0.17, 4.6, 6), _build_crown(birch_lobes, false), Color(0.88, 0.87, 0.84), Color(0.42, 0.68, 0.25), 0.19, 4.4)
	_scatter_trees(rng, farm_xz, placed, hazard_body, "Pine", 70, _build_trunk(0.12, 0.24, 3.2, 6), _build_crown(pine_tiers, true), Color(0.32, 0.22, 0.15), Color(0.14, 0.34, 0.16), 0.24, 4.0)
	_scatter_trees(rng, farm_xz, placed, hazard_body, "Oak", 45, _build_trunk(0.22, 0.36, 3.6, 7), _build_crown(oak_lobes, false), Color(0.38, 0.27, 0.17), Color(0.24, 0.50, 0.17), 0.34, 3.8)
	_scatter_boulders(rng, farm_xz, placed)
	_scatter_ground_cover(rng)

func _scatter_trees(rng: RandomNumberGenerator, farm_xz: Vector2, placed: PackedVector2Array, hazard_body: StaticBody3D, prefix: String, target: int, trunk_mesh: ArrayMesh, crown_mesh: ArrayMesh, trunk_col: Color, crown_col: Color, col_r: float, col_h: float) -> void:
	var xforms: Array[Transform3D] = []
	var col_shape: CylinderShape3D = CylinderShape3D.new()
	col_shape.radius = col_r
	col_shape.height = col_h
	var attempts: int = 0
	while xforms.size() < target and attempts < target * 40:
		attempts += 1
		var x: float = rng.randf_range(-WORLD_LIMIT, WORLD_LIMIT)
		var z: float = rng.randf_range(-WORLD_LIMIT, WORLD_LIMIT)
		var td: float = TerrainData.get_trail_distance(x, z)
		if not _can_place_prop(x, z, td, farm_xz, placed, 6.5):
			continue
		var h: float = TerrainData.get_height(x, z)
		var s: float = rng.randf_range(0.82, 1.24)
		var basis: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.92, 1.12), s))
		xforms.append(Transform3D(basis, Vector3(x, h, z)))
		placed.append(Vector2(x, z))
		if td <= 45.0:
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = col_shape
			cs.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), Vector3(x, h + col_h * 0.5 * s, z))
			hazard_body.add_child(cs)
	add_child(_make_mm(prefix + "Trunks", trunk_mesh, _make_mat(trunk_col, false, false), xforms, [], true))
	add_child(_make_mm(prefix + "Crowns", crown_mesh, _make_mat(crown_col, false, false), xforms, [], true))

func _scatter_boulders(rng: RandomNumberGenerator, farm_xz: Vector2, placed: PackedVector2Array) -> void:
	var xforms: Array[Transform3D] = []
	var attempts: int = 0
	while xforms.size() < 65 and attempts < 3900:
		attempts += 1
		var x: float = rng.randf_range(-WORLD_LIMIT, WORLD_LIMIT)
		var z: float = rng.randf_range(-WORLD_LIMIT, WORLD_LIMIT)
		var td: float = TerrainData.get_trail_distance(x, z)
		if not _can_place_prop(x, z, td, farm_xz, placed, 3.2):
			continue
		var h: float = TerrainData.get_height(x, z)
		var n: Vector3 = TerrainData.get_normal(x, z)
		if not (td < TRAIL_PROP_CLEAR + 12.0 or h < WATER_PROP_CLEAR + 2.8 or n.y < 0.91) and attempts < 2600:
			continue
		var sx: float = rng.randf_range(0.65, 1.85)
		var sy: float = sx * rng.randf_range(0.55, 0.92)
		var b: Basis = _align_to_normal(n, rng.randf_range(0.0, TAU), Vector3(sx, sy, sx * rng.randf_range(0.75, 1.2)))
		xforms.append(Transform3D(b, Vector3(x, h - sy * 0.18, z)))
		placed.append(Vector2(x, z))
	var sph: SphereMesh = _make_sphere(6, 3)
	var rock_mesh: ArrayMesh = _build_faceted(sph, PackedVector3Array([Vector3.ZERO, Vector3.ONE]), 0.22, true)
	add_child(_make_mm("MossyBoulders", rock_mesh, _make_mat(Color.WHITE, true, false), xforms, [], true))

func _scatter_ground_cover(rng: RandomNumberGenerator) -> void:
	var grass_xf: Array[Transform3D] = _sample_meadow(rng, 1400, 0.6, 0.4, 0.80, 0.75, 1.45, -0.03, true)
	var sh: Shader = Shader.new()
	sh.code = GRASS_SHADER
	var g_mat: ShaderMaterial = ShaderMaterial.new()
	g_mat.shader = sh
	add_child(_make_mm("GrassTufts", _build_grass_mesh(), g_mat, grass_xf, [], false))
	var flower_xf: Array[Transform3D] = _sample_meadow(rng, 320, 0.8, 0.45, 0.82, 0.80, 1.35, 0.0, false)
	var cols: Array[Color] = []
	for i: int in range(flower_xf.size()):
		cols.append(FLOWER_COLORS[rng.randi() % FLOWER_COLORS.size()])
	add_child(_make_mm("Wildflowers", _build_flower_mesh(), _make_mat(Color.WHITE, true, true), flower_xf, cols, false))

func _sample_meadow(rng: RandomNumberGenerator, target: int, trail_pad: float, water_pad: float, min_ny: float, min_s: float, max_s: float, y_off: float, vary_y: bool) -> Array[Transform3D]:
	var xforms: Array[Transform3D] = []
	var attempts: int = 0
	while xforms.size() < target and attempts < target * 14:
		attempts += 1
		var x: float = rng.randf_range(-WORLD_LIMIT, WORLD_LIMIT)
		var z: float = rng.randf_range(-WORLD_LIMIT, WORLD_LIMIT)
		if TerrainData.get_trail_distance(x, z) <= TerrainData.TRAIL_HALF_WIDTH + trail_pad:
			continue
		var h: float = TerrainData.get_height(x, z)
		var n: Vector3 = TerrainData.get_normal(x, z)
		if h <= TerrainData.WATER_LEVEL + water_pad or n.y <= min_ny:
			continue
		var s: float = rng.randf_range(min_s, max_s)
		var sy: float = s * rng.randf_range(0.85, 1.25) if vary_y else s
		xforms.append(Transform3D(_align_to_normal(n, rng.randf_range(0.0, TAU), Vector3(s, sy, s)), Vector3(x, h + y_off, z)))
	return xforms

func _can_place_prop(x: float, z: float, td: float, farm_xz: Vector2, placed: PackedVector2Array, min_dist: float) -> bool:
	if td < TRAIL_PROP_CLEAR or Vector2(x, z).distance_to(farm_xz) < FARM_CLEAR:
		return false
	if TerrainData.get_height(x, z) < WATER_PROP_CLEAR or TerrainData.get_normal(x, z).y < MIN_PROP_NORMAL_Y:
		return false
	var min_d2: float = min_dist * min_dist
	for p: Vector2 in placed:
		if Vector2(x - p.x, z - p.y).length_squared() < min_d2:
			return false
	return true

func _build_trunk(top_r: float, bot_r: float, h: float, segs: int) -> ArrayMesh:
	var cyl: CylinderMesh = _make_cyl(top_r, bot_r, h, segs)
	return _build_faceted(cyl, PackedVector3Array([Vector3(0.0, h * 0.5 - 0.25, 0.0), Vector3.ONE]), 0.0, false)

func _build_crown(pairs: PackedVector3Array, is_cone: bool) -> ArrayMesh:
	var src: Mesh = _make_cyl(0.04, 1.0, 1.0, 7) if is_cone else _make_sphere(7, 4)
	return _build_faceted(src, pairs, 0.0, false)

func _make_cyl(top_r: float, bot_r: float, h: float, segs: int) -> CylinderMesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c

func _make_sphere(segs: int, rings: int) -> SphereMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = segs
	s.rings = rings
	return s

func _build_faceted(src: Mesh, pairs: PackedVector3Array, deform: float, mossy: bool) -> ArrayMesh:
	var arrays: Array = src.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idxs: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count: int = idxs.size() if not idxs.is_empty() else verts.size()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in range(0, pairs.size(), 2):
		var xf: Transform3D = Transform3D(Basis.IDENTITY.scaled(pairs[j + 1]), pairs[j])
		for i: int in range(count):
			var v: Vector3 = verts[idxs[i]] if not idxs.is_empty() else verts[i]
			if deform > 0.0:
				var d: float = 1.0 + deform * sin(v.x * 5.3 + v.z * 3.7) * cos(v.y * 4.1 - v.x * 2.9)
				v *= Vector3(1.15 * d, 0.72 * d, 1.05 * d)
			var p: Vector3 = xf * v
			st.set_smooth_group(-1)
			if mossy:
				st.set_color(Color(0.46, 0.47, 0.45).lerp(Color(0.34, 0.48, 0.26), clampf((p.y + 0.1) * 1.3, 0.0, 1.0)))
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()

func _build_grass_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(3):
		var a: float = float(i) * (TAU / 3.0) + 0.3
		var ca: float = cos(a)
		var sa: float = sin(a)
		st.set_smooth_group(-1)
		st.set_color(Color(0.16, 0.36, 0.11))
		st.add_vertex(Vector3(-sa * 0.08, 0.0, ca * 0.08))
		st.add_vertex(Vector3(sa * 0.08, 0.0, -ca * 0.08))
		st.set_color(Color(0.48, 0.72, 0.22))
		st.add_vertex(Vector3(ca * 0.14, 0.56 - float(i) * 0.05, sa * 0.14))
	st.generate_normals()
	return st.commit()

func _build_flower_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	st.set_color(Color.WHITE)
	for o: Vector3 in [Vector3(0.0, 0.17, 0.0), Vector3(0.16, 0.23, 0.12)]:
		var c: Vector3 = o + Vector3(0.0, -0.02, 0.0)
		for i: int in range(5):
			var a0: float = float(i) * (TAU / 5.0)
			var tip: Vector3 = o + Vector3(cos(a0) * 0.18, 0.05, sin(a0) * 0.18)
			st.add_vertex(c)
			st.add_vertex(o + Vector3(cos(a0 + 0.34) * 0.07, 0.02, sin(a0 + 0.34) * 0.07))
			st.add_vertex(tip)
			st.add_vertex(c)
			st.add_vertex(tip)
			st.add_vertex(o + Vector3(cos(a0 - 0.34) * 0.07, 0.02, sin(a0 - 0.34) * 0.07))
	st.generate_normals()
	return st.commit()

func _make_mm(node_name: String, mesh: Mesh, mat: Material, xforms: Array[Transform3D], cols: Array[Color], cast_shadows: bool) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, cols[i])
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst

func _make_mat(col: Color, use_vcol: bool, double_sided: bool) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	mat.vertex_color_use_as_albedo = use_vcol
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _align_to_normal(normal: Vector3, yaw: float, scale_vec: Vector3) -> Basis:
	var up: Vector3 = normal.normalized()
	var right: Vector3 = up.cross(Vector3(sin(yaw), 0.0, cos(yaw)))
	right = Vector3.RIGHT if right.length_squared() < 0.0001 else right.normalized()
	return Basis(right, up, right.cross(up).normalized()).scaled(scale_vec)
