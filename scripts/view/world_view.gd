class_name WorldView
extends Node2D
## Dibuja la simulación alrededor de la cámara. Solo lee; nunca decide reglas.

## Unidades de la simulación por píxel con zoom 1.
const UNITS: float = 10.0
const PLANET_SHADER: Shader = preload("res://shaders/planet.gdshader")
const TRAIL: int = 22
const CLOAK_SHADER: Shader = preload("res://shaders/cloak.gdshader")
## Lado de la distorsión de una mina camuflada, en píxeles.
const CLOAK_SIZE: float = 76.0

var sim: GameSim
## Centro de la vista, en unidades de la simulación.
var focus: Vector2
var _discs: Array[ColorRect] = []
var _trails: Dictionary[int, PackedVector2Array] = {}
## Adónde manda la misión, o `Vector2.INF`.
var goal: Vector2 = Vector2.INF
var _clock: float = 0.0
## Distorsiones de minas ajenas; se reutilizan.
var _cloaks: Array[ColorRect] = []
var _fleet := FleetView.new()


func setup(game: GameSim) -> void:
	sim = game
	focus = sim.ships[sim.me].pos
	for p: PlanetState in sim.planets:
		var disc := ColorRect.new()
		disc.size = Vector2.ONE * p.radius * 15.5
		disc.pivot_offset = disc.size / 2.0
		disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc.show_behind_parent = true
		var material_ := ShaderMaterial.new()
		material_.shader = PLANET_SHADER
		material_.set_shader_parameter(&"seed", float(p.look_seed))
		disc.material = material_
		add_child(disc)
		_discs.append(disc)
		paint_planet(p.id)
	sim.planet_changed.connect(paint_planet)
	add_child(_fleet)
	move_child(_fleet, 0)
	_fleet.setup(self)


## Posición en píxeles, por el camino más corto desde el foco.
func to_view(pos: Vector2) -> Vector2:
	return Rules.delta(focus, pos) / UNITS


func to_sim(local: Vector2) -> Vector2:
	return Rules.wrap_pos(focus + local * UNITS)


func paint_planet(id: int) -> void:
	var p: PlanetState = sim.planets[id]
	var material_: ShaderMaterial = _discs[id].material
	var warm: float = float(p.look_seed % 97) / 97.0
	var base: Color = Palette.color(&"dust").lerp(Palette.color(&"nebula"), warm)
	var top: Color = Palette.color(&"neutral")
	# Tono del tipo de mundo, con una variación propia de cada planeta.
	top.h = warm
	var world: WorldDef = p.world()
	top.h = fposmod(world.hue + (warm - 0.5) * 0.12, 1.0)
	top.s = world.tint
	base.h = fposmod(top.h + 0.08, 1.0)
	if world.water > 0.6:
		base = Palette.color(&"shield").darkened(0.3)
	material_.set_shader_parameter(&"water", world.water)
	material_.set_shader_parameter(&"frost", world.frost)
	material_.set_shader_parameter(&"molten", world.molten)
	material_.set_shader_parameter(&"lava", Palette.captain(5))
	material_.set_shader_parameter(&"low", base.lightened(0.12))
	material_.set_shader_parameter(&"high", top)
	material_.set_shader_parameter(&"air", planet_color(p))
	material_.set_shader_parameter(&"dead", 1.0 if p.ruin_t > 0.0 else 0.35 * float(p.empire == 0))
	material_.set_shader_parameter(&"lamps", Palette.color(&"city"))
	material_.set_shader_parameter(&"steel", Palette.color(&"hull"))


func planet_color(p: PlanetState) -> Color:
	if not p.visited & 1 << sim.me:
		return Palette.color(&"neutral")
	if p.ruin_t > 0.0:
		return Palette.color(&"alert")
	var captain: int = sim.owner_of(p)
	if captain >= 0:
		return Palette.captain(captain)
	return Palette.captain(sim.head_of(sim.side_of(p)))


func refresh(dt: float, center: Vector2) -> void:
	focus = center
	_clock += dt
	for ship: ShipState in sim.ships:
		if not ship.alive or ship.trader_of != Rules.NONE:
			_trails.erase(ship.id)
			continue
		var trail: PackedVector2Array = _trails.get(ship.id, PackedVector2Array())
		if trail.is_empty() or Rules.delta(trail[0], ship.pos).length() > 60.0:
			trail.insert(0, ship.pos)
			if trail.size() > TRAIL or (trail.size() > 1 and Rules.delta(trail[0], trail[1]).length() > 2000.0):
				trail.resize(mini(trail.size() - 1, TRAIL))
		elif ship.vel == Vector2.ZERO and trail.size() > 1:
			trail.resize(trail.size() - 1)
		_trails[ship.id] = trail
	for p: PlanetState in sim.planets:
		_discs[p.id].position = to_view(p.pos) - _discs[p.id].size / 2.0
		(_discs[p.id].material as ShaderMaterial).set_shader_parameter(&"urban", urbanity(p))
	_fleet.refresh(dt)
	_place_cloaks()
	queue_redraw()


## Mina armada de otro bando fuera del alcance del detector propio.
func cloaked(shot: ShotState) -> bool:
	var me: ShipState = sim.ships[sim.me]
	return shot.armed and sim.relation(shot.side, me.side) != Rules.Pact.ALLY and not me.spots(shot.pos)


func _place_cloaks() -> void:
	var used: int = 0
	for shot: ShotState in sim.shots:
		var at: Vector2 = to_view(shot.pos)
		if not cloaked(shot) or at.length() > view_reach():
			continue
		if used == _cloaks.size():
			var veil := ColorRect.new()
			veil.size = Vector2.ONE * CLOAK_SIZE
			veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var glass := ShaderMaterial.new()
			glass.shader = CLOAK_SHADER
			glass.set_shader_parameter(&"rim", Palette.color(&"nebula").lightened(0.5))
			veil.material = glass
			add_child(veil)
			_cloaks.append(veil)
		_cloaks[used].show()
		_cloaks[used].position = at - _cloaks[used].size / 2.0
		(_cloaks[used].material as ShaderMaterial).set_shader_parameter(&"phase", float(shot.id % 7))
		used += 1
	for i: int in range(used, _cloaks.size()):
		_cloaks[i].hide()


func _draw() -> void:
	if sim == null:
		return
	_draw_barriers()
	for trader: ShipState in sim.routes_of(sim.me):
		_draw_lane(trader)
	var reach: float = view_reach()
	for p: PlanetState in sim.planets:
		var at: Vector2 = to_view(p.pos)
		_discs[p.id].visible = at.length() < reach + 100.0
		if _discs[p.id].visible:
			_draw_planet(p, at)
	for shot: ShotState in sim.shots:
		if not cloaked(shot):
			_draw_shot(shot, to_view(shot.pos))
	for ship: ShipState in sim.ships:
		if ship.alive and sim.ships[sim.me].sees(ship):
			_draw_ship(ship, to_view(ship.pos))
	if goal.is_finite() and sim.ships[sim.me].alive:
		_draw_goal()


## Flecha junto a la nave que apunta al objetivo; cerca, un anillo que late.
func _draw_goal() -> void:
	var way: Vector2 = Rules.delta(sim.ships[sim.me].pos, goal) / UNITS
	var from: Vector2 = to_view(sim.ships[sim.me].pos)
	var tint: Color = Palette.color(&"mineral", 0.7 + 0.3 * sin(_clock * 4.0))
	if way.length() < 200.0:
		draw_arc(from + way, 84.0, 0.0, TAU, 48, tint, 2.0, true)
		return
	var tip: Vector2 = from + way.normalized() * 104.0
	for i: int in 2:
		var at: Vector2 = tip - way.normalized() * 11.0 * i
		draw_polyline(PackedVector2Array([at + way.normalized().rotated(2.5) * 18.0, at, at + way.normalized().rotated(-2.5) * 18.0]), tint, 3.0, true)


## Distancia del centro a la que algo deja de verse, en píxeles del mundo.
## Solo cuenta el zoom de la cámara: el rectángulo del visor ya descuenta la escala de la ventana.
func view_reach() -> float:
	return get_viewport_rect().size.length() / maxf(get_viewport().canvas_transform.get_scale().x, 0.1) * 0.6


## Cuánta ciudad se ve, de 0 a 1.
static func urbanity(p: PlanetState) -> float:
	return pow(p.development() / Rules.SCALE, 0.7) if p.empire > 0 else 0.0


func _draw_barriers() -> void:
	var tint: Color = Palette.color(&"nebula", 0.9).lightened(0.25)
	for half: float in [0.0, Rules.world / 2.0]:
		var at: Vector2 = to_view(Vector2(half, half))
		draw_dashed_line(Vector2(at.x, -4000.0), Vector2(at.x, 4000.0), tint, 2.0, 18.0)
		draw_dashed_line(Vector2(-4000.0, at.y), Vector2(4000.0, at.y), tint, 2.0, 18.0)


func _draw_planet(p: PlanetState, at: Vector2) -> void:
	var color: Color = planet_color(p)
	var ring: float = p.reach() / UNITS
	draw_arc(at, ring, 0.0, TAU, 64, Color(color, 0.22), 1.0, true)
	_draw_traffic(p, at)
	if not p.visited & 1 << sim.me:
		return
	draw_emblem(self, at + Vector2(0.0, -ring - 13.0), 5.0, sim.owner_of(p), sim.head_of(sim.side_of(p)))
	for i: int in p.shields:
		draw_arc(at, ring * 0.72 + i * 3.5, _clock * 0.2 + i, _clock * 0.2 + i + TAU * 0.8, 48, Palette.color(&"shield", 0.45), 1.5, true)
	if p.distress:
		draw_arc(at, ring + 5.0 + 4.0 * sin(_clock * 4.0), 0.0, TAU, 48, Palette.color(&"alert", 0.8), 2.0, true)


## Tráfico orbital: crece con el desarrollo hasta envolver el planeta.
func _draw_traffic(p: PlanetState, at: Vector2) -> void:
	var busy: float = urbanity(p)
	for i: int in int(maxf(busy - 0.25, 0.0) * 64.0):
		var lane: int = i % 3
		var turn: float = _clock * (0.25 + 0.07 * lane) * (1.0 if lane != 1 else -1.0) + i * 2.4 + p.id
		var size: float = p.radius * (6.9 + lane * 0.7)
		var spot: Vector2 = Vector2(cos(turn) * size, sin(turn) * size * (0.35 + 0.2 * lane)).rotated(p.id + lane * 1.1)
		# La mitad lejana de la órbita queda tapada por el planeta.
		if sin(turn) < 0.0 and spot.length() < p.radius * 6.2:
			continue
		draw_circle(at + spot, 1.1, Palette.color(&"city", 0.9))


func _draw_lane(trader: ShipState) -> void:
	var from: Vector2 = to_view(trader.pos)
	var to: Vector2 = from + Rules.delta(trader.pos, sim.planets[trader.route_to].pos) / UNITS
	draw_dashed_line(from, to, Palette.captain(sim.me, 0.22), 1.5, 14.0)


## `captain`: dueño, con su figura. Sin dueño, un anillo del color de `friend`.
## Forma del bando: el color nunca es la única señal.
static func draw_emblem(on: CanvasItem, at: Vector2, size: float, captain: int, friend: int) -> void:
	var sides: int = [4, 3, 4, 6, 5, 3][captain] if captain >= 0 else 0
	var color: Color = Palette.captain(captain)
	if sides == 0:
		color = Palette.captain(friend)
		on.draw_arc(at, size, 0.0, TAU, 20, color, 1.6, true)
		return
	var points: PackedVector2Array = []
	for i: int in sides:
		var turn: float = -PI / 2.0 + [0.0, 0.0, PI / 4.0, 0.0, 0.0, PI][captain]
		points.append(at + Vector2.from_angle(turn + TAU * i / sides) * size)
	on.draw_colored_polygon(points, color)


func _draw_ship(ship: ShipState, at: Vector2) -> void:
	var color: Color = Palette.captain(ship.trader_of if ship.trader_of >= 0 else (sim.head_of(ship.side) if ship.is_drone else ship.id))
	var ghost: float = 0.35 if ship.stealth else 1.0
	_draw_trail(ship, color, ghost)
	if ship.vel != Vector2.ZERO or ship.thrust != Vector2.ZERO:
		var push: float = 44.0 if ship.burning else (16.0 if ship.thrust != Vector2.ZERO else 8.0)
		draw_set_transform_matrix(Transform2D(ship.heading, Vector2(1.0, cos(FleetView.TILT)), 0.0, at))
		for jet: Vector3 in ShipForge.ENGINES[FleetView.design_of(ship)]:
			var length: float = (push + 4.0 * sin(_clock * 45.0 + jet.y)) * jet.z / 4.0
			for layer: int in 3:
				var width: float = jet.z * (1.5 - layer * 0.45)
				draw_colored_polygon(PackedVector2Array([Vector2(jet.x + 1.0, jet.y - width), Vector2(jet.x - length * (1.0 - layer * 0.22), jet.y), Vector2(jet.x + 1.0, jet.y + width)]), Color(color.lightened(layer * 0.4), (0.25 + layer * 0.3) * ghost))
		draw_set_transform(Vector2.ZERO)
	if ship.mission == Rules.Mission.MINE and ship.vel.length() < 1.0:
		_draw_beam(ship, at)
	if ship.is_drone:
		return
	if ship.id != sim.me:
		var font: Font = ThemeDB.get_project_theme().get_font(&"font", &"LabelDim")
		var px: int = ThemeDB.get_project_theme().get_font_size(&"font_size", &"LabelDim")
		draw_string(font, at + Vector2(-60.0, 60.0), ship.pilot, HORIZONTAL_ALIGNMENT_CENTER, 120.0, px, color)
		if ship.side == sim.leader() and sim.at_war(ship.side, sim.ships[sim.me].side):
			draw_string(font, at + Vector2(-60.0, 76.0), "vale %s" % Ui.number(sim.captain_bounty(ship.side)), HORIZONTAL_ALIGNMENT_CENTER, 120.0, px, Palette.color(&"mineral"))
	if ship.id == sim.me and ship.detector() > 0.0:
		_draw_scan(at, ship.detector() / UNITS)
	draw_circle(at, 34.0, Color(color, 0.05 * ghost))
	var layers: int = sim.effective_layers(ship)
	for i: int in layers:
		var spent: float = ship.shield_pool / Rules.SHIELD_POOL if i == layers - 1 else 1.0
		draw_arc(at, 38.0 + i * 3.5, 0.0, TAU, 40, Palette.color(&"shield", 0.18 + 0.5 * spent), 0.4 + sim.shelter(ship), true)
	if ship.scream:
		var wave: float = fposmod(_clock * 90.0, 90.0)
		draw_arc(at, wave, 0.0, TAU, 40, Palette.color(&"mineral", 0.5 * (1.0 - wave / 90.0)), 2.0, true)
	if ship.beam_t > 0.0:
		var cure: float = fposmod(_clock * 60.0, 120.0)
		draw_arc(at, cure, 0.0, TAU, 48, Palette.color(&"energy", 0.6 * (1.0 - cure / 120.0)), 3.0, true)
	if ship.mining:
		_draw_beam(ship, at)


## Borde punteado de lo que descubre el detector propio.
func _draw_scan(at: Vector2, radius: float) -> void:
	var count: int = int(radius / 8.0)
	for i: int in count:
		var turn: float = TAU * i / count + _clock * 0.05
		draw_arc(at, radius, turn, turn + PI / count, 3, Palette.color(&"energy", 0.3), 1.5, true)


## Haz de minería hasta el planeta o la roca que tiene al lado.
func _draw_beam(ship: ShipState, at: Vector2) -> void:
	var p: PlanetState = sim.planet_at(ship.pos)
	var rock: AsteroidState = sim.asteroid_at(ship.pos)
	if p == null and rock == null:
		return
	var goal: Vector2 = to_view(p.pos if p != null else rock.pos)
	draw_line(at, goal + Vector2.from_angle(_clock * 5.0) * 8.0, Palette.color(&"mineral", 0.7), 2.0, true)


func _draw_trail(ship: ShipState, color: Color, ghost: float) -> void:
	var trail: PackedVector2Array = _trails.get(ship.id, PackedVector2Array())
	var last: Vector2 = to_view(ship.pos)
	for i: int in trail.size():
		var next: Vector2 = to_view(trail[i])
		var fade: float = 1.0 - float(i) / TRAIL
		draw_line(last, next, Color(color, 0.4 * fade * ghost), 5.0 * fade + 0.5, true)
		last = next


func _draw_shot(shot: ShotState, at: Vector2) -> void:
	var color: Color = Palette.captain(sim.head_of(shot.side))
	var ahead: Vector2 = shot.vel.normalized()
	match shot.weapon:
		Rules.Weapon.LASER:
			draw_line(at - ahead * 46.0, at, Color(color, 0.35), 5.0, true)
			draw_line(at - ahead * 46.0, at, color.lightened(0.6), 2.0, true)
		Rules.Weapon.MINE:
			var pulse: float = 0.5 + 0.5 * sin(_clock * 6.0) if shot.armed else 1.0
			draw_arc(at, 7.0, 0.0, TAU, 6, color, 2.0, true)
			draw_circle(at, 2.5, Color(Palette.color(&"alert"), pulse))
		_:
			var size: float = [0.0, 3.0, 0.0, 5.0, 7.0, 6.0][shot.weapon]
			var core: Color = Palette.color(&"energy") if shot.weapon == Rules.Weapon.PLAGUE else color
			draw_line(at - ahead * size * 6.0, at, Color(core, 0.35), size, true)
			draw_circle(at, size * 2.2, Color(core, 0.2))
			draw_circle(at, size, core.lightened(0.5))
