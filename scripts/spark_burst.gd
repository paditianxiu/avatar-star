extends Control

class Particle:
	var position := Vector2.ZERO
	var velocity := Vector2.ZERO
	var life := 0.0
	var max_life := 1.0
	var radius := 2.0
	var color := Color.WHITE


var _particles: Array[Particle] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func emit_burst(origin: Vector2, color: Color, count: int = 18) -> void:
	for index in range(count):
		var angle := randf() * TAU
		var speed := randf_range(55.0, 190.0)
		var particle := Particle.new()
		particle.position = origin
		particle.velocity = Vector2.RIGHT.rotated(angle) * speed
		particle.max_life = randf_range(0.45, 1.05)
		particle.life = particle.max_life
		particle.radius = randf_range(1.2, 3.2)
		particle.color = color.lerp(Color.WHITE, randf_range(0.0, 0.58))
		_particles.append(particle)
	set_process(true)


func _process(delta: float) -> void:
	for particle in _particles:
		particle.life -= delta
		particle.velocity *= 0.985
		particle.velocity.y += 20.0 * delta
		particle.position += particle.velocity * delta
	_particles = _particles.filter(func(particle: Particle) -> bool: return particle.life > 0.0)
	queue_redraw()
	if _particles.is_empty():
		set_process(false)


func _draw() -> void:
	for particle in _particles:
		var ratio := clampf(particle.life / particle.max_life, 0.0, 1.0)
		var color := particle.color
		color.a *= ratio
		draw_circle(particle.position, particle.radius * (0.6 + ratio * 0.6), color)
