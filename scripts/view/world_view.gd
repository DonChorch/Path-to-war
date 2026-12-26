class_name WorldView
extends Node2D
## Dibuja la simulación alrededor de la cámara. Solo lee; nunca decide reglas.

## Unidades de la simulación por píxel con zoom 1.
const UNITS: float = 10.0
const PLANET_SHADER: Shader = preload("res://shaders/planet.gdshader")
const TRAIL: int = 22

var sim: GameSim
## Centro de la vista, en unidades de la simulación.
var focus: Vector2
var _discs: Array[ColorRect] = []
var _trails: Dictionary[int, PackedVector2Array] = {}
var _clock: float = 0.0


func setup(game: GameSim) -> void:
	sim = game
	focus = sim.ships[0].pos
	for p: PlanetState in sim.planets:
		var disc := ColorRect.new()
		disc.size = Vector2.ONE * p.radius * 11.0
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
	# Tono propio por planeta; los vacíos quedan casi grises.
	top.h = warm
	top.s = 0.42 if p.empire > 0 else 0.12
	base.h = fposmod(warm + 0.08, 1.0)
	material_.set_shader_parameter(&"low", base.lightened(0.12))
	material_.set_shader_parameter(&"high", top)
	material_.set_shader_parameter(&"air", _planet_color(p))
	material_.set_shader_parameter(&"dead", float(p.empire == 0))


func _planet_color(p: PlanetState) -> Color:
	if not p.visited & 1:
		return Palette.color(&"neutral")
	var captain: int = sim.owner_of(p)
	if captain >= 0:
		return Palette.captain(captain)
	match sim.side_of(p):
		Rules.Side.GREEN:
			return Palette.color(&"player")
		Rules.Side.RED:
			return Palette.color(&"rival_a")
	return Palette.color(&"neutral")


func refresh(dt: float, center: Vector2) -> void:
	focus = center
	_clock += dt
	for ship: ShipState in sim.ships:
		if not ship.alive:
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
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	_draw_barriers()
	var reach: float = get_viewport_rect().size.length() / maxf(get_viewport_transform().get_scale().x, 0.1) * 0.6
	for p: PlanetState in sim.planets:
		var at: Vector2 = to_view(p.pos)
		_discs[p.id].visible = at.length() < reach + 100.0
		if _discs[p.id].visible:
			_draw_planet(p, at)
	for shot: ShotState in sim.shots:
		_draw_shot(shot, to_view(shot.pos))
	for ship: ShipState in sim.ships:
		if ship.alive and (not ship.hidden() or ship.id == 0):
			_draw_ship(ship, to_view(ship.pos))


func _draw_barriers() -> void:
	var tint: Color = Palette.color(&"nebula", 0.9).lightened(0.25)
	for half: float in [0.0, Rules.WORLD / 2.0]:
		var at: Vector2 = to_view(Vector2(half, half))
		draw_dashed_line(Vector2(at.x, -4000.0), Vector2(at.x, 4000.0), tint, 2.0, 18.0)
		draw_dashed_line(Vector2(-4000.0, at.y), Vector2(4000.0, at.y), tint, 2.0, 18.0)


func _draw_planet(p: PlanetState, at: Vector2) -> void:
	var color: Color = _planet_color(p)
	var ring: float = p.reach() / UNITS
	draw_arc(at, ring, 0.0, TAU, 64, Color(color, 0.22), 1.0, true)
	if not p.visited & 1:
		return
	draw_emblem(self, at + Vector2(0.0, -ring - 13.0), 5.0, sim.owner_of(p), sim.side_of(p))
	for i: int in p.shields:
		draw_arc(at, ring * 0.72 + i * 3.5, _clock * 0.2 + i, _clock * 0.2 + i + TAU * 0.8, 48, Palette.color(&"shield", 0.45), 1.5, true)
	if p.distress:
		draw_arc(at, ring + 5.0 + 4.0 * sin(_clock * 4.0), 0.0, TAU, 48, Palette.color(&"alert", 0.8), 2.0, true)


## Forma del bando: el color nunca es la única señal.
static func draw_emblem(on: CanvasItem, at: Vector2, size: float, captain: int, side: int) -> void:
	var sides: int = [4, 3, 4, 6][captain] if captain >= 0 else 0
	var color: Color = Palette.captain(captain)
	if sides == 0:
		color = Palette.color([&"player", &"rival_a"][side] if side >= 0 else &"neutral")
		on.draw_arc(at, size, 0.0, TAU, 20, color, 1.6, true)
		return
	var points: PackedVector2Array = []
	for i: int in sides:
		var turn: float = -PI / 2.0 + (PI / 4.0 if captain == 2 else 0.0)
		points.append(at + Vector2.from_angle(turn + TAU * i / sides) * size)
	on.draw_colored_polygon(points, color)


func _draw_ship(ship: ShipState, at: Vector2) -> void:
	var color: Color = Palette.captain(ship.id if not ship.is_drone else (0 if ship.side == Rules.Side.GREEN else 1))
	var ghost: float = 0.35 if ship.stealth else 1.0
	_draw_trail(ship, color, ghost)
	draw_set_transform(at, ship.heading)
	if ship.is_drone:
		draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(0, 5), Vector2(-5, 0), Vector2(0, -5)]), Palette.color(&"surface"))
		draw_polyline(PackedVector2Array([Vector2(8, 0), Vector2(0, 5), Vector2(-5, 0), Vector2(0, -5), Vector2(8, 0)]), color, 1.6, true)
		draw_set_transform(Vector2.ZERO)
		return
	var hull: PackedVector2Array = _hulls[ship.id]
	if ship.thrust != Vector2.ZERO:
		var flame: float = (16.0 if ship.boost else 9.0) + 3.0 * sin(_clock * 40.0 + ship.id)
		draw_colored_polygon(PackedVector2Array([Vector2(-10, 4), Vector2(-10 - flame, 0), Vector2(-10, -4)]), Color(color.lightened(0.5), 0.8 * ghost))
	draw_circle(Vector2.ZERO, 24.0, Color(color, 0.07 * ghost))
	draw_colored_polygon(hull, Color(Palette.color(&"dust").lerp(color, 0.22), ghost))
	var outline: PackedVector2Array = hull.duplicate()
	outline.append(hull[0])
	draw_polyline(outline, Color(color, ghost), 2.0, true)
	draw_circle(Vector2(4, 0), 2.6, Color(color.lightened(0.6), ghost))
	draw_set_transform(Vector2.ZERO)
	var layers: int = sim.effective_layers(ship)
	for i: int in layers:
		var spent: float = ship.shield_pool / Rules.SHIELD_POOL if i == layers - 1 else 1.0
		draw_arc(at, 23.0 + i * 3.5, 0.0, TAU, 40, Palette.color(&"shield", 0.18 + 0.5 * spent), 1.4, true)
	if ship.scream:
		var wave: float = fposmod(_clock * 90.0, 90.0)
		draw_arc(at, wave, 0.0, TAU, 40, Palette.color(&"mineral", 0.5 * (1.0 - wave / 90.0)), 2.0, true)
	if ship.beam_t > 0.0:
		var cure: float = fposmod(_clock * 60.0, 120.0)
		draw_arc(at, cure, 0.0, TAU, 48, Palette.color(&"energy", 0.6 * (1.0 - cure / 120.0)), 3.0, true)
	if ship.mining and ship.orbit >= 0:
		var rock: Vector2 = to_view(sim.planets[ship.orbit].pos)
		draw_line(at, rock + Vector2.from_angle(_clock * 5.0) * 8.0, Palette.color(&"mineral", 0.7), 2.0, true)


## Siluetas propias por capitán: chevrón, triángulo, cuadrado y hexágono.
static var _hulls: Array[PackedVector2Array] = [
	PackedVector2Array([Vector2(18, 0), Vector2(-10, 12), Vector2(-5, 0), Vector2(-10, -12)]),
	PackedVector2Array([Vector2(17, 0), Vector2(-11, 13), Vector2(-11, -13)]),
	PackedVector2Array([Vector2(14, -7), Vector2(14, 7), Vector2(-11, 11), Vector2(-11, -11)]),
	PackedVector2Array([Vector2(16, 0), Vector2(7, 11), Vector2(-8, 11), Vector2(-13, 0), Vector2(-8, -11), Vector2(7, -11)]),
]


func _draw_trail(ship: ShipState, color: Color, ghost: float) -> void:
	var trail: PackedVector2Array = _trails.get(ship.id, PackedVector2Array())
	var last: Vector2 = to_view(ship.pos)
	for i: int in trail.size():
		var next: Vector2 = to_view(trail[i])
		var fade: float = 1.0 - float(i) / TRAIL
		draw_line(last, next, Color(color, 0.4 * fade * ghost), 5.0 * fade + 0.5, true)
		last = next


func _draw_shot(shot: ShotState, at: Vector2) -> void:
	var color: Color = Palette.color(&"player" if shot.side == Rules.Side.GREEN else &"rival_a")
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
