extends Node3D

const TerrainData = preload("res://scripts/world/terrain_data.gd")

## Cycles Sunny, Sunset, and Rainstorm presets with smooth sky, fog, and particle transitions.

const TRANSITION_DURATION: float = 2.5
const FOLLOW_LERP_SPEED: float = 10.0
const COLOR_KEYS: Array[String] = ["sky_top", "sky_horizon", "ground_horizon", "ground_bottom", "sun_color", "fog_color", "ambient_color"]
const FLOAT_KEYS: Array[String] = ["sun_energy", "fog_density", "fog_aerial", "ambient_sky", "ambient_energy", "glow_intensity", "glow_bloom"]

const PRESETS: Array[Dictionary] = [
	{
		"name": "Sunny", "is_dark": false, "is_rain": false,
		"sky_top": Color(0.18, 0.43, 0.82), "sky_horizon": Color(0.66, 0.80, 0.92),
		"ground_horizon": Color(0.46, 0.62, 0.44), "ground_bottom": Color(0.15, 0.28, 0.12),
		"sun_color": Color(1.0, 0.95, 0.82), "sun_energy": 1.02, "sun_rot": Vector3(-42.0, -35.0, 0.0),
		"fog_color": Color(0.68, 0.79, 0.89), "fog_density": 0.0014, "fog_aerial": 0.30,
		"ambient_color": Color(0.24, 0.36, 0.52), "ambient_sky": 0.42, "ambient_energy": 0.72,
		"glow_intensity": 0.25, "glow_bloom": 0.03,
	},
	{
		"name": "Sunset", "is_dark": true, "is_rain": false,
		"sky_top": Color(0.14, 0.20, 0.44), "sky_horizon": Color(0.88, 0.46, 0.24),
		"ground_horizon": Color(0.48, 0.28, 0.20), "ground_bottom": Color(0.14, 0.10, 0.12),
		"sun_color": Color(1.0, 0.58, 0.28), "sun_energy": 0.94, "sun_rot": Vector3(-14.0, -68.0, 0.0),
		"fog_color": Color(0.76, 0.44, 0.26), "fog_density": 0.0024, "fog_aerial": 0.35,
		"ambient_color": Color(0.32, 0.22, 0.30), "ambient_sky": 0.38, "ambient_energy": 0.52,
		"glow_intensity": 0.36, "glow_bloom": 0.06,
	},
	{
		"name": "Rainstorm", "is_dark": true, "is_rain": true,
		"sky_top": Color(0.10, 0.14, 0.22), "sky_horizon": Color(0.22, 0.28, 0.38),
		"ground_horizon": Color(0.16, 0.21, 0.26), "ground_bottom": Color(0.08, 0.11, 0.15),
		"sun_color": Color(0.58, 0.68, 0.84), "sun_energy": 0.46, "sun_rot": Vector3(-34.0, -25.0, 0.0),
		"fog_color": Color(0.26, 0.33, 0.43), "fog_density": 0.0046, "fog_aerial": 0.32,
		"ambient_color": Color(0.18, 0.24, 0.34), "ambient_sky": 0.35, "ambient_energy": 0.44,
		"glow_intensity": 0.24, "glow_bloom": 0.04,
	},
]

var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _rain_particles: CPUParticles3D
var _ripple_particles: CPUParticles3D
var _mote_particles: CPUParticles3D

var _preset_idx: int = 0
var _transition_t: float = 1.0
var _from_state: Dictionary = {}
var _current_state: Dictionary = {}
var _bike_pos: Vector3 = Vector3.ZERO
var _follow_pos: Vector3 = Vector3.ZERO
var _has_bike_pos: bool = false

func _ready() -> void:
	_resolve_world_nodes()
	_build_particles()
	_current_state = PRESETS[0].duplicate()
	_from_state = _current_state.duplicate()
	_apply_visual_state(_current_state)
	_apply_particle_mode(PRESETS[0])
	if GameEvents.has_signal("bike_dynamics_updated"):
		GameEvents.bike_dynamics_updated.connect(_on_bike_dynamics_updated)
	call_deferred("_emit_current_weather")

func _process(delta: float) -> void:
	if InputController.weather_just_pressed:
		_cycle_preset()
	if _transition_t < 1.0:
		_transition_t = minf(_transition_t + delta / TRANSITION_DURATION, 1.0)
		_current_state = _lerp_state(_from_state, PRESETS[_preset_idx], smoothstep(0.0, 1.0, _transition_t))
		_apply_visual_state(_current_state)
	_update_particle_follow(delta)

func _resolve_world_nodes() -> void:
	_world_env = get_node_or_null("../WorldEnvironment") as WorldEnvironment
	_sun = get_node_or_null("../DirectionalLight3D") as DirectionalLight3D
	if _sun != null:
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		_sun.directional_shadow_max_distance = 70.0
		_sun.directional_shadow_blend_splits = false
	if _world_env == null:
		return
	if _world_env.environment == null:
		_world_env.environment = Environment.new()
	_env = _world_env.environment
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 0.92
	_env.fog_enabled = true
	_env.glow_enabled = false
	if _env.sky == null:
		_env.sky = Sky.new()
	if _env.sky.sky_material is ProceduralSkyMaterial:
		_sky_mat = _env.sky.sky_material as ProceduralSkyMaterial
	else:
		_sky_mat = ProceduralSkyMaterial.new()
		_env.sky.sky_material = _sky_mat

func _cycle_preset() -> void:
	_from_state = _current_state.duplicate()
	_preset_idx = (_preset_idx + 1) % PRESETS.size()
	_transition_t = 0.0
	_apply_particle_mode(PRESETS[_preset_idx])
	_emit_current_weather()

func _emit_current_weather() -> void:
	var preset: Dictionary = PRESETS[_preset_idx]
	GameEvents.weather_changed.emit(String(preset["name"]), bool(preset["is_dark"]), bool(preset["is_rain"]))

func _on_bike_dynamics_updated(
	_fc: float, _rc: float, _st: float, _ln: float,
	_dr: float, _br: bool, world_pos: Vector3, _hdg: float
) -> void:
	_bike_pos = world_pos
	if not _has_bike_pos:
		_follow_pos = world_pos
		_has_bike_pos = true

func _update_particle_follow(delta: float) -> void:
	if not _has_bike_pos:
		return
	_follow_pos = _follow_pos.lerp(_bike_pos, clampf(delta * FOLLOW_LERP_SPEED, 0.0, 1.0))
	var ground_y: float = TerrainData.get_fast_height(_follow_pos.x, _follow_pos.z)
	_rain_particles.global_position = Vector3(_follow_pos.x, _follow_pos.y + 13.0, _follow_pos.z)
	_ripple_particles.global_position = Vector3(_follow_pos.x, ground_y + 0.08, _follow_pos.z)
	_mote_particles.global_position = Vector3(_follow_pos.x, _follow_pos.y + 2.5, _follow_pos.z)

func _lerp_state(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out: Dictionary = {"sun_rot": (a["sun_rot"] as Vector3).lerp(b["sun_rot"] as Vector3, t)}
	for k: String in COLOR_KEYS:
		out[k] = (a[k] as Color).lerp(b[k] as Color, t)
	for k: String in FLOAT_KEYS:
		out[k] = lerpf(float(a[k]), float(b[k]), t)
	return out

func _apply_visual_state(s: Dictionary) -> void:
	if _sky_mat != null:
		_sky_mat.sky_top_color = s["sky_top"] as Color
		_sky_mat.sky_horizon_color = s["sky_horizon"] as Color
		_sky_mat.ground_horizon_color = s["ground_horizon"] as Color
		_sky_mat.ground_bottom_color = s["ground_bottom"] as Color
	if _env != null:
		_env.fog_light_color = s["fog_color"] as Color
		_env.fog_density = float(s["fog_density"])
		_env.fog_aerial_perspective = float(s["fog_aerial"])
		_env.ambient_light_color = s["ambient_color"] as Color
		_env.ambient_light_sky_contribution = float(s["ambient_sky"])
		_env.ambient_light_energy = float(s["ambient_energy"])
		_env.glow_enabled = false
		_env.glow_intensity = float(s["glow_intensity"])
		_env.glow_bloom = float(s["glow_bloom"])
	if _sun != null:
		_sun.light_color = s["sun_color"] as Color
		_sun.light_energy = float(s["sun_energy"])
		_sun.rotation_degrees = s["sun_rot"] as Vector3

func _apply_particle_mode(preset: Dictionary) -> void:
	var is_rain: bool = bool(preset["is_rain"])
	_rain_particles.emitting = is_rain
	_ripple_particles.emitting = is_rain
	_mote_particles.emitting = not is_rain

func _build_particles() -> void:
	_rain_particles = _create_rain_particles()
	_ripple_particles = _create_ripple_particles()
	_mote_particles = _create_mote_particles()
	add_child(_rain_particles)
	add_child(_ripple_particles)
	add_child(_mote_particles)

func _make_box_emitter(node_name: String, count: int, life: float, extents: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.amount = count
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	return p

func _create_rain_particles() -> CPUParticles3D:
	var p: CPUParticles3D = _make_box_emitter("RainStreaks", 180, 0.85, Vector3(16.0, 2.0, 16.0))
	p.direction = Vector3(0.22, -1.0, 0.14).normalized()
	p.spread = 3.0
	p.gravity = Vector3(1.8, -14.0, 1.0)
	p.initial_velocity_min = 19.0
	p.initial_velocity_max = 24.0
	p.particle_flag_align_y = true
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.025, 0.95, 0.025)
	mesh.material = _make_unshaded_mat(Color(0.76, 0.85, 0.96, 0.48), false)
	p.mesh = mesh
	return p

func _create_ripple_particles() -> CPUParticles3D:
	var p: CPUParticles3D = _make_box_emitter("PuddleRipples", 64, 0.55, Vector3(11.0, 0.05, 11.0))
	p.gravity = Vector3.ZERO
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.25))
	curve.add_point(Vector2(1.0, 1.75))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(0.82, 0.9, 1.0, 0.5))
	grad.set_color(1, Color(0.82, 0.9, 1.0, 0.0))
	p.color_ramp = grad
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.14
	mesh.outer_radius = 0.20
	mesh.rings = 10
	mesh.ring_segments = 6
	mesh.material = _make_unshaded_mat(Color.WHITE, true)
	p.mesh = mesh
	return p

func _create_mote_particles() -> CPUParticles3D:
	var p: CPUParticles3D = _make_box_emitter("WindMotes", 72, 4.2, Vector3(14.0, 4.0, 14.0))
	p.direction = Vector3(1.0, -0.15, 0.4).normalized()
	p.spread = 32.0
	p.gravity = Vector3(0.4, -0.25, 0.15)
	p.initial_velocity_min = 1.4
	p.initial_velocity_max = 2.8
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.94, 0.68, 0.0))
	grad.add_point(0.25, Color(1.0, 0.92, 0.62, 0.72))
	grad.set_color(grad.get_point_count() - 1, Color(0.95, 0.85, 0.52, 0.0))
	p.color_ramp = grad
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.09, 0.02, 0.12)
	mesh.material = _make_unshaded_mat(Color.WHITE, true)
	p.mesh = mesh
	return p

func _make_unshaded_mat(albedo: Color, use_vertex_color: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = albedo
	mat.vertex_color_use_as_albedo = use_vertex_color
	return mat
