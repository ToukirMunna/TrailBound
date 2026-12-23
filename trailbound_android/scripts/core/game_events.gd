extends Node

## Central event bus decoupling bike physics, world state, audio, and UI.
signal telemetry_updated(speed_kmh: float, rpm: float, gear: int, is_airborne: bool)
signal bike_dynamics_updated(front_comp: float, rear_comp: float, steer: float, lean: float, drift: float, braking: bool, world_pos: Vector3, heading_rad: float)
signal gear_changed(new_gear: int, is_upshift: bool)
signal surface_changed(surface_type: String)
signal landing_impact(intensity: float)
signal stunt_recorded(label: String, detail: String, points: int)
signal checkpoint_reached(index: int, total: int, lap: int, split_time: float)
signal lap_completed(lap: int, lap_time: float, best_time: float)
signal weather_changed(preset_name: String, is_dark: bool, is_rain: bool)
signal headlight_toggled(enabled: bool)
signal camera_mode_changed(mode_name: String)
signal wiped_out(reason: String)
signal respawned()
signal touch_visibility_changed(visible: bool)
