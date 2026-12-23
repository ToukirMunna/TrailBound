extends CanvasLayer

## HUD controller listening strictly to GameEvents and InputController; zero physics logic.

const TOAST_DURATION: float = 2.2

@onready var _gauge: Control = $BottomLeft/Tachometer
@onready var _speed_label: Label = $BottomLeft/SpeedLabel
@onready var _gear_label: Label = $BottomLeft/GearRow/GearLabel
@onready var _surface_panel: PanelContainer = $BottomLeft/GearRow/SurfaceTag
@onready var _surface_label: Label = $BottomLeft/GearRow/SurfaceTag/SurfaceLabel

@onready var _circuit_panel: PanelContainer = $TopLeft/CircuitPanel
@onready var _lap_label: Label = $TopLeft/CircuitPanel/CircuitVBox/LapRow/LapLabel
@onready var _cp_label: Label = $TopLeft/CircuitPanel/CircuitVBox/LapRow/CheckpointLabel
@onready var _timer_label: Label = $TopLeft/CircuitPanel/CircuitVBox/TimerRow/TimerLabel
@onready var _best_label: Label = $TopLeft/CircuitPanel/CircuitVBox/TimerRow/BestLabel
@onready var _stunt_toast: Label = $TopLeft/StuntToast

@onready var _btn_weather: Button = $TopRight/BtnWeather
@onready var _btn_lights: Button = $TopRight/BtnLights
@onready var _btn_camera: Button = $TopRight/BtnCamera
@onready var _btn_touch_toggle: Button = $TopRight/BtnTouchToggle
@onready var _btn_help: Button = $TopRight/BtnHelp

@onready var _help_panel: PanelContainer = $HelpPanel
@onready var _minimap_frame: PanelContainer = $MinimapFrame
@onready var _wipeout_panel: PanelContainer = $WipeoutBanner
@onready var _wipeout_label: Label = $WipeoutBanner/WipeoutLabel

@onready var _touch_layer: Control = $TouchControls
@onready var _btn_left: Button = $TouchControls/LeftPad/BtnLeft
@onready var _btn_right: Button = $TouchControls/LeftPad/BtnRight
@onready var _btn_drift: Button = $TouchControls/RightPad/BtnDrift
@onready var _btn_respawn: Button = $TouchControls/RightPad/BtnRespawn
@onready var _btn_brake: Button = $TouchControls/RightPad/BtnBrake
@onready var _btn_gas: Button = $TouchControls/RightPad/BtnGas

var _lap_timer: float = 0.0
var _toast_timer: float = 0.0


func _ready() -> void:
	_connect_events()
	_wire_buttons()
	_apply_glass_styles()
	_wipeout_panel.visible = false
	_help_panel.visible = false
	_stunt_toast.modulate.a = 0.0
	_touch_layer.visible = InputController.is_touch_overlay_enabled()


func _process(delta: float) -> void:
	_lap_timer += delta
	_timer_label.text = _format_time(_lap_timer)
	if InputController.help_just_pressed:
		_help_panel.visible = not _help_panel.visible
	if _toast_timer > 0.0:
		_toast_timer = maxf(_toast_timer - delta, 0.0)
		var fade: float = clampf(_toast_timer / 0.8, 0.0, 1.0)
		_stunt_toast.modulate.a = fade


func _connect_events() -> void:
	GameEvents.telemetry_updated.connect(_on_telemetry_updated)
	GameEvents.surface_changed.connect(_on_surface_changed)
	GameEvents.stunt_recorded.connect(_on_stunt_recorded)
	GameEvents.checkpoint_reached.connect(_on_checkpoint_reached)
	GameEvents.lap_completed.connect(_on_lap_completed)
	GameEvents.weather_changed.connect(_on_weather_changed)
	GameEvents.headlight_toggled.connect(_on_headlight_toggled)
	GameEvents.camera_mode_changed.connect(_on_camera_mode_changed)
	GameEvents.wiped_out.connect(_on_wiped_out)
	GameEvents.respawned.connect(_on_respawned)
	GameEvents.touch_visibility_changed.connect(_on_touch_visibility_changed)


func _wire_buttons() -> void:
	_btn_weather.pressed.connect(func() -> void: InputController.trigger_touch_weather())
	_btn_lights.pressed.connect(func() -> void: InputController.trigger_touch_headlight())
	_btn_camera.pressed.connect(func() -> void: InputController.trigger_touch_camera())
	_btn_touch_toggle.pressed.connect(func() -> void: InputController.toggle_touch_overlay_preview())
	_btn_help.pressed.connect(func() -> void: _help_panel.visible = not _help_panel.visible)

	_btn_left.button_down.connect(func() -> void: InputController.set_touch_left(true))
	_btn_left.button_up.connect(func() -> void: InputController.set_touch_left(false))
	_btn_right.button_down.connect(func() -> void: InputController.set_touch_right(true))
	_btn_right.button_up.connect(func() -> void: InputController.set_touch_right(false))
	_btn_drift.button_down.connect(func() -> void: InputController.set_touch_drift(true))
	_btn_drift.button_up.connect(func() -> void: InputController.set_touch_drift(false))
	_btn_brake.button_down.connect(func() -> void: InputController.set_touch_brake(true))
	_btn_brake.button_up.connect(func() -> void: InputController.set_touch_brake(false))
	_btn_gas.button_down.connect(func() -> void: InputController.set_touch_throttle(true))
	_btn_gas.button_up.connect(func() -> void: InputController.set_touch_throttle(false))
	_btn_respawn.pressed.connect(func() -> void: InputController.trigger_touch_respawn())


func _apply_glass_styles() -> void:
	var glass: StyleBoxFlat = _make_box(Color(0.06, 0.08, 0.11, 0.72), Color(1.0, 1.0, 1.0, 0.18), 8, 10, 6)
	var minimap_box: StyleBoxFlat = _make_box(Color(0.05, 0.07, 0.10, 0.84), Color(1.0, 1.0, 1.0, 0.24), 8, 5, 5)
	var wipeout_box: StyleBoxFlat = _make_box(Color(0.42, 0.08, 0.08, 0.86), Color(1.0, 0.45, 0.35, 0.55), 8, 16, 8)
	var help_box: StyleBoxFlat = _make_box(Color(0.05, 0.07, 0.10, 0.88), Color(1.0, 1.0, 1.0, 0.22), 10, 18, 14)
	var tag_box: StyleBoxFlat = _make_box(Color(0.08, 0.10, 0.13, 0.76), Color(0.88, 0.78, 0.58, 0.45), 5, 7, 2)

	_circuit_panel.add_theme_stylebox_override("panel", glass)
	_minimap_frame.add_theme_stylebox_override("panel", minimap_box)
	_wipeout_panel.add_theme_stylebox_override("panel", wipeout_box)
	_help_panel.add_theme_stylebox_override("panel", help_box)
	_surface_panel.add_theme_stylebox_override("panel", tag_box)

	var pill_btns: Array[Button] = [_btn_weather, _btn_lights, _btn_camera, _btn_touch_toggle, _btn_help]
	for btn: Button in pill_btns:
		_style_button(btn, 7, 10, 5)

	var touch_btns: Array[Button] = [_btn_left, _btn_right, _btn_drift, _btn_respawn, _btn_brake, _btn_gas]
	for btn: Button in touch_btns:
		_style_button(btn, 10, 10, 8)


func _style_button(btn: Button, radius: int, pad_x: int, pad_y: int) -> void:
	var normal: StyleBoxFlat = _make_box(Color(0.07, 0.09, 0.12, 0.72), Color(1.0, 1.0, 1.0, 0.20), radius, pad_x, pad_y)
	var hover: StyleBoxFlat = _make_box(Color(0.14, 0.18, 0.24, 0.84), Color(1.0, 1.0, 1.0, 0.38), radius, pad_x, pad_y)
	var pressed: StyleBoxFlat = _make_box(Color(0.24, 0.30, 0.38, 0.90), Color(1.0, 0.85, 0.45, 0.75), radius, pad_x, pad_y)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", Color(0.95, 0.97, 0.99, 0.96))


func _make_box(bg: Color, border: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb


func _on_telemetry_updated(speed_kmh: float, rpm: float, gear: int, _is_airborne: bool) -> void:
	_speed_label.text = "%d km/h" % int(round(speed_kmh))
	_gear_label.text = "Gear %d  |  %d RPM" % [gear, int(round(rpm))]
	_gauge.set_rpm(rpm)


func _on_surface_changed(surface_type: String) -> void:
	_surface_label.text = surface_type.to_upper()


func _on_stunt_recorded(label: String, detail: String, points: int) -> void:
	_show_toast("%s  %s  +%d" % [label, detail, points], Color(1.0, 0.92, 0.56))


func _on_checkpoint_reached(index: int, total: int, lap: int, _split_time: float) -> void:
	_lap_label.text = "LAP %d" % lap
	_cp_label.text = "CP %d/%d" % [index + 1, total]


func _on_lap_completed(lap: int, lap_time: float, best_time: float) -> void:
	_lap_label.text = "LAP %d" % (lap + 1)
	_lap_timer = 0.0
	_best_label.text = "BEST %s" % _format_time(best_time)
	_show_toast("LAP COMPLETE!  %s" % _format_time(lap_time), Color(0.55, 1.0, 0.65))


func _on_weather_changed(preset_name: String, _is_dark: bool, _is_rain: bool) -> void:
	_btn_weather.text = "%s [F]" % preset_name.capitalize()


func _on_headlight_toggled(enabled: bool) -> void:
	_btn_lights.text = "Lights On [L]" if enabled else "Lights [L]"


func _on_camera_mode_changed(mode_name: String) -> void:
	_btn_camera.text = "%s [C]" % mode_name


func _on_wiped_out(reason: String) -> void:
	_wipeout_label.text = "Wipeout: %s" % reason
	_wipeout_panel.visible = true


func _on_respawned() -> void:
	_wipeout_panel.visible = false


func _on_touch_visibility_changed(is_visible: bool) -> void:
	_touch_layer.visible = is_visible


func _show_toast(message: String, color: Color) -> void:
	_stunt_toast.text = message
	_stunt_toast.add_theme_color_override("font_color", color)
	_stunt_toast.modulate.a = 1.0
	_toast_timer = TOAST_DURATION


func _format_time(seconds: float) -> String:
	var total_tenths: int = int(floor(maxf(seconds, 0.0) * 10.0))
	var mins: int = total_tenths / 600
	var secs: int = (total_tenths / 10) % 60
	var tenths: int = total_tenths % 10
	return "%02d:%02d.%d" % [mins, secs, tenths]
