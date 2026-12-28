class_name Fx
extends Node2D
## Explosiones, chispas y números que saltan. Hija de `WorldView`; posiciones de simulación.

## Un planeta fue arrasado: `game.gd` pone cámara y sonido.
signal razed(pos: Vector2)
signal hold_filled
## Una mejora de un planeta propio llegó a `level`.
signal leveled(level: int, top: bool)

const BURSTS: int = 16
const SHOCKS: int = 4
const SHOCK_SHADER: Shader = preload("res://shaders/shock.gdshader")
## Segundos entre el impacto y la onda que consume un planeta arrasado.
const RAZE_DELAY: float = 0.45
const NUKE_TIME: float = 3.2
const DIG_BEAT: float = 0.6
## Formas de `_draw_ring` que no son de un arma.
const MUZZLE: int = -2
const STAR: int = -3
const REMNANT: int = -4
const BLOOM: int = -5
const SHATTER: int = -6
const BREAK: int = -7
## Color de cada `Rules.Cat`, también en las marcas del planeta.
const TINTS: Array[StringName] = [&"mineral", &"city", &"player", &"rival_e", &"energy", &"shield"]

static var _glow: GradientTexture2D
static var _puff: ImageTexture

var _world: WorldView
var _rings: Array[Dictionary] = []
var _bursts: Array[GPUParticles2D] = []
var _places: Array[Vector2] = []
var _next: int = 0
var _shocks: Array[ColorRect] = []
## Onda en curso de cada `_shocks`: `pos`, `age`, `time`.
var _waves: Array[Dictionary] = []
var _next_shock: int = 0
var _copy := BackBufferCopy.new()
var _nukes: Array[Dictionary] = []
var _pops: Array[Dictionary] = []
var _text := Node2D.new()
var _cargo: float = 0.0
var _dig_t: float = 0.0
## Última población vista de cada planeta y último minuto de tributos: así salta solo lo que se gana.
var _people: PackedFloat32Array = []
var _taxed: int = 0
## Último nivel visto de cada mejora: `planeta * mejoras + mejora`.
var _levels: PackedInt32Array = []


## Mancha de luz suave, para halos y chispas.
static func glow() -> GradientTexture2D:
	if _glow == null:
		_glow = GradientTexture2D.new()
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(0.5, 0.0)
		_glow.width = 64
		_glow.height = 64
		_glow.gradient = Gradient.new()
		_glow.gradient.set_color(0, Palette.color(&"text"))
		_glow.gradient.set_color(1, Palette.color(&"text", 0.0))
		_glow.gradient.add_point(0.35, Palette.color(&"text", 0.35))
	return _glow


## Bocanada de gas: una mancha con volutas. Girada y de varios tamaños, no se repite a la vista.
static func puff(on: CanvasItem, at: Vector2, radius: float, turn: float, color: Color) -> void:
	if _puff == null:
		var churn := FastNoiseLite.new()
		churn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		churn.frequency = 0.014
		var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		for y: int in 64:
			for x: int in 64:
				var far: float = Vector2(x - 31.5, y - 31.5).length() / 31.5
				var curl: float = churn.get_noise_2d(x, y) * 0.5 + 0.5
				image.set_pixel(x, y, Palette.color(&"text", smoothstep(1.0, 0.2, far + 0.55 * (1.0 - curl)) * (0.3 + 0.7 * curl)))
		_puff = ImageTexture.create_from_image(image)
	on.draw_set_transform(at, turn)
	on.draw_texture_rect(_puff, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)
	on.draw_set_transform(Vector2.ZERO)


## Halo estirado a lo largo de `ahead`, para rayos.
static func beam(on: CanvasItem, at: Vector2, ahead: Vector2, length: float, radius: float, color: Color) -> void:
	on.draw_set_transform(at, ahead.angle())
	on.draw_texture_rect(glow(), Rect2(-length / 2.0, -radius, length, radius * 2.0), false, color)
	on.draw_set_transform(Vector2.ZERO)


static func halo(on: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	on.draw_texture_rect(glow(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## Un arco que salta en `count` pedazos hacia afuera. `age`, de 0 a 1.
static func shards(on: CanvasItem, center: Vector2, radius: float, from: float, to: float, thick: float, count: int, reach: float, age: float, color: Color) -> void:
	var left: float = 1.0 - age
	var out: float = 1.0 - left * left * left
	var ink := Color(color.lerp(Palette.color(&"text"), left * left), minf(left * 2.0, 1.0))
	var part: float = (to - from) / count
	for i: int in count:
		# Azar fijo por pedazo: el corte es irregular pero no tiembla.
		var luck: float = absf(sin(i * 12.9 + from * 7.0))
		var mid: float = from + part * (i + 0.5)
		var way: Vector2 = Vector2.from_angle(mid)
		var home: Vector2 = way * radius
		var shape: PackedVector2Array = []
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5 + 0.5 * luck), Vector2(0.5 - 0.6 * luck, 0.5), Vector2(-0.5, 0.5 - 0.3 * luck)]:
			var tip: Vector2 = Vector2.from_angle(mid + part * corner.x) * (radius + thick * corner.y) - home
			shape.append(center + home + way.rotated((luck - 0.5) * 1.4) * reach * (0.4 + luck) * out + tip.rotated((luck - 0.5) * 7.0 * out) * (0.35 + 0.65 * left))
		on.draw_colored_polygon(shape, ink)


func setup(world: WorldView) -> void:
	_world = world
	_cargo = world.sim.ships[world.sim.me].cargo
	for p: PlanetState in world.sim.planets:
		_people.append(p.population)
		for c: int in p.levels.size():
			_levels.append(p.level(c))
	_taxed = int(world.sim.time) / Rules.TAX_TURN
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_copy.hide()
	add_child(_copy)
	for i: int in SHOCKS:
		var rect := ColorRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var look := ShaderMaterial.new()
		look.shader = SHOCK_SHADER
		look.set_shader_parameter(&"hot", Palette.color(&"text"))
		look.set_shader_parameter(&"warm", Palette.color(&"rival_e"))
		look.set_shader_parameter(&"smoke", Palette.color(&"hull_dark"))
		rect.material = look
		rect.hide()
		add_child(rect)
		_shocks.append(rect)
		_waves.append({})
	var motion := ParticleProcessMaterial.new()
	motion.spread = 180.0
	motion.gravity = Vector3.ZERO
	motion.initial_velocity_min = 30.0
	motion.initial_velocity_max = 190.0
	motion.damping_min = 60.0
	motion.damping_max = 160.0
	motion.scale_min = 0.06
	motion.scale_max = 0.2
	var fade := CurveTexture.new()
	fade.curve = Curve.new()
	fade.curve.add_point(Vector2(0.0, 1.0))
	fade.curve.add_point(Vector2(1.0, 0.0))
	motion.alpha_curve = fade
	for i: int in BURSTS:
		var burst := GPUParticles2D.new()
		burst.process_material = motion
		burst.material = add
		burst.texture = glow()
		burst.amount = 48
		burst.lifetime = 0.9
		burst.explosiveness = 0.95
		burst.one_shot = true
		burst.emitting = false
		add_child(burst)
		_bursts.append(burst)
		_places.append(Vector2.ZERO)
	# Encima de los carteles del mundo.
	_text.z_index = 2
	_text.draw.connect(_draw_pops)
	_text.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_text)


## `size` en píxeles. `weapon` da la forma; sin arma, onda simple.
func blast(pos: Vector2, size: float, color: Color, weapon: int = Rules.NONE) -> void:
	_rings.append({"pos": pos, "size": size, "color": color, "age": 0.0, "weapon": weapon, "turn": randf() * TAU, "rate": 1.1 if weapon == Rules.Weapon.PLAGUE else 1.7})
	if weapon != Rules.Weapon.LASER:
		_sparks(pos, size, color)


## Fogonazo en la boca del arma.
func flash(ship: ShipState, color: Color, size: float) -> void:
	_rings.append({"pos": ship.pos, "size": size, "color": color, "age": 0.35, "weapon": MUZZLE, "turn": ship.heading, "rate": 3.4})


## Se rompió una capa: el contorno del escudo salta en pedazos, que siguen el rumbo de la nave.
func shatter(ship: ShipState, radius: float) -> void:
	_rings.append({"pos": ship.pos, "drift": ship.vel, "size": radius, "color": Palette.color(&"shield"), "age": 0.0, "weapon": SHATTER, "turn": randf() * TAU, "rate": 1.2})
	_sparks(ship.pos, radius, Palette.color(&"shield"))


## Número o palabra que sube y se apaga. Con ícono, dura más.
func pop(pos: Vector2, text: String, color: Color, big: bool = false, icon: StringName = &"") -> void:
	_pops.append({"pos": pos, "text": text, "color": color, "age": 0.0, "big": big, "icon": icon})


## Dinero que da un planeta: sale a su izquierda.
func earn(p: PlanetState, credits: float) -> void:
	pop(p.pos - Vector2(p.reach(), 0.0), "+" + Ui.number(credits), Palette.color(&"mineral"), false, &"credits")


## Pequeña supernova: destello en cruz, onda que curva el espacio y una nube que tarda en apagarse.
func nova(pos: Vector2, color: Color) -> void:
	_shock(pos, 330.0, 2.0)
	_rings.append({"pos": pos, "size": 300.0, "color": color, "age": 0.0, "weapon": STAR, "turn": randf() * TAU, "rate": 1.0})
	_rings.append({"pos": pos, "size": 130.0, "color": color, "age": 0.0, "weapon": REMNANT, "turn": randf() * TAU, "rate": 0.14})
	for i: int in 3:
		_sparks(pos, 100.0 + 60.0 * i, color if i else Palette.color(&"mineral"))


## Bomba nuclear. `p`: planeta alcanzado, o `null` en el vacío. Llamar antes de que baje su población.
func nuke(pos: Vector2, p: PlanetState) -> void:
	if p == null:
		_shock(pos, 190.0, 1.5)
		return
	var arm: Vector2 = Rules.delta(p.pos, pos) / WorldView.UNITS / WorldView.disc_radius(p)
	arm = arm.limit_length(0.75)
	var spot: Vector2 = Rules.wrap_pos(p.pos + arm * WorldView.disc_radius(p) * WorldView.UNITS)
	_world.burn(p.id, arm, 2.4)
	_shock(spot, WorldView.disc_radius(p) * 3.6, 2.2)
	_rings.append({"pos": spot, "size": WorldView.disc_radius(p), "color": Palette.color(&"rival_e"), "age": 0.0, "weapon": BREAK, "turn": arm.angle() if arm != Vector2.ZERO else randf() * TAU, "rate": 0.42})
	for i: int in 3:
		_sparks(spot, 90.0 + 60.0 * i, Palette.color(&"mineral" if i else &"text"))
	_nukes.append({"planet": p.id, "age": 0.0, "before": p.population, "fallen": p.ruin_t > 0.0 or p.empire == 0})


## Un planeta propio sube de nivel: destello, dos anillos y su nombre. Al máximo, además una estrella dorada.
func level_up(p: PlanetState, category: int, level: int) -> void:
	var top: bool = level == p.top_level(category)
	var color: Color = Palette.color(TINTS[category])
	var size: float = WorldView.disc_radius(p) * (1.7 + 0.18 * level)
	# Comprar rápido no amontona carteles ni destellos: queda el último.
	_pops = _pops.filter(func(note: Dictionary) -> bool: return not note["big"] or note["pos"] != p.pos)
	_rings = _rings.filter(func(ring: Dictionary) -> bool: return ring["weapon"] != BLOOM or ring["pos"] != p.pos)
	_rings.append({"pos": p.pos, "size": size, "color": color, "age": 0.0, "weapon": BLOOM, "turn": randf() * TAU, "rate": 0.75})
	for i: int in 1 + level / 2:
		_sparks(p.pos, 90.0 + 35.0 * i, color if i != 1 else Palette.color(&"text"))
	if top:
		_rings.append({"pos": p.pos, "size": size * 1.3, "color": Palette.color(&"mineral"), "age": 0.0, "weapon": STAR, "turn": randf() * TAU, "rate": 0.6})
	pop(p.pos, tr("{0} · nivel {1}").format([tr(Catalog.CATEGORIES[category]), level]), Palette.color(&"mineral") if top else color.lightened(0.25), true, StringName((Rules.Cat.keys()[category] as String).to_lower()))
	leveled.emit(level, top)


func _sparks(pos: Vector2, size: float, color: Color) -> void:
	var burst: GPUParticles2D = _bursts[_next]
	_places[_next] = pos
	_next = (_next + 1) % BURSTS
	burst.modulate = color.lightened(0.4)
	burst.scale = Vector2.ONE * clampf(size / 60.0, 0.4, 3.5)
	burst.restart()


func _shock(pos: Vector2, radius: float, time: float) -> void:
	_waves[_next_shock] = {"pos": pos, "age": 0.0, "time": time}
	var rect: ColorRect = _shocks[_next_shock]
	_next_shock = (_next_shock + 1) % SHOCKS
	rect.size = Vector2.ONE * radius * 2.0
	# La más nueva tapa a las anteriores; los textos, a todas.
	rect.move_to_front()
	_text.move_to_front()
	(rect.material as ShaderMaterial).set_shader_parameter(&"seed", randf() * 50.0)


func refresh(dt: float) -> void:
	for ring: Dictionary in _rings:
		ring["age"] += dt * float(ring["rate"])
		if ring.has("drift"):
			ring["pos"] = Rules.wrap_pos(ring["pos"] + ring["drift"] * dt)
	_rings = _rings.filter(func(ring: Dictionary) -> bool: return ring["age"] < 1.0)
	for i: int in BURSTS:
		_bursts[i].position = _world.to_view(_places[i])
	var bending: bool = false
	for i: int in SHOCKS:
		var wave: Dictionary = _waves[i]
		if not wave.is_empty():
			wave["age"] += dt / float(wave["time"])
			if wave["age"] >= 1.0:
				wave.clear()
		_shocks[i].visible = not wave.is_empty()
		if _shocks[i].visible:
			bending = true
			_shocks[i].position = _world.to_view(wave["pos"]) - _shocks[i].size / 2.0
			(_shocks[i].material as ShaderMaterial).set_shader_parameter(&"age", wave["age"])
	_copy.visible = bending
	for hit: Dictionary in _nukes:
		hit["age"] += dt
		var p: PlanetState = _world.sim.planets[hit["planet"]]
		if not hit["fallen"] and p.ruin_t > 0.0 and hit["age"] >= RAZE_DELAY:
			_raze(p)
			# Las demás bombas en curso sobre este planeta no lo arrasan otra vez.
			for other: Dictionary in _nukes:
				other["fallen"] = other["fallen"] or other["planet"] == p.id
	_nukes = _nukes.filter(func(hit: Dictionary) -> bool: return hit["age"] < NUKE_TIME)
	for note: Dictionary in _pops:
		note["age"] += dt / (2.4 if note["big"] or note["icon"] != &"" else 1.1)
	_pops = _pops.filter(func(note: Dictionary) -> bool: return note["age"] < 1.0)
	_watch_hold(dt)
	_watch_planets()
	_watch_levels()
	queue_redraw()
	_text.queue_redraw()


func _raze(p: PlanetState) -> void:
	_world.burn(p.id, Vector2.ZERO, 3.6)
	_shock(p.pos, WorldView.disc_radius(p) * 7.0, 2.8)
	for i: int in 4:
		_sparks(p.pos, 130.0 + 40.0 * i, Palette.color([&"text", &"mineral", &"rival_e", &"alert"][i]))
	pop(p.pos, tr("ARRASADO"), Palette.color(&"alert"), true)
	razed.emit(p.pos)


## Lo que entra en la bodega propia mientras se mina.
func _watch_hold(dt: float) -> void:
	var ship: ShipState = _world.sim.ships[_world.sim.me]
	if ship.mining:
		_dig_t += dt
	if _dig_t > 0.0 and (_dig_t >= DIG_BEAT or not ship.mining):
		if ship.cargo - _cargo >= 1.0:
			pop(ship.pos, "+" + Ui.number(ship.cargo - _cargo), Palette.color(&"mineral"))
		if not ship.mining and ship.alive and ship.cargo >= ship.max_cargo():
			blast(ship.pos, 60.0, Palette.color(&"mineral"))
			hold_filled.emit()
		_dig_t = 0.0
	if _dig_t == 0.0 or not ship.mining:
		_cargo = ship.cargo


## Lo que ganan los planetas propios: habitantes en cada turno y tributo cada minuto.
func _watch_planets() -> void:
	var sim: GameSim = _world.sim
	var me: ShipState = sim.ships[sim.me]
	var minute: int = int(sim.time) / Rules.TAX_TURN
	for p: PlanetState in sim.planets:
		var born: float = p.population - _people[p.id]
		_people[p.id] = p.population
		if me.eliminated or sim.side_of(p) != me.side or _world.to_view(p.pos).length() > _world.view_reach():
			continue
		if born >= 1.0:
			pop(p.pos + Vector2(p.reach(), 0.0), "+" + Ui.number(born), Palette.color(&"energy"), false, &"city")
		if minute > _taxed:
			earn(p, sim.tribute(p))
	_taxed = maxi(_taxed, minute)


## Niveles que suben o se pierden en los planetas propios a la vista.
func _watch_levels() -> void:
	var sim: GameSim = _world.sim
	var me: ShipState = sim.ships[sim.me]
	for p: PlanetState in sim.planets:
		var lost: PackedStringArray = []
		var shown: bool = not me.eliminated and p.visited & 1 << me.id and (sim.side_of(p) == me.side or me.orbit == p.id) and _world.to_view(p.pos).length() <= _world.view_reach()
		for c: int in p.levels.size():
			var spot: int = p.id * p.levels.size() + c
			var level: int = p.level(c)
			if shown and level > _levels[spot]:
				level_up(p, c, level)
			elif shown and level < _levels[spot]:
				lost.append("%s %d" % [tr(Catalog.CATEGORIES[c]), level])
			_levels[spot] = level
		if not lost.is_empty():
			pop(p.pos + Vector2(0.0, p.reach()), tr("Baja: %s") % lost[0] if lost.size() == 1 else tr("Baja: %d mejoras") % lost.size(), Palette.color(&"alert"), false, &"upgrades")


func _draw() -> void:
	for ring: Dictionary in _rings:
		_draw_ring(ring, _world.to_view(ring["pos"]))


func _draw_ring(ring: Dictionary, at: Vector2) -> void:
	var left: float = 1.0 - float(ring["age"])
	var full: float = ring["size"]
	var size: float = full * (1.0 - pow(left, 3.0))
	var color: Color = ring["color"]
	var pale: Color = color.lightened(0.6)
	var turn: float = ring["turn"]
	match ring["weapon"]:
		MUZZLE:
			var nose: Vector2 = at + Vector2.from_angle(turn) * 26.0
			halo(self, nose, full * (0.6 + left), Color(color, left))
			halo(self, nose, full * 0.4, Color(pale, left))
			return
		SHATTER:
			halo(self, at, full * 1.5, Color(pale, 0.6 * left * left * left * Settings.shake))
			shards(self, at, full, turn, turn + TAU, full * 0.22, 18, full * 0.9, ring["age"], color)
			shards(self, at, full * 0.72, turn, turn + TAU, full * 0.12, 11, full * 0.7, ring["age"], color)
			return
		BREAK:
			# La luz revienta la corteza por las grietas, un anillo de fuego barre el espacio y salen trozos al rojo.
			var out: float = 1.0 - left * left * left
			var glare: float = left * left * Settings.shake
			halo(self, at, full * (5.0 + 2.0 * out), Color(color, 0.6 * glare))
			for i: int in 9:
				var way: Vector2 = Vector2.from_angle(turn + TAU * i / 9.0 + 0.35 * sin(i * 5.1))
				var reach: float = full * (2.2 + 2.6 * absf(sin(i * 3.7))) * (0.5 + 0.5 * out)
				var wide: float = full * 0.16 * left * (0.8 + 0.2 * sin(float(ring["age"]) * 160.0 + i * 2.0))
				var root := Color(Palette.color(&"mineral").lightened(0.5), 0.9 * left)
				draw_primitive(PackedVector2Array([at + way.orthogonal() * wide, at + way.rotated(0.05) * reach, at + way.rotated(-0.05) * reach, at - way.orthogonal() * wide]), PackedColorArray([root, Color(color, 0.0), Color(color, 0.0), root]), PackedVector2Array())
			draw_set_transform(at, -0.3, Vector2(1.0, 0.3))
			# Frente blanco y fino, con el fuego deshilachado hacia adentro.
			for i: int in 72:
				var ways: Array[Vector2] = [Vector2.from_angle(TAU * i / 72.0), Vector2.from_angle(TAU * (i + 1) / 72.0)]
				var depth: Array[float] = []
				for k: int in 2:
					depth.append(0.68 + 0.14 * sin((i + k) % 72 * TAU / 72.0 * 9.0 + turn) + 0.08 * sin((i + k) % 72 * TAU / 72.0 * 23.0 + 4.0 * out))
				var rim: float = full * 6.5 * out
				var lit := Color(color.lerp(Palette.color(&"mineral"), left), minf(1.5 * left * left, 0.8))
				draw_primitive(PackedVector2Array([ways[0] * rim, ways[1] * rim, ways[1] * rim * depth[1], ways[0] * rim * depth[0]]), PackedColorArray([lit, lit, Color(color, 0.0), Color(color, 0.0)]), PackedVector2Array())
				draw_primitive(PackedVector2Array([ways[0] * rim * 1.012, ways[1] * rim * 1.012, ways[1] * rim * 0.965, ways[0] * rim * 0.965]), PackedColorArray([Color(Palette.color(&"text"), left * left), Color(Palette.color(&"text"), left * left), Color(lit, 0.0), Color(lit, 0.0)]), PackedVector2Array())
			draw_set_transform(Vector2.ZERO)
			for i: int in 26:
				var luck: float = absf(sin(i * 12.9))
				var way: Vector2 = Vector2.from_angle(turn + TAU * i / 26.0 + 0.3 * sin(i * 7.7))
				var spot: Vector2 = at + way * full * (0.8 + 2.6 * luck) * out
				var big: float = full * (0.03 + 0.06 * absf(sin(i * 4.7))) * (0.4 + 0.6 * left)
				var tail: Vector2 = way.orthogonal() * big * 0.4
				draw_primitive(PackedVector2Array([spot + tail, spot - way * full * 0.5 * left, spot - tail]), PackedColorArray([Color(color, 0.7 * left), Color(color, 0.0), Color(color, 0.7 * left)]), PackedVector2Array())
				var rock: PackedVector2Array = []
				for k: int in 5:
					rock.append(spot + Vector2.from_angle(TAU * k / 5.0 + i + 5.0 * out * luck) * big * (0.65 + 0.35 * sin(k * 2.3 + i)))
				draw_colored_polygon(rock, Color(color.lerp(Palette.color(&"mineral"), left), minf(2.0 * left, 1.0)))
			return
		STAR:
			halo(self, at, full * (0.5 + left), Color(pale, left * left))
			for i: int in 12:
				var way: Vector2 = Vector2.from_angle(turn + TAU * i / 12.0)
				var reach: float = full * (1.5 if i % 3 == 0 else 0.7) * (0.35 + 0.65 * (1.0 - left * left))
				var base: Vector2 = way.orthogonal() * full * 0.03 * left
				draw_primitive(PackedVector2Array([at + base, at + way * reach, at - base]), PackedColorArray([Color(pale, 0.7 * left * left)]), PackedVector2Array())
			draw_arc(at, size * 1.1, 0.0, TAU, 72, Color(color, 0.8 * left), 1.0 + 7.0 * left, true)
			return
		BLOOM:
			# Dos anillos seguidos y rayos que se abren desde el planeta.
			var burst: float = left * left
			halo(self, at, full * (0.9 + 0.5 * (1.0 - left)), Color(pale, 0.6 * burst * Settings.shake))
			for i: int in 14:
				var way: Vector2 = Vector2.from_angle(turn + TAU * i / 14.0 + 0.5 * (1.0 - left))
				draw_line(at + way * full * 0.55, at + way * (full * 0.55 + size * (0.75 if i % 2 else 0.45)), Color(pale, 0.55 * burst), 0.5 + 3.0 * left, true)
			draw_arc(at, size * 1.15, 0.0, TAU, 72, Color(color, left), 1.0 + 6.0 * left, true)
			var late: float = maxf(float(ring["age"]) - 0.18, 0.0) / 0.82
			draw_arc(at, full * 1.15 * (1.0 - pow(1.0 - late, 3.0)), 0.0, TAU, 72, Color(pale, 0.7 * left * minf(late * 8.0, 1.0)), 1.0 + 2.0 * left, true)
			return
		REMNANT:
			# Entra de a poco: primero manda el destello.
			var veil: float = minf(float(ring["age"]) * 12.0, 1.0) * left * left * 0.3
			for i: int in 11:
				var far: Vector2 = Vector2.from_angle(turn + i * 2.4) * size * (0.25 + 0.09 * i)
				halo(self, at + far, full * (0.5 + 0.06 * (i % 4)), Color(color if i % 2 else Palette.color(&"nebula_hot"), veil))
			return
		Rules.Weapon.LASER:
			# Destello en cruz y astillas de metal fundido.
			halo(self, at, full * 2.4, Color(color, left))
			halo(self, at, full * 1.1, Color(Palette.color(&"text"), left * left))
			for i: int in 2:
				beam(self, at, Vector2.from_angle(turn + PI / 2.0 * i), full * (7.0 if i else 4.5) * left, full * 0.22, pale)
			_draw_streaks(at, turn, 9, size * 2.4, pale, left)
			draw_arc(at, size * 1.3, 0.0, TAU, 28, Color(color, 0.6 * left * left), 1.5, true)
			return
		Rules.Weapon.TORPEDO:
			# Los misiles pegan uno tras otro alrededor del blanco.
			for i: int in WorldView.SWARM:
				var t: float = (float(ring["age"]) - i * 0.05) / 0.45
				if t <= 0.0 or t >= 1.0:
					continue
				var spot: Vector2 = at + Vector2.from_angle(turn + i * 2.4) * full * (0.15 + 0.06 * i)
				halo(self, spot, full * (0.45 + 0.35 * t), Color(Palette.color(&"rival_e"), 1.0 - t))
				halo(self, spot, full * 0.3 * (1.0 - t), pale)
				draw_arc(spot, full * 0.45 * t, 0.0, TAU, 20, Color(color, 0.7 * (1.0 - t)), 1.5, true)
			return
		Rules.Weapon.MINE:
			_draw_streaks(at, turn, 16, size * 1.7, pale, left)
		Rules.Weapon.PLASMA:
			_draw_flare(at, full, size, turn, left)
			return
		Rules.Weapon.PLAGUE:
			# La cápsula revienta: el gas se abre en volutas y las esporas salen más lejos.
			var gas: Color = Palette.color(&"gas")
			halo(self, at, full * (0.6 + left), Color(color, 0.7 * left * left * left))
			for i: int in 14:
				var drift: Vector2 = Vector2.from_angle(turn + i * 2.4) * size * (0.1 + 0.075 * i)
				puff(self, at + drift, full * (0.35 + 0.45 * float(ring["age"])), turn + i + float(ring["age"]) * (1.0 if i % 2 else -1.0), Color(gas.darkened(0.15 * (i % 4)), 0.75 * left))
			for i: int in 22:
				var spore: Vector2 = Vector2.from_angle(turn + i * 2.4 + 0.5 * sin(i + 6.0 * left)) * size * (0.7 + 0.05 * (i * 7 % 22))
				draw_circle(at + spore, 0.8 + 1.4 * left, Color(color.lightened(0.4), left))
			return
	halo(self, at, size * 1.3 + 6.0, Color(pale, left * left))
	draw_circle(at, size, Color(color, 0.10 * left))
	draw_arc(at, size, 0.0, TAU, 48, Color(color.lightened(0.3), 0.9 * left), 1.0 + 4.0 * left, true)


## Llamarada solar: corona de lenguas, fuego que se deshilacha y una onda.
func _draw_flare(at: Vector2, full: float, size: float, turn: float, left: float) -> void:
	var gold: Color = Palette.color(&"mineral")
	var fire: Color = Palette.color(&"rival_e")
	halo(self, at, full * (0.9 + 0.9 * left), Color(fire, left))
	halo(self, at, full * 0.8 * left, Color(gold.lightened(0.6), left))
	for i: int in 18:
		var way: Vector2 = Vector2.from_angle(turn + TAU * i / 18.0 + 0.25 * sin(i * 7.0))
		var reach: float = size * (0.8 + 0.8 * absf(sin(i * 5.3 + turn)))
		var bend: Vector2 = way.orthogonal() * reach * 0.18 * sin(i * 3.1 + 3.0 * left)
		var base: Vector2 = way.orthogonal() * full * 0.09 * left
		var root: Color = Color(gold, 0.85 * left)
		draw_primitive(PackedVector2Array([at + base, at + way * reach + bend, at - base]), PackedColorArray([root, Color(fire, 0.0), root]), PackedVector2Array())
	for i: int in 12:
		var way: Vector2 = Vector2.from_angle(turn + i * 2.4) * size * (0.25 + 0.06 * i)
		puff(self, at + way, full * (0.3 + 0.35 * (1.0 - left)), i + left * (1.5 if i % 2 else -1.5), Color(gold.lerp(fire, 1.0 - left), 0.8 * left))
	draw_arc(at, size * 1.1, 0.0, TAU, 48, Color(gold.lightened(0.3), 0.8 * left * left), 1.0 + 3.0 * left, true)


func _draw_streaks(at: Vector2, turn: float, count: int, reach: float, color: Color, left: float) -> void:
	for i: int in count:
		var way: Vector2 = Vector2.from_angle(turn + TAU * i / count + 0.3 * sin(i * 7.0))
		var far: float = reach * (0.6 + 0.4 * absf(sin(i * 5.3 + turn)))
		draw_line(at + way * far * (1.0 - 0.5 * left), at + way * far, Color(color, left), 0.5 + 2.0 * left, true)


func _draw_pops() -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	for note: Dictionary in _pops:
		var at: Vector2 = _world.to_view(note["pos"]) - Vector2(0.0, 44.0 + 34.0 * float(note["age"]))
		var color := Color(note["color"], minf(4.0 - 4.0 * float(note["age"]), 1.0))
		var half: float = _write(theme, 0.8 if not note["big"] else (1.9 if note["icon"] == &"" else 0.7), at, note["text"], color)
		if note["icon"] != &"":
			_text.draw_texture_rect(Ui.icon(note["icon"]), Rect2(at + (Vector2(-half - 28.0, -17.0) if note["big"] else Vector2(-half - 23.0, -15.0)), Vector2.ONE * (21.0 if note["big"] else 18.0)), false, color)
	var told: Array[int] = []
	for hit: Dictionary in _nukes:
		var p: PlanetState = _world.sim.planets[hit["planet"]]
		# La cuenta más vieja ya incluye las bombas siguientes.
		if told.has(p.id) or not p.visited & 1 << _world.sim.me:
			continue
		told.append(p.id)
		var lost: float = float(hit["before"]) - p.population
		if lost < 1.0:
			continue
		var run: float = 1.0 - pow(1.0 - minf(float(hit["age"]) / 0.9, 1.0), 3.0)
		var fade: float = clampf((NUKE_TIME - float(hit["age"])) * 2.0, 0.0, 1.0)
		var at: Vector2 = _world.to_view(p.pos) + Vector2(0.0, WorldView.disc_radius(p) + 34.0)
		var half: float = _write(theme, 1.1, at, "−" + Ui.number(lost * run), Color(Palette.color(&"mineral"), fade))
		_text.draw_texture_rect(Ui.icon(&"colonists"), Rect2(at + Vector2(half + 5.0, -21.0), Vector2(26.0, 26.0)), false, Color(Palette.color(&"mineral"), fade))


## Texto centrado con borde. Devuelve la mitad de su ancho.
func _write(theme: Theme, zoom: float, at: Vector2, text: String, color: Color) -> float:
	var font: Font = theme.get_font(&"font", &"LabelHeading")
	var px: int = theme.get_font_size(&"font_size", &"LabelHeading")
	var from := Vector2(-200.0, 0.0)
	_text.draw_set_transform(at, 0.0, Vector2.ONE * zoom)
	_text.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_CENTER, 400.0, px, 6, Palette.color(&"space", color.a))
	_text.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_CENTER, 400.0, px, color)
	_text.draw_set_transform(Vector2.ZERO)
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x * zoom / 2.0
