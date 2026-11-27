extends Control

var accent := Color(0.25, 0.95, 0.92, 1.0)
var energy := 1.0
var _phase := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_accent(value: Color) -> void:
	accent = value
	queue_redraw()


func _process(delta: float) -> void:
	_phase += delta * 0.42
	queue_redraw()


func _draw() -> void:
	var center := size * Vector2(0.5, 0.52)
	var max_radius: float = minf(size.x, size.y) * 0.46
	for ring in range(5):
		var wave: float = fmod(_phase + float(ring) * 0.19, 1.0)
		var radius: float = max_radius * (0.22 + wave * 0.72)
		var alpha: float = (1.0 - wave) * 0.075 * energy
		draw_circle(center, radius, Color(accent.r, accent.g, accent.b, alpha))

	for index in range(3):
		var pulse: float = 0.5 + 0.5 * sin(_phase * 2.0 + float(index) * 2.1)
		var radius: float = max_radius * (0.31 + float(index) * 0.1 + pulse * 0.025)
		draw_arc(
			center,
			radius,
			0.0,
			TAU,
			96,
			Color(accent.r, accent.g, accent.b, 0.07 * energy),
			3.0,
			true
		)

	var core := Color(accent.r, accent.g, accent.b, 0.095 * energy)
	draw_circle(center, max_radius * 0.23, core)
