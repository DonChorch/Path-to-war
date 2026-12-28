class_name Minimap
extends Control
## Radar de toda la galaxia. Clic: piloto automático o salto.

signal picked(pos: Vector2, planet: int)

const SIDE: float = 208.0
const SNAP: float = 9.0
const INFLUENCE: Shader = preload("res://shaders/influence.gdshader")

var sim: GameSim
var waypoint: Vector2 = Vector2.INF
## Adónde manda la misión, o `Vector2.INF`.
var goal: Vector2 = Vector2.INF
## La práctica pide elegir un punto aquí.
var lit: bool = false
## Tramos que señala el panel de órbita (planetas de salida y destino), y si son para atacar.
var aims: Array[Vector2i] = []
var hostile: bool = false
var _pings: Dictionary[int, float] = {}
## Segundos que le quedan de parpadeo a la ruta de cada carguero propio atacado.
var _raided: Dictionary[int, float] = {}
var _stains: PackedVector4Array = []
var _ground := ColorRect.new()


func setup(game: GameSim) -> void:
	sim = game
	sim.planet_hit.connect(_on_planet_hit)
	sim.ship_hit.connect(_on_ship_hit)
	for p: PlanetState in sim.planets:
		_stains.append(Vector4(p.pos.x / Rules.world, p.pos.y / Rules.world, 0.0, 0.0))
	# El sombreador siempre lee 64.
	_stains.resize(64)
	var paint := ShaderMaterial.new()
	paint.shader = INFLUENCE
	paint.set_shader_parameter(&"ground", Palette.color(&"surface"))
	var tints: PackedColorArray = []
	for side: int in Rules.CAPTAINS:
		tints.append(Palette.captain(sim.head_of(side) if side < sim.sides else side))
	paint.set_shader_parameter(&"tints", tints)
	_ground.material = paint
	_ground.show_behind_parent = true
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ground)
	_ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(dt: float) -> void:
	for timers: Dictionary[int, float] in [_pings, _raided]:
		for id: int in timers.keys():
			timers[id] -= dt
			if timers[id] <= 0.0:
				timers.erase(id)
	_spread(dt)
	queue_redraw()


## La mancha crece al ganar un planeta y se encoge al perderlo; solo cuenta lo explorado.
func _spread(dt: float) -> void:
	for p: PlanetState in sim.planets:
		var stain: Vector4 = _stains[p.id]
		var side: int = Fog.side_of(sim, _mine(), p) if _known(p) else Rules.NONE
		var goal: float = 0.0
		if stain.z < 0.002 and side != Rules.NONE:
			stain.w = side
		if side == int(stain.w):
			# Lo que cambió fuera de la vista no se nota en la mancha.
			goal = maxf(stain.z, Rules.INFLUENCE / Rules.world) if Fog.stale(sim, _mine(), p) else sim.influence(p) / Rules.world
		stain.z = lerpf(stain.z, goal, 1.0 - exp(-3.0 * dt))
		_stains[p.id] = stain
	(_ground.material as ShaderMaterial).set_shader_parameter(&"worlds", _stains)


func _on_planet_hit(id: int, _attacker: int) -> void:
	if sim.side_of(sim.planets[id]) == sim.ships[sim.me].side:
		ping(id)


func _on_ship_hit(id: int, _damage: int, _lost: bool) -> void:
	if sim.ships[id].trader_of == sim.me:
		_raided[id] = 4.0


## Aviso rojo sobre un planeta.
func ping(id: int) -> void:
	_pings[id] = 4.0


func to_map(pos: Vector2) -> Vector2:
	return pos / Rules.world * size


func _sun_near(point: Vector2) -> int:
	for sun: int in sim.suns.size():
		if to_map(sim.suns[sun]).distance_to(point) < SNAP:
			return sun
	return Rules.NONE


func _planet_near(point: Vector2) -> int:
	var best: float = SNAP
	var found: int = Rules.NONE
	for p: PlanetState in sim.planets:
		var distance: float = to_map(p.pos).distance_to(point)
		if distance < best:
			best = distance
			found = p.id
	return found


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var planet: int = _planet_near(click.position)
		var goal: Vector2 = sim.planets[planet].pos if planet >= 0 else click.position / size * Rules.world
		var sun: int = _sun_near(click.position)
		if planet < 0 and sun >= 0:
			goal = sim.suns[sun]
		elif planet < 0:
			for rock: AsteroidState in sim.asteroids:
				if to_map(rock.pos).distance_to(click.position) < 3.0:
					goal = rock.pos
		picked.emit(goal, planet)
		accept_event()


func _get_tooltip(at: Vector2) -> String:
	var id: int = _planet_near(at)
	if id < 0:
		var sun: int = _sun_near(at)
		if sun < 0:
			return ""
		var side: int = sim.spheres[sun]
		if side == Rules.NONE:
			return tr("Sol %s: sin esfera") % Dyson.NAMES[sun]
		return tr("Sol {0}: esfera de {1}, gana en {2}").format([Dyson.NAMES[sun], Hud.faction_name(sim, side), Ui.clock(maxf(Dyson.left(sim, sun), 0.0))])
	var p: PlanetState = sim.planets[id]
	if not _known(p):
		return tr("%s: sin explorar") % p.title
	var kind: String = tr(p.world().title).to_lower()
	if not Fog.sees(sim, _mine(), p):
		return tr("{0}: mundo {1}. La última vez que lo viste: {2}.").format([p.title, kind, _memory(p)])
	if p.empire == 0:
		return "%s: %s, %s, %s t" % [p.title, kind, Hud.side_name(sim, p).to_lower(), Ui.number(p.resources)]
	return tr("{0}: mundo {1}. {2}. Desarrollo {3} %").format([p.title, kind, Hud.side_name(sim, p), int(p.development() * 100.0 / Rules.SCALE)])


## Tramos rectos entre dos planetas. Si el camino corto cruza el borde, sigue por el lado opuesto.
func lane(a: int, b: int) -> Array[PackedVector2Array]:
	var from: Vector2 = to_map(sim.planets[a].pos)
	var to: Vector2 = to_map(sim.planets[b].pos)
	var way: Vector2 = Rules.delta(sim.planets[a].pos, sim.planets[b].pos) / Rules.world * size
	if (from + way).distance_to(to) < 0.5:
		return [PackedVector2Array([from, to])]
	var edge: PackedVector2Array = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	return Geometry2D.intersect_polyline_with_polygon([from, from + way], edge) + Geometry2D.intersect_polyline_with_polygon([to - way, to], edge)


## Rutas propias: fijas de planeta a planeta; en rojo y parpadeando si atacan al carguero.
func _draw_routes() -> void:
	for trader: ShipState in sim.routes_of(sim.me):
		var raided: bool = _raided.has(trader.id)
		if raided and fposmod(_raided[trader.id], 0.5) < 0.2:
			continue
		# Siempre en el mismo sentido: al dar la vuelta el carguero, la línea no se mueve.
		for part: PackedVector2Array in lane(mini(trader.route_from, trader.route_to), maxi(trader.route_from, trader.route_to)):
			draw_line(part[0], part[-1], Palette.color(&"alert") if raided else Palette.captain(sim.me, 0.55), 2.0 if raided else 1.0, true)


## Lo señalado resalta sobre el resto, que se apaga: mira en cada destino y línea hasta él.
func _draw_aims() -> void:
	if aims.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Palette.color(&"space", 0.55))
	var ink: Color = Palette.color(&"alert" if hostile else &"energy")
	for aim: Vector2i in aims:
		var from: Vector2 = to_map(sim.planets[aim.x].pos)
		var to: Vector2 = to_map(sim.planets[aim.y].pos)
		for part: PackedVector2Array in lane(aim.x, aim.y):
			draw_dashed_line(part[0], part[-1], ink, 2.0, 5.0)
		draw_circle(from, 3.0, ink)
		draw_circle(to, 3.0, Palette.color(&"text"))
		var reach: float = 9.0 + 2.0 * Ui.beat()
		draw_arc(to, reach, 0.0, TAU, 28, ink, 2.0, true)
		for i: int in 4:
			var arm: Vector2 = Vector2.from_angle(i * PI / 2.0)
			draw_line(to + arm * (reach - 3.0), to + arm * (reach + 4.0), ink, 2.0, true)


func _known(p: PlanetState) -> bool:
	return Fog.known(sim, sim.ships[sim.me], p)


func _mine() -> int:
	return sim.ships[sim.me].side


func _memory(p: PlanetState) -> String:
	if Fog.ruined(sim, _mine(), p):
		return tr("arrasado")
	var empire: int = Fog.empire_of(sim, _mine(), p)
	var side: int = Fog.side_of(sim, _mine(), p)
	if empire == 0:
		return tr("deshabitado")
	if empire <= sim.captains:
		return tr("colonia de %s") % Hud.captain_name(sim, empire - 1)
	return "%s, %s" % [tr(Catalog.POWERS[empire]), tr("indeciso") if side == Rules.NONE else tr("afín a %s") % Hud.faction_name(sim, side)]


func _draw() -> void:
	for i: int in range(1, sim.config.map_size):
		var line: Color = Palette.color(&"border", 1.0 if i * 2 == sim.config.map_size else 0.4)
		draw_line(Vector2(size.x * i / sim.config.map_size, 0.0), Vector2(size.x * i / sim.config.map_size, size.y), line)
		draw_line(Vector2(0.0, size.y * i / sim.config.map_size), Vector2(size.x, size.y * i / sim.config.map_size), line)
	for rock: AsteroidState in sim.asteroids:
		draw_circle(to_map(rock.pos), 1.0, Palette.color(&"mineral", 0.3 + 0.6 * rock.ore / rock.size))
	_draw_routes()
	for p: PlanetState in sim.planets:
		var at: Vector2 = to_map(p.pos)
		var empire: int = Fog.empire_of(sim, _mine(), p)
		if not _known(p):
			draw_circle(at, 1.6, Palette.color(&"text_dim", 0.6))
		elif Fog.ruined(sim, _mine(), p):
			for arm: Vector2 in [Vector2(3.0, 3.0), Vector2(3.0, -3.0)]:
				draw_line(at - arm, at + arm, Palette.color(&"alert"), 1.5, true)
		elif empire == 0:
			draw_circle(at, 2.0, Palette.color(&"mineral", 0.65))
		else:
			WorldView.draw_emblem(self, at, 4.5, empire - 1 if empire <= sim.captains else Rules.NONE, sim.head_of(Fog.side_of(sim, _mine(), p)))
		if p.distress and p.visited & 1 << sim.me and Fog.sees(sim, _mine(), p):
			draw_arc(at, 7.0, 0.0, TAU, 16, Palette.color(&"alert", 0.8), 1.0, true)
	for sun: int in sim.suns.size():
		var at: Vector2 = to_map(sim.suns[sun])
		for ray: int in 4:
			var way: Vector2 = Vector2.from_angle(ray * PI / 4.0) * 7.0
			draw_line(at - way, at + way, Palette.color(&"mineral", 0.8), 1.0, true)
		draw_circle(at, 3.5, Palette.color(&"mineral"))
		if sim.spheres[sun] != Rules.NONE:
			var beat: float = fposmod(sim.time, 1.0)
			draw_arc(at, 8.0, 0.0, TAU, 24, Palette.captain(sim.head_of(sim.spheres[sun])), 2.0, true)
			draw_arc(at, 8.0 + 12.0 * beat, 0.0, TAU, 24, Palette.color(&"alert", 1.0 - beat), 1.5, true)
	for id: int in _pings:
		var age: float = fposmod(_pings[id], 1.0)
		draw_arc(to_map(sim.planets[id].pos), 5.0 + 16.0 * (1.0 - age), 0.0, TAU, 24, Palette.color(&"alert", age), 2.0, true)
	_draw_aims()
	var me: ShipState = sim.ships[sim.me]
	if lit:
		draw_rect(Rect2(Vector2.ZERO, size), Palette.color(&"neon", Ui.beat()), false, 3.0)
	if goal.is_finite():
		draw_arc(to_map(goal), 9.0, 0.0, TAU, 24, Palette.color(&"neon"), 2.0, true)
	if waypoint.is_finite():
		draw_dashed_line(to_map(me.pos), to_map(me.pos) + Rules.delta(me.pos, waypoint) / Rules.world * size, Palette.captain(sim.me, 0.6), 1.0, 4.0)
	var eyes: PackedVector2Array = Fog.lookouts(sim, me.side)
	var seen: Array[ShipState] = sim.ships.filter(func(ship: ShipState) -> bool: return ship.alive and Fog.spots(sim, me.side, ship, eyes))
	for ship: ShipState in seen:
		if ship.trader_of >= 0:
			draw_rect(Rect2(to_map(ship.pos) - Vector2.ONE * 1.5, Vector2.ONE * 3.0), Palette.captain(ship.trader_of))
		elif ship.mission == Rules.Mission.MINE:
			draw_circle(to_map(ship.pos), 1.7, Palette.captain(sim.head_of(ship.side)))
		elif ship.mission != Rules.Mission.NONE:
			var bow: Vector2 = Vector2.from_angle(ship.heading) * (5.5 if ship.flagship == ship.id else 2.8)
			draw_colored_polygon(PackedVector2Array([to_map(ship.pos) + bow, to_map(ship.pos) + bow.rotated(2.4), to_map(ship.pos) + bow.rotated(-2.4)]), Palette.captain(sim.head_of(ship.side)))
			if ship.mission == Rules.Mission.BUILD and ship.flagship == ship.id:
				draw_arc(to_map(ship.pos), 8.0, 0.0, TAU, 20, Palette.color(&"alert"), 1.5, true)
	for ship: ShipState in seen:
		if ship.id < sim.captains and me.sees(ship):
			var tip: Vector2 = Vector2.from_angle(ship.heading)
			var at: Vector2 = to_map(ship.pos)
			var color: Color = Palette.captain(ship.id)
			draw_circle(at, 5.5, Color(color, 0.25))
			draw_colored_polygon(PackedVector2Array([at + tip * 6.0, at + tip.rotated(2.5) * 5.0, at + tip.rotated(-2.5) * 5.0]), color.lightened(0.3))
	draw_rect(Rect2(Vector2.ZERO, size), Palette.color(&"border"), false, 1.0)
