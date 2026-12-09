extends Node

## Unified input provider merging keyboard, gamepad, and touch controls.

var throttle: float = 0.0
var brake: float = 0.0
var steer: float = 0.0
var lean: float = 0.0
var respawn_just_pressed: bool = false

var _touch_throttle: float = 0.0
var _touch_brake: float = 0.0
var _touch_left: float = 0.0
var _touch_right: float = 0.0
var _touch_respawn_queued: bool = false
var _touch_overlay_forced: bool = false


func _ready() -> void:
	_ensure_default_actions()


func _process(_delta: float) -> void:
	var kb_throttle := Input.get_action_strength("throttle")
	var kb_brake := Input.get_action_strength("brake")
	var kb_steer := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
	var kb_lean := Input.get_action_strength("lean_forward") - Input.get_action_strength("lean_back")

	var touch_steer := _touch_left - _touch_right
	throttle = clampf(maxf(kb_throttle, _touch_throttle), 0.0, 1.0)
	brake = clampf(maxf(kb_brake, _touch_brake), 0.0, 1.0)
	steer = clampf(kb_steer + touch_steer, -1.0, 1.0)
	lean = clampf(kb_lean, -1.0, 1.0)

	respawn_just_pressed = Input.is_action_just_pressed("respawn") or _touch_respawn_queued
	_touch_respawn_queued = false


func set_touch_throttle(pressed: bool) -> void:
	_touch_throttle = 1.0 if pressed else 0.0


func set_touch_brake(pressed: bool) -> void:
	_touch_brake = 1.0 if pressed else 0.0


func set_touch_left(pressed: bool) -> void:
	_touch_left = 1.0 if pressed else 0.0


func set_touch_right(pressed: bool) -> void:
	_touch_right = 1.0 if pressed else 0.0


func trigger_touch_respawn() -> void:
	_touch_respawn_queued = true


func is_touch_overlay_enabled() -> bool:
	return DisplayServer.is_touchscreen_available() or _touch_overlay_forced


func toggle_touch_overlay_preview() -> void:
	_touch_overlay_forced = not _touch_overlay_forced
	GameEvents.touch_visibility_changed.emit(is_touch_overlay_enabled())


func _ensure_default_actions() -> void:
	_bind_key("throttle", KEY_W)
	_bind_key("throttle", KEY_UP)
	_bind_joy_axis("throttle", JOY_AXIS_TRIGGER_RIGHT, 1.0)

	_bind_key("brake", KEY_S)
	_bind_key("brake", KEY_DOWN)
	_bind_joy_axis("brake", JOY_AXIS_TRIGGER_LEFT, 1.0)

	_bind_key("steer_left", KEY_A)
	_bind_key("steer_left", KEY_LEFT)
	_bind_joy_axis("steer_left", JOY_AXIS_LEFT_X, -1.0)

	_bind_key("steer_right", KEY_D)
	_bind_key("steer_right", KEY_RIGHT)
	_bind_joy_axis("steer_right", JOY_AXIS_LEFT_X, 1.0)

	_bind_key("lean_forward", KEY_SHIFT)
	_bind_key("lean_back", KEY_CTRL)
	_bind_key("respawn", KEY_R)


func _bind_key(action: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)


func _bind_joy_axis(action: StringName, axis: JoyAxis, axis_value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = axis_value
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)
