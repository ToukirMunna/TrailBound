extends Node3D

## Renders riding VFX: fading rear tire tracks, surface dust, landing bursts, and exhaust puffs.

const MAX_SEGMENTS: int = 70
const MIN_TRACK_STEP: float = 0.45
const TRACK_LIFT: float = 0.045
const REAR_TIRE_OFFSET: Vector3 = Vector3(0.0, 0.0, 0.68)
const TRACK_COLOR: Color = Color(0.24, 0.16, 0.10, 1.0)
const SURFACE_TINTS: Dictionary = {
	"dirt": [Color(0.72, 0.56, 0.38, 0.78), Color(0.56, 0.42, 0.28, 0.90)],
	"grass": [Color(0.56, 0.62, 0.38, 0.65), Color(0.42, 0.50, 0.28, 0.85)],
	"wood": [Color(0.78, 0.72, 0.60, 0.42), Color(0.64, 0.56, 0.44, 0.60)],
}

var _track_mesh: ArrayMesh
var _segments: Array[Dictionary] = []
var _ring_head: int = 0
var _ring_count: int = 0
var _last_track_pos: Vector3 = Vector3.ZERO
var _has_track_pos: bool = false
var _needs_ribbon_break: bool = true

var _dust_particles: CPUParticles3D
var _dust_mat: StandardMaterial3D
var _landing_particles: CPUParticles3D
var _landing_mat: StandardMaterial3D
var _exhaust_particles: CPUParticles3D

var _speed_kmh: float = 0.0
var _is_airborne: bool = false
var _drift: float = 0.0
var _braking: bool = false

func _ready() -> void:
	_segments.resize(MAX_SEGMENTS)
	_setup_tire_track_ribbon()
	_setup_particles()
	_apply_surface_tint("dirt")
	GameEvents.telemetry_updated.connect(_on_telemetry_updated)
	GameEvents.bike_dynamics_updated.connect(_on_bike_dynamics_updated)
	GameEvents.gear_changed.connect(_on_gear_changed)
	GameEvents.surface_changed.connect(_apply_surface_tint)
	GameEvents.landing_impact.connect(_on_landing_impact)
	GameEvents.wiped_out.connect(_on_wiped_out)
	GameEvents.respawned.connect(_on_respawned)

func _process(_delta: float) -> void:
	_update_tire_tracks()
	_update_dust_plume()

func _setup_tire_track_ribbon() -> void:
	_track_mesh = ArrayMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.98
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "RearTireTracks"
	mi.top_level = true
	mi.mesh = _track_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _setup_particles() -> void:
	_dust_mat = _make_mat(Color(0.72, 0.56, 0.38, 0.78))
	_dust_particles = _make_emitter("RearDustPlume", Vector3(0.0, 0.14, 0.78), 28, 0.65, false, _make_puff(0.16, 6, 4, _dust_mat), Vector3(0.0, 0.45, 1.0), 32.0, Vector3(0.0, 0.6, 0.0), Vector2(1.4, 3.2), Vector2(0.45, 1.85), 0.85)
	_dust_particles.randomness = 0.35
	_dust_particles.damping_min = 1.6
	_dust_particles.damping_max = 2.4

	_landing_mat = _make_mat(Color(0.56, 0.42, 0.28, 0.90))
	_landing_particles = _make_emitter("LandingDirtBurst", Vector3(0.0, 0.12, 0.15), 22, 0.52, true, _make_puff(0.10, 5, 3, _landing_mat), Vector3(0.0, 0.8, 0.0), 78.0, Vector3(0.0, -9.2, 0.0), Vector2(2.6, 5.4), Vector2(0.9, 0.35), 0.95)
	_landing_particles.explosiveness = 0.92
	_landing_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_landing_particles.emission_box_extents = Vector3(0.28, 0.06, 0.72)

	var exhaust_mat := _make_mat(Color(0.84, 0.86, 0.88, 0.50))
	_exhaust_particles = _make_emitter("ExhaustPuff", Vector3(0.16, 0.62, 0.78), 7, 0.38, true, _make_puff(0.07, 6, 4, exhaust_mat), Vector3(0.15, 0.22, 1.0), 22.0, Vector3(0.0, 1.4, 0.0), Vector2(1.6, 2.8), Vector2(0.55, 1.9), 0.65)
	_exhaust_particles.explosiveness = 0.85
	_exhaust_particles.damping_min = 2.2
	_exhaust_particles.damping_max = 3.2

func _update_tire_tracks() -> void:
	if _is_airborne:
		return
	var parent_node := get_parent() as Node3D
	var bike_xf: Transform3D = parent_node.global_transform if parent_node != null else global_transform
	var rear_pos: Vector3 = bike_xf * REAR_TIRE_OFFSET
	var step_dist: float = rear_pos.distance_to(_last_track_pos) if _has_track_pos else MIN_TRACK_STEP
	if not _needs_ribbon_break and step_dist < MIN_TRACK_STEP:
		return
	var normal: Vector3 = bike_xf.basis.y.normalized()
	if normal.y < 0.5:
		normal = Vector3.UP
	var right_dir: Vector3 = (bike_xf.basis.x - normal * bike_xf.basis.x.dot(normal)).normalized()
	if right_dir.length_squared() < 0.001:
		right_dir = Vector3.RIGHT
	var drifting: bool = _braking or absf(_drift) > 0.22
	var half_w: float = (0.34 if drifting else 0.22) * 0.5
	var center: Vector3 = rear_pos + normal * TRACK_LIFT
	var write_idx: int = (_ring_head + _ring_count) % MAX_SEGMENTS
	var is_break: bool = _needs_ribbon_break or (not _has_track_pos) or (step_dist > 6.0)
	_segments[write_idx] = {"left_pt": center - right_dir * half_w, "right_pt": center + right_dir * half_w, "alpha_weight": 0.85 if drifting else 0.72, "is_break": is_break}
	if _ring_count < MAX_SEGMENTS:
		_ring_count += 1
	else:
		_ring_head = (_ring_head + 1) % MAX_SEGMENTS
	_last_track_pos = rear_pos
	_has_track_pos = true
	_needs_ribbon_break = false
	_rebuild_track_mesh()

func _rebuild_track_mesh() -> void:
	_track_mesh.clear_surfaces()
	if _ring_count < 2:
		return
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var denom: float = float(maxi(_ring_count - 1, 1))
	var up := Vector3.UP
	for i: int in range(1, _ring_count):
		var prev: Dictionary = _segments[(_ring_head + i - 1) % MAX_SEGMENTS]
		var curr: Dictionary = _segments[(_ring_head + i) % MAX_SEGMENTS]
		if bool(curr["is_break"]):
			continue
		var c0 := Color(TRACK_COLOR.r, TRACK_COLOR.g, TRACK_COLOR.b, (float(i - 1) / denom) * float(prev["alpha_weight"]))
		var c1 := Color(TRACK_COLOR.r, TRACK_COLOR.g, TRACK_COLOR.b, (float(i) / denom) * float(curr["alpha_weight"]))
		verts.append_array(PackedVector3Array([prev["left_pt"], prev["right_pt"], curr["right_pt"], prev["left_pt"], curr["right_pt"], curr["left_pt"]]))
		normals.append_array(PackedVector3Array([up, up, up, up, up, up]))
		colors.append_array(PackedColorArray([c0, c0, c1, c0, c1, c1]))
	if verts.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	_track_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

func _update_dust_plume() -> void:
	var drift_amt: float = clampf(absf(_drift), 0.0, 1.0)
	var active: bool = (not _is_airborne) and (_speed_kmh > 10.0 or drift_amt > 0.22)
	_dust_particles.emitting = active
	if not active:
		return
	var speed_t: float = clampf((_speed_kmh - 10.0) / 70.0, 0.0, 1.0)
	var intensity: float = clampf(speed_t * 0.75 + drift_amt * 0.65, 0.15, 1.35)
	_dust_particles.speed_scale = lerpf(0.85, 1.65, clampf(intensity, 0.0, 1.0))
	_dust_particles.initial_velocity_min = 1.2 + intensity * 1.4
	_dust_particles.initial_velocity_max = 2.6 + intensity * 2.8
	_dust_particles.scale_amount_max = 1.0 + intensity * 0.65

func _apply_surface_tint(surface_type: String) -> void:
	var pair: Array = SURFACE_TINTS.get(surface_type, SURFACE_TINTS["dirt"])
	_dust_mat.albedo_color = pair[0]
	_landing_mat.albedo_color = pair[1]

func _make_emitter(node_name: String, pos: Vector3, amount: int, lifetime: float, one_shot: bool, mesh: Mesh, dir: Vector3, spread: float, grav: Vector3, vel: Vector2, scale_pts: Vector2, fade_alpha: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.position = pos
	p.local_coords = false
	p.one_shot = one_shot
	p.emitting = false
	p.amount = amount
	p.lifetime = lifetime
	p.mesh = mesh
	p.direction = dir
	p.spread = spread
	p.gravity = grav
	p.initial_velocity_min = vel.x
	p.initial_velocity_max = vel.y
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, scale_pts.x))
	curve.add_point(Vector2(1.0, scale_pts.y))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, fade_alpha))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	p.color_ramp = grad
	add_child(p)
	return p

func _make_mat(albedo: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.95
	return m

func _make_puff(radius: float, radial_segs: int, rings: int, mat: StandardMaterial3D) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = radial_segs
	mesh.rings = rings
	mesh.material = mat
	return mesh

func _on_telemetry_updated(speed_kmh: float, _rpm: float, _gear: int, is_airborne: bool) -> void:
	if is_airborne and not _is_airborne:
		_needs_ribbon_break = true
	_speed_kmh = speed_kmh
	_is_airborne = is_airborne

func _on_bike_dynamics_updated(_fc: float, _rc: float, _st: float, _ln: float, drift: float, braking: bool, _pos: Vector3, _hdg: float) -> void:
	_drift = drift
	_braking = braking

func _on_gear_changed(_new_gear: int, _is_upshift: bool) -> void:
	_exhaust_particles.restart()
	_exhaust_particles.emitting = true

func _on_landing_impact(intensity: float) -> void:
	if intensity < 0.25:
		return
	var clamped: float = clampf(intensity, 0.25, 1.5)
	_landing_particles.initial_velocity_min = 2.2 + clamped * 2.4
	_landing_particles.initial_velocity_max = 4.2 + clamped * 4.0
	_landing_particles.scale_amount_max = 0.8 + clamped * 0.7
	_landing_particles.restart()
	_landing_particles.emitting = true

func _on_wiped_out(_reason: String) -> void:
	_needs_ribbon_break = true

func _on_respawned() -> void:
	_needs_ribbon_break = true
	_has_track_pos = false
