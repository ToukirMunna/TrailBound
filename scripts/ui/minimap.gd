extends Control

const TerrainData = preload("res://scripts/world/terrain_data.gd")

## Live square countryside minimap driven strictly by TerrainData and GameEvents.

const MAP_PADDING: float = 16.0
const CREEK_SAMPLES: int = 24
const PULSE_SPEED: float = 4.2

var _trail_points: PackedVector2Array = PackedVector2Array()
var _checkpoint_points: PackedVector2Array = PackedVector2Array()
var _creek_points: PackedVector2Array = PackedVector2Array()
var _bounds_min: Vector2 = Vector2(-115.0, -115.0)
var _bounds_max: Vector2 = Vector2(115.0, 115.0)
var _rider_pos: Vector2 = Vector2.ZERO
var _rider_heading: float = 0.0
var _has_rider: bool = false
var _active_cp_index: int = 0
var _pulse_time: float = 0.0


func _ready() -> void:
	_load_map_geometry()
	GameEvents.bike_dynamics_updated.connect(_on_bike_dynamics_updated)
	GameEvents.checkpoint_reached.connect(_on_checkpoint_reached)


func _process(delta: float) -> void:
	_pulse_time += delta
	queue_redraw()


func _on_bike_dynamics_updated(_fc: float, _rc: float, _st: float, _ln: float, _dr: float, _br: bool, world_pos: Vector3, heading_rad: float) -> void:
	_rider_pos = Vector2(world_pos.x, world_pos.z)
	_rider_heading = heading_rad
	_has_rider = true


func _on_checkpoint_reached(index: int, _total: int, _lap: int, _split_time: float) -> void:
	_active_cp_index = index


func _load_map_geometry() -> void:
	var raw_trail: PackedVector3Array = TerrainData.get_trail_points()
	if raw_trail.is_empty():
		return
	_trail_points.resize(raw_trail.size())
	var min_v: Vector2 = Vector2(INF, INF)
	var max_v: Vector2 = Vector2(-INF, -INF)
	for i: int in range(raw_trail.size()):
		var p: Vector2 = Vector2(raw_trail[i].x, raw_trail[i].z)
		_trail_points[i] = p
		min_v = Vector2(minf(min_v.x, p.x), minf(min_v.y, p.y))
		max_v = Vector2(maxf(max_v.x, p.x), maxf(max_v.y, p.y))
	_bounds_min = min_v
	_bounds_max = max_v

	var cps: Array[Transform3D] = TerrainData.get_checkpoint_transforms()
	_checkpoint_points.resize(cps.size())
	for i: int in range(cps.size()):
		_checkpoint_points[i] = Vector2(cps[i].origin.x, cps[i].origin.z)

	var b_center: Vector3 = TerrainData.get_bridge_info().get("center", Vector3(24.0, 0.0, 92.0))
	_creek_points.resize(CREEK_SAMPLES)
	for i: int in range(CREEK_SAMPLES):
		var wz: float = lerpf(-30.0, 128.0, float(i) / float(CREEK_SAMPLES - 1))
		_creek_points[i] = Vector2(b_center.x + 24.0 * sin((b_center.z - wz) * 0.015), wz)


func _world_to_map(world_xz: Vector2) -> Vector2:
	var span: Vector2 = _bounds_max - _bounds_min
	var scale: float = maxf(minf(size.x, size.y) - MAP_PADDING * 2.0, 1.0) / maxf(maxf(span.x, span.y), 1.0)
	return size * 0.5 + (world_xz - (_bounds_min + _bounds_max) * 0.5) * scale


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.25, 0.16, 0.94), true)
	_draw_contours_and_creek()
	_draw_trail_loop()
	_draw_checkpoints()
	if _has_rider:
		_draw_rider_arrow()
	_draw_compass_north()


func _draw_contours_and_creek() -> void:
	var hill_a: Vector2 = _world_to_map(Vector2(-16.0, -6.0))
	var hill_b: Vector2 = _world_to_map(Vector2(-76.0, -82.0))
	draw_arc(hill_a, 20.0, 0.0, TAU, 28, Color(0.30, 0.44, 0.27, 0.45), 1.2, true)
	draw_arc(hill_a, 11.0, 0.0, TAU, 22, Color(0.36, 0.52, 0.31, 0.42), 1.0, true)
	draw_arc(hill_b, 22.0, 0.0, TAU, 28, Color(0.30, 0.44, 0.27, 0.38), 1.1, true)
	if _creek_points.size() >= 2:
		var mapped: PackedVector2Array = PackedVector2Array()
		mapped.resize(_creek_points.size())
		for i: int in range(_creek_points.size()):
			mapped[i] = _world_to_map(_creek_points[i])
		draw_polyline(mapped, Color(0.24, 0.54, 0.78, 0.72), 4.0, true)
		draw_polyline(mapped, Color(0.45, 0.74, 0.94, 0.55), 1.6, true)


func _draw_trail_loop() -> void:
	if _trail_points.size() < 3:
		return
	var mapped: PackedVector2Array = PackedVector2Array()
	mapped.resize(_trail_points.size() + 1)
	for i: int in range(_trail_points.size()):
		mapped[i] = _world_to_map(_trail_points[i])
	mapped[_trail_points.size()] = mapped[0]
	draw_polyline(mapped, Color(0.42, 0.31, 0.20, 0.95), 5.2, true)
	draw_polyline(mapped, Color(0.84, 0.72, 0.52, 0.96), 2.6, true)


func _draw_checkpoints() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_pulse_time * PULSE_SPEED)
	for i: int in range(_checkpoint_points.size()):
		var pt: Vector2 = _world_to_map(_checkpoint_points[i])
		if i == _active_cp_index:
			draw_arc(pt, lerpf(4.8, 7.6, pulse), 0.0, TAU, 20, Color(1.0, 0.78, 0.22, lerpf(0.95, 0.4, pulse)), 1.8, true)
			draw_circle(pt, 3.4, Color(0.96, 0.24, 0.18, 0.98))
			draw_circle(pt, 1.5, Color(1.0, 0.92, 0.55, 0.98))
		else:
			draw_circle(pt, 2.2, Color(0.68, 0.70, 0.72, 0.65))


func _draw_rider_arrow() -> void:
	var p: Vector2 = _world_to_map(_rider_pos)
	var dir: Vector2 = Vector2(-sin(_rider_heading), -cos(_rider_heading))
	var right: Vector2 = Vector2(-dir.y, dir.x)
	var poly: PackedVector2Array = PackedVector2Array([
		p + dir * 7.8, p - dir * 5.2 + right * 4.8, p - dir * 2.6, p - dir * 5.2 - right * 4.8
	])
	var outline: PackedVector2Array = PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]])
	draw_colored_polygon(poly, Color(1.0, 1.0, 1.0, 0.98))
	draw_polyline(outline, Color(0.06, 0.08, 0.10, 0.95), 1.5, true)


func _draw_compass_north() -> void:
	var font: Font = ThemeDB.fallback_font
	var pos: Vector2 = Vector2(size.x * 0.5 - 4.0, 13.0)
	draw_string(font, pos + Vector2(1.0, 1.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.0, 0.0, 0.0, 0.75))
	draw_string(font, pos, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.94, 0.96, 0.98, 0.9))
