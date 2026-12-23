extends RefCounted
## Deterministic mathematical terrain heightfield and closed countryside trail loop.

const WORLD_HALF_SIZE: float = 175.0
const TRAIL_HALF_WIDTH: float = 3.8
const WATER_LEVEL: float = -2.2
const BRIDGE_DECK_Y: float = WATER_LEVEL + 2.4
const BRIDGE_LENGTH: float = 20.0
const BRIDGE_WIDTH: float = 7.8
const TRAIL_BLEND_OUT: float = TRAIL_HALF_WIDTH + 6.5
const SAMPLES_PER_SEG: int = 10
const CHECKPOINT_COUNT: int = 10
const BRIDGE_SAMPLE_IDX: int = 105
const SPAWN_BACK_OFFSET: float = 6.0
const FARMSTEAD_XZ: Vector2 = Vector2(-60.0, 60.0)
const FAST_GRID: int = 128
const FAST_TD_PAD: float = 14.0

const CONTROL_POINTS: Array[Vector2] = [
	Vector2(-62.0, 80.0), Vector2(-102.0, 46.0), Vector2(-82.0, -8.0), Vector2(-86.0, -70.0),
	Vector2(-30.0, -104.0), Vector2(32.0, -80.0), Vector2(88.0, -64.0), Vector2(104.0, -8.0),
	Vector2(96.0, 52.0), Vector2(62.0, 94.0), Vector2(16.0, 94.0), Vector2(-24.0, 92.0),
]
const EAST_ROLLERS: Array[Vector4] = [
	Vector4(101.2, -32.6, 1.4, 110.0), Vector4(104.2, 10.3, 1.7, 115.0), Vector4(96.0, 52.0, 1.3, 105.0),
]

static var _cached_trail_xz: PackedVector2Array = PackedVector2Array()
static var _cached_trail_3d: PackedVector3Array = PackedVector3Array()
static var _cached_arc_lengths: PackedFloat32Array = PackedFloat32Array()
static var _cached_total_length: float = 0.0
static var _cached_bridge: Dictionary = {}
static var _cached_checkpoints: Array[Transform3D] = []
static var _fast_h: PackedFloat32Array = PackedFloat32Array()
static var _fast_td: PackedFloat32Array = PackedFloat32Array()
static var _is_initialized: bool = false

static func get_water_level() -> float:
	return WATER_LEVEL
static func get_farmstead_pos() -> Vector3:
	return Vector3(FARMSTEAD_XZ.x, get_height(FARMSTEAD_XZ.x, FARMSTEAD_XZ.y), FARMSTEAD_XZ.y)
static func get_trail_points() -> PackedVector3Array:
	_ensure_cache()
	return _cached_trail_3d
static func get_checkpoint_transforms() -> Array[Transform3D]:
	_ensure_cache()
	return _cached_checkpoints
static func get_bridge_info() -> Dictionary:
	_ensure_cache()
	return _cached_bridge
static func get_trail_distance(x: float, z: float) -> float:
	_ensure_cache()
	return _closest_trail_point(x, z).z
static func get_fast_height(x: float, z: float) -> float:
	_ensure_fast_grid()
	return _sample_fast_grid(_fast_h, x, z)
static func get_fast_trail_distance(x: float, z: float) -> float:
	_ensure_fast_grid()
	return _sample_fast_grid(_fast_td, x, z)

static func get_base_height(x: float, z: float) -> float:
	_ensure_cache()
	var h: float = 6.2 + 4.2 * sin(x * 0.016 + 0.4) * cos(z * 0.014 - 0.3)
	h += 2.6 * cos(x * 0.026 - z * 0.019 + 0.8) + 1.2 * sin(x * 0.044 + z * 0.038) + 0.45 * cos(x * 0.075 - z * 0.068)
	var dx_nw: float = x + 76.0; var dz_nw: float = z + 82.0
	h += 10.0 * exp(-(dx_nw * dx_nw + dz_nw * dz_nw) / 3800.0)
	var dx_c: float = x + 16.0; var dz_c: float = z + 6.0
	h += 14.5 * exp(-(dx_c * dx_c + dz_c * dz_c) / 680.0)
	var creek_mask: float = smoothstep(-35.0, 25.0, z)
	var d_creek: float = absf(x - _creek_center_x(z))
	h = lerpf(h, 0.4, (1.0 - smoothstep(14.0, 48.0, d_creek)) * creek_mask * 0.85)
	h = lerpf(h, WATER_LEVEL - 1.6, (1.0 - smoothstep(3.0, 9.5, d_creek)) * creek_mask)
	return lerpf(h, 5.2, 1.0 - smoothstep(11.0, 23.0, Vector2(x, z).distance_to(FARMSTEAD_XZ)))

static func get_height(x: float, z: float) -> float:
	_ensure_cache()
	var base_h: float = get_base_height(x, z)
	var closest: Vector3 = _closest_trail_point(x, z)
	if closest.z >= TRAIL_BLEND_OUT:
		return base_h
	var center_h: float = _trail_center_height(closest.x, closest.y)
	return lerpf(base_h, center_h, 1.0 - smoothstep(TRAIL_HALF_WIDTH * 0.9, TRAIL_BLEND_OUT, closest.z))

static func get_normal(x: float, z: float) -> Vector3:
	const EPS: float = 0.6
	var hx: float = get_height(x + EPS, z) - get_height(x - EPS, z)
	var hz: float = get_height(x, z + EPS) - get_height(x, z - EPS)
	var n: Vector3 = Vector3(-hx, 2.0 * EPS, -hz)
	return n.normalized() if n.length_squared() >= 0.000001 else Vector3.UP

static func get_fast_normal(x: float, z: float) -> Vector3:
	_ensure_fast_grid()
	const EPS: float = 1.4
	var hx: float = _sample_fast_grid(_fast_h, x + EPS, z) - _sample_fast_grid(_fast_h, x - EPS, z)
	var hz: float = _sample_fast_grid(_fast_h, x, z + EPS) - _sample_fast_grid(_fast_h, x, z - EPS)
	var n: Vector3 = Vector3(-hx, 2.0 * EPS, -hz)
	return n.normalized() if n.length_squared() >= 0.000001 else Vector3.UP

static func get_surface_type(x: float, z: float) -> String:
	_ensure_cache()
	var c: Vector3 = _cached_bridge["center"]
	var fwd: Vector3 = _cached_bridge["forward"]
	var rel: Vector2 = Vector2(x - c.x, z - c.z)
	if absf(rel.dot(Vector2(fwd.x, fwd.z))) <= float(_cached_bridge["length"]) * 0.5 and absf(rel.dot(Vector2(-fwd.z, fwd.x))) <= float(_cached_bridge["width"]) * 0.5:
		return "wood"
	if get_trail_distance(x, z) <= TRAIL_HALF_WIDTH:
		return "dirt"
	return "rock" if get_normal(x, z).y < 0.78 else "grass"

static func get_spawn_transform() -> Transform3D:
	_ensure_cache()
	var sample: Dictionary = _sample_trail_at_dist(fposmod(-SPAWN_BACK_OFFSET, maxf(_cached_total_length, 1.0)))
	var pos_xz: Vector2 = sample["pos"]
	var fwd_xz: Vector2 = sample["fwd"]
	return _make_trail_transform(Vector3(pos_xz.x, get_height(pos_xz.x, pos_xz.y) + 0.75, pos_xz.y), Vector3(fwd_xz.x, 0.0, fwd_xz.y))

static func _ensure_cache() -> void:
	if _is_initialized:
		return
	var n: int = CONTROL_POINTS.size()
	var count: int = n * SAMPLES_PER_SEG
	_cached_trail_xz.resize(count)
	for i: int in range(n):
		var p0: Vector2 = CONTROL_POINTS[(i - 1 + n) % n]; var p1: Vector2 = CONTROL_POINTS[i]
		var p2: Vector2 = CONTROL_POINTS[(i + 1) % n]; var p3: Vector2 = CONTROL_POINTS[(i + 2) % n]
		for s: int in range(SAMPLES_PER_SEG):
			_cached_trail_xz[i * SAMPLES_PER_SEG + s] = _catmull_rom(p0, p1, p2, p3, float(s) / float(SAMPLES_PER_SEG))
	_cached_arc_lengths.resize(count + 1)
	_cached_arc_lengths[0] = 0.0
	for i: int in range(count):
		_cached_arc_lengths[i + 1] = _cached_arc_lengths[i] + _cached_trail_xz[i].distance_to(_cached_trail_xz[(i + 1) % count])
	_cached_total_length = maxf(_cached_arc_lengths[count], 1.0)
	var b_idx: int = BRIDGE_SAMPLE_IDX % count
	var b_pt: Vector2 = _cached_trail_xz[b_idx]
	var b_tan: Vector2 = _cached_trail_xz[(b_idx + 1) % count] - _cached_trail_xz[(b_idx - 1 + count) % count]
	var b_fwd: Vector2 = b_tan.normalized() if b_tan.length_squared() > 0.0001 else Vector2(-1.0, 0.0)
	_cached_bridge = {"center": Vector3(b_pt.x, BRIDGE_DECK_Y, b_pt.y), "forward": Vector3(b_fwd.x, 0.0, b_fwd.y), "length": BRIDGE_LENGTH, "width": BRIDGE_WIDTH}
	_is_initialized = true
	_cached_trail_3d.resize(count)
	for i: int in range(count):
		var pt: Vector2 = _cached_trail_xz[i]
		_cached_trail_3d[i] = Vector3(pt.x, get_height(pt.x, pt.y), pt.y)
	_build_checkpoints()

static func _ensure_fast_grid() -> void:
	if not _fast_h.is_empty():
		return
	_ensure_cache()
	var total: int = FAST_GRID * FAST_GRID
	_fast_td.resize(total); _fast_td.fill(99.0)
	var span: float = WORLD_HALF_SIZE * 2.0; var max_i: int = FAST_GRID - 1
	var step: float = span / float(max_i); var inv_step: float = float(max_i) / span
	var count: int = _cached_trail_xz.size()
	for i: int in range(count):
		var a: Vector2 = _cached_trail_xz[i]; var b: Vector2 = _cached_trail_xz[(i + 1) % count]
		var x0: int = maxi(0, int(floor((minf(a.x, b.x) - FAST_TD_PAD + WORLD_HALF_SIZE) * inv_step)))
		var x1: int = mini(max_i, int(ceil((maxf(a.x, b.x) + FAST_TD_PAD + WORLD_HALF_SIZE) * inv_step)))
		var z0: int = maxi(0, int(floor((minf(a.y, b.y) - FAST_TD_PAD + WORLD_HALF_SIZE) * inv_step)))
		var z1: int = mini(max_i, int(ceil((maxf(a.y, b.y) + FAST_TD_PAD + WORLD_HALF_SIZE) * inv_step)))
		var dx: float = b.x - a.x; var dz: float = b.y - a.y; var l2: float = dx * dx + dz * dz
		for iz: int in range(z0, z1 + 1):
			var wz: float = -WORLD_HALF_SIZE + float(iz) * step; var row: int = iz * FAST_GRID
			for ix: int in range(x0, x1 + 1):
				var wx: float = -WORLD_HALF_SIZE + float(ix) * step
				var t: float = clampf(((wx - a.x) * dx + (wz - a.y) * dz) / l2, 0.0, 1.0) if l2 > 0.000001 else 0.0
				var ex: float = wx - (a.x + dx * t); var ez: float = wz - (a.y + dz * t)
				var d: float = sqrt(ex * ex + ez * ez)
				if d < _fast_td[row + ix]:
					_fast_td[row + ix] = d
	_fast_h.resize(total)
	for iz: int in range(FAST_GRID):
		var wz: float = -WORLD_HALF_SIZE + float(iz) * step; var row: int = iz * FAST_GRID
		for ix: int in range(FAST_GRID):
			var wx: float = -WORLD_HALF_SIZE + float(ix) * step; var idx: int = row + ix
			_fast_h[idx] = get_base_height(wx, wz) if _fast_td[idx] >= TRAIL_BLEND_OUT else get_height(wx, wz)

static func _sample_fast_grid(grid: PackedFloat32Array, x: float, z: float) -> float:
	var max_i: int = FAST_GRID - 1
	var gx: float = clampf((x + WORLD_HALF_SIZE) / (WORLD_HALF_SIZE * 2.0) * float(max_i), 0.0, float(max_i))
	var gz: float = clampf((z + WORLD_HALF_SIZE) / (WORLD_HALF_SIZE * 2.0) * float(max_i), 0.0, float(max_i))
	var ix: int = mini(int(gx), max_i - 1); var iz: int = mini(int(gz), max_i - 1)
	var fx: float = gx - float(ix); var fz: float = gz - float(iz)
	var r0: int = iz * FAST_GRID + ix; var r1: int = r0 + FAST_GRID
	return lerpf(lerpf(grid[r0], grid[r0 + 1], fx), lerpf(grid[r1], grid[r1 + 1], fx), fz)

static func _build_checkpoints() -> void:
	_cached_checkpoints.clear()
	var step: float = _cached_total_length / float(CHECKPOINT_COUNT)
	for i: int in range(CHECKPOINT_COUNT):
		var sample: Dictionary = _sample_trail_at_dist(step * float(i))
		var p: Vector2 = sample["pos"]; var f: Vector2 = sample["fwd"]
		_cached_checkpoints.append(_make_trail_transform(Vector3(p.x, get_height(p.x, p.y), p.y), Vector3(f.x, 0.0, f.y)))

static func _sample_trail_at_dist(target_dist: float) -> Dictionary:
	var count: int = _cached_trail_xz.size()
	var d: float = fposmod(target_dist, _cached_total_length)
	for i: int in range(count):
		var d0: float = _cached_arc_lengths[i]; var d1: float = _cached_arc_lengths[i + 1]
		if d <= d1 or i == count - 1:
			var t: float = clampf((d - d0) / maxf(d1 - d0, 0.0001), 0.0, 1.0)
			var a: Vector2 = _cached_trail_xz[i]; var b: Vector2 = _cached_trail_xz[(i + 1) % count]
			var diff: Vector2 = b - a
			return {"pos": a.lerp(b, t), "fwd": diff.normalized() if diff.length_squared() > 0.0001 else Vector2(0.0, -1.0)}
	return {"pos": _cached_trail_xz[0], "fwd": Vector2(0.0, -1.0)}

static func _closest_trail_point(x: float, z: float) -> Vector3:
	var count: int = _cached_trail_xz.size()
	var best_d2: float = INF; var best_x: float = 0.0; var best_z: float = 0.0
	for i: int in range(count):
		var a: Vector2 = _cached_trail_xz[i]; var b: Vector2 = _cached_trail_xz[(i + 1) % count]
		var dx: float = b.x - a.x; var dz: float = b.y - a.y; var l2: float = dx * dx + dz * dz
		var t: float = clampf(((x - a.x) * dx + (z - a.y) * dz) / l2, 0.0, 1.0) if l2 > 0.000001 else 0.0
		var px: float = a.x + dx * t; var pz: float = a.y + dz * t
		var d2: float = (x - px) * (x - px) + (z - pz) * (z - pz)
		if d2 < best_d2:
			best_d2 = d2; best_x = px; best_z = pz
	return Vector3(best_x, best_z, sqrt(best_d2))

static func _trail_center_height(cx: float, cz: float) -> float:
	var h: float = get_base_height(cx, cz)
	for r: Vector4 in EAST_ROLLERS:
		var dx: float = cx - r.x; var dz: float = cz - r.y
		h += r.z * exp(-(dx * dx + dz * dz) / maxf(r.w, 1.0))
	var bc: Vector3 = _cached_bridge["center"]
	return lerpf(h, BRIDGE_DECK_Y, 1.0 - smoothstep(BRIDGE_LENGTH * 0.5, BRIDGE_LENGTH * 0.5 + 22.0, Vector2(cx - bc.x, cz - bc.z).length()))

static func _creek_center_x(z: float) -> float:
	var bc: Vector3 = _cached_bridge["center"]
	return bc.x + 24.0 * sin((bc.z - z) * 0.015)

static func _catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2: float = t * t; var t3: float = t2 * t
	return 0.5 * (2.0 * p1 + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

static func _make_trail_transform(origin: Vector3, forward_dir: Vector3) -> Transform3D:
	var fwd: Vector3 = forward_dir.normalized() if forward_dir.length_squared() > 0.0001 else Vector3.FORWARD
	var right: Vector3 = fwd.cross(Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(right, right.cross(fwd).normalized(), -fwd), origin)
