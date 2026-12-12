extends Control

## Minimalist white arc tachometer gauge with dark backing, redline, and active fill.

var rpm_ratio: float = 0.1


func set_rpm(rpm: float, min_rpm: float = 1500.0, max_rpm: float = 9000.0) -> void:
	rpm_ratio = clampf((rpm - min_rpm) / maxf(max_rpm - min_rpm, 1.0), 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = Vector2(size.x * 0.5, size.y * 0.86)
	var radius: float = minf(size.x * 0.44, size.y * 0.72)
	var start_ang: float = PI * 1.05
	var end_ang: float = PI * 1.95
	var redline_ang: float = lerpf(start_ang, end_ang, 7.0 / 8.0)

	# Dark translucent backing arc for contrast against bright sky and clouds.
	draw_arc(center, radius, start_ang, end_ang, 32, Color(0.05, 0.07, 0.10, 0.62), 9.0, true)
	draw_arc(center, radius, start_ang, end_ang, 32, Color(1.0, 1.0, 1.0, 0.32), 2.0, true)
	draw_arc(center, radius, redline_ang, end_ang, 10, Color(0.96, 0.24, 0.20, 0.88), 3.0, true)

	var needle_ang: float = lerpf(start_ang, end_ang, rpm_ratio)
	if rpm_ratio > 0.01:
		var fill_col: Color = Color(0.98, 0.26, 0.22, 0.92) if rpm_ratio >= 0.86 else Color(1.0, 0.96, 0.90, 0.88)
		draw_arc(center, radius, start_ang, needle_ang, 28, fill_col, 3.6, true)

	for i: int in range(9):
		var t: float = float(i) / 8.0
		var ang: float = lerpf(start_ang, end_ang, t)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var tick_len: float = 7.0 if i % 2 == 0 else 5.0
		var outer: Vector2 = center + dir * (radius + 1.0)
		var inner: Vector2 = center + dir * (radius - tick_len)
		var col: Color = Color(0.98, 0.26, 0.22, 0.95) if i >= 7 else Color(1.0, 1.0, 1.0, 0.85)
		draw_line(inner, outer, col, 1.8, true)

	var needle_dir: Vector2 = Vector2(cos(needle_ang), sin(needle_ang))
	var tip: Vector2 = center + needle_dir * (radius - 3.0)
	var glow_col: Color = Color(1.0, 0.32, 0.25, 0.36) if rpm_ratio >= 0.86 else Color(1.0, 0.96, 0.88, 0.30)
	draw_line(center, tip, glow_col, 5.4, true)
	draw_line(center, tip, Color(1.0, 1.0, 1.0, 0.98), 2.2, true)

	draw_circle(center, 5.0, Color(0.06, 0.08, 0.11, 0.92))
	draw_circle(center, 3.0, Color(1.0, 1.0, 1.0, 0.96))
