class_name GameScreen
extends Node
## Pantalla de partida: entrada → simulación → vista.

const STEER_KEYS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D]

## Configuración de la próxima partida; la escribe el menú.
static var next_config: MatchConfig = MatchConfig.new()

var sim: GameSim
var player: ShipState
var weapon: int = Rules.Weapon.LASER
var paused: bool = false
## Destino del piloto automático, o `Vector2.INF`.
var waypoint: Vector2 = Vector2.INF
var _waypoint_planet: int = Rules.NONE
var _shake: float = 0.0
var _zoom: float = 1.0
var _pause: Control
var _pause_first: Button
var _options: OptionsPanel

@onready var world: WorldView = $World
@onready var fx: Fx = $World/Fx
@onready var camera: Camera2D = $Camera
@onready var sky: ColorRect = $Sky/Stars
@onready var hud: Hud = $Ui/Hud
@onready var sfx: Sfx = $Sfx


static func paint_sky(rect: ColorRect) -> void:
	var stars: ShaderMaterial = rect.material
	for pair: Array in [[&"space", &"space"], [&"nebula", &"nebula"], [&"dust", &"dust"], [&"star", &"text"], [&"tint", &"player"]]:
		stars.set_shader_parameter(pair[0], Palette.color(pair[1]))


func _ready() -> void:
	Controls.setup()
	sim = GameSim.new(next_config)
	player = sim.ships[0]
	world.setup(sim)
	fx.setup(world)
	hud.setup(sim)
	paint_sky(sky)
	_build_pause()
	sim.exploded.connect(_on_exploded)
	sim.fired.connect(_on_fired)
	sim.ship_hit.connect(_on_ship_hit)
	sim.ship_destroyed.connect(_on_ship_destroyed)
	sim.game_over.connect(_on_game_over)
	sim.trade_done.connect(_on_trade_done)
	hud.minimap.picked.connect(_on_map_picked)
	hud.orbit.acted.connect(func(_done: bool, sound: StringName) -> void: sfx.play(sound))
	hud.orbit.left.connect(_toggle_orbit)
	hud.notify("Tu base es %s. Mina, comercia y gana planetas." % sim.planets[player.home].title, &"text")


func _process(dt: float) -> void:
	var frozen: bool = paused or (Settings.pause_in_orbit and player.orbit >= 0 and not player.mining)
	if not paused:
		_steer(dt)
		frozen = frozen and player.thrust == Vector2.ZERO
	if not frozen:
		sim.tick(minf(dt, 0.1))
	_move_camera(dt)
	world.refresh(0.0 if frozen else dt, player.pos)
	fx.refresh(0.0 if frozen else dt)
	hud.weapon = weapon
	hud.minimap.waypoint = waypoint


# --- Entrada -----------------------------------------------------------------

func _steer(dt: float) -> void:
	# Con el foco en un panel, flechas y Espacio son de la interfaz.
	var in_ui: bool = get_viewport().gui_get_focus_owner() != null
	var axis := Vector2.ZERO
	if not in_ui:
		axis = Vector2(Input.get_axis(&"left", &"right"), Input.get_axis(&"up", &"down"))
	player.boost = Input.is_action_pressed(&"boost")
	if axis != Vector2.ZERO or not player.alive:
		waypoint = Vector2.INF
	if waypoint.is_finite():
		_autopilot()
	elif Settings.classic_controls:
		if player.orbit < 0:
			player.heading += axis.x * Rules.TURN_RATE * dt
		player.thrust = Vector2.from_angle(player.heading) * maxf(-axis.y, 0.0)
	else:
		player.thrust = axis.limit_length(1.0)
		if player.orbit < 0:
			var wanted: float = Rules.delta(player.pos, aim()).angle() if axis == Vector2.ZERO else axis.angle()
			player.heading = rotate_toward(player.heading, wanted, 12.0 * dt)
	var trigger: bool = Input.is_action_pressed(&"fire") and not in_ui
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null:
		trigger = true
	if trigger:
		sim.fire(player, weapon, aim())


func _autopilot() -> void:
	if player.orbit >= 0:
		sim.leave_orbit(player)
	player.steer_to(waypoint, 0.0)
	if not Rules.in_box(player.pos, waypoint, 400.0):
		return
	waypoint = Vector2.INF
	player.thrust = Vector2.ZERO
	if _waypoint_planet >= 0 and player.orbit < 0:
		_toggle_orbit()


## Punto de mira: el ratón, o un punto al frente con el control clásico.
func aim() -> Vector2:
	if Settings.classic_controls:
		return Rules.wrap_pos(player.pos + Vector2.from_angle(player.heading) * 3500.0)
	return world.to_sim(world.get_local_mouse_position())


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.physical_keycode in STEER_KEYS and not paused:
		get_viewport().gui_release_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if get_viewport().gui_get_focus_owner() != null and not paused:
			get_viewport().gui_release_focus()
		elif not sim.over and not _options.visible:
			set_paused(not paused)
		return
	if paused:
		return
	if event.is_action_pressed(&"orbit"):
		_toggle_orbit()
	elif event.is_action_pressed(&"shields"):
		player.shields_up = not player.shields_up
		sfx.play(&"click")
	elif event.is_action_pressed(&"stealth"):
		_device(sim.toggle_stealth(player))
	elif event.is_action_pressed(&"scream"):
		_device(sim.toggle_scream(player))
	elif event.is_action_pressed(&"antiplague"):
		_device(sim.use_antiplague(player))
	elif event.is_action_pressed(&"warp"):
		hud.warp_armed = not hud.warp_armed and player.inv[Rules.Item.WARP] > 0
		_device(hud.warp_armed)
	for i: int in Catalog.WEAPONS.size():
		if event.is_action_pressed(StringName("weapon_%d" % (i + 1))):
			weapon = i
			sfx.play(&"click", 0.6)


func _device(done: bool) -> void:
	sfx.play(&"dock" if done else &"deny")


func _toggle_orbit() -> void:
	get_viewport().gui_release_focus()
	if player.orbit >= 0:
		sim.leave_orbit(player)
	elif sim.enter_orbit(player):
		waypoint = Vector2.INF
		sfx.play(&"dock")
		world.paint_planet(player.orbit)


func _on_map_picked(pos: Vector2, planet: int) -> void:
	if hud.warp_armed:
		hud.warp_armed = false
		var from: Vector2 = player.pos
		if sim.warp(player, pos):
			sfx.play(&"warp")
			fx.blast(from, 60.0, Palette.color(&"shield"))
			fx.blast(player.pos, 90.0, Palette.color(&"shield"))
		else:
			sfx.play(&"deny")
	elif sim.barrier_kills(player) and Rules.quadrant(player.pos) != Rules.quadrant(pos):
		hud.notify("La barrera te destruiría: el piloto no cruza", &"alert")
		sfx.play(&"deny")
	elif player.alive and planet != player.orbit:
		waypoint = pos
		_waypoint_planet = planet


# --- Cámara y efectos --------------------------------------------------------

func _move_camera(dt: float) -> void:
	# Acerca en órbita y aleja con la velocidad.
	var wanted: float = 1.75 if player.orbit >= 0 else clampf(1.15 - player.notch() * 0.05, 0.65, 1.15)
	_zoom = lerpf(_zoom, wanted, 1.0 - exp(-2.5 * dt))
	_shake = maxf(_shake - dt * 1.8, 0.0)
	camera.zoom = Vector2.ONE * _zoom
	camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 14.0 * _shake * _shake * Settings.shake
	var stars: ShaderMaterial = sky.material
	stars.set_shader_parameter(&"offset", player.pos / WorldView.UNITS + camera.offset)
	stars.set_shader_parameter(&"zoom", _zoom)
	stars.set_shader_parameter(&"screen", sky.size)


## 1 junto al jugador, 0 a 6.000 unidades o más.
func _nearness(pos: Vector2) -> float:
	return clampf(1.0 - Rules.delta(player.pos, pos).length() / 6000.0, 0.0, 1.0)


func _on_exploded(pos: Vector2, kind: int, power: int) -> void:
	var near: float = _nearness(pos)
	if near <= 0.0:
		return
	var color: Color = Palette.color([&"player", &"mineral", &"alert", &"rival_c", &"text", &"energy"][kind])
	fx.blast(pos, [14.0, 34.0, 44.0, 60.0, 110.0, 70.0][kind], color)
	if kind != Rules.Weapon.LASER:
		_shake = minf(_shake + near * clampf(power / 5000.0, 0.15, 1.0), 1.0)
		sfx.play(&"boom", near * clampf(power / 4000.0, 0.35, 1.0))


func _on_fired(id: int, kind: int) -> void:
	var near: float = _nearness(sim.ships[id].pos) if id >= 0 else 0.4
	sfx.play([&"laser", &"torpedo", &"torpedo", &"heavy", &"heavy", &"heavy"][kind], near * 0.7)


func _on_trade_done(trader_id: int, planet_id: int, _income: int) -> void:
	if sim.ships[trader_id].trader_of == 0:
		sfx.play(&"coin", _nearness(sim.planets[planet_id].pos) * 0.6)


func _on_ship_hit(id: int, damage: int, shield_lost: bool) -> void:
	if sim.ships[id].trader_of == 0:
		hud.minimap.ping(sim.ships[id].route_to)
	if id != 0:
		return
	_shake = minf(_shake + damage / 2500.0, 1.0)
	sfx.play(&"hit", clampf(damage / 600.0, 0.2, 1.0))
	if shield_lost:
		hud.notify("Perdiste una capa de escudo", &"alert")
		sfx.play(&"alert")


func _on_ship_destroyed(id: int, _killer: int) -> void:
	var near: float = _nearness(sim.ships[id].pos)
	fx.blast(sim.ships[id].pos, 90.0, Palette.color(&"mineral"))
	sfx.play(&"boom", near)
	if id == 0:
		_shake = 1.0


# --- Pausa y final -----------------------------------------------------------

func _build_pause() -> void:
	_pause = Control.new()
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	$Ui.add_child(_pause)
	var column: VBoxContainer = Ui.dialog(_pause, "Pausa", 300.0)
	_pause_first = Ui.button("Continuar", set_paused.bind(false))
	column.add_child(_pause_first)
	column.add_child(Ui.button("Ajustes", func() -> void:
		_pause.hide()
		_options.open()))
	column.add_child(Ui.button("Reiniciar mapa", restart))
	column.add_child(Ui.button("Menú principal", leave))
	_pause.hide()
	_options = OptionsPanel.new()
	$Ui.add_child(_options)
	_options.closed.connect(set_paused.bind(true))


func set_paused(on: bool) -> void:
	paused = on
	_pause.visible = on
	if on:
		_pause_first.grab_focus()
	else:
		get_viewport().gui_release_focus()


func restart() -> void:
	get_tree().reload_current_scene()


func leave() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_game_over(winner: int, reason: String) -> void:
	paused = true
	var won: bool = winner == player.side
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	$Ui.add_child(screen)
	var column: VBoxContainer = Ui.dialog(screen, "", 460.0)
	var title: Label = Ui.label("VICTORIA" if won else "DERROTA", &"LabelTitle")
	title.modulate = Palette.color(&"text" if won else &"alert")
	column.add_child(title)
	column.add_child(Ui.label("Motivo: %s." % reason))
	var table: Array = range(sim.sides)
	table.sort_custom(func(a: int, b: int) -> bool: return sim.score(a) > sim.score(b))
	for side: int in table:
		var line: Label = Ui.label("%s: %s puntos, %s" % ["Tú" if side == 0 else Hud.captain_name(sim, side), Ui.number(sim.score(side)), Hud.planets_text(sim.count_planets(side))])
		line.modulate = Palette.captain(side)
		column.add_child(line)
	var again: Button = Ui.button("Repetir mapa", restart)
	column.add_child(again)
	column.add_child(Ui.button("Menú principal", leave))
	again.grab_focus()
	sfx.play(&"warp" if won else &"alert")
