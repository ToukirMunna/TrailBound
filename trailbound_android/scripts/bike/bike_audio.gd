extends Node

## Layered bike audio: dual-band RPM engine crossfade, surface roll, skid, wind, and SFX.

const SILENT_DB: float = -60.0
const RPM_MIN: float = 1800.0
const RPM_SPAN: float = 7200.0
const WIND_SPEED_START: float = 45.0
const WIND_SPEED_SPAN: float = 65.0

var _engine_low: AudioStreamPlayer
var _engine_high: AudioStreamPlayer
var _dirt_player: AudioStreamPlayer
var _grass_player: AudioStreamPlayer
var _skid_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _shift_player: AudioStreamPlayer
var _thud_player: AudioStreamPlayer
var _crash_player: AudioStreamPlayer

var _speed_kmh: float = 0.0
var _rpm: float = RPM_MIN
var _is_airborne: bool = false
var _air_time: float = 0.0
var _drift: float = 0.0
var _braking: bool = false
var _surface_type: String = "dirt"
var _grass_blend: float = 0.0
var _is_wiped_out: bool = false


func _ready() -> void:
	_engine_low = _make_player("res://assets/audio/engine_loop.wav", true, -12.0)
	_engine_high = _make_player("res://assets/audio/engine_high_loop.wav", true, SILENT_DB)
	_dirt_player = _make_player("res://assets/audio/dirt_loop.wav", true, SILENT_DB)
	_grass_player = _make_player("res://assets/audio/grass_loop.wav", true, SILENT_DB)
	_skid_player = _make_player("res://assets/audio/skid_loop.wav", true, SILENT_DB)
	_wind_player = _make_player("res://assets/audio/wind_loop.wav", true, SILENT_DB)
	_shift_player = _make_player("res://assets/audio/gear_shift.wav", false, -6.0)
	_thud_player = _make_player("res://assets/audio/land_thud.wav", false, -4.0)
	_crash_player = _make_player("res://assets/audio/wipeout_crash.wav", false, -2.0)

	for player: AudioStreamPlayer in [
		_engine_low, _engine_high, _dirt_player, _grass_player, _skid_player, _wind_player
	]:
		if player.stream != null:
			player.play()

	_connect_signals()


func _process(delta: float) -> void:
	if _is_airborne and not _is_wiped_out:
		_air_time += delta
	else:
		_air_time = 0.0

	_update_engine_mix(delta)
	_update_surface_mix(delta)
	_update_skid_and_wind(delta)


func _connect_signals() -> void:
	GameEvents.telemetry_updated.connect(_on_telemetry_updated)
	GameEvents.bike_dynamics_updated.connect(_on_bike_dynamics_updated)
	GameEvents.gear_changed.connect(_on_gear_changed)
	GameEvents.surface_changed.connect(_on_surface_changed)
	GameEvents.landing_impact.connect(_on_landing_impact)
	GameEvents.wiped_out.connect(_on_wiped_out)
	GameEvents.respawned.connect(_on_respawned)


func _update_engine_mix(delta: float) -> void:
	var rate: float = clampf(delta * 10.0, 0.0, 1.0)
	if _is_wiped_out:
		_engine_low.volume_db = lerpf(_engine_low.volume_db, -30.0, rate)
		_engine_high.volume_db = lerpf(_engine_high.volume_db, SILENT_DB, rate)
		return

	var rpm_t: float = clampf((_rpm - RPM_MIN) / RPM_SPAN, 0.0, 1.0)
	var throttle: float = InputController.throttle
	var high_blend: float = clampf((rpm_t - 0.28) / 0.52 + throttle * 0.18, 0.0, 1.0)

	var target_low_pitch: float = lerpf(0.68, 1.85, rpm_t)
	var target_high_pitch: float = lerpf(0.62, 1.38, rpm_t)
	_engine_low.pitch_scale = lerpf(_engine_low.pitch_scale, target_low_pitch, rate)
	_engine_high.pitch_scale = lerpf(_engine_high.pitch_scale, target_high_pitch, rate)

	var base_db: float = lerpf(-13.5, -5.5, rpm_t) + throttle * 3.5
	var low_weight: float = cos(high_blend * PI * 0.5)
	var high_weight: float = sin(high_blend * PI * 0.5)
	var low_db: float = _weighted_db(low_weight, base_db)
	var high_db: float = _weighted_db(high_weight, base_db + 0.5)

	_engine_low.volume_db = lerpf(_engine_low.volume_db, low_db, rate)
	_engine_high.volume_db = lerpf(_engine_high.volume_db, high_db, rate)


func _update_surface_mix(delta: float) -> void:
	var rate: float = clampf(delta * 8.0, 0.0, 1.0)
	var target_grass: float = 1.0 if _surface_type.contains("grass") else 0.0
	_grass_blend = lerpf(_grass_blend, target_grass, clampf(delta * 6.5, 0.0, 1.0))

	var roll_t: float = 0.0
	if not _is_airborne and not _is_wiped_out:
		roll_t = clampf((_speed_kmh - 4.0) / 68.0, 0.0, 1.0)

	var dirt_gain: float = roll_t * (1.0 - _grass_blend)
	var grass_gain: float = roll_t * _grass_blend
	var roll_pitch: float = lerpf(0.85, 1.25, roll_t)

	_dirt_player.volume_db = lerpf(_dirt_player.volume_db, _weighted_db(dirt_gain, -7.5), rate)
	_grass_player.volume_db = lerpf(_grass_player.volume_db, _weighted_db(grass_gain, -8.5), rate)
	_dirt_player.pitch_scale = lerpf(_dirt_player.pitch_scale, roll_pitch, rate)
	_grass_player.pitch_scale = lerpf(_grass_player.pitch_scale, roll_pitch, rate)


func _update_skid_and_wind(delta: float) -> void:
	var rate: float = clampf(delta * 9.0, 0.0, 1.0)
	var skid_t: float = 0.0
	if not _is_airborne and not _is_wiped_out and _speed_kmh > 8.0:
		var drift_amt: float = clampf(absf(_drift), 0.0, 1.0) * clampf((_speed_kmh - 8.0) / 35.0, 0.0, 1.0)
		var brake_load: float = maxf(InputController.brake, 0.75) if _braking else 0.0
		var brake_amt: float = brake_load * clampf((_speed_kmh - 14.0) / 45.0, 0.0, 1.0)
		skid_t = clampf(maxf(drift_amt, brake_amt * 0.85), 0.0, 1.0)

	var speed_wind: float = clampf((_speed_kmh - WIND_SPEED_START) / WIND_SPEED_SPAN, 0.0, 1.0)
	var air_wind: float = clampf(_air_time / 0.85, 0.0, 1.0) * 0.65 if _is_airborne else 0.0
	var wind_t: float = 0.0 if _is_wiped_out else clampf(maxf(speed_wind, air_wind), 0.0, 1.0)

	_skid_player.volume_db = lerpf(_skid_player.volume_db, _weighted_db(skid_t, -6.5), rate)
	_skid_player.pitch_scale = lerpf(_skid_player.pitch_scale, lerpf(0.9, 1.18, skid_t), rate)
	_wind_player.volume_db = lerpf(_wind_player.volume_db, _weighted_db(wind_t, -8.5), rate)
	_wind_player.pitch_scale = lerpf(_wind_player.pitch_scale, lerpf(0.85, 1.32, wind_t), rate)


func _on_telemetry_updated(speed_kmh: float, rpm: float, _gear: int, is_airborne: bool) -> void:
	_speed_kmh = speed_kmh
	_rpm = rpm
	_is_airborne = is_airborne


func _on_bike_dynamics_updated(
	_front_comp: float,
	_rear_comp: float,
	_steer: float,
	_lean: float,
	drift: float,
	braking: bool,
	_world_pos: Vector3,
	_heading_rad: float
) -> void:
	_drift = drift
	_braking = braking


func _on_gear_changed(_new_gear: int, is_upshift: bool) -> void:
	if _is_wiped_out or _shift_player.stream == null:
		return
	_shift_player.pitch_scale = randf_range(1.04, 1.14) if is_upshift else randf_range(0.84, 0.94)
	_shift_player.volume_db = -6.5 if is_upshift else -5.5
	_shift_player.play()


func _on_surface_changed(surface_type: String) -> void:
	_surface_type = surface_type.to_lower()


func _on_landing_impact(intensity: float) -> void:
	if _is_wiped_out or _thud_player.stream == null:
		return
	var k: float = clampf(intensity, 0.0, 1.0)
	if k < 0.05:
		return
	_thud_player.volume_db = lerpf(-14.0, -1.5, k)
	_thud_player.pitch_scale = lerpf(1.12, 0.82, k)
	_thud_player.play()


func _on_wiped_out(_reason: String) -> void:
	_is_wiped_out = true
	if _crash_player.stream != null:
		_crash_player.pitch_scale = randf_range(0.94, 1.06)
		_crash_player.play()


func _on_respawned() -> void:
	_is_wiped_out = false
	_is_airborne = false
	_air_time = 0.0
	_drift = 0.0
	_braking = false


func _weighted_db(weight: float, max_db: float) -> float:
	if weight <= 0.01:
		return SILENT_DB
	return maxf(max_db + linear_to_db(weight), SILENT_DB)


func _make_player(path: String, loop_enabled: bool, initial_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	var stream := load(path)
	if stream is AudioStreamWAV and loop_enabled:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	player.stream = stream
	player.volume_db = initial_db
	add_child(player)
	return player
