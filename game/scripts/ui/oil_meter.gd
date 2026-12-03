class_name OilMeter
extends Control

var current := 6
var maximum := 6
var dark := false


func set_values(value: int, max_value: int, is_dark: bool) -> void:
	current = value
	maximum = max_value
	dark = is_dark
	queue_redraw()


func _draw() -> void:
	var segments := maxi(maximum, 1)
	var dot_radius := minf(5.0, size.y * 0.36) if dark else 0.0
	var usable := maxf(0.0, size.x - dot_radius * 2.5)
	var step := minf(26.0, usable / float(segments))
	var gap := minf(4.0, step * 0.20)
	var width := maxf(0.0, step - gap)
	var height := minf(13.0, size.y * 0.82)
	for i in range(segments):
		var rect := Rect2(Vector2(i * step, (size.y - height) * 0.5), Vector2(width, height))
		var filled := i < current
		var color := Color("#d8a548") if filled else Color(0.27, 0.24, 0.18, 0.9)
		if dark and not filled:
			color = Color(0.20, 0.20, 0.24, 0.9)
		draw_rect(rect, color)
		draw_rect(rect, Color(0.95, 0.82, 0.53, 0.38 if filled else 0.15), false, 1.0)
	if dark:
		draw_circle(Vector2(size.x - dot_radius, size.y * 0.5), dot_radius, Color(0.55, 0.59, 0.72, 0.75))
