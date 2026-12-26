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
## Placas de una esfera terminada, contando las de atrás.
const SPHERE_PANELS: int = 72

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
var fleet := FleetView.new()
## La mayor población que se le vio a cada planeta: es la barra llena.
var _peak: Dictionary[int, float] = {}
## Segundos desde la última bomba nuclear en cada planeta.
var _burns: Dictionary[int, float] = {}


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
		material_.set_shader_parameter(&"blaze", Palette.color(&"mineral"))
		disc.material = material_
		add_child(disc)
		_discs.append(disc)
		paint_planet(p.id)
	sim.planet_changed.connect(paint_planet)
	add_child(fleet)
	move_child(fleet, 0)
	fleet.setup(self)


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
	material_.set_shader_parameter(&"crop", Palette.color(Fx.TINTS[Rules.Cat.FARMING]))
	material_.set_shader_parameter(&"forge", Palette.color(Fx.TINTS[Rules.Cat.MANUFACTURING]))
	material_.set_shader_parameter(&"ore", Palette.color(Fx.TINTS[Rules.Cat.MINING]))


## Radio del disco que se ve, en píxeles.
static func disc_radius(p: PlanetState) -> float:
	return p.radius * 6.2


## Un frente de fuego recorre el planeta desde `hit` (en radios del disco) hasta `size` radianes.
func burn(id: int, hit: Vector2, size: float) -> void:
	_burns[id] = 0.0
	var look: ShaderMaterial = _discs[id].material
	look.set_shader_parameter(&"hit", hit)
	look.set_shader_parameter(&"hit_size", size)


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
		_peak[p.id] = maxf(_peak.get(p.id, 0.0), p.population) if p.empire > 0 else 0.0
		_discs[p.id].position = to_view(p.pos) - _discs[p.id].size / 2.0
		(_discs[p.id].material as ShaderMaterial).set_shader_parameter(&"urban", urbanity(p))
		# Marcas de cada mejora: x minería, y educación, z fabricación, w agricultura. Puerto y defensa van en órbita.
		var marks := Vector4.ZERO
		if p.empire > 0:
			marks = Vector4(p.level(Rules.Cat.MINING), p.level(Rules.Cat.EDUCATION), p.level(Rules.Cat.MANUFACTURING), p.level(Rules.Cat.FARMING)) / Rules.LEVEL_COST.size()
		(_discs[p.id].material as ShaderMaterial).set_shader_parameter(&"marks", marks)
		var look: ShaderMaterial = _discs[p.id].material
		look.set_shader_parameter(&"ember", clampf(p.ruin_t / 8.0, 0.0, 1.0))
		if _burns.has(p.id):
			_burns[p.id] += dt
			if _burns[p.id] > 25.0:
				_burns.erase(p.id)
			look.set_shader_parameter(&"hit_age", _burns.get(p.id, -1.0))
	fleet.refresh(dt)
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
	for sun: int in sim.suns.size():
		if to_view(sim.suns[sun]).length() < reach + 260.0:
			_draw_sun(sun, to_view(sim.suns[sun]))
	for shot: ShotState in sim.shots:
		if not cloaked(shot):
			_draw_shot(shot, to_view(shot.pos))
	for ship: ShipState in sim.ships:
		if ship.alive and sim.ships[sim.me].sees(ship):
			_draw_ship(ship, to_view(ship.pos))
	if goal.is_finite() and sim.ships[sim.me].alive:
		_draw_goal()


## Un sol y los paneles que lo encierran: aparecen de a uno durante la construcción.
func _draw_sun(sun: int, at: Vector2) -> void:
	var hot: Color = Palette.color(&"mineral")
	var side: int = sim.spheres[sun]
	var closed: float = Dyson.built(sim, sun) if side != Rules.NONE else 0.0
	var glow: float = 1.0 - 0.55 * closed
	Fx.halo(self, at, 210.0 + 6.0 * sin(_clock * 0.9), Color(Palette.color(&"rival_e"), 0.55 * glow))
	Fx.halo(self, at, 120.0, Color(hot, 0.8 * glow))
	for i: int in 12:
		var turn: float = TAU * i / 12.0 + _clock * 0.05
		var length: float = 66.0 + 10.0 * sin(_clock * 0.8 + i * 1.7)
		draw_primitive(PackedVector2Array([at + Vector2.from_angle(turn - 0.12) * 44.0, at + Vector2.from_angle(turn + 0.12) * 44.0, at + Vector2.from_angle(turn) * length]), PackedColorArray([Color(hot, 0.7), Color(hot, 0.7), Color(hot, 0.0)]), PackedVector2Array())
	draw_circle(at, 46.0, hot)
	draw_circle(at, 38.0, hot.lightened(0.45))
	var theme: Theme = ThemeDB.get_project_theme()
	var font: Font = theme.get_font(&"font", &"LabelDim")
	var px: int = theme.get_font_size(&"font_size", &"LabelDim")
	if side == Rules.NONE:
		draw_string(font, at + Vector2(-90.0, 100.0), "Sol %s" % Dyson.NAMES[sun], HORIZONTAL_ALIGNMENT_CENTER, 180.0, px, hot)
		return
	var tint: Color = Palette.captain(sim.head_of(side))
	# Placas repartidas sobre una esfera que gira; solo se dibujan las de la cara visible, más chatas hacia el borde.
	for i: int in ceili(closed * SPHERE_PANELS):
		var tall: float = 1.0 - 2.0 * (i + 0.5) / SPHERE_PANELS
		var wide: float = sqrt(1.0 - tall * tall)
		var turn: float = i * 2.4 + _clock * 0.15
		var depth: float = wide * sin(turn)
		if depth < 0.05:
			continue
		var spot := Vector2(wide * cos(turn), tall)
		draw_set_transform(at + spot * 76.0, spot.angle(), Vector2(maxf(depth, 0.2), 1.0))
		var plate: PackedVector2Array = []
		for k: int in 7:
			plate.append(Vector2.from_angle(TAU * k / 6.0) * 14.0)
		draw_colored_polygon(plate.slice(0, 6), Palette.color(&"hull_dark").lerp(Palette.color(&"hull"), depth * 0.35))
		draw_polyline(plate, Color(tint, 0.35 + 0.65 * depth), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	var left: float = clampf(sim.sphere_hp[sun] / Dyson.toughness(sim), 0.0, 1.0)
	var bar := Rect2(at + Vector2(-60.0, 106.0), Vector2(120.0, 7.0))
	draw_rect(bar, Palette.color(&"space", 0.75))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), tint)
	draw_rect(bar, Color(tint, 0.6), false, 1.0)
	draw_string(font, at + Vector2(-140.0, 132.0), "Esfera de %s · %s" % [sim.side_title(side), Ui.clock(maxf(Dyson.left(sim, sun), 0.0))], HORIZONTAL_ALIGNMENT_CENTER, 280.0, px, tint)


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
	if p.empire > 0:
		_draw_port(p, at)
		_draw_guard(p, at)
		_draw_people(p, at + Vector2(0.0, -ring - 30.0))
		_draw_crew(p, at + Vector2(0.0, -ring - 66.0))
	for i: int in p.shields:
		draw_arc(at, ring * 0.72 + i * 3.5, _clock * 0.2 + i, _clock * 0.2 + i + TAU * 0.8, 48, Palette.color(&"shield", 0.45), 1.5, true)
	if p.distress:
		draw_arc(at, ring + 5.0 + 4.0 * sin(_clock * 4.0), 0.0, TAU, 48, Palette.color(&"alert", 0.8), 2.0, true)


## Población: barra que se vacía bajo ataque y cuántos quedan. En cero, el planeta se puede colonizar.
func _draw_people(p: PlanetState, at: Vector2) -> void:
	var left: float = clampf(p.population / maxf(_peak.get(p.id, 0.0), 1.0), 0.0, 1.0)
	var color: Color = Palette.color(&"energy" if left > 0.6 else (&"mineral" if left > 0.3 else &"alert"))
	var bar := Rect2(at - Vector2(36.0, 3.0), Vector2(72.0, 6.0))
	draw_rect(bar, Palette.color(&"space", 0.75))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), color)
	draw_rect(bar, Color(color, 0.6), false, 1.0)
	var font: Font = ThemeDB.get_project_theme().get_font(&"font", &"LabelDim")
	var px: int = ThemeDB.get_project_theme().get_font_size(&"font_size", &"LabelDim")
	var text: String = "%s hab.%s" % [Ui.number(p.population), " · plaga" if p.plague >= 1.0 else ""]
	draw_string(font, at + Vector2(-90.0, -9.0), text, HORIZONTAL_ALIGNMENT_CENTER, 180.0, px, color)


## Colonos que esperan en un planeta propio. Late cuando alcanzan para fundar una colonia.
func _draw_crew(p: PlanetState, at: Vector2) -> void:
	var me: ShipState = sim.ships[sim.me]
	var waiting: int = int(p.colonists)
	if waiting < 1 or p.colonist_side != me.side or sim.side_of(p) != me.side or me.orbit == p.id:
		return
	var enough: bool = waiting >= Rules.MIN_COLONY
	var color: Color = Palette.color(&"energy", 0.85 + 0.15 * sin(_clock * 4.0)) if enough else Palette.color(&"text_dim")
	var theme: Theme = ThemeDB.get_project_theme()
	var font: Font = theme.get_font(&"font", &"LabelDim")
	var px: int = theme.get_font_size(&"font_size", &"LabelDim")
	var text: String = "%s colonos%s" % [Ui.number(waiting), " listos" if enough else ""]
	var half: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x / 2.0
	draw_string(font, at + Vector2(-half + 10.0, 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, color)
	draw_texture_rect(Ui.icon(&"colonists"), Rect2(at + Vector2(-half - 12.0, -9.0), Vector2(18.0, 18.0)), false, color)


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


## Puerto: naves que entran y salen, dos por nivel.
func _draw_port(p: PlanetState, at: Vector2) -> void:
	var tint: Color = Palette.color(Fx.TINTS[Rules.Cat.PORT])
	var near: float = disc_radius(p) * 0.9
	for i: int in p.level(Rules.Cat.PORT) * 2:
		var trip: float = fposmod(_clock * (0.10 + 0.015 * (i % 4)) + i * 0.37, 1.0)
		var way: Vector2 = Vector2.from_angle(i * 2.4 + p.id + trip * 0.7)
		# La mitad llega y la mitad se va.
		var far: float = trip if i % 2 == 0 else 1.0 - trip
		var spot: Vector2 = at + way * (near + far * far * 78.0)
		var course: Vector2 = way if i % 2 == 0 else -way
		var shine: float = sin(trip * PI)
		draw_line(spot - course * 13.0, spot, Color(tint, 0.55 * shine), 1.5, true)
		draw_circle(spot, 2.0, Color(tint.lightened(0.6), shine))


## Defensa: un satélite armado por nivel.
func _draw_guard(p: PlanetState, at: Vector2) -> void:
	var count: int = p.level(Rules.Cat.DEFENSE)
	var tint: Color = Palette.color(Fx.TINTS[Rules.Cat.DEFENSE])
	for i: int in count:
		var turn: float = _clock * -0.16 + TAU * i / count + p.id
		var spot: Vector2 = at + Vector2.from_angle(turn) * (disc_radius(p) + 11.0)
		draw_set_transform(spot, turn)
		draw_rect(Rect2(-2.5, -8.0, 5.0, 16.0), Color(tint, 0.55))
		draw_rect(Rect2(-3.5, -3.0, 7.0, 6.0), Palette.color(&"hull").lightened(0.2))
		draw_circle(Vector2(4.5, 0.0), 1.6 + 0.5 * sin(_clock * 3.0 + i), tint.lightened(0.5))
	draw_set_transform(Vector2.ZERO)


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
		push *= ship.pace()
		draw_set_transform_matrix(Transform2D(ship.heading, Vector2(1.0, cos(FleetView.TILT)), 0.0, at))
		for jet: Vector3 in ShipForge.ENGINES[FleetView.design_of(ship)]:
			var length: float = (push + 4.0 * sin(_clock * 45.0 + jet.y)) * jet.z / 4.0
			for layer: int in 3:
				var width: float = jet.z * (1.5 - layer * 0.45)
				draw_colored_polygon(PackedVector2Array([Vector2(jet.x + 1.0, jet.y - width), Vector2(jet.x - length * (1.0 - layer * 0.22), jet.y), Vector2(jet.x + 1.0, jet.y + width)]), Color(color.lightened(layer * 0.4), (0.25 + layer * 0.3) * ghost))
		draw_set_transform(Vector2.ZERO)
	if ship.mission == Rules.Mission.MINE and ship.vel.length() < 1.0:
		_draw_beam(ship, at)
	if ship.slow_t > 0.0:
		_draw_slowed(at)
	if ship.mission == Rules.Mission.BUILD and ship.flagship == ship.id:
		_draw_builder(at, color)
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
	if ship.scream:
		var wave: float = fposmod(_clock * 90.0, 90.0)
		draw_arc(at, wave, 0.0, TAU, 40, Palette.color(&"mineral", 0.5 * (1.0 - wave / 90.0)), 2.0, true)
	if ship.beam_t > 0.0:
		var cure: float = fposmod(_clock * 60.0, 120.0)
		draw_arc(at, cure, 0.0, TAU, 48, Palette.color(&"energy", 0.6 * (1.0 - cure / 120.0)), 3.0, true)
	if ship.mining:
		_draw_beam(ship, at)


## Nombre bajo la constructora: es el blanco que todos buscan.
func _draw_builder(at: Vector2, color: Color) -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	draw_string(theme.get_font(&"font", &"LabelDim"), at + Vector2(-70.0, 76.0), "Constructora", HORIZONTAL_ALIGNMENT_CENTER, 140.0, theme.get_font_size(&"font_size", &"LabelDim"), color)


## Frenada por una mina: arcos con púas que se cierran sobre la nave.
func _draw_slowed(at: Vector2) -> void:
	var grip: float = 40.0 - 6.0 * fposmod(_clock * 1.5, 1.0)
	for i: int in 3:
		var turn: float = TAU * i / 3.0 - _clock * 0.7
		var way: Vector2 = Vector2.from_angle(turn)
		draw_arc(at, grip, turn - 0.6, turn + 0.6, 12, Palette.color(&"alert", 0.85), 2.5, true)
		draw_line(at + way * grip, at + way * (grip - 9.0), Palette.color(&"alert", 0.85), 2.5, true)


## Borde punteado de lo que descubre el detector propio.
func _draw_scan(at: Vector2, radius: float) -> void:
	var count: int = int(radius / 8.0)
	for i: int in count:
		var turn: float = TAU * i / count + _clock * 0.05
		draw_arc(at, radius, turn, turn + PI / count, 3, Palette.color(&"energy", 0.3), 1.5, true)


## Rayo de minería: calienta un punto, saltan chispas y los trozos de mineral vuelan a la nave.
func _draw_beam(ship: ShipState, at: Vector2) -> void:
	var p: PlanetState = sim.planet_at(ship.pos)
	var rock: AsteroidState = sim.asteroid_at(ship.pos)
	if p == null and rock == null:
		return
	var core: Vector2 = to_view(p.pos if p != null else rock.pos)
	# Justo encima no hay hacia dónde tirar el rayo.
	if at.distance_to(core) < 12.0:
		return
	var out: Vector2 = (at - core).normalized()
	var side: Vector2 = out.orthogonal()
	var spot: Vector2 = core + out * minf(disc_radius(p) * 0.2 if p != null else 0.0, at.distance_to(core) * 0.4)
	spot += side * 7.0 * sin(_clock * 1.7) + out * 3.0 * sin(_clock * 2.9)
	var ore: Color = Palette.color(&"mineral")
	var hot: Color = Palette.color(&"rival_e")
	var pulse: float = 0.85 + 0.15 * sin(_clock * 16.0)
	for layer: int in 3:
		var wide: float = [5.0, 2.6, 1.0][layer] * pulse
		draw_primitive(PackedVector2Array([at + side * wide * 0.5, at - side * wide * 0.5, spot - side * wide, spot + side * wide]), PackedColorArray([Color(ore.lightened(layer * 0.4), [0.18, 0.45, 0.95][layer])]), PackedVector2Array())
	Fx.halo(self, spot, 34.0 * pulse, Color(hot, 0.75))
	Fx.halo(self, spot, 13.0, Palette.color(&"text", 0.95))
	for i: int in 14:
		var life: float = fposmod(_clock * (1.3 + 0.07 * (i % 5)) + i * 0.37, 1.0)
		var way: Vector2 = out.rotated(1.25 * sin(i * 12.9 + floorf(_clock * 1.3 + i * 0.37)))
		var tip: Vector2 = spot + way * (6.0 + 34.0 * (1.0 - pow(1.0 - life, 2.0)))
		draw_line(tip - way * 7.0 * (1.0 - life), tip, Color(ore.lerp(hot, life), 1.0 - life), 1.6, true)
	for i: int in 7:
		var way: float = fposmod(_clock * 0.75 + i / 7.0, 1.0)
		# Suben curvándose y aceleran al llegar.
		var here: Vector2 = spot.lerp(at, way * way) + side * sin(way * PI) * 13.0 * sin(i * 2.6 + 0.8)
		var size: float = (2.2 + 1.3 * (i % 3)) * clampf(way * 6.0, 0.2, 1.0) * (1.0 - 0.5 * way)
		var chunk: PackedVector2Array = []
		for k: int in 4:
			chunk.append(here + Vector2.from_angle(_clock * 3.0 + i + TAU * k / 4.0) * size * (0.75 + 0.25 * sin(k * 2.3 + i)))
		Fx.halo(self, here, size * 3.0, Color(ore, 0.5))
		draw_primitive(chunk, PackedColorArray([ore.lerp(Palette.color(&"hull_dark"), 0.25 * (i % 3))]), PackedVector2Array())
	Fx.halo(self, at, 11.0 * pulse, Color(ore, 0.6))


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
	var side: Vector2 = ahead.orthogonal()
	var beat: float = _clock * 9.0 + shot.id
	match shot.weapon:
		Rules.Weapon.LASER:
			_draw_tail(at, ahead, 62.0, 5.0, color)
			draw_line(at - ahead * 34.0, at, color.lightened(0.8), 2.2, true)
			Fx.halo(self, at, 13.0, Color(color.lightened(0.4), 0.9))
		Rules.Weapon.MINE:
			var pulse: float = 0.5 + 0.5 * sin(_clock * 6.0) if shot.armed else 1.0
			Fx.halo(self, at, 18.0, Palette.color(&"alert", 0.55 * pulse))
			for i: int in 6:
				var spike: Vector2 = Vector2.from_angle(_clock * 0.5 + TAU * i / 6.0)
				draw_line(at + spike * 6.0, at + spike * 10.5, color, 1.6, true)
			draw_arc(at, 7.0, 0.0, TAU, 6, color, 2.0, true)
			draw_circle(at, 2.5, Color(Palette.color(&"alert"), pulse))
		Rules.Weapon.TORPEDO:
			# Cohete: cuerpo, llama y humo.
			for i: int in 6:
				Fx.halo(self, at - ahead * (16.0 + i * 11.0) + side * 2.0 * sin(beat + i * 2.0), 6.0 + i * 1.8, Palette.color(&"hull", 0.34 - 0.05 * i))
			_draw_tail(at - ahead * 5.0, ahead, 24.0 + 5.0 * sin(beat * 3.0), 4.0, Palette.color(&"rival_e"))
			draw_colored_polygon(PackedVector2Array([at + ahead * 8.0, at + side * 2.8 + ahead * 2.0, at + side * 2.8 - ahead * 7.0, at - side * 2.8 - ahead * 7.0, at - side * 2.8 + ahead * 2.0]), color.lightened(0.35))
		Rules.Weapon.PLASMA:
			_draw_tail(at, ahead, 54.0, 9.0, color)
			Fx.halo(self, at, 25.0 + 2.0 * sin(beat), Color(color, 0.9))
			for i: int in 3:
				var arc: float = beat * (0.7 + 0.25 * i) + i * 2.1
				draw_arc(at, 9.0 + 2.0 * i, arc, arc + 1.5, 10, color.lightened(0.6), 1.5, true)
			draw_circle(at, 5.0, color.lightened(0.8))
		Rules.Weapon.NEUTRON:
			# Se distingue de lejos: núcleo blanco, anillos que giran y una estela larga.
			_draw_tail(at, ahead, 150.0, 13.0, Palette.color(&"rival_e"))
			_draw_tail(at, ahead, 90.0, 6.0, Palette.color(&"text"))
			Fx.halo(self, at, 46.0 + 5.0 * sin(beat), Palette.color(&"rival_e", 0.85))
			for i: int in 2:
				draw_set_transform(at, beat * 0.35 * (1.0 if i else -1.0) + i, Vector2(1.0, 0.38))
				draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 32, color.lightened(0.3), 2.0, true)
			draw_set_transform(Vector2.ZERO)
			Fx.halo(self, at, 17.0, Palette.color(&"text"))
			draw_circle(at, 5.5, Palette.color(&"text"))
		Rules.Weapon.PLAGUE:
			var sick: Color = Palette.color(&"energy")
			for i: int in 7:
				var sway: Vector2 = side * sin(beat * 0.6 + i * 1.9) * (3.0 + i) - ahead * i * 7.0
				Fx.halo(self, at + sway, 13.0 - i, Color(sick, 0.6 - 0.07 * i))
			draw_circle(at, 3.5, sick.lightened(0.5))


## Estela que se afina y se apaga hacia atrás.
func _draw_tail(at: Vector2, ahead: Vector2, length: float, width: float, color: Color) -> void:
	var side: Vector2 = ahead.orthogonal() * width / 2.0
	draw_primitive(PackedVector2Array([at + side, at - side, at - ahead * length]), PackedColorArray([color, color, Color(color, 0.0)]), PackedVector2Array())
