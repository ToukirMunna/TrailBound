extends Node3D
## Deterministic stylized branching trees, forest bushes, and trailside stones.

const TerrainData = preload("res://scripts/world/terrain_data.gd")
const RNG_SEED: int = 42111
const WORLD_LIMIT: float = TerrainData.WORLD_HALF_SIZE - 8.0
const TRAIL_TREE_CLEAR: float = TerrainData.TRAIL_HALF_WIDTH + 3.8
const FARM_CLEAR: float = 16.0
const WATER_PROP_CLEAR: float = TerrainData.WATER_LEVEL + 0.5
const MIN_PROP_NORMAL_Y: float = 0.78

var BIRCH_PUFFS: PackedVector3Array = PackedVector3Array([
	Vector3(0.05, 5.4, 0.0), Vector3(1.05, 1.05, 1.05), Vector3(0.85, 4.85, 0.45), Vector3(0.95, 0.9, 0.95), Vector3(-0.82, 5.05, -0.48), Vector3(0.92, 0.92, 0.92), Vector3(0.45, 5.75, -0.35), Vector3(0.82, 0.85, 0.82),
	Vector3(-0.42, 5.55, 0.55), Vector3(0.86, 0.88, 0.86), Vector3(0.95, 4.25, -0.35), Vector3(0.75, 0.72, 0.75), Vector3(-0.75, 4.35, 0.45), Vector3(0.78, 0.75, 0.78), Vector3(0.15, 4.4, 0.85), Vector3(0.76, 0.72, 0.76),
	Vector3(-0.18, 4.5, -0.88), Vector3(0.78, 0.74, 0.78), Vector3(0.0, 6.15, 0.1), Vector3(0.75, 0.78, 0.75),
])
var OAK_PUFFS: PackedVector3Array = PackedVector3Array([
	Vector3(0.0, 5.2, 0.0), Vector3(1.55, 1.25, 1.55), Vector3(1.45, 4.35, 0.72), Vector3(1.28, 1.05, 1.28), Vector3(-1.38, 4.45, 0.62), Vector3(1.26, 1.04, 1.26), Vector3(-0.15, 4.5, -1.42), Vector3(1.28, 1.06, 1.28),
	Vector3(1.15, 5.1, -0.85), Vector3(1.18, 1.0, 1.18), Vector3(-1.12, 5.05, -0.88), Vector3(1.16, 0.98, 1.16), Vector3(0.22, 4.3, 1.48), Vector3(1.22, 0.98, 1.22), Vector3(0.85, 5.75, 0.35), Vector3(1.12, 0.96, 1.12),
	Vector3(-0.82, 5.7, 0.32), Vector3(1.1, 0.95, 1.1), Vector3(0.0, 5.85, -0.75), Vector3(1.08, 0.95, 1.08), Vector3(1.92, 3.85, -0.12), Vector3(0.98, 0.85, 0.98), Vector3(-1.85, 3.9, -0.18), Vector3(0.96, 0.84, 0.96),
	Vector3(-0.65, 3.85, 1.25), Vector3(0.96, 0.82, 0.96), Vector3(0.05, 6.25, 0.02), Vector3(1.05, 0.92, 1.05),
])
var BUSH_PUFFS: PackedVector3Array = PackedVector3Array([
	Vector3(0.0, 0.58, 0.0), Vector3(0.85, 0.66, 0.85), Vector3(0.58, 0.42, 0.28), Vector3(0.62, 0.52, 0.62), Vector3(-0.56, 0.44, 0.32), Vector3(0.60, 0.50, 0.60),
	Vector3(0.15, 0.40, -0.58), Vector3(0.62, 0.48, 0.62), Vector3(-0.32, 0.42, -0.45), Vector3(0.56, 0.46, 0.56),
])

func _ready() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = RNG_SEED
	var fp: Vector3 = TerrainData.get_farmstead_pos()
	var farm_xz: Vector2 = Vector2(fp.x, fp.z)
	var trail_pts: PackedVector3Array = TerrainData.get_trail_points()
	var placed: PackedVector2Array = PackedVector2Array()
	var hazard_body: StaticBody3D = StaticBody3D.new()
	hazard_body.name = "TreeTrunkColliders"
	hazard_body.add_to_group("hazard")
	add_child(hazard_body)
	var vcol_mat: StandardMaterial3D = _make_mat(false)
	var pine_mat: StandardMaterial3D = _make_mat(true)
	var birch_limbs: Array = [[Vector3(0.0, -0.3, 0.0), Vector3(0.05, 4.7, 0.0), 0.17, 0.09, 6, 7], [Vector3(0.02, 2.5, 0.0), Vector3(0.85, 4.65, 0.45), 0.09, 0.05, 5, 4], [Vector3(0.03, 3.0, 0.0), Vector3(-0.78, 4.9, -0.52), 0.08, 0.045, 5, 4]]
	var pine_limbs: Array = [[Vector3(0.0, -0.3, 0.0), Vector3(0.0, 6.4, 0.0), 0.25, 0.06, 6, 3]]
	var oak_limbs: Array = [[Vector3(0.0, -0.35, 0.0), Vector3(0.12, 2.75, -0.06), 0.38, 0.24, 7, 3], [Vector3(0.08, 2.35, -0.04), Vector3(1.35, 4.05, 0.65), 0.20, 0.10, 5, 2], [Vector3(0.08, 2.45, -0.04), Vector3(-1.25, 4.15, 0.55), 0.19, 0.10, 5, 2], [Vector3(0.08, 2.55, -0.04), Vector3(-0.12, 4.25, -1.30), 0.19, 0.10, 5, 2]]
	_scatter_trees(rng, trail_pts, farm_xz, placed, hazard_body, "Birch", 100, _build_trunk(birch_limbs, Color("#EAE8E2"), Color("#242629"), true), _build_puff_mesh(BIRCH_PUFFS, Color("#295717"), Color("#538A28"), 3.7, 6.6, 0.0), vcol_mat, vcol_mat, 0.18, 4.6)
	_scatter_trees(rng, trail_pts, farm_xz, placed, hazard_body, "Pine", 130, _build_trunk(pine_limbs, Color("#2E1E14"), Color("#1E130C"), false), _build_pine_crown(), vcol_mat, pine_mat, 0.24, 4.8)
	_scatter_trees(rng, trail_pts, farm_xz, placed, hazard_body, "Oak", 80, _build_trunk(oak_limbs, Color("#3A2617"), Color("#26180E"), false), _build_puff_mesh(OAK_PUFFS, Color("#14320F"), Color("#3B6E1D"), 3.1, 6.9, 0.0), vcol_mat, vcol_mat, 0.34, 4.0)
	_scatter_bushes(rng, trail_pts, farm_xz, placed, vcol_mat)
	_scatter_stones(rng, trail_pts, farm_xz, placed, vcol_mat)

func _scatter_trees(rng: RandomNumberGenerator, trail_pts: PackedVector3Array, farm_xz: Vector2, placed: PackedVector2Array, hazard_body: StaticBody3D, prefix: String, target: int, trunk_mesh: ArrayMesh, crown_mesh: ArrayMesh, trunk_mat: Material, crown_mat: Material, col_r: float, col_h: float) -> void:
	var xforms: Array[Transform3D] = []
	var col_shape: CylinderShape3D = CylinderShape3D.new()
	col_shape.radius = col_r
	col_shape.height = col_h
	var attempts: int = 0
	var corridor_quota: int = int(float(target) * 0.58)
	while xforms.size() < target and attempts < target * 45:
		attempts += 1
		var pt: Vector2 = _pick_candidate(rng, trail_pts, xforms.size() < corridor_quota, TRAIL_TREE_CLEAR + 0.3, TRAIL_TREE_CLEAR + 22.0)
		var td: float = TerrainData.get_trail_distance(pt.x, pt.y)
		if not _can_place_prop(pt.x, pt.y, td, TRAIL_TREE_CLEAR, farm_xz, placed, 4.8):
			continue
		var h: float = TerrainData.get_height(pt.x, pt.y)
		var s: float = rng.randf_range(0.84, 1.28)
		var sy: float = s * rng.randf_range(0.92, 1.15)
		xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, sy, s)), Vector3(pt.x, h, pt.y)))
		placed.append(pt)
		if td <= 48.0:
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = col_shape
			cs.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(s, sy, s)), Vector3(pt.x, h + col_h * 0.5 * sy, pt.y))
			hazard_body.add_child(cs)
	add_child(_make_mm(prefix + "Trunks", trunk_mesh, trunk_mat, xforms))
	add_child(_make_mm(prefix + "Crowns", crown_mesh, crown_mat, xforms))

func _scatter_bushes(rng: RandomNumberGenerator, trail_pts: PackedVector3Array, farm_xz: Vector2, placed: PackedVector2Array, mat: Material) -> void:
	var xforms: Array[Transform3D] = []
	var attempts: int = 0
	while xforms.size() < 115 and attempts < 4600:
		attempts += 1
		var pt: Vector2 = _pick_candidate(rng, trail_pts, xforms.size() < 65, TerrainData.TRAIL_HALF_WIDTH + 2.4, TRAIL_TREE_CLEAR + 18.0)
		var td: float = TerrainData.get_trail_distance(pt.x, pt.y)
		if not _can_place_prop(pt.x, pt.y, td, TerrainData.TRAIL_HALF_WIDTH + 2.2, farm_xz, placed, 2.4):
			continue
		var h: float = TerrainData.get_height(pt.x, pt.y)
		var n: Vector3 = TerrainData.get_normal(pt.x, pt.y)
		var s: float = rng.randf_range(0.75, 1.35)
		xforms.append(Transform3D(_align_to_normal(n, rng.randf_range(0.0, TAU), Vector3(s, s * rng.randf_range(0.8, 1.15), s)), Vector3(pt.x, h - 0.08, pt.y)))
		placed.append(pt)
	add_child(_make_mm("ForestBushes", _build_puff_mesh(BUSH_PUFFS, Color("#224B16"), Color("#3A6E20"), 0.05, 1.15, 0.0), mat, xforms))

func _scatter_stones(rng: RandomNumberGenerator, trail_pts: PackedVector3Array, farm_xz: Vector2, placed: PackedVector2Array, mat: Material) -> void:
	var xforms: Array[Transform3D] = []
	var attempts: int = 0
	while xforms.size() < 170 and attempts < 6800:
		attempts += 1
		var is_pebble: bool = xforms.size() < 105
		var pt: Vector2 = _pick_candidate(rng, trail_pts, is_pebble, TerrainData.TRAIL_HALF_WIDTH + 0.35, TerrainData.TRAIL_HALF_WIDTH + 2.8)
		var td: float = TerrainData.get_trail_distance(pt.x, pt.y)
		var min_clear: float = TerrainData.TRAIL_HALF_WIDTH + 0.35 if is_pebble else TRAIL_TREE_CLEAR
		if not _can_place_prop(pt.x, pt.y, td, min_clear, farm_xz, placed, 1.4 if is_pebble else 3.0):
			continue
		var h: float = TerrainData.get_height(pt.x, pt.y)
		var n: Vector3 = TerrainData.get_normal(pt.x, pt.y)
		if not is_pebble and not (h < WATER_PROP_CLEAR + 3.0 or n.y < 0.90) and attempts < 5600:
			continue
		var sx: float = rng.randf_range(0.22, 0.52) if is_pebble else rng.randf_range(0.75, 1.85)
		var sy: float = sx * rng.randf_range(0.48, 0.78)
		xforms.append(Transform3D(_align_to_normal(n, rng.randf_range(0.0, TAU), Vector3(sx, sy, sx * rng.randf_range(0.75, 1.2))), Vector3(pt.x, h - sy * 0.22, pt.y)))
		placed.append(pt)
	add_child(_make_mm("TrailStones", _build_puff_mesh(PackedVector3Array([Vector3.ZERO, Vector3.ONE]), Color("#393D42"), Color("#545A5E"), -0.7, 0.7, 0.22), mat, xforms))

func _pick_candidate(rng: RandomNumberGenerator, trail_pts: PackedVector3Array, near_trail: bool, min_off: float, max_off: float) -> Vector2:
	if near_trail and not trail_pts.is_empty():
		var tp: Vector3 = trail_pts[rng.randi() % trail_pts.size()]
		var ang: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(min_off, max_off)
		return Vector2(clampf(tp.x + cos(ang) * dist, -WORLD_LIMIT, WORLD_LIMIT), clampf(tp.z + sin(ang) * dist, -WORLD_LIMIT, WORLD_LIMIT))
	return Vector2(rng.randf_range(-WORLD_LIMIT, WORLD_LIMIT), rng.randf_range(-WORLD_LIMIT, WORLD_LIMIT))

func _can_place_prop(x: float, z: float, td: float, trail_clear: float, farm_xz: Vector2, placed: PackedVector2Array, min_dist: float) -> bool:
	if td < trail_clear or Vector2(x, z).distance_to(farm_xz) < FARM_CLEAR:
		return false
	if TerrainData.get_height(x, z) < WATER_PROP_CLEAR or TerrainData.get_normal(x, z).y < MIN_PROP_NORMAL_Y:
		return false
	var min_d2: float = min_dist * min_dist
	for p: Vector2 in placed:
		if Vector2(x - p.x, z - p.y).length_squared() < min_d2:
			return false
	return true

func _build_trunk(limbs: Array, base_col: Color, band_col: Color, add_bands: bool) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l: Array in limbs:
		_add_limb(st, l[0], l[1], l[2], l[3], l[4], l[5], base_col, band_col, add_bands)
	st.generate_normals()
	return st.commit()

func _build_pine_crown() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t: int in range(6):
		var f: float = float(t) / 5.0
		var yb: float = lerpf(1.75, 5.85, f)
		var apex: Vector3 = Vector3(0.0, yb + lerpf(1.75, 1.35, f), 0.0)
		var ro: float = lerpf(2.25, 0.72, f)
		var rot: float = float(t) * 0.62
		var c_tip: Color = Color("#143817").lerp(Color("#224E1E"), clampf(f + 0.18, 0.0, 1.0))
		var c_edg: Color = Color("#143817").lerp(Color("#224E1E"), f * 0.55)
		for i: int in range(10):
			var a0: float = rot + float(i) * (TAU / 10.0)
			var a1: float = rot + float((i + 1) % 10) * (TAU / 10.0)
			var r0: float = ro if (i % 2 == 0) else ro * 0.56
			var r1: float = ro if ((i + 1) % 2 == 0) else ro * 0.56
			st.set_smooth_group(-1)
			st.set_color(c_tip)
			st.add_vertex(apex)
			st.set_color(c_edg)
			st.add_vertex(Vector3(cos(a0) * r0, yb - (0.34 if i % 2 == 0 else 0.04), sin(a0) * r0))
			st.add_vertex(Vector3(cos(a1) * r1, yb - (0.34 if (i + 1) % 2 == 0 else 0.04), sin(a1) * r1))
	st.generate_normals()
	return st.commit()

func _build_puff_mesh(pairs: PackedVector3Array, bot_col: Color, top_col: Color, y_min: float, y_max: float, deform: float) -> ArrayMesh:
	var sph: SphereMesh = SphereMesh.new()
	sph.radial_segments = 6 if deform > 0.0 else 7
	sph.rings = 3 if deform > 0.0 else 4
	var arrays: Array = sph.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idxs: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inv_span: float = 1.0 / maxf(y_max - y_min, 0.01)
	for j: int in range(0, pairs.size(), 2):
		var xf: Transform3D = Transform3D(Basis.IDENTITY.scaled(pairs[j + 1] * 2.0), pairs[j])
		for i: int in range(idxs.size()):
			var v: Vector3 = verts[idxs[i]]
			if deform > 0.0:
				var d: float = 1.0 + deform * sin(v.x * 10.6 + v.z * 7.4) * cos(v.y * 8.2 - v.x * 5.8)
				v *= Vector3(1.15 * d, 0.72 * d, 1.05 * d)
			var p: Vector3 = xf * v
			st.set_smooth_group(-1)
			st.set_color(bot_col.lerp(top_col, clampf((p.y - y_min) * inv_span, 0.0, 1.0)))
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()

func _add_limb(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, segs: int, rings: int, base_col: Color, band_col: Color, add_bands: bool) -> void:
	var axis: Vector3 = (p1 - p0).normalized()
	var sa: Vector3 = axis.cross(Vector3.RIGHT if absf(axis.dot(Vector3.UP)) > 0.92 else Vector3.UP).normalized()
	var sb: Vector3 = axis.cross(sa).normalized()
	for r: int in range(rings):
		var t0: float = float(r) / float(rings)
		var t1: float = float(r + 1) / float(rings)
		var c0: Vector3 = p0.lerp(p1, t0)
		var c1: Vector3 = p0.lerp(p1, t1)
		var rad0: float = lerpf(r0, r1, t0)
		var rad1: float = lerpf(r0, r1, t1)
		for s: int in range(segs):
			var a0: float = float(s) * (TAU / float(segs))
			var a1: float = float((s + 1) % segs) * (TAU / float(segs))
			var d0: Vector3 = sa * cos(a0) + sb * sin(a0)
			var d1: Vector3 = sa * cos(a1) + sb * sin(a1)
			var band: bool = add_bands and ((r % 2 == 1 and (s + r) % 3 == 0) or (r == 0 and s % 2 == 0))
			st.set_smooth_group(-1)
			st.set_color(band_col if band else base_col.lerp(band_col, (1.0 - t0) * 0.14))
			st.add_vertex(c0 + d0 * rad0)
			st.add_vertex(c1 + d0 * rad1)
			st.add_vertex(c1 + d1 * rad1)
			st.add_vertex(c0 + d0 * rad0)
			st.add_vertex(c1 + d1 * rad1)
			st.add_vertex(c0 + d1 * rad0)

func _make_mm(node_name: String, mesh: Mesh, mat: Material, xforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return inst

func _make_mat(double_sided: bool) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.9
	mat.metallic_specular = 0.08
	mat.vertex_color_use_as_albedo = true
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _align_to_normal(normal: Vector3, yaw: float, scale_vec: Vector3) -> Basis:
	var up: Vector3 = normal.normalized()
	var right: Vector3 = up.cross(Vector3(sin(yaw), 0.0, cos(yaw)))
	right = Vector3.RIGHT if right.length_squared() < 0.0001 else right.normalized()
	return Basis(right, up, right.cross(up).normalized()).scaled(scale_vec)
