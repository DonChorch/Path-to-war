class_name Minimap
extends Control
## Radar de toda la galaxia. Clic: piloto automático o salto.

signal picked(pos: Vector2, planet: int)

const SIDE: float = 208.0
const SNAP: float = 9.0

var sim: GameSim
var waypoint: Vector2 = Vector2.INF
var _pings: Dictionary[int, float] = {}


func setup(game: GameSim) -> void:
	sim = game
	sim.planet_hit.connect(_on_planet_hit)


func _process(dt: float) -> void:
	for id: int in _pings.keys():
		_pings[id] -= dt
		if _pings[id] <= 0.0:
			_pings.erase(id)
	queue_redraw()


func _on_planet_hit(id: int, _attacker: int) -> void:
	if sim.side_of(sim.planets[id]) == sim.ships[sim.me].side:
		ping(id)


## Aviso rojo sobre un planeta.
func ping(id: int) -> void:
	_pings[id] = 4.0


func to_map(pos: Vector2) -> Vector2:
	return pos / Rules.WORLD * size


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
		picked.emit(sim.planets[planet].pos if planet >= 0 else click.position / size * Rules.WORLD, planet)
		accept_event()


func _get_tooltip(at: Vector2) -> String:
	var id: int = _planet_near(at)
	if id < 0:
		return ""
	var p: PlanetState = sim.planets[id]
	if not _known(p):
		return "%s: sin explorar" % p.title
	if p.empire == 0:
		return "%s: %s, %s t" % [p.title, Hud.side_name(sim, p).to_lower(), Ui.number(p.resources)]
	return "%s: %s. Desarrollo %d %%" % [p.title, Hud.side_name(sim, p), p.development() * 100.0 / Rules.SCALE]


func _known(p: PlanetState) -> bool:
	return p.visited & 1 << sim.me or sim.ships[sim.me].inv[Rules.Item.GUIDE] > 0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.color(&"surface"))
	for i: int in range(1, 8):
		var line: Color = Palette.color(&"border", 1.0 if i == 4 else 0.4)
		draw_line(Vector2(size.x * i / 8.0, 0.0), Vector2(size.x * i / 8.0, size.y), line)
		draw_line(Vector2(0.0, size.y * i / 8.0), Vector2(size.x, size.y * i / 8.0), line)
	for p: PlanetState in sim.planets:
		var at: Vector2 = to_map(p.pos)
		if not _known(p):
			draw_circle(at, 1.6, Palette.color(&"text_dim", 0.6))
		elif p.ruin_t > 0.0:
			for arm: Vector2 in [Vector2(3.0, 3.0), Vector2(3.0, -3.0)]:
				draw_line(at - arm, at + arm, Palette.color(&"alert"), 1.5, true)
		elif p.empire == 0:
			draw_circle(at, 2.0, Palette.color(&"mineral", 0.65))
		else:
			WorldView.draw_emblem(self, at, 4.5, sim.owner_of(p), sim.head_of(sim.side_of(p)))
		if p.distress and p.visited & 1 << sim.me:
			draw_arc(at, 7.0, 0.0, TAU, 16, Palette.color(&"alert", 0.8), 1.0, true)
	for id: int in _pings:
		var age: float = fposmod(_pings[id], 1.0)
		draw_arc(to_map(sim.planets[id].pos), 5.0 + 16.0 * (1.0 - age), 0.0, TAU, 24, Palette.color(&"alert", age), 2.0, true)
	var me: ShipState = sim.ships[sim.me]
	if waypoint.is_finite():
		draw_dashed_line(to_map(me.pos), to_map(me.pos) + Rules.delta(me.pos, waypoint) / Rules.WORLD * size, Palette.captain(sim.me, 0.6), 1.0, 4.0)
	for ship: ShipState in sim.ships:
		if ship.alive and ship.trader_of >= 0:
			if ship.trader_of == sim.me:
				draw_line(to_map(ship.pos), to_map(ship.pos) + Rules.delta(ship.pos, sim.planets[ship.route_to].pos) / Rules.WORLD * size, Palette.captain(sim.me, 0.25), 1.0)
			draw_rect(Rect2(to_map(ship.pos) - Vector2.ONE * 1.5, Vector2.ONE * 3.0), Palette.captain(ship.trader_of))
		elif ship.alive and ship.mission != Rules.Mission.NONE:
			var bow: Vector2 = Vector2.from_angle(ship.heading) * 3.5
			draw_colored_polygon(PackedVector2Array([to_map(ship.pos) + bow, to_map(ship.pos) + bow.rotated(2.4), to_map(ship.pos) + bow.rotated(-2.4)]), Palette.captain(sim.head_of(ship.side)))
	for i: int in sim.captains:
		var ship: ShipState = sim.ships[i]
		if ship.alive and (i == sim.me or not ship.hidden()):
			var tip: Vector2 = Vector2.from_angle(ship.heading)
			var at: Vector2 = to_map(ship.pos)
			var color: Color = Palette.captain(i)
			draw_circle(at, 5.5, Color(color, 0.25))
			draw_colored_polygon(PackedVector2Array([at + tip * 6.0, at + tip.rotated(2.5) * 5.0, at + tip.rotated(-2.5) * 5.0]), color.lightened(0.3))
	draw_rect(Rect2(Vector2.ZERO, size), Palette.color(&"border"), false, 1.0)
