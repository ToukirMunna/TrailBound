extends CanvasLayer

## HUD controller listening to GameEvents; zero physics logic.

@onready var _gauge: Control = $BottomLeft/Tachometer
@onready var _speed_label: Label = $BottomLeft/SpeedLabel
@onready var _gear_label: Label = $BottomLeft/GearLabel
@onready var _wipeout_panel: PanelContainer = $WipeoutBanner
@onready var _wipeout_label: Label = $WipeoutBanner/WipeoutLabel
@onready var _touch_layer: Control = $TouchControls
@onready var _btn_left: Button = $TouchControls/LeftPad/BtnLeft
@onready var _btn_right: Button = $TouchControls/LeftPad/BtnRight
@onready var _btn_brake: Button = $TouchControls/RightPad/BtnBrake
@onready var _btn_gas: Button = $TouchControls/RightPad/BtnGas
@onready var _btn_respawn: Button = $TouchControls/RightPad/BtnRespawn
@onready var _btn_touch_toggle: Button = $TopRight/BtnTouchToggle


func _ready() -> void:
	GameEvents.telemetry_updated.connect(_on_telemetry_updated)
	GameEvents.wiped_out.connect(_on_wiped_out)
	GameEvents.respawned.connect(_on_respawned)
	GameEvents.touch_visibility_changed.connect(_on_touch_visibility_changed)

	_wipeout_panel.visible = false
	_touch_layer.visible = InputController.is_touch_overlay_enabled()
	_wire_touch_buttons()


func _on_telemetry_updated(speed_kmh: float, rpm: float, gear: int, _is_airborne: bool) -> void:
	_speed_label.text = "%d km/h" % int(round(speed_kmh))
	_gear_label.text = "Gear %d  |  %d RPM" % [gear, int(round(rpm))]
	_gauge.set_rpm(rpm)


func _on_wiped_out(reason: String) -> void:
	_wipeout_label.text = "Wipeout: %s" % reason
	_wipeout_panel.visible = true


func _on_respawned() -> void:
	_wipeout_panel.visible = false


func _on_touch_visibility_changed(is_visible: bool) -> void:
	_touch_layer.visible = is_visible


func _wire_touch_buttons() -> void:
	_btn_left.button_down.connect(func() -> void: InputController.set_touch_left(true))
	_btn_left.button_up.connect(func() -> void: InputController.set_touch_left(false))
	_btn_right.button_down.connect(func() -> void: InputController.set_touch_right(true))
	_btn_right.button_up.connect(func() -> void: InputController.set_touch_right(false))
	_btn_gas.button_down.connect(func() -> void: InputController.set_touch_throttle(true))
	_btn_gas.button_up.connect(func() -> void: InputController.set_touch_throttle(false))
	_btn_brake.button_down.connect(func() -> void: InputController.set_touch_brake(true))
	_btn_brake.button_up.connect(func() -> void: InputController.set_touch_brake(false))
	_btn_respawn.pressed.connect(func() -> void: InputController.trigger_touch_respawn())
	_btn_touch_toggle.pressed.connect(func() -> void: InputController.toggle_touch_overlay_preview())
