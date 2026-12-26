class_name GameScreen
extends Node
## Pantalla de partida: entrada → simulación → vista.

## Configuración de la próxima partida; la escribe el menú.
static var next_config: MatchConfig = MatchConfig.new()

var sim: GameSim
var player: ShipState
var weapon: int = Rules.Weapon.LASER
var _shake: float = 0.0
var _zoom: float = 1.0

@onready var world: WorldView = $World
@onready var camera: Camera2D = $Camera
@onready var sky: ColorRect = $Sky/Stars


func _ready() -> void:
	Controls.setup()
	sim = GameSim.new(next_config)
	player = sim.ships[0]
	world.setup(sim)
	sim.exploded.connect(_on_exploded)
	var stars: ShaderMaterial = sky.material
	for pair: Array in [[&"space", &"space"], [&"nebula", &"nebula"], [&"dust", &"dust"], [&"star", &"text"], [&"tint", &"player"]]:
		stars.set_shader_parameter(pair[0], Palette.color(pair[1]))


func _process(dt: float) -> void:
	_steer(dt)
	sim.tick(minf(dt, 0.1))
	_move_camera(dt)
	world.refresh(dt, player.pos)


func _steer(dt: float) -> void:
	player.boost = Input.is_action_pressed(&"boost")
	var axis := Vector2(Input.get_axis(&"left", &"right"), Input.get_axis(&"up", &"down"))
	if Settings.classic_controls:
		player.heading += axis.x * Rules.TURN_RATE * dt
		player.thrust = Vector2.from_angle(player.heading) * maxf(-axis.y, 0.0)
	else:
		player.thrust = axis.limit_length(1.0)
		if player.orbit < 0:
			player.heading = rotate_toward(player.heading, (aim() - player.pos).angle() if axis == Vector2.ZERO else axis.angle(), 12.0 * dt)
	if Input.is_action_pressed(&"fire") or (not Settings.classic_controls and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		sim.fire(player, weapon, aim())


## Punto de mira: el ratón, o un punto al frente con el control clásico.
func aim() -> Vector2:
	if Settings.classic_controls:
		return player.pos + Vector2.from_angle(player.heading) * 3500.0
	return player.pos + world.get_local_mouse_position() * WorldView.UNITS


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"orbit"):
		if player.orbit >= 0:
			sim.leave_orbit(player)
		else:
			sim.enter_orbit(player)
	elif event.is_action_pressed(&"shields"):
		player.shields_up = not player.shields_up
	for i: int in Catalog.WEAPONS.size():
		if event.is_action_pressed(StringName("weapon_%d" % (i + 1))):
			weapon = i


func _move_camera(dt: float) -> void:
	# Acerca en órbita y aleja con la velocidad.
	var wanted: float = 1.35 if player.orbit >= 0 else clampf(1.15 - player.notch() * 0.05, 0.65, 1.15)
	_zoom = lerpf(_zoom, wanted, 1.0 - exp(-2.5 * dt))
	_shake = maxf(_shake - dt * 1.8, 0.0)
	camera.zoom = Vector2.ONE * _zoom
	camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 14.0 * _shake * _shake * Settings.shake
	var stars: ShaderMaterial = sky.material
	stars.set_shader_parameter(&"offset", player.pos / WorldView.UNITS + camera.offset)
	stars.set_shader_parameter(&"zoom", _zoom)
	stars.set_shader_parameter(&"screen", sky.size)


func _on_exploded(pos: Vector2, _weapon: int, power: int) -> void:
	var near: float = clampf(1.0 - Rules.delta(player.pos, pos).length() / 5000.0, 0.0, 1.0)
	_shake = minf(_shake + near * clampf(power / 4000.0, 0.15, 1.0), 1.0)
