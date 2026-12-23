extends Node3D
## Deterministic GLB foliage and countryside prop scatter via MultiMeshInstance3D.

const TerrainData = preload("res://scripts/world/terrain_data.gd")
const RNG_SEED: int = 42111
const WORLD_LIMIT: float = TerrainData.WORLD_HALF_SIZE - 8.0
const TRAIL_TREE_CLEAR: float = TerrainData.TRAIL_HALF_WIDTH + 3.8
const HERO_TRAIL_MAX: float = 24.0
const FOREST_TRAIL_MIN: float = 18.0
const COLLIDER_TRAIL_MAX: float = 45.0
const FARM_CLEAR: float = 16.0
const WATER_PROP_CLEAR: float = TerrainData.WATER_LEVEL + 0.5
const MIN_PROP_NORMAL_Y: float = 0.78
const SINK_Y: float = 0.15

const MODEL_BIRCH_Q: String = "res://assets/models/tree_birch_q.glb"
const MODEL_OAK_Q: String = "res://assets/models/tree_oak_q.glb"
const MODEL_PINE_Q: String = "res://assets/models/tree_pine_q.glb"
const MODEL_PINE_K: String = "res://assets/models/pine_kenney.glb"
const MODEL_OAK_K: String = "res://assets/models/oak_kenney.glb"
const MODEL_BUSH_Q: String = "res://assets/models/bush_q.glb"
const MODEL_ROCK_K: String = "res://assets/models/rock_kenney.glb"
const MODEL_STUMP: String = "res://assets/models/stump.glb"
const MODEL_LOG_STACK: String = "res://assets/models/log_stack.glb"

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
	_scatter_hero_trees(rng, trail_pts, farm_xz, placed, hazard_body)
	_scatter_forest_trees(rng, trail_pts, farm_xz, placed, hazard_body)
	_scatter_ground_props(rng, trail_pts, farm_xz, placed)

func _scatter_hero_trees(rng: RandomNumberGenerator, trail_pts: PackedVector3Array, farm_xz: Vector2, placed: PackedVector2Array, hazard_body: StaticBody3D) -> void:
	_scatter_tree_group(rng, trail_pts, farm_xz, placed, hazard_body, "HeroBirch", MODEL_BIRCH_Q, 18, TRAIL_TREE_CLEAR, HERO_TRAIL_MAX, true, 0.88, 1.16, 5.2, 0.24, 4.8, 115.0)
	_scatter_tree_group(rng, trail_pts, farm_xz, placed, hazard_body, "HeroOak", MODEL_OAK_Q, 18, TRAIL_TREE_CLEAR, HERO_TRAIL_MAX, true, 0.86, 1.14, 5.6, 0.32, 4.6, 115.0)
	_scatter_tree_group(rng, trail_pts, farm_xz, placed, hazard_body, "HeroPine", MODEL_PINE_Q, 20, TRAIL_TREE_CLEAR, HERO_TRAIL_MAX, true, 0.88, 1.18, 5.0, 0.26, 5.2, 115.0)

func _scatter_forest_trees(rng: RandomNumberGenerator, trail_pts: PackedVector3Array, farm_xz: Vector2, placed: PackedVector2Array, hazard_body: StaticBody3D) -> void:
	var max_td: float = WORLD_LIMIT * 2.5
	_scatter_tree_group(rng, trail_pts, farm_xz, placed, hazard_body, "ForestPine", MODEL_PINE_K, 90, FOREST_TRAIL_MIN, max_td, false, 1.1, 1.6, 5.0, 0.24, 4.8, 175.0)
	_scatter_tree_group(rng, trail_pts, farm_xz, placed, hazard_body, "ForestOak", MODEL_OAK_K, 65, FOREST_TRAIL_MIN, max_td, false, 1.1, 1.55, 5.2, 0.30, 4.2, 175.0)

func _scatter_ground_props(rng: RandomNumberGenerator, trail_pts: PackedVector3Array, farm_xz: Vector2, placed: PackedVector2Array) -> void:
	_scatter_prop_group(rng, trail_pts, farm_xz, placed, "ForestBushes", MODEL_BUSH_Q, 42, 0.62, TRAIL_TREE_CLEAR, 26.0, 0.8, 1.3, 2.8, 75.0)
	_scatter_prop_group(rng, trail_pts, farm_xz, placed, "TerrainRocks", MODEL_ROCK_K, 100, 0.45, TRAIL_TREE_CLEAR, 24.0, 0.8, 2.2, 2.2, 80.0)
	_scatter_prop_group(rng, trail_pts, farm_xz, placed, "TreeStumps", MODEL_STUMP, 24, 0.55, TRAIL_TREE_CLEAR, 28.0, 0.85, 1.35, 2.6, 80.0)
	_scatter_prop_group(rng, trail_pts, farm_xz, placed, "LogStacks", MODEL_LOG_STACK, 14, 0.65, TRAIL_TREE_CLEAR, 26.0, 0.85, 1.25, 3.2, 80.0)

func _scatter_tree_group(rng: RandomNumberGenerator, trail_pts: PackedVector3Array, farm_xz: Vector2, placed: PackedVector2Array, hazard_body: StaticBody3D, node_name: String, res_path: String, target: int, min_td: float, max_td: float, near_trail: bool, min_s: float, max_s: float, spacing: float, col_r: float, col_h: float, vis_end: float) -> void:
	var mesh: Mesh = _extract_glb_mesh(res_path)
	if mesh == null:
		return
	var xforms: Array[Transform3D] = []
	var col_shape: CylinderShape3D = CylinderShape3D.new()
	col_shape.radius = col_r
	col_shape.height = col_h
	var attempts: int = 0
	var max_attempts: int = target * 60
	while xforms.size() < target and attempts < max_attempts:
		attempts += 1
		var pt: Vector2 = _pick_candidate(rng, trail_pts, near_trail, min_td, max_td)
		var td: float = TerrainData.get_trail_distance(pt.x, pt.y)
		if td < min_td or td > max_td:
			continue
		if not _can_place_prop(pt.x, pt.y, td, farm_xz, placed, spacing):
			continue
		var h: float = TerrainData.get_height(pt.x, pt.y)
		var s: float = rng.randf_range(min_s, max_s)
		var sy: float = s * rng.randf_range(0.92, 1.12)
		var y_pos: float = h - SINK_Y
		xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, sy, s)), Vector3(pt.x, y_pos, pt.y)))
		placed.append(pt)
		if td <= COLLIDER_TRAIL_MAX:
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = col_shape
			cs.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(s, sy, s)), Vector3(pt.x, y_pos + col_h * 0.5 * sy, pt.y))
			hazard_body.add_child(cs)
	if not xforms.is_empty():
		add_child(_make_mm(node_name, mesh, xforms, true, vis_end))

func _scatter_prop_group(rng: RandomNumberGenerator, trail_pts: PackedVector3Array, farm_xz: Vector2, placed: PackedVector2Array, node_name: String, res_path: String, target: int, near_ratio: float, min_off: float, max_off: float, min_s: float, max_s: float, spacing: float, vis_end: float) -> void:
	var mesh: Mesh = _extract_glb_mesh(res_path)
	if mesh == null:
		return
	var xforms: Array[Transform3D] = []
	var near_quota: int = int(float(target) * near_ratio)
	var attempts: int = 0
	var max_attempts: int = target * 50
	while xforms.size() < target and attempts < max_attempts:
		attempts += 1
		var pt: Vector2 = _pick_candidate(rng, trail_pts, xforms.size() < near_quota, min_off, max_off)
		var td: float = TerrainData.get_trail_distance(pt.x, pt.y)
		if not _can_place_prop(pt.x, pt.y, td, farm_xz, placed, spacing):
			continue
		var h: float = TerrainData.get_height(pt.x, pt.y)
		var n: Vector3 = TerrainData.get_normal(pt.x, pt.y)
		var s: float = rng.randf_range(min_s, max_s)
		var sy: float = s * rng.randf_range(0.85, 1.15)
		var basis: Basis = _align_to_normal(n, rng.randf_range(0.0, TAU), Vector3(s, sy, s))
		xforms.append(Transform3D(basis, Vector3(pt.x, h - SINK_Y, pt.y)))
		placed.append(pt)
	if not xforms.is_empty():
		add_child(_make_mm(node_name, mesh, xforms, false, vis_end))

func _extract_glb_mesh(res_path: String) -> Mesh:
	var res: Resource = load(res_path)
	if not (res is PackedScene):
		return null
	var inst: Node = (res as PackedScene).instantiate()
	if inst == null:
		return null
	var mi: MeshInstance3D = _find_mesh_instance(inst)
	var mesh: Mesh = mi.mesh if mi != null else null
	inst.free()
	return mesh

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = _find_mesh_instance(child)
		if found != null:
			return found
	return null

func _pick_candidate(rng: RandomNumberGenerator, trail_pts: PackedVector3Array, near_trail: bool, min_off: float, max_off: float) -> Vector2:
	if near_trail and not trail_pts.is_empty():
		var tp: Vector3 = trail_pts[rng.randi() % trail_pts.size()]
		var ang: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(min_off, max_off)
		return Vector2(clampf(tp.x + cos(ang) * dist, -WORLD_LIMIT, WORLD_LIMIT), clampf(tp.z + sin(ang) * dist, -WORLD_LIMIT, WORLD_LIMIT))
	return Vector2(rng.randf_range(-WORLD_LIMIT, WORLD_LIMIT), rng.randf_range(-WORLD_LIMIT, WORLD_LIMIT))

func _can_place_prop(x: float, z: float, td: float, farm_xz: Vector2, placed: PackedVector2Array, min_dist: float) -> bool:
	if td < TRAIL_TREE_CLEAR or Vector2(x, z).distance_to(farm_xz) < FARM_CLEAR:
		return false
	if TerrainData.get_height(x, z) < WATER_PROP_CLEAR or TerrainData.get_normal(x, z).y < MIN_PROP_NORMAL_Y:
		return false
	var min_d2: float = min_dist * min_dist
	for p: Vector2 in placed:
		if Vector2(x - p.x, z - p.y).length_squared() < min_d2:
			return false
	return true

func _make_mm(node_name: String, mesh: Mesh, xforms: Array[Transform3D], cast_shadows: bool, vis_end: float) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.visibility_range_end = vis_end
	return inst

func _align_to_normal(normal: Vector3, yaw: float, scale_vec: Vector3) -> Basis:
	var up: Vector3 = normal.normalized()
	var right: Vector3 = up.cross(Vector3(sin(yaw), 0.0, cos(yaw)))
	right = Vector3.RIGHT if right.length_squared() < 0.0001 else right.normalized()
	return Basis(right, up, right.cross(up).normalized()).scaled(scale_vec)
