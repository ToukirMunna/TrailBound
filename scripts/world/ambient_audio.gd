extends Node

## World ambient audio: weather crossfade (birds/rain), storm thunder, and race chimes.

const SILENT_DB: float = -60.0
const BIRDS_DB: float = -12.0
const RAIN_DB: float = -8.5
const CROSSFADE_SPEED: float = 0.65
const THUNDER_MIN_SEC: float = 8.0
const THUNDER_MAX_SEC: float = 18.0

var _birds_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer
var _thunder_player: AudioStreamPlayer
var _checkpoint_player: AudioStreamPlayer
var _lap_player: AudioStreamPlayer

var _is_rain: bool = false
var _rain_blend: float = 0.0
var _thunder_timer: float = 0.0


func _ready() -> void:
	_birds_player = _make_player("res://assets/audio/ambient_birds.wav", true, BIRDS_DB)
	_rain_player = _make_player("res://assets/audio/rain_loop.wav", true, SILENT_DB)
	_thunder_player = _make_player("res://assets/audio/thunder_rumble.wav", false, -6.0)
	_checkpoint_player = _make_player("res://assets/audio/checkpoint_chime.wav", false, -4.0)
	_lap_player = _make_player("res://assets/audio/lap_fanfare.wav", false, -3.0)

	if _birds_player.stream != null:
		_birds_player.play()
	if _rain_player.stream != null:
		_rain_player.play()

	GameEvents.weather_changed.connect(_on_weather_changed)
	GameEvents.checkpoint_reached.connect(_on_checkpoint_reached)
	GameEvents.lap_completed.connect(_on_lap_completed)


func _process(delta: float) -> void:
	var target_rain: float = 1.0 if _is_rain else 0.0
	_rain_blend = move_toward(_rain_blend, target_rain, delta * CROSSFADE_SPEED)

	var birds_weight: float = cos(_rain_blend * PI * 0.5)
	var rain_weight: float = sin(_rain_blend * PI * 0.5)
	_birds_player.volume_db = _weighted_db(birds_weight, BIRDS_DB)
	_rain_player.volume_db = _weighted_db(rain_weight, RAIN_DB)

	if _is_rain:
		_thunder_timer -= delta
		if _thunder_timer <= 0.0:
			_play_thunder()
			_thunder_timer = randf_range(THUNDER_MIN_SEC, THUNDER_MAX_SEC)


func _on_weather_changed(_preset_name: String, _is_dark: bool, is_rain: bool) -> void:
	if is_rain and not _is_rain:
		_thunder_timer = randf_range(THUNDER_MIN_SEC, THUNDER_MAX_SEC)
	_is_rain = is_rain


func _on_checkpoint_reached(_index: int, _total: int, _lap: int, _split_time: float) -> void:
	if _checkpoint_player.stream != null:
		_checkpoint_player.pitch_scale = randf_range(0.98, 1.03)
		_checkpoint_player.play()


func _on_lap_completed(_lap: int, _lap_time: float, _best_time: float) -> void:
	if _lap_player.stream != null:
		_lap_player.play()


func _play_thunder() -> void:
	if _thunder_player.stream == null:
		return
	_thunder_player.pitch_scale = randf_range(0.88, 1.08)
	_thunder_player.volume_db = randf_range(-8.5, -4.5)
	_thunder_player.play()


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
