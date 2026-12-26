class_name Fx
extends Node2D
## Ondas expansivas y chispas. Hija de `WorldView`; posiciones de simulación.

const BURSTS: int = 12

var _world: WorldView
var _rings: Array[Dictionary] = []
var _bursts: Array[GPUParticles2D] = []
var _places: Array[Vector2] = []
var _next: int = 0


func setup(world: WorldView) -> void:
	_world = world
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(0.5, 0.0)
	glow.width = 12
	glow.height = 12
	glow.gradient = Gradient.new()
	glow.gradient.set_color(0, Palette.color(&"text"))
	glow.gradient.set_color(1, Palette.color(&"text", 0.0))
	var motion := ParticleProcessMaterial.new()
	motion.spread = 180.0
	motion.gravity = Vector3.ZERO
	motion.initial_velocity_min = 30.0
	motion.initial_velocity_max = 190.0
	motion.damping_min = 60.0
	motion.damping_max = 160.0
	motion.scale_min = 0.3
	motion.scale_max = 1.1
	var fade := CurveTexture.new()
	fade.curve = Curve.new()
	fade.curve.add_point(Vector2(0.0, 1.0))
	fade.curve.add_point(Vector2(1.0, 0.0))
	motion.alpha_curve = fade
	for i: int in BURSTS:
		var burst := GPUParticles2D.new()
		burst.process_material = motion
		burst.texture = glow
		burst.amount = 36
		burst.lifetime = 0.8
		burst.explosiveness = 0.95
		burst.one_shot = true
		burst.emitting = false
		add_child(burst)
		_bursts.append(burst)
		_places.append(Vector2.ZERO)


## `size` en píxeles.
func blast(pos: Vector2, size: float, color: Color) -> void:
	_rings.append({"pos": pos, "size": size, "color": color, "age": 0.0})
	var burst: GPUParticles2D = _bursts[_next]
	_places[_next] = pos
	_next = (_next + 1) % BURSTS
	burst.modulate = color.lightened(0.4)
	burst.scale = Vector2.ONE * clampf(size / 60.0, 0.4, 2.5)
	burst.restart()


func refresh(dt: float) -> void:
	for ring: Dictionary in _rings:
		ring["age"] += dt * 1.7
	_rings = _rings.filter(func(ring: Dictionary) -> bool: return ring["age"] < 1.0)
	for i: int in BURSTS:
		_bursts[i].position = _world.to_view(_places[i])
	queue_redraw()


func _draw() -> void:
	for ring: Dictionary in _rings:
		var age: float = ring["age"]
		var at: Vector2 = _world.to_view(ring["pos"])
		var size: float = ring["size"] * (1.0 - pow(1.0 - age, 3.0))
		var color: Color = ring["color"]
		draw_circle(at, size * 0.6, Color(color.lightened(0.5), 0.5 * pow(1.0 - age, 3.0)))
		draw_circle(at, size, Color(color, 0.16 * (1.0 - age)))
		draw_arc(at, size, 0.0, TAU, 48, Color(color.lightened(0.3), 0.9 * (1.0 - age)), 1.0 + 4.0 * (1.0 - age), true)
