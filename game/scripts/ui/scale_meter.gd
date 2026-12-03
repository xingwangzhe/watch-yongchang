class_name ScaleMeter
extends Control

const COLORS := {
	"red": Color("#d65342"),
	"yellow": Color("#d8b64d"),
	"blue": Color("#4c8fbf"),
	"green": Color("#5b9b61"),
	"black": Color("#34313e"),
}

var collected: Array[String] = []


func set_scales(values: Array) -> void:
	collected.clear()
	for value in values:
		collected.append(str(value))
	queue_redraw()


func _draw() -> void:
	var order := ["red", "yellow", "blue", "green", "black"]
	var step := minf(26.0, size.x / float(order.size()))
	var radius := minf(10.0, minf(step * 0.40, size.y * 0.44))
	if radius <= 0.0:
		return
	var line := minf(1.6, radius * 0.2)
	for i in range(order.size()):
		var color_name: String = order[i]
		var center := Vector2((i + 0.5) * step, size.y * 0.5)
		var unlocked := collected.has(color_name)
		var color: Color = COLORS[color_name]
		if unlocked:
			draw_circle(center, radius * 0.90, Color(color, 0.24))
			draw_circle(center, radius * 0.60, color)
			draw_arc(center, radius, 0.0, TAU, 18, Color(color, 0.88), line, true)
		else:
			draw_circle(center, radius * 0.70, Color(0.15, 0.15, 0.16, 0.9))
			draw_arc(center, radius * 0.80, 0.0, TAU, 16, Color(0.55, 0.49, 0.37, 0.28), line, true)
