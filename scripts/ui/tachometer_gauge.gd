extends Control

## Minimalist white arc tachometer gauge inspired by the reference HUD.

var rpm_ratio: float = 0.1


func set_rpm(rpm: float, min_rpm: float = 1500.0, max_rpm: float = 9000.0) -> void:
	rpm_ratio = clampf((rpm - min_rpm) / maxf(max_rpm - min_rpm, 1.0), 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.85)
	var radius := minf(size.x * 0.44, size.y * 0.72)
	var start_ang := PI * 1.05
	var end_ang := PI * 1.95

	draw_arc(center, radius, start_ang, end_ang, 28, Color(1, 1, 1, 0.75), 2.0, true)

	for i in range(9):
		var t := float(i) / 8.0
		var ang := lerpf(start_ang, end_ang, t)
		var outer := center + Vector2(cos(ang), sin(ang)) * radius
		var inner := center + Vector2(cos(ang), sin(ang)) * (radius - 6.0)
		var col := Color(0.95, 0.3, 0.25, 0.9) if i >= 7 else Color(1, 1, 1, 0.75)
		draw_line(inner, outer, col, 1.8, true)

	var needle_ang := lerpf(start_ang, end_ang, rpm_ratio)
	var tip := center + Vector2(cos(needle_ang), sin(needle_ang)) * (radius - 4.0)
	draw_line(center, tip, Color(1, 1, 1, 0.95), 2.5, true)
	draw_circle(center, 3.5, Color(1, 1, 1, 0.95))
