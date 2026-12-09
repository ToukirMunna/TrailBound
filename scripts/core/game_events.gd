extends Node

## Central event bus decoupling bike physics/world state from UI.
signal telemetry_updated(speed_kmh: float, rpm: float, gear: int, is_airborne: bool)
signal wiped_out(reason: String)
signal respawned()
signal touch_visibility_changed(visible: bool)
