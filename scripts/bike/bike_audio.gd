extends Node

## Plays engine RPM loop, dirt tire roll, landing thud, and wipeout crash SFX via GameEvents.

var _engine_player: AudioStreamPlayer
var _dirt_player: AudioStreamPlayer
var _thud_player: AudioStreamPlayer
var _crash_player: AudioStreamPlayer

var _was_airborne: bool = false
var _air_time: float = 0.0
var _is_wiped_out: bool = false


func _ready() -> void:
	_engine_player = _make_player("res://assets/audio/engine_loop.wav", true, -10.0)
	_dirt_player = _make_player("res://assets/audio/dirt_loop.wav", true, -80.0)
	_thud_player = _make_player("res://assets/audio/land_thud.wav", false, -4.0)
	_crash_player = _make_player("res://assets/audio/wipeout_crash.wav", false, -2.0)

	if _engine_player.stream != null:
		_engine_player.play()
	if _dirt_player.stream != null:
		_dirt_player.play()

	GameEvents.telemetry_updated.connect(_on_telemetry_updated)
	GameEvents.wiped_out.connect(_on_wiped_out)
	GameEvents.respawned.connect(_on_respawned)


func _process(delta: float) -> void:
	if _was_airborne:
		_air_time += delta


func _on_telemetry_updated(speed_kmh: float, rpm: float, _gear: int, is_airborne: bool) -> void:
	if _is_wiped_out:
		return

	var rpm_t := clampf((rpm - 1800.0) / 7200.0, 0.0, 1.0)
	_engine_player.pitch_scale = lerpf(0.62, 2.1, rpm_t)
	var throttle_boost := InputController.throttle * 4.5
	_engine_player.volume_db = lerpf(-13.0, -5.0, rpm_t) + throttle_boost

	var dirt_t := 0.0 if is_airborne else clampf((speed_kmh - 6.0) / 70.0, 0.0, 1.0)
	_dirt_player.volume_db = lerpf(-45.0, -9.0, dirt_t)

	if _was_airborne and not is_airborne and _air_time > 0.16:
		_thud_player.play()
	if not is_airborne:
		_air_time = 0.0
	_was_airborne = is_airborne


func _on_wiped_out(_reason: String) -> void:
	_is_wiped_out = true
	_engine_player.volume_db = -26.0
	_dirt_player.volume_db = -45.0
	_crash_player.play()


func _on_respawned() -> void:
	_is_wiped_out = false
	_was_airborne = false
	_air_time = 0.0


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
