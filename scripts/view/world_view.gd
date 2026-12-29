class_name WorldView
extends Node2D
## Dibuja la simulación alrededor de la cámara. Solo lee; nunca decide reglas.

## Unidades de la simulación por píxel con zoom 1.
const UNITS: float = 10.0
const PLANET_SHADER: Shader = preload("res://shaders/planet.gdshader")
const TRAIL: int = 22
const JET_LAYERS: int = 6
const CLOAK_SHADER: Shader = preload("res://shaders/cloak.gdshader")
## Colores del Planetbreaker, en `Palette`. También los usa la introducción (`scripts/intro/disparo.gd`).
const BREAKER_TONES: Array[Array] = [[&"hot", &"text"], [&"gold", &"mineral"], [&"warm", &"rival_e"], [&"ember", &"alert"], [&"smoke", &"space"]]
const BREAKER_SHADER: Shader = preload("res://shaders/breaker.gdshader")
## Cuadrado del rompemundos en vuelo, en píxeles.
const BREAKER_SIZE := Vector2(560.0, 240.0)
## Lado de la distorsión de una mina camuflada, en píxeles.
const CLOAK_SIZE: float = 76.0
const SUN_SHADER: Shader = preload("res://shaders/sun.gdshader")
## Radio de un sol, en píxeles, y lado de su cuadrado, en radios.
const SUN_RADIUS: float = 54.0
const SUN_SPAN: float = 6.4
## Placas de una esfera terminada, contando las de atrás.
const SPHERE_PANELS: int = 72
## Misiles que se ven por disparo, y segundos que dura su humo.
const SWARM: int = 12
const SMOKE_TIME: float = 0.8
const SMOKE_STEP: float = 0.03
## Largo de un transbordador, en píxeles, y su dibujo según la raza, en el orden de `Catalog.RACES`.
const SHUTTLE: float = 9.5
const SHUTTLES: Array[Texture2D] = [
	preload("res://resources/shuttles/terran.webp"), preload("res://resources/shuttles/krath.webp"),
	preload("res://resources/shuttles/veyl.webp"), preload("res://resources/shuttles/dromar.webp"),
	preload("res://resources/shuttles/syndar.webp"), preload("res://resources/shuttles/oolu.webp"),
]

## Superficie habitada de cada raza: color y, en el alfa, altura de sus edificios. Y su luz de noche, en `Palette`.
const CITIES: Array[Texture2D] = [
	preload("res://resources/cities/terran.webp"), preload("res://resources/cities/krath.webp"),
	preload("res://resources/cities/veyl.webp"), preload("res://resources/cities/dromar.webp"),
	preload("res://resources/cities/syndar.webp"), preload("res://resources/cities/oolu.webp"),
]
const GLOWS: Array[StringName] = [&"glow_terran", &"glow_krath", &"glow_veyl", &"glow_dromar", &"glow_syndar", &"glow_oolu"]
const PLAGUE_SHADER: Shader = preload("res://shaders/plague.gdshader")
const DOME_SHADER: Shader = preload("res://shaders/planet_shield.gdshader")
const EMITTER_SHADER: Shader = preload("res://shaders/emitter.gdshader")
## Emisores del escudo planetario: largo y distancia de la boca al centro, en radios del planeta. La distancia es la de `planet_shield.gdshader`.
const EMITTER: float = 0.4
const EMITTER_ORBIT: float = 1.5
const EMITTERS: Array[Texture2D] = [
	preload("res://resources/ships/terran_emitter.webp"), preload("res://resources/ships/krath_emitter.webp"),
	preload("res://resources/ships/veyl_emitter.webp"), preload("res://resources/ships/dromar_emitter.webp"),
	preload("res://resources/ships/syndar_emitter.webp"), preload("res://resources/ships/oolu_emitter.webp"),
]

var sim: GameSim
## Centro de la vista, en unidades de la simulación.
var focus: Vector2
var _discs: Array[ColorRect] = []
var _suns: Array[ColorRect] = []
var _trails: Dictionary[int, PackedVector2Array] = {}
## Adónde manda la misión, o `Vector2.INF`.
var goal: Vector2 = Vector2.INF
var _clock: float = 0.0
## Distorsiones de minas ajenas; se reutilizan.
var _cloaks: Array[ColorRect] = []
## Planetbreaker en vuelo; se reutilizan.
var _breakers: Array[ColorRect] = []
var fleet := FleetView.new()
## Distorsiones de las naves con velo: justo encima de las naves, debajo de los efectos.
var warps := Node2D.new()
## Segundos que lleva a la vista cada disparo: la estela no sale por detrás de quien tiró.
var _flown: Dictionary[int, float] = {}
## La mayor población que se le vio a cada planeta: es la barra llena.
var _peak: Dictionary[int, float] = {}
## Salvas de misiles, por disparo: `from`, `ahead`, `side`, `age`, `total`, `trails` con sus `times`, y `gone`, los segundos desde que estalló.
var _swarms: Dictionary[int, Dictionary] = {}
## Nube de plaga y burbuja del escudo de cada planeta que las tuvo.
var _fogs: Dictionary[int, ColorRect] = {}
var _domes: Dictionary[int, ColorRect] = {}
## Últimos impactos en cada escudo planetario: dirección, segundos y fuerza.
var _blows: Dictionary[int, PackedVector4Array] = {}
var _last_blast: Vector2
var _guards := Node2D.new()
## Carteles y emblemas: van por encima de las distorsiones, que solo deforman el espacio.
var _labels := Node2D.new()
## Segundos desde la última bomba nuclear en cada planeta.
var _burns: Dictionary[int, float] = {}


func setup(game: GameSim) -> void:
	sim = game
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	focus = sim.ships[sim.me].pos
	# Antes que los planetas: la corona queda detrás de ellos.
	for sun: int in sim.suns.size():
		var ball := ColorRect.new()
		ball.size = Vector2.ONE * SUN_RADIUS * SUN_SPAN
		ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ball.show_behind_parent = true
		var gas := ShaderMaterial.new()
		gas.shader = SUN_SHADER
		gas.set_shader_parameter(&"seed", sun * 3.7)
		gas.set_shader_parameter(&"span", SUN_SPAN)
		for tone: Array in [[&"hot", &"text"], [&"gold", &"mineral"], [&"warm", &"rival_e"], [&"ember", &"alert"], [&"dark", &"space"]]:
			gas.set_shader_parameter(tone[0], Palette.color(tone[1]))
		ball.material = gas
		add_child(ball)
		_suns.append(ball)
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
	# El estallido se avisa justo antes que el golpe al planeta.
	sim.exploded.connect(func(pos: Vector2, _weapon: int, _power: int) -> void: _last_blast = pos)
	sim.planet_hit.connect(_on_planet_hit)
	var paint := ShaderMaterial.new()
	paint.shader = EMITTER_SHADER
	_guards.material = paint
	_guards.draw.connect(_draw_emitters)
	add_child(warps)
	move_child(warps, 0)
	add_child(fleet)
	move_child(fleet, 0)
	add_child(_guards)
	move_child(_guards, 0)
	fleet.setup(self)
	_labels.z_index = 1
	_labels.draw.connect(_draw_labels)
	add_child(_labels)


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
	if p.empire > 0:
		var race: int = Catalog.RACES.find(sim.race_of(p))
		material_.set_shader_parameter(&"civ", CITIES[race])
		material_.set_shader_parameter(&"glow_tint", Palette.color(GLOWS[race]))
		# Las ciudades de los Oolu prefieren el agua.
		material_.set_shader_parameter(&"swims", float(race == 5))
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
	_track_swarms(dt)
	var flown: Dictionary[int, float] = {}
	for shot: ShotState in sim.shots:
		flown[shot.id] = _flown.get(shot.id, 0.0) + dt
	_flown = flown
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
		# La raíz deja ver las colonias chicas.
		(_discs[p.id].material as ShaderMaterial).set_shader_parameter(&"people", sqrt(clampf(p.population / Rules.MAX_POPULATION, 0.0, 1.0)) if p.empire > 0 else 0.0)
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
		_discs[p.id].visible = to_view(p.pos).length() < view_reach() + 100.0
		_place_plague(p)
		_place_dome(p, dt)
	_guards.queue_redraw()
	fleet.refresh(dt)
	for sun: int in _suns.size():
		var at: Vector2 = to_view(sim.suns[sun])
		_suns[sun].position = at - _suns[sun].size / 2.0
		_suns[sun].visible = at.length() < view_reach() + _suns[sun].size.x
		(_suns[sun].material as ShaderMaterial).set_shader_parameter(&"shine", sunshine(sun))
	_place_cloaks()
	_place_breakers()
	_labels.queue_redraw()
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


func _place_breakers() -> void:
	var used: int = 0
	for shot: ShotState in sim.shots:
		var at: Vector2 = to_view(shot.pos)
		if shot.weapon != Rules.Weapon.NEUTRON or at.length() > view_reach() + BREAKER_SIZE.x:
			continue
		if used == _breakers.size():
			var rect := ColorRect.new()
			rect.size = BREAKER_SIZE
			rect.pivot_offset = BREAKER_SIZE * Vector2(0.8, 0.5)
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var fire := ShaderMaterial.new()
			fire.shader = BREAKER_SHADER
			fire.set_shader_parameter(&"size", BREAKER_SIZE)
			for tone: Array in BREAKER_TONES:
				fire.set_shader_parameter(tone[0], Palette.color(tone[1]))
			rect.material = fire
			add_child(rect)
			_breakers.append(rect)
		_breakers[used].show()
		_breakers[used].position = at - _breakers[used].pivot_offset
		_breakers[used].rotation = shot.vel.angle()
		var look: ShaderMaterial = _breakers[used].material
		look.set_shader_parameter(&"seed", float(shot.id % 50))
		look.set_shader_parameter(&"tail", minf(_flown.get(shot.id, 0.0) * shot.vel.length() / UNITS / 25.0, 16.5))
		used += 1
	for i: int in range(used, _breakers.size()):
		_breakers[i].hide()


func _draw() -> void:
	if sim == null:
		return
	_draw_barriers()
	for trader: ShipState in sim.routes_of(sim.me):
		_draw_lane(trader)
	var reach: float = view_reach()
	for p: PlanetState in sim.planets:
		var at: Vector2 = to_view(p.pos)
		if _discs[p.id].visible:
			_draw_planet(p, at)
	for sun: int in sim.suns.size():
		if to_view(sim.suns[sun]).length() < reach + 260.0:
			_draw_sun(sun, to_view(sim.suns[sun]))
	for shot: ShotState in sim.shots:
		if not cloaked(shot):
			_draw_shot(shot, to_view(shot.pos))
	for id: int in _swarms:
		var from: Vector2 = to_view(_swarms[id]["from"])
		if from.length() < reach + Rules.AIM_RANGE / UNITS:
			_draw_swarm(_swarms[id], from)
	for ship: ShipState in sim.ships:
		if ship.alive and ship.trader_of != Rules.NONE and ship.think_t > 0.0 and to_view(ship.pos).length() < reach + 100.0:
			_draw_gangway(ship)
	for ship: ShipState in sim.ships:
		if ship.alive and sim.ships[sim.me].sees(ship):
			_draw_ship(ship, to_view(ship.pos))
	if goal.is_finite() and sim.ships[sim.me].alive:
		_draw_goal()


## Luz de un sol que deja pasar su esfera, de 0 a 1.
func sunshine(sun: int) -> float:
	return 1.0 - Dyson.built(sim, sun) if sim.spheres[sun] != Rules.NONE else 1.0


## Los paneles que encierran un sol: aparecen de a uno durante la construcción.
func _draw_sun(sun: int, at: Vector2) -> void:
	var side: int = sim.spheres[sun]
	var closed: float = Dyson.built(sim, sun) if side != Rules.NONE else 0.0
	if side == Rules.NONE:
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


## Nombre del sol, o vida y cuenta atrás de su esfera.
func _draw_sun_label(sun: int, at: Vector2) -> void:
	var side: int = sim.spheres[sun]
	var theme: Theme = ThemeDB.get_project_theme()
	var font: Font = theme.get_font(&"font", &"LabelDim")
	var px: int = theme.get_font_size(&"font_size", &"LabelDim")
	if side == Rules.NONE:
		_labels.draw_string(font, at + Vector2(-90.0, 100.0), tr("Sol %s") % Dyson.NAMES[sun], HORIZONTAL_ALIGNMENT_CENTER, 180.0, px, Palette.color(&"mineral"))
		return
	var tint: Color = Palette.captain(sim.head_of(side))
	var left: float = clampf(sim.sphere_hp[sun] / Dyson.toughness(sim), 0.0, 1.0)
	var bar := Rect2(at + Vector2(-60.0, 106.0), Vector2(120.0, 7.0))
	_labels.draw_rect(bar, Palette.color(&"space", 0.75))
	_labels.draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), tint)
	_labels.draw_rect(bar, Color(tint, 0.6), false, 1.0)
	_labels.draw_string(font, at + Vector2(-140.0, 132.0), tr("Esfera de {0} · {1}").format([Hud.faction_name(sim, side), Ui.clock(maxf(Dyson.left(sim, sun), 0.0))]), HORIZONTAL_ALIGNMENT_CENTER, 280.0, px, tint)


## Flecha junto a la nave que apunta al objetivo; cerca, un anillo que late.
func _draw_goal() -> void:
	var way: Vector2 = Rules.delta(sim.ships[sim.me].pos, goal) / UNITS
	var from: Vector2 = to_view(sim.ships[sim.me].pos)
	var tint: Color = Palette.color(&"neon", Ui.beat())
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


## Cuánto se desarrolló el planeta, de 0 a 1.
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
	if p.empire > 0:
		_draw_port(p, at)
	if p.distress:
		draw_arc(at, ring + 5.0 + 4.0 * sin(_clock * 4.0), 0.0, TAU, 48, Palette.color(&"alert", 0.8), 2.0, true)


func _draw_labels() -> void:
	var me: ShipState = sim.ships[sim.me]
	for p: PlanetState in sim.planets:
		if not _discs[p.id].visible or not p.visited & 1 << sim.me:
			continue
		var over: Vector2 = to_view(p.pos) - Vector2(0.0, _crown(p))
		draw_emblem(_labels, over - Vector2(0.0, 13.0), 5.0, sim.owner_of(p), sim.head_of(sim.side_of(p)))
		if p.empire > 0:
			_draw_people(p, over - Vector2(0.0, 30.0))
			_draw_crew(p, over - Vector2(0.0, 66.0))
	for sun: int in sim.suns.size():
		if to_view(sim.suns[sun]).length() < view_reach() + 260.0:
			_draw_sun_label(sun, to_view(sim.suns[sun]))
	for ship: ShipState in sim.ships:
		if ship.alive and me.sees(ship):
			_draw_ship_label(ship, to_view(ship.pos))


## Población: barra que se vacía bajo ataque y cuántos quedan. En cero, el planeta se puede colonizar.
func _draw_people(p: PlanetState, at: Vector2) -> void:
	var left: float = clampf(p.population / maxf(_peak.get(p.id, 0.0), 1.0), 0.0, 1.0)
	var color: Color = Palette.color(&"energy" if left > 0.6 else (&"mineral" if left > 0.3 else &"alert"))
	var bar := Rect2(at - Vector2(36.0, 3.0), Vector2(72.0, 6.0))
	_labels.draw_rect(bar, Palette.color(&"space", 0.75))
	_labels.draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), color)
	_labels.draw_rect(bar, Color(color, 0.6), false, 1.0)
	var font: Font = ThemeDB.get_project_theme().get_font(&"font", &"LabelDim")
	var px: int = ThemeDB.get_project_theme().get_font_size(&"font_size", &"LabelDim")
	var text: String = tr("%s hab.") % Ui.number(p.population) + (tr(" · plaga") if p.plague >= 1.0 else "")
	_labels.draw_string(font, at + Vector2(-90.0, -9.0), text, HORIZONTAL_ALIGNMENT_CENTER, 180.0, px, color)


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
	var text: String = (tr("%s colonos listos") if enough else tr("%s colonos")) % Ui.number(waiting)
	var half: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x / 2.0
	_labels.draw_string(font, at + Vector2(-half + 10.0, 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, color)
	_labels.draw_texture_rect(Ui.icon(&"colonists"), Rect2(at + Vector2(-half - 12.0, -9.0), Vector2(18.0, 18.0)), false, color)


## Transbordadores entre el planeta y su estación: más cuanto más desarrollado.
func _draw_traffic(p: PlanetState, at: Vector2) -> void:
	if p.station() == 0:
		return
	var race: int = Catalog.RACES.find(sim.race_of(p))
	for i: int in int(maxf(urbanity(p) - 0.25, 0.0) * 16.0):
		var now: Vector3 = _shuttle(p, i, _clock)
		var spot := Vector2(now.x, now.y)
		# La mitad lejana de la órbita queda tapada por el planeta.
		if now.z < 0.0 and spot.length() < p.radius * 6.2:
			continue
		var past: Vector3 = _shuttle(p, i, _clock - 0.1)
		_draw_craft(at + spot, (spot - Vector2(past.x, past.y)).normalized(), race, Palette.color(&"city", 0.9), 1.0)


## Transbordador de la raza del planeta, con los dos motores encendidos.
func _draw_craft(at: Vector2, nose: Vector2, race: int, tint: Color, seen: float) -> void:
	draw_set_transform(at, nose.angle())
	for side: float in [-0.32 * SHUTTLE, 0.32 * SHUTTLE]:
		draw_primitive(PackedVector2Array([Vector2(-0.4 * SHUTTLE, side - 0.9), Vector2(-0.4 * SHUTTLE, side + 0.9), Vector2(-0.8 * SHUTTLE, side)]), PackedColorArray([Color(tint, 0.8 * seen), Color(tint, 0.8 * seen), Color(tint, 0.0)]), PackedVector2Array())
	var skin: Texture2D = SHUTTLES[race]
	var size: Vector2 = Vector2(SHUTTLE, SHUTTLE * skin.get_height() / skin.get_width())
	draw_texture_rect(skin, Rect2(-size / 2.0, size), false, Palette.color(&"text", seen))
	draw_set_transform(Vector2.ZERO)


## Dónde va el transbordador `i`, desde el centro del planeta; `z` negativa: del lado lejano.
func _shuttle(p: PlanetState, i: int, time: float) -> Vector3:
	var lane: int = i % 3
	var turn: float = time * (0.25 + 0.07 * lane) * (1.0 if lane != 1 else -1.0) + i * 2.4 + p.id
	var size: float = p.radius * (6.9 + lane * 0.7)
	var spot: Vector2 = Vector2(cos(turn) * size, sin(turn) * size * (0.35 + 0.2 * lane)).rotated(p.id + lane * 1.1)
	# Orbita un rato, va, descarga bajo la estación y vuelve a su órbita.
	var trip: float = fposmod(time / (13.0 + i % 5) + i * 0.618, 1.0)
	var gone: float = smoothstep(0.25, 0.5, trip) * (1.0 - smoothstep(0.6, 0.85, trip))
	var dock: Vector2 = (Rules.delta(p.pos, p.station_pos()) + Vector2.from_angle(i * 2.4) * Rules.STATION_SIZE[p.station()] * 0.5) / UNITS
	# Ida por una mano y vuelta por la otra.
	var side: Vector2 = (dock - spot).normalized().orthogonal() * sin(gone * PI) * (9.0 + i % 4 * 2.0) * (1.0 if trip < 0.55 else -1.0)
	spot = spot.lerp(dock, gone) + side
	return Vector3(spot.x, spot.y, sin(turn))


## Puerto: naves que entran y salen, dos por nivel. Van a la estación, si hay.
func _draw_port(p: PlanetState, at: Vector2) -> void:
	var tint: Color = Palette.color(Fx.TINTS[Rules.Cat.PORT])
	var near: float = disc_radius(p) * 0.9
	var out: float = Rules.delta(p.pos, p.station_pos()).angle()
	if p.station() > 0:
		at = to_view(p.station_pos())
		near = Rules.STATION_SIZE[p.station()] / UNITS * 0.8
	for i: int in p.level(Rules.Cat.PORT) * 2:
		var trip: float = fposmod(_clock * (0.10 + 0.015 * (i % 4)) + i * 0.37, 1.0)
		var turn: float = i * 2.4 + p.id + trip * 0.7
		if p.station() > 0:
			# Del lado de afuera: no cruzan el planeta.
			turn = out + sin(turn) * Rules.BERTH_ARC
		var way: Vector2 = Vector2.from_angle(turn)
		# La mitad llega y la mitad se va.
		var far: float = trip if i % 2 == 0 else 1.0 - trip
		var spot: Vector2 = at + way * (near + far * far * 78.0)
		var course: Vector2 = way if i % 2 == 0 else -way
		var shine: float = sin(trip * PI)
		_draw_craft(spot, course, Catalog.RACES.find(sim.race_of(p)), tint, shine)


## Emisores instalados: uno por nivel de Defensa. Un bombardeo puede bajar la Defensa con los escudos todavía puestos.
static func emitters(p: PlanetState) -> int:
	return maxi(p.level(Rules.Cat.DEFENSE), p.shields)


## Ángulo del primer emisor; los demás se reparten parejo.
func _first_emitter(p: PlanetState) -> float:
	return p.id * 1.7 + _clock * 0.12


## Altura libre sobre el planeta para el emblema y los textos: por fuera del escudo, si lo tiene.
func _crown(p: PlanetState) -> float:
	return disc_radius(p) * Rules.DOME + 4.0 if emitters(p) > 0 else p.reach() / UNITS


## Los emisores van bajo la burbuja y apuntan hacia afuera. Encendidos, tantos como escudos quedan; el último se apaga al gastarse.
func _draw_emitters() -> void:
	for p: PlanetState in sim.planets:
		if not _discs[p.id].visible or p.empire == 0 or not p.visited & 1 << sim.me:
			continue
		var count: int = emitters(p)
		var skin: Texture2D = EMITTERS[Catalog.RACES.find(sim.race_of(p))]
		var size := Vector2(1.0, float(skin.get_height()) / skin.get_width()) * EMITTER * disc_radius(p)
		for i: int in count:
			var turn: float = _first_emitter(p) + TAU * i / count
			var power: float = 0.0 if i >= p.shields else (_shield_left(p) if i == p.shields - 1 else 1.0)
			_guards.draw_set_transform(to_view(p.pos) + Vector2.from_angle(turn) * disc_radius(p) * EMITTER_ORBIT, turn)
			_guards.draw_texture_rect(skin, Rect2(Vector2(-size.x, -size.y / 2.0), size), false, Color(planet_color(p), power * power))
	_guards.draw_set_transform(Vector2.ZERO)


## Lo que le queda a la capa que se está gastando, de 0 a 1.
static func _shield_left(p: PlanetState) -> float:
	return clampf(1.0 - p.shield_heat / Rules.PLANET_LAYER_HEAT, 0.0, 1.0)


## Capa sobre un planeta, de `radii` radios de lado. Se crea la primera vez que hace falta.
func _veil(veils: Dictionary[int, ColorRect], p: PlanetState, shader: Shader, radii: float) -> ShaderMaterial:
	if not veils.has(p.id):
		var veil := ColorRect.new()
		veil.size = Vector2.ONE * disc_radius(p) * radii
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.show_behind_parent = true
		var paint := ShaderMaterial.new()
		paint.shader = shader
		paint.set_shader_parameter(&"seed", float(p.id))
		veil.material = paint
		add_child(veil)
		veils[p.id] = veil
	veils[p.id].show()
	veils[p.id].position = to_view(p.pos) - veils[p.id].size / 2.0
	return veils[p.id].material


func _place_plague(p: PlanetState) -> void:
	if p.plague < 1.0 or p.empire == 0 or not _discs[p.id].visible:
		if _fogs.has(p.id):
			_fogs[p.id].hide()
		return
	var fresh: bool = not _fogs.has(p.id)
	var paint: ShaderMaterial = _veil(_fogs, p, PLAGUE_SHADER, 3.2)
	if fresh:
		paint.set_shader_parameter(&"gas", Palette.color(&"gas"))
		# Sobre los planetas y bajo los escudos.
		move_child(_fogs[p.id], _discs[-1].get_index() + 1)
	# La raíz hace visible el contagio desde el primer impacto.
	paint.set_shader_parameter(&"sick", sqrt(clampf(p.plague / Rules.SCALE, 0.0, 1.0)))


func _place_dome(p: PlanetState, dt: float) -> void:
	var blows: PackedVector4Array = _blows.get(p.id, PackedVector4Array())
	for i: int in blows.size():
		blows[i].z += dt
		if blows[i].z > 2.0:
			blows[i].w = 0.0
	_blows[p.id] = blows
	if p.shields == 0 or not _discs[p.id].visible or not p.visited & 1 << sim.me:
		if _domes.has(p.id):
			_domes[p.id].hide()
		return
	var paint: ShaderMaterial = _veil(_domes, p, DOME_SHADER, 4.0)
	paint.set_shader_parameter(&"tint", Palette.color(&"shield"))
	paint.set_shader_parameter(&"spark", Palette.color(&"text"))
	paint.set_shader_parameter(&"emitters", emitters(p))
	paint.set_shader_parameter(&"lit", p.shields)
	paint.set_shader_parameter(&"left", _shield_left(p))
	paint.set_shader_parameter(&"first", _first_emitter(p))
	blows = blows.duplicate()
	blows.resize(4)
	paint.set_shader_parameter(&"hits", blows)


## El escudo del planeta ondula desde donde pegó el último estallido.
func _on_planet_hit(id: int, _attacker: int) -> void:
	var way: Vector2 = Rules.delta(sim.planets[id].pos, _last_blast).normalized()
	var blows: PackedVector4Array = _blows.get(id, PackedVector4Array())
	if blows.size() >= 4:
		blows.remove_at(0)
	blows.append(Vector4(way.x, way.y, 0.0, 1.0))
	_blows[id] = blows


## Brazo que une un carguero atracado con su estación. Los modelos van encima y tapan las puntas.
func _draw_gangway(trader: ShipState) -> void:
	for p: PlanetState in sim.planets:
		# Por cercanía: un invitado no sabe en qué tramo va la ruta de otro.
		var way: Vector2 = Rules.delta(trader.pos, p.station_pos()) / UNITS
		if p.station() == 0 or not p.visited & 1 << sim.me or way.length() > (Rules.STATION_SIZE[p.station()] + Rules.TRADER_NOSE + 60.0) / UNITS:
			continue
		var at: Vector2 = to_view(trader.pos)
		var side: Vector2 = way.normalized().orthogonal() * 3.2
		draw_line(at, at + way, Palette.color(&"hull").darkened(0.35), 6.0, true)
		draw_line(at + side, at + way + side, Palette.color(&"hull").lightened(0.25), 1.4, true)
		draw_line(at - side, at + way - side, Palette.color(&"hull").lightened(0.25), 1.4, true)
		# La carga pasa por el brazo.
		for i: int in 5:
			draw_circle(at + way * fposmod(_clock * 0.55 + i / 5.0, 1.0), 1.7, Palette.color(&"mineral"))
		return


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


func ship_color(ship: ShipState) -> Color:
	return Palette.captain(ship.trader_of if ship.trader_of >= 0 else (sim.head_of(ship.side) if ship.is_drone else ship.id))


func _draw_ship(ship: ShipState, at: Vector2) -> void:
	var color: Color = ship_color(ship)
	var ghost: float = 1.0 - fleet.veil(ship) * (0.8 if fleet.known(ship) else 1.0)
	_draw_trail(ship, color, ghost)
	if ship.vel != Vector2.ZERO or ship.thrust != Vector2.ZERO:
		var push: float = 44.0 if ship.burning else (16.0 if ship.thrust != Vector2.ZERO else 8.0)
		push *= ship.pace() / 16.0
		draw_set_transform_matrix(Transform2D(ship.heading, Vector2(1.0, cos(FleetView.TILT)), 0.0, at))
		# Chorro suave: capas cada vez más angostas y blancas, que se apagan hacia atrás.
		for jet: Vector3 in ShipForge.jets(FleetView.design_of(ship)):
			var length: float = 5.0 * maxf(jet.z, 1.4) * push * (1.0 + 0.08 * sin(_clock * 45.0 + jet.y))
			for layer: int in JET_LAYERS:
				var k: float = float(layer) / (JET_LAYERS - 1)
				var wide: float = maxf(jet.z, 1.0) * lerpf(1.25, 0.3, k)
				var far: float = jet.x - length * lerpf(2.6, 0.9, k)
				var tone: Color = color.lerp(Palette.color(&"text"), k * k * 0.9)
				var hot := Color(tone, (0.16 + 0.12 * k) * 10.0 / JET_LAYERS * ghost)
				var cold := Color(tone, 0.0)
				draw_primitive(PackedVector2Array([Vector2(jet.x + 1.5, jet.y - wide), Vector2(far, jet.y - wide * 0.25), Vector2(far, jet.y + wide * 0.25), Vector2(jet.x + 1.5, jet.y + wide)]), PackedColorArray([hot, cold, cold, hot]), PackedVector2Array())
		draw_set_transform(Vector2.ZERO)
	if ship.mission == Rules.Mission.MINE and ship.vel.length() < 1.0:
		_draw_beam(ship, at)
	if ship.plague >= 1.0:
		_draw_sick(ship, at, ghost)
	if ship.slow_t > 0.0:
		_draw_slowed(at)
	if ship.is_drone:
		return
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


## Nombre del piloto y lo que vale el líder; en la constructora, su oficio: es el blanco que todos buscan.
func _draw_ship_label(ship: ShipState, at: Vector2) -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	var font: Font = theme.get_font(&"font", &"LabelDim")
	var px: int = theme.get_font_size(&"font_size", &"LabelDim")
	var color: Color = ship_color(ship)
	if ship.mission == Rules.Mission.BUILD and ship.flagship == ship.id:
		_labels.draw_string(font, at + Vector2(-70.0, 76.0), tr("Constructora"), HORIZONTAL_ALIGNMENT_CENTER, 140.0, px, color)
	if ship.is_drone or ship.id == sim.me:
		return
	_labels.draw_string(font, at + Vector2(-60.0, 60.0), ship.pilot, HORIZONTAL_ALIGNMENT_CENTER, 120.0, px, color)
	if ship.side == sim.leader() and sim.at_war(ship.side, sim.ships[sim.me].side):
		_labels.draw_string(font, at + Vector2(-60.0, 76.0), tr("vale %s") % Ui.number(sim.captain_bounty(ship)), HORIZONTAL_ALIGNMENT_CENTER, 120.0, px, Palette.color(&"mineral"))


## Cuánto se nota la plaga a bordo, de 0 a 1. La raíz la hace visible desde el primer contagio.
static func sickness(ship: ShipState) -> float:
	return sqrt(clampf(ship.plague / Rules.SCALE, 0.0, 1.0)) if ship.plague >= 1.0 else 0.0


## Nave infectada: pierde gas por el casco, que queda atrás al moverse, y la rondan esporas. Las manchas las pinta `FleetView`.
func _draw_sick(ship: ShipState, at: Vector2, ghost: float) -> void:
	var sick: float = (0.45 + 0.55 * sickness(ship)) * ghost
	var gas: Color = Palette.color(&"gas")
	var half: float = fleet.shield_radius(ship)
	var wake: Vector2 = -ship.vel / UNITS
	for i: int in 16:
		var life: float = fposmod(_clock * 0.45 + i * 0.618, 1.0)
		var turn: float = i * 2.4 + floorf(_clock * 0.45 + i * 0.618) * 1.7
		var leak: Vector2 = Vector2(cos(turn) * 0.75, sin(turn) * 0.3).rotated(ship.heading) * half
		var spot: Vector2 = at + leak * (1.0 + 0.7 * life) + (wake * life * 0.7).limit_length(110.0 * life)
		Fx.puff(self, spot, half * (0.22 + 0.4 * life), turn + life * (1.5 if i % 2 else -1.5), Color(gas.darkened(0.12 * (i % 4)), 0.8 * sick * sin(PI * sqrt(life))))
	for i: int in 9:
		var turn: float = _clock * (0.5 + 0.09 * (i % 4)) * (1.0 if i % 2 else -1.0) + i * 2.4
		var spore: Vector2 = Vector2(cos(turn), 0.62 * sin(turn)).rotated(ship.heading) * half * (1.0 + 0.12 * sin(_clock * 2.0 + i))
		Fx.halo(self, at + spore, 5.0, Color(gas, 0.7 * sick))
		draw_circle(at + spore, 1.3, Color(gas.lightened(0.5), ghost))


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


func shot_color(shot: ShotState) -> Color:
	return Palette.captain(sim.head_of(shot.side))


func _draw_shot(shot: ShotState, at: Vector2) -> void:
	var color: Color = shot_color(shot)
	var ahead: Vector2 = shot.vel.normalized()
	var side: Vector2 = ahead.orthogonal()
	var beat: float = _clock * 9.0 + shot.id
	var flown: float = _flown.get(shot.id, 0.0) * shot.vel.length() / UNITS
	match shot.weapon:
		Rules.Weapon.LASER:
			# Dardo de luz: vaina del color del bando, alma blanca y un destello en la punta.
			var long: float = minf(74.0, flown)
			Fx.beam(self, at - ahead * long * 0.42, ahead, long * 1.5, 15.0, Color(color, 0.75))
			_draw_dart(at, ahead, long, 6.0, color)
			_draw_dart(at, ahead, long * 0.8, 2.8, Palette.color(&"text"))
			Fx.halo(self, at - ahead * 5.0, 17.0, Color(color.lightened(0.5), 0.95))
			Fx.beam(self, at - ahead * 5.0, side, 30.0 + 8.0 * sin(beat * 3.0), 2.4, color.lightened(0.7))
		Rules.Weapon.MINE:
			var pulse: float = 0.5 + 0.5 * sin(_clock * 6.0) if shot.armed else 1.0
			# El modelo lo pone `FleetView`; debajo late su luz.
			Fx.halo(self, at, 24.0, Palette.color(&"alert", 0.8 * pulse))
		Rules.Weapon.TORPEDO:
			# Los dibuja `_draw_swarm`: su humo dura más que el disparo.
			pass
		Rules.Weapon.PLASMA:
			_draw_lance(at, ahead, minf(130.0, flown), beat, color)
		Rules.Weapon.NEUTRON:
			# El fuego lo pone `_place_breakers`; debajo, su resplandor sobre el espacio.
			Fx.halo(self, at, 150.0 + 14.0 * sin(beat * 2.3), Palette.color(&"alert", 0.5))
			Fx.beam(self, at - ahead * minf(flown, 300.0) * 0.4, ahead, minf(flown, 300.0) * 1.5, 80.0, Palette.color(&"rival_e", 0.45))
		Rules.Weapon.PLAGUE:
			_draw_pod(at, ahead, flown, beat)


## Rayo que nace en punta, engorda cerca de la cabeza y se apaga atrás.
func _draw_dart(at: Vector2, ahead: Vector2, length: float, width: float, color: Color) -> void:
	var side: Vector2 = ahead.orthogonal() * width / 2.0
	var neck: Vector2 = at - ahead * length * 0.16
	draw_primitive(PackedVector2Array([at, neck + side, neck - side]), PackedColorArray([color]), PackedVector2Array())
	draw_primitive(PackedVector2Array([neck + side, neck - side, at - ahead * length]), PackedColorArray([color, color, Color(color, 0.0)]), PackedVector2Array())


## Lanza solar: asta de fuego blanco con llamas que se peinan hacia atrás. El halo lleva el color del bando.
func _draw_lance(at: Vector2, ahead: Vector2, long: float, beat: float, color: Color) -> void:
	var side: Vector2 = ahead.orthogonal()
	var gold: Color = Palette.color(&"mineral")
	var fire: Color = Palette.color(&"rival_e")
	Fx.beam(self, at - ahead * long * 0.35, ahead, long * 1.7, 34.0, Color(color, 0.55))
	Fx.beam(self, at - ahead * long * 0.3, ahead, long * 1.4, 20.0, Color(fire, 0.9))
	# Llamas: bocanadas que nacen en la punta y se deshacen hacia atrás, abriéndose.
	for i: int in 22:
		var way: float = fposmod(beat * 0.13 + i * 0.618, 1.0)
		var sway: float = (3.0 + 10.0 * way) * sin(i * 2.4 + beat * 0.25)
		var tone: Color = gold.lightened(0.3 * (1.0 - way)).lerp(fire, minf(way * 1.6, 1.0))
		Fx.puff(self, at - ahead * long * way * 1.05 + side * sway, (9.0 + 9.0 * sin(way * PI)) * minf(long / 60.0, 1.0), i * 1.9 + beat * 0.2, Color(tone, 0.95 * (1.0 - way)))
	_draw_dart(at + ahead * 8.0, ahead, long, 11.0, gold)
	_draw_dart(at + ahead * 6.0, ahead, long * 0.8, 5.5, Palette.color(&"text"))
	Fx.halo(self, at - ahead * 8.0, 26.0 + 3.0 * sin(beat * 2.0), Color(gold.lightened(0.4), 0.95))
	Fx.beam(self, at - ahead * 8.0, side, 44.0 + 8.0 * sin(beat * 1.7), 2.4, Color(gold.lightened(0.6), 0.7))
	# Onda de proa.
	for i: int in 2:
		draw_arc(at - ahead * (14.0 + 10.0 * i), 22.0 + 7.0 * i, ahead.angle() - 0.75, ahead.angle() + 0.75, 14, Color(color.lightened(0.3), 0.5 - 0.25 * i), 1.6 - 0.5 * i, true)


## Cápsula de plaga: gota de gas que bulle, con el germen adentro y esporas que se le escapan.
func _draw_pod(at: Vector2, ahead: Vector2, flown: float, beat: float) -> void:
	var side: Vector2 = ahead.orthogonal()
	var gas: Color = Palette.color(&"gas")
	var sick: Color = Palette.color(&"energy")
	for i: int in range(13, -1, -1):
		var back: float = i * 9.0
		if back > flown:
			continue
		var age: float = i / 13.0
		var sway: Vector2 = side * sin(beat * 0.35 - i * 0.8) * (2.0 + 9.0 * age)
		Fx.puff(self, at - ahead * back + sway, 15.0 + 11.0 * age, i * 2.1 + beat * (0.08 if i % 2 else -0.08), Color(gas.darkened(0.45 * age + 0.1 * (i % 3)), 0.9 * (1.0 - age)))
	Fx.halo(self, at, 34.0 + 3.0 * sin(beat * 0.5), Color(sick, 0.6))
	# La membrana late y se deforma.
	var skin: PackedVector2Array = []
	for i: int in 25:
		var turn: float = TAU * (i % 24) / 24.0
		skin.append(at + (Vector2.from_angle(turn) * (11.0 + 1.3 * sin(turn * 3.0 + beat * 0.6) + 0.9 * sin(turn * 5.0 - beat * 0.8))))
	draw_colored_polygon(skin.slice(0, 24), Color(gas.darkened(0.7), 0.75))
	for i: int in 7:
		Fx.puff(self, at + Vector2.from_angle(i * 0.9 + beat * 0.07) * 8.0, 12.0, i * 1.7 - beat * 0.15, Color(gas.darkened(0.12 * (i % 3)), 0.6))
	draw_polyline(skin, Color(sick.lightened(0.4), 0.55), 1.2, true)
	for i: int in 5:
		var germ: Vector2 = at + Vector2.from_angle(i * 2.4 + beat * 0.12) * (6.0 if i else 0.0)
		Fx.halo(self, germ, 6.0 if i else 11.0, sick.lightened(0.6))
	for i: int in 8:
		var life: float = fposmod(beat * 0.05 + i * 0.618, 1.0)
		var spore: Vector2 = at + Vector2.from_angle(i * 2.4 + beat * 0.03) * (12.0 + 20.0 * life) - ahead * 26.0 * life * life
		draw_circle(spore, 1.8 * (1.0 - life) + 0.4, Color(sick.lightened(0.3), 1.0 - life))


func _track_swarms(dt: float) -> void:
	for id: int in _swarms:
		_swarms[id]["age" if _swarms[id]["gone"] == 0.0 else "gone"] += dt
	var flying: Dictionary[int, bool] = {}
	for shot: ShotState in sim.shots:
		if shot.weapon != Rules.Weapon.TORPEDO:
			continue
		flying[shot.id] = true
		if not _swarms.has(shot.id):
			var fresh: Array[PackedVector2Array] = []
			for k: int in SWARM:
				fresh.append(PackedVector2Array())
			_swarms[shot.id] = {"from": shot.pos, "ahead": shot.vel.normalized(), "side": shot.side, "age": 0.0, "total": shot.life, "gone": 0.0, "trails": fresh, "times": PackedFloat32Array()}
		_fly_swarm(shot.id, _swarms[shot.id], Rules.delta(_swarms[shot.id]["from"], shot.pos) / UNITS)
	for id: int in _swarms.keys():
		if not flying.has(id):
			_swarms[id]["gone"] = maxf(_swarms[id]["gone"], 0.001)
			if _swarms[id]["gone"] > SMOKE_TIME:
				_swarms.erase(id)


## Suma un punto a cada estela. El último es el misil y se mueve hasta que toca dejar otro.
func _fly_swarm(id: int, salvo: Dictionary, at: Vector2) -> void:
	var age: float = salvo["age"]
	var times: PackedFloat32Array = salvo["times"]
	var trails: Array[PackedVector2Array] = salvo["trails"]
	var side: Vector2 = Vector2(salvo["ahead"]).orthogonal()
	var stay: bool = times.size() > 1 and age - times[-2] < SMOKE_STEP
	if stay:
		times[-1] = age
	else:
		times.append(age)
	var stale: bool = age - times[0] > SMOKE_TIME
	if stale:
		times.remove_at(0)
	salvo["times"] = times
	for k: int in SWARM:
		var stray: Vector2 = _stray(id, k, age, salvo["total"])
		var spot: Vector2 = at - Vector2(salvo["ahead"]) * stray.x + side * stray.y
		if stay:
			trails[k][-1] = spot
		else:
			trails[k].append(spot)
		if stale:
			trails[k].remove_at(0)


## Cuánto se aparta el misil `k` del disparo real a los `age` segundos: `x` hacia atrás, `y` al costado, en píxeles.
func _stray(id: int, k: int, age: float, total: float) -> Vector2:
	# Se abre en abanico, serpentea y se cierra sobre el blanco.
	var near: float = smoothstep(0.3, 1.0, age / maxf(total, 0.01))
	var open: float = smoothstep(0.0, 0.22, age) * (1.0 - 0.85 * near)
	var fan: float = (k + 0.5) / SWARM * 2.0 - 1.0
	var wave: float = age * (11.0 + (k * 5 + id) % 4 * 2.0) + k * 2.4 + id
	var wide: float = minf(12.0 + total * 45.0, 50.0)
	return Vector2(((k * 5) % SWARM * 4.5 + 18.0 + 18.0 * cos(wave)) * open, fan * wide * open + sin(wave) * 18.0 * open)


## Enjambre de misiles, cada uno con su estela. Es solo dibujo: el impacto lo decide el disparo del centro.
func _draw_swarm(salvo: Dictionary, at: Vector2) -> void:
	var gone: float = salvo["gone"]
	var times: PackedFloat32Array = salvo["times"]
	if times.size() < 2:
		return
	var smoke: Color = Palette.color(&"hull").lightened(0.35)
	var fire: Color = Palette.color(&"rival_e")
	var color: Color = Palette.captain(sim.head_of(salvo["side"]))
	var tones: PackedColorArray = []
	for time: float in times:
		tones.append(Color(smoke, 0.6 * maxf(1.0 - (float(salvo["age"]) - time + gone) / SMOKE_TIME, 0.0)))
	draw_set_transform(at)
	for path: PackedVector2Array in salvo["trails"]:
		draw_polyline_colors(path, tones, 2.6, true)
		if gone > 0.0:
			continue
		var tip: Vector2 = path[-1]
		var nose: Vector2 = (tip - path[-2]).normalized()
		var wing: Vector2 = nose.orthogonal()
		_draw_tail(tip - nose * 3.0, nose, 15.0 + 4.0 * sin(_clock * 40.0 + tip.y), 3.4, fire)
		Fx.halo(self, tip - nose * 4.0, 6.0, Color(fire.lightened(0.4), 0.9))
		draw_primitive(PackedVector2Array([tip + nose * 5.0, tip - nose * 3.5 + wing * 1.9, tip - nose * 3.5 - wing * 1.9]), PackedColorArray([color.lightened(0.7), color, color]), PackedVector2Array())
	draw_set_transform(Vector2.ZERO)


## Estela que se afina y se apaga hacia atrás.
func _draw_tail(at: Vector2, ahead: Vector2, length: float, width: float, color: Color) -> void:
	var side: Vector2 = ahead.orthogonal() * width / 2.0
	draw_primitive(PackedVector2Array([at + side, at - side, at - ahead * length]), PackedColorArray([color, color, Color(color, 0.0)]), PackedVector2Array())
