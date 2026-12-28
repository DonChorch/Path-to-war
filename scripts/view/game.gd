class_name GameScreen
extends Node
## Pantalla de partida: entrada → simulación → vista.

const STEER_KEYS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D]
## Cuánto se achica todo con la vista alejada: 0,7 deja ver un 43 % más de lado a lado.
const FAR: float = 0.7

## Configuración de la próxima partida; la escribe el menú.
static var next_config: MatchConfig = MatchConfig.new()

## Partida cargada que hay que seguir en vez de crear una; la escribe el menú.
static var next_sim: GameSim

## Misión con la que empieza la próxima partida, o NONE; la escribe el menú y la repite «Reiniciar mapa».
static var next_mission: int = Rules.NONE

var sim: GameSim
var player: ShipState
var weapon: int = Rules.Weapon.LASER
var paused: bool = false
## Destino del piloto automático, o `Vector2.INF`.
var waypoint: Vector2 = Vector2.INF
var _waypoint_planet: int = Rules.NONE
var _shake: float = 0.0
## Si se estaba disparando en el fotograma anterior.
var _trigger: bool = false
## Arma elegida y munición que tenía: avisa al gastar la última.
var _stock: Vector2i
## Instante congelado que da peso a un gran impacto; en red no se usa.
var _freeze: float = 0.0
var _flash := ColorRect.new()
## De dónde vino la última explosión: el escudo ondula desde ahí.
var _last_blast: Vector2
## Punto que sigue la cámara.
var _eye: Vector2
## Como `_eye`, pero sin saltar al cruzar el borde: el fondo no se corta.
var _sky_eye: Vector2
var _zoom: float = 1.0
## Vista alejada, con Z o la rueda. Sigue igual en la próxima partida.
static var far: bool = false
var _pause: Control
var _pause_first: Button
var _options: OptionsPanel
var _saves: SavesPanel
## Conexión de esta partida, o `null` si es de un jugador.
var _net: Net

@onready var world: WorldView = $World
@onready var fx: Fx = $World/Fx
@onready var camera: Camera2D = $Camera
@onready var sky: ColorRect = $Sky/Stars
@onready var hud: Hud = $Ui/Hud
@onready var sfx: Sfx = $Sfx


static func paint_sky(rect: ColorRect) -> void:
	var stars: ShaderMaterial = rect.material
	stars.set_shader_parameter(&"gas", preload("res://resources/nebula.png"))
	for pair: Array in [[&"space", &"space"], [&"nebula", &"nebula"], [&"dust", &"dust"], [&"hot", &"nebula_hot"], [&"cold", &"nebula_cold"], [&"star", &"text"], [&"tint", &"player"]]:
		stars.set_shader_parameter(pair[0], Palette.color(pair[1]))


func _ready() -> void:
	Controls.setup()
	Music.shared().play(&"explore")
	var resumed: bool = next_sim != null
	sim = next_sim if resumed else GameSim.new(next_config)
	next_sim = null
	_net = Net.link
	Balance.apply(Settings.tuning if BalancePanel.available() else {})
	if _net != null:
		sim.me = _net.seat
	elif next_mission == Missions.DRILL and not resumed:
		Drill.start(sim)
	elif next_mission == Missions.CONQUEST and not resumed:
		Conquest.start(sim)
	elif next_mission == Missions.ENVOY and not resumed:
		Envoy.start(sim)
	elif not resumed:
		sim.mission = next_mission
	player = sim.ships[sim.me]
	world.setup(sim)
	fx.setup(world)
	fx.razed.connect(_on_razed)
	fx.hold_filled.connect(func() -> void:
		sfx.play(&"coin")
		hud.notify("Bodega llena: vende el mineral", &"mineral"))
	fx.leveled.connect(func(level: int, top: bool) -> void:
		# Cada nivel suena más agudo que el anterior.
		sfx.play(&"colony", 0.9, 0.8 + 0.12 * level)
		if top:
			sfx.play(&"warp", 0.5, 1.5))
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Palette.color(&"text", 0.0)
	$Ui.add_child(_flash)
	$Ui.move_child(_flash, 0)
	hud.setup(sim)
	hud.coach.world = world
	hud.coach.skipped.connect(func() -> void:
		get_viewport().gui_release_focus()
		command(&"skip_missions", [], &"click"))
	hud.coach.course_wanted.connect(func(mission: int) -> void:
		MainMenu.guide(mission)
		restart())
	paint_sky(sky)
	_build_pause()
	sim.exploded.connect(_on_exploded)
	sim.fired.connect(_on_fired)
	sim.ship_hit.connect(_on_ship_hit)
	sim.ship_destroyed.connect(_on_ship_destroyed)
	sim.game_over.connect(_on_game_over)
	sim.trade_done.connect(_on_trade_done)
	sim.notice.connect(_on_notice)
	hud.minimap.picked.connect(_on_map_picked)
	hud.drained.connect(func(_level: int) -> void: sfx.play(&"deny"))
	hud.orbit.wanted.connect(command)
	hud.orbit.left.connect(_toggle_orbit)
	hud.diplomacy.wanted.connect(command)
	hud.comms.wanted.connect(command)
	# En la práctica no tapa la primera misión: ahí se abre con T.
	if not resumed and sim.mission < 0:
		hud.comms.refresh()
		hud.comms.show()
	hud.notify(tr("Partida cargada.") if resumed else tr("Tu base es %s. Mina, comercia y gana planetas.") % sim.planets[player.home].title, &"text")
	if _net != null:
		_net.answered.connect(_on_answered)
		_net.closed.connect(_on_net_closed)
		_net.attach(sim)


func _process(dt: float) -> void:
	var frozen: bool = paused or (Settings.pause_in_orbit and player.orbit >= 0 and not player.mining)
	var trigger: bool = false
	if not paused:
		trigger = _steer(dt)
		frozen = frozen and player.thrust == Vector2.ZERO
	if _net != null:
		# En red nadie detiene a los demás: la pausa solo suelta los mandos.
		if paused:
			player.thrust = Vector2.ZERO
			player.boost = false
		frozen = sim.over or _net.waiting(dt)
	if Net.is_client():
		_net.send_input(player, trigger, weapon, aim(), dt)
		if not frozen:
			sim.coast(minf(dt, 0.1))
	elif not frozen and _freeze <= 0.0:
		if trigger:
			sim.fire(player, weapon, aim())
		if _net != null:
			_net.drive(dt)
		sim.tick(minf(dt, 0.1))
	if _net != null and _net.hosting:
		_net.broadcast(dt)
	_freeze -= dt
	var before: Vector2 = _eye
	_eye = _watched().pos
	_sky_eye += Rules.delta(before, _eye)
	_move_camera(dt)
	world.refresh(0.0 if frozen else dt, _eye)
	fx.refresh(0.0 if frozen else dt)
	hud.weapon = weapon
	_show_reticle(trigger, dt)
	hud.minimap.waypoint = waypoint
	hud.minimap.goal = hud.coach.goal()
	world.goal = hud.minimap.goal
	hud.minimap.aims = hud.orbit.aims()
	hud.minimap.hostile = hud.orbit.on_fleets()
	hud.orbit.away = world.goal.is_finite()


# --- Entrada -----------------------------------------------------------------

## Aplica los mandos a la nave propia. Devuelve si se quiere disparar.
func _steer(dt: float) -> bool:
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
	var hovered: Control = get_viewport().gui_get_hovered_control()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and (hovered == null or hovered.is_in_group(&"help")):
		trigger = true
	return trigger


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


## La mira del arma elegida. Con el control clásico el ratón no apunta: queda la flecha.
func _show_reticle(trigger: bool, dt: float) -> void:
	var ammo: int = Catalog.WEAPONS[weapon].ammo
	var stock: int = 1 if ammo < 0 else player.inv[ammo]
	var clicked: bool = trigger and not _trigger
	_trigger = trigger
	if player.alive and stock <= 0 and (clicked or (_stock.x == weapon and _stock.y > 0)):
		hud.notify(tr("Sin munición de %s: compra más en un planeta") % tr(Catalog.WEAPONS[weapon].title).to_lower(), &"alert")
		sfx.play(&"deny")
		Reticle.kick(true)
	elif clicked:
		Reticle.kick()
	_stock = Vector2i(weapon, stock)
	if Settings.classic_controls or player.eliminated or sim.over:
		Reticle.clear(get_tree())
		return
	var ready: bool = player.alive and not player.mining and player.charge > Rules.SHOT_COST and stock > 0
	Reticle.aim(get_tree(), weapon, ready, get_window().get_final_transform().get_scale().x, dt)


func _exit_tree() -> void:
	Reticle.clear(get_tree())


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.physical_keycode in STEER_KEYS and not paused:
		get_viewport().gui_release_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if hud.diplomacy.visible and not paused:
			hud.diplomacy.toggle()
			get_viewport().gui_release_focus()
		elif hud.comms.visible and not paused:
			hud.comms.toggle()
		elif get_viewport().gui_get_focus_owner() != null and not paused:
			get_viewport().gui_release_focus()
		elif not sim.over and not _options.visible and not (_saves != null and _saves.visible):
			set_paused(not paused)
		return
	if paused:
		return
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		far = wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN
	elif event.is_action_pressed(&"zoom"):
		far = not far
	if event.is_action_pressed(&"orbit"):
		_toggle_orbit()
	elif event.is_action_pressed(&"diplomacy"):
		hud.diplomacy.toggle()
		if not hud.diplomacy.visible:
			get_viewport().gui_release_focus()
	elif event.is_action_pressed(&"comms"):
		hud.comms.toggle()
	elif event.is_action_pressed(&"shields"):
		command(&"shields", [], &"click")
	elif event.is_action_pressed(&"stealth"):
		command(&"stealth", [], &"stealth")
	elif event.is_action_pressed(&"scream"):
		command(&"scream", [], &"scream")
	elif event.is_action_pressed(&"antiplague"):
		command(&"antiplague", [], &"dock")
	elif event.is_action_pressed(&"warp"):
		hud.warp_armed = not hud.warp_armed and player.inv[Rules.Item.WARP] > 0
		sfx.play(&"dock" if hud.warp_armed else &"deny")
	for i: int in Catalog.WEAPONS.size():
		if event.is_action_pressed(StringName("weapon_%d" % (i + 1))):
			weapon = i
			sfx.play(&"click", 0.6)


## Da una orden: aquí mismo, o al anfitrión si la partida es de otro equipo.
func command(name_: StringName, args: Array, sound: StringName) -> void:
	if Net.is_client():
		_net.send_order(name_, args, sound)
	else:
		_on_answered(sim.order(sim.me, name_, args), sound)


func _on_answered(done: bool, sound: StringName) -> void:
	sfx.play(sound if done else &"deny")
	if done and sound == &"warp":
		fx.blast(player.pos, 90.0, Palette.color(&"shield"))
	hud.orbit.refresh_soon()
	hud.diplomacy.refresh()
	if hud.comms.visible:
		hud.comms.refresh()


func _toggle_orbit() -> void:
	get_viewport().gui_release_focus()
	if player.orbit >= 0:
		command(&"leave_orbit", [], &"click")
	elif player.alive and sim.planet_at(player.pos) != null:
		waypoint = Vector2.INF
		command(&"enter_orbit", [], &"dock")
		world.paint_planet(sim.planet_at(player.pos).id)
	elif player.mining or sim.asteroid_at(player.pos) != null:
		waypoint = Vector2.INF
		player.thrust = Vector2.ZERO
		command(&"mining", [], &"click")


func _on_map_picked(pos: Vector2, planet: int) -> void:
	if hud.warp_armed:
		hud.warp_armed = false
		fx.blast(player.pos, 60.0, Palette.color(&"shield"))
		command(&"warp", [pos], &"warp")
	elif sim.barrier_kills(player) and Rules.quadrant(player.pos) != Rules.quadrant(pos):
		hud.notify("La barrera te destruiría: el piloto no cruza", &"alert")
		sfx.play(&"deny")
	elif player.alive and planet != player.orbit:
		waypoint = pos
		_waypoint_planet = planet


# --- Cámara y efectos --------------------------------------------------------

## La nave propia o, si quedó fuera de la partida, la de quien siga en pie.
func _watched() -> ShipState:
	if player.eliminated:
		for i: int in sim.captains:
			if sim.ships[i].alive:
				return sim.ships[i]
	return player


func _move_camera(dt: float) -> void:
	# Acerca en órbita y aleja con la velocidad.
	var wanted: float = 1.75 if player.orbit >= 0 else clampf(1.15 - player.notch() * 0.05, 0.65, 1.15)
	if far:
		# Nunca más ancho que el mapa: da la vuelta y se vería cortado.
		wanted = maxf(wanted * FAR, get_viewport().get_visible_rect().size.x * WorldView.UNITS / Rules.world)
	_zoom = lerpf(_zoom, wanted, 1.0 - exp(-2.5 * dt))
	_shake = maxf(_shake - dt * 1.8, 0.0)
	_flash.color.a = maxf(_flash.color.a - dt * 1.1, 0.0)
	camera.zoom = Vector2.ONE * _zoom
	camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 14.0 * _shake * _shake * Settings.shake
	var stars: ShaderMaterial = sky.material
	stars.set_shader_parameter(&"offset", _sky_eye / WorldView.UNITS + camera.offset)
	stars.set_shader_parameter(&"zoom", _zoom)
	stars.set_shader_parameter(&"screen", sky.size)


## 1 junto al jugador, 0 a 6.000 unidades o más.
func _nearness(pos: Vector2) -> float:
	return clampf(1.0 - Rules.delta(_eye, pos).length() / 6000.0, 0.0, 1.0)


func _on_exploded(pos: Vector2, kind: int, power: int) -> void:
	_last_blast = pos
	var near: float = _nearness(pos)
	if near <= 0.0:
		return
	var color: Color = Palette.color(Reticle.COLORS[kind])
	fx.blast(pos, [14.0, 34.0, 44.0, 60.0, 110.0, 70.0][kind], color, kind)
	if kind == Rules.Weapon.NEUTRON:
		_nuke(pos, power, near)
	elif kind != Rules.Weapon.LASER:
		_shake = minf(_shake + near * clampf(power / 5000.0, 0.15, 1.0), 1.0)
		sfx.play(&"boom", near * clampf(power / 4000.0, 0.35, 1.0))


func _nuke(pos: Vector2, power: int, near: float) -> void:
	var target: PlanetState = null
	for p: PlanetState in sim.planets:
		if Rules.blast(power, pos, p.pos) > 100 and (target == null or Rules.delta(pos, p.pos).length() < Rules.delta(pos, target.pos).length()):
			target = p
	fx.nuke(pos, target)
	_shake = maxf(_shake, 0.4 + 0.6 * near)
	sfx.play(&"nuke", near if target == null else maxf(near, 0.6))
	if target != null:
		_blaze(0.3 + 0.4 * near)
		_freeze = 0.07
		sfx.play(&"boom_big", maxf(near, 0.6), 0.7)


func _on_razed(pos: Vector2) -> void:
	var near: float = maxf(_nearness(pos), 0.6)
	_shake = 1.0
	_blaze(0.8 * near)
	_freeze = 0.12
	sfx.play(&"nuke", near, 0.75)
	sfx.play(&"boom_big", near, 0.5)


## Destello de pantalla, con un golpe de cámara. Nunca más de dos por segundo, y se regula con la sacudida.
func _blaze(strength: float) -> void:
	if _flash.color.a <= 0.05:
		_flash.color.a = strength * Settings.shake
	_zoom *= 1.0 + 0.06 * strength * Settings.shake


func _on_fired(id: int, kind: int) -> void:
	if id == sim.me:
		Reticle.kick()
	var near: float = _nearness(sim.ships[id].pos if id >= 0 else sim.planets[-id - 1].pos)
	sfx.play([&"laser", &"torpedo", &"mine", &"plasma", &"neutron", &"plague"][kind], near * 0.7)
	if id >= 0 and near > 0.0:
		fx.flash(sim.ships[id], Palette.captain(sim.head_of(sim.ships[id].side)), [9.0, 14.0, 9.0, 20.0, 90.0, 16.0][kind])
		if kind == Rules.Weapon.NEUTRON:
			_shake = maxf(_shake, 0.7 * near)


func _on_trade_done(trader_id: int, planet_id: int, income: int) -> void:
	if sim.ships[trader_id].trader_of == sim.me:
		fx.earn(sim.planets[planet_id], income)
		sfx.play(&"coin", _nearness(sim.planets[planet_id].pos) * 0.6)


func _on_ship_hit(id: int, damage: int, shield_lost: bool) -> void:
	if sim.ships[id].trader_of == sim.me:
		hud.minimap.ping(sim.ships[id].route_to)
	if shield_lost or sim.effective_layers(sim.ships[id]) > 0:
		world.fleet.strike(sim.ships[id], _last_blast, damage)
	if shield_lost and _nearness(sim.ships[id].pos) > 0.0:
		fx.shatter(sim.ships[id], world.fleet.shield_radius(sim.ships[id]))
	if id == sim.me or _nearness(sim.ships[id].pos) > 0.5:
		Music.shared().fight()
	if id != sim.me:
		return
	_shake = minf(_shake + damage / 2500.0, 1.0)
	sfx.play(&"hit", clampf(damage / 600.0, 0.2, 1.0))
	if shield_lost:
		hud.notify(tr("Perdiste una capa de escudo"), &"alert")
		sfx.play(&"shield_down")


func _on_notice(captain: int, _key: StringName, _args: Dictionary, kind: StringName) -> void:
	if captain == sim.me and kind == &"alert":
		sfx.alarm()


func _on_ship_destroyed(id: int, _killer: int) -> void:
	var ship: ShipState = sim.ships[id]
	var near: float = _nearness(ship.pos)
	var big: bool = not ship.is_drone or ship.flagship == id
	if near > 0.0:
		world.fleet.wreck(ship)
		if big:
			fx.nova(ship.pos, Palette.captain(sim.head_of(ship.side)))
			_shake = maxf(_shake, 0.3 + 0.7 * near)
			_blaze(0.45 * near)
			sfx.play(&"nuke", near * 0.7, 1.2)
		else:
			fx.blast(ship.pos, 90.0, Palette.color(&"mineral"), Rules.Weapon.MINE)
	sfx.play(&"boom_big" if big else &"boom", near)
	if id == sim.me:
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
	if _net == null:
		_saves = SavesPanel.new()
		_saves.sim = sim
		_saves.closed.connect(set_paused.bind(true))
		column.add_child(Ui.button("Guardar partida", func() -> void:
			_pause.hide()
			_saves.open()))
		column.add_child(Ui.button("Reiniciar mapa", restart))
	if BalancePanel.available():
		var tuner := BalancePanel.new()
		tuner.closed.connect(set_paused.bind(true))
		$Ui.add_child(tuner)
		column.add_child(Ui.button("Balance del combate", func() -> void:
			_pause.hide()
			tuner.open()))
	column.add_child(Ui.button("Menú principal" if _net == null else ("Cerrar la partida para todos" if _net.hosting else "Salir de la partida"), leave))
	_pause.hide()
	_options = OptionsPanel.new()
	$Ui.add_child(_options)
	if _saves != null:
		$Ui.add_child(_saves)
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
	if Net.link != null:
		Net.link.leave()
		return
	_to_menu()


func _on_net_closed(reason: String) -> void:
	LobbyScreen.last_error = reason
	_to_menu()


func _to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_game_over(winner: int, reason: StringName, args: Dictionary) -> void:
	if Net.is_client():
		Settings.remember_match("")
	paused = true
	Music.shared().stop()
	var won: bool = sim.relation(winner, player.side) == Rules.Pact.ALLY
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	$Ui.add_child(screen)
	var column: VBoxContainer = Ui.dialog(screen, "", 460.0)
	var title: Label = Ui.label("VICTORIA" if won else "DERROTA", &"LabelTitle")
	title.modulate = Palette.color(&"text" if won else &"alert")
	column.add_child(title)
	column.add_child(Ui.label(tr("Motivo: %s.") % Hud.say(sim, Notices.ENDINGS[reason], args)))
	if won and winner != player.side:
		column.add_child(Ui.label("Ganas junto a tu aliado."))
	var table: Array = range(sim.sides)
	table.sort_custom(func(a: int, b: int) -> bool: return sim.score(a) > sim.score(b))
	for side: int in table:
		var line: Label = Ui.label(tr("{0}: {1} puntos, {2}").format([tr("Tú") if side == player.side and sim.sides == sim.captains else (tr("Tu equipo") if side == player.side else Hud.faction_name(sim, side)), Ui.number(sim.score(side)), Hud.planets_text(sim.count_planets(side))]))
		line.modulate = Palette.captain(sim.head_of(side))
		column.add_child(line)
		var quest: int = sim.quests[side]
		if quest != Rules.NONE:
			column.add_child(Ui.label("      " + tr("Misión: {0}, {1}").format([tr(Secrets.LIST[quest]["title"]), CommsPanel.progress_text(sim.quest_now[side], Secrets.goal(sim, side, quest))]), &"LabelDim"))
	var again: Button = Ui.button("Repetir mapa", restart) if _net == null else Ui.button("Volver a la sala", _to_menu)
	column.add_child(again)
	column.add_child(Ui.button("Menú principal" if _net == null else "Desconectarse", leave))
	again.grab_focus()
	sfx.play(&"victory" if won else &"defeat")
