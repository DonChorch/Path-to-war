class_name NetSync
extends RefCounted
## Estado de la partida ↔ datos de red. Sin conexión: solo empaqueta y aplica.

const CAPTAIN_BYTES: int = 24
const HELPER_BYTES: int = 12
## Toneladas por unidad del byte con que viaja el mineral de un asteroide.
const ORE_STEP: float = 8.0
## Error a partir del cual se salta a la posición del anfitrión en vez de deslizarse.
const SNAP: float = 1500.0
## Señales que viajan tal cual, con los tipos de sus datos.
const SIGNALS: Dictionary[StringName, Array] = {
	&"exploded": [TYPE_VECTOR2, TYPE_INT, TYPE_INT], &"fired": [TYPE_INT, TYPE_INT], &"ship_hit": [TYPE_INT, TYPE_INT, TYPE_BOOL],
	&"ship_destroyed": [TYPE_INT, TYPE_INT], &"ship_respawned": [TYPE_INT], &"planet_hit": [TYPE_INT, TYPE_INT],
	&"planet_changed": [TYPE_INT], &"trade_done": [TYPE_INT, TYPE_INT, TYPE_INT],
	&"notice": [TYPE_INT, TYPE_STRING_NAME, TYPE_DICTIONARY, TYPE_STRING_NAME], &"game_over": [TYPE_INT, TYPE_STRING_NAME, TYPE_DICTIONARY],
	&"revealed": [TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY],
}


# --- Movimiento: pequeño y muy frecuente ---------------------------------------

static func pack_fleet(sim: GameSim) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	for ship: ShipState in sim.ships:
		if ship.is_drone and not ship.alive:
			continue
		out.put_u8(ship.id)
		out.put_u16(int(ship.pos.x) & 0xffff)
		out.put_u16(int(ship.pos.y) & 0xffff)
		out.put_half(ship.vel.x)
		out.put_half(ship.vel.y)
		out.put_half(wrapf(ship.heading, -PI, PI))
		if ship.is_drone:
			out.put_u8(int(ship.think_t > 0.0) | int(ship.slow_t > 0.0) << 1)
			continue
		out.put_u8(int(ship.alive) | int(ship.shields_up) << 1 | int(ship.stealth) << 2 | int(ship.scream) << 3 | int(ship.mining) << 4 | int(ship.boost) << 5 | int(ship.beam_t > 0.0) << 6 | int(ship.slow_t > 0.0) << 7)
		out.put_8(ship.orbit)
		out.put_8(int(ship.thrust.x * 127.0))
		out.put_8(int(ship.thrust.y * 127.0))
		out.put_u16(int(ship.energy))
		out.put_u16(int(ship.charge))
		out.put_u8(int(ship.boost_t * 20.0))
		out.put_half(ship.shield_pool)
		out.put_u8(ship.inv[Rules.Item.SHIELD])
		out.put_u8(ceili(clampf(ship.plague / Rules.SCALE, 0.0, 1.0) * 255.0))
	return out.data_array


static func apply_fleet(sim: GameSim, data: PackedByteArray) -> void:
	var from := StreamPeerBuffer.new()
	from.data_array = data
	var seen: Dictionary[int, bool] = {}
	while from.get_available_bytes() >= HELPER_BYTES:
		var id: int = from.get_u8()
		if id >= sim.ships.size() or (id < sim.captains and from.get_available_bytes() < CAPTAIN_BYTES - 1):
			break
		var ship: ShipState = sim.ships[id]
		seen[id] = true
		var pos := Vector2(from.get_u16(), from.get_u16())
		var vel := Vector2(from.get_half(), from.get_half())
		var heading: float = from.get_half()
		var mine: bool = id == sim.me
		var gap: Vector2 = Rules.delta(ship.pos, pos)
		var was_alive: bool = ship.alive
		if ship.is_drone:
			ship.slow_t = 1.0 if from.get_u8() & 2 else 0.0
			ship.alive = true
			ship.eliminated = false
		else:
			var flags: int = from.get_u8()
			ship.alive = flags & 1
			ship.shields_up = flags & 2
			ship.set_stealth(flags & 4)
			ship.scream = flags & 8
			ship.mining = flags & 16
			ship.beam_t = 1.0 if flags & 64 else 0.0
			ship.slow_t = 1.0 if flags & 128 else 0.0
			var orbit: int = clampi(from.get_8(), Rules.NONE, sim.planets.size() - 1)
			var thrust := Vector2(from.get_8(), from.get_8()) / 127.0
			ship.energy = from.get_u16()
			ship.charge = from.get_u16()
			ship.boost_t = from.get_u8() / 20.0
			ship.shield_pool = from.get_half()
			ship.inv[Rules.Item.SHIELD] = from.get_u8()
			var plague: float = from.get_u8() / 255.0 * Rules.SCALE
			# Con la nave propia manda el piloto: el dato del anfitrión llega con retraso.
			if not mine:
				# La propia llega exacta con sus libros.
				ship.plague = plague
				ship.thrust = thrust
				ship.boost = flags & 32
			if not mine or ship.thrust == Vector2.ZERO:
				ship.orbit = orbit
		if gap.length() > SNAP or not was_alive:
			ship.pos = pos
			ship.vel = vel
			ship.heading = heading
			continue
		ship.pos = Rules.wrap_pos(ship.pos + gap * (0.12 if mine else 0.3))
		if not mine:
			ship.vel = vel
			ship.heading = lerp_angle(ship.heading, heading, 0.5)
	for i: int in range(sim.captains, sim.ships.size()):
		if not seen.has(i):
			sim.ships[i].alive = false
			sim.ships[i].eliminated = true


# --- Economía: completa y menos frecuente ----------------------------------------

static func pack_planet(p: PlanetState) -> PackedFloat32Array:
	var out: PackedFloat32Array = [p.id, p.empire, p.visited, p.resources, p.population, p.plague, p.shields, p.colonists, p.colonist_side, float(p.distress), p.ruin_t, p.fleet_t]
	out.append_array(p.standing)
	out.append_array(p.levels)
	out.append_array(p.stock)
	return out


static func apply_planet(sim: GameSim, data: PackedFloat32Array) -> void:
	if data.size() != 12 + Rules.CAPTAINS + 6 + Rules.Item.size() or int(data[0]) < 0 or int(data[0]) >= sim.planets.size():
		return
	var p: PlanetState = sim.planets[int(data[0])]
	var changed: bool = p.empire != int(data[1]) or p.visited != int(data[2]) or (p.ruin_t > 0.0) != (data[10] > 0.0)
	p.empire = clampi(int(data[1]), 0, Rules.EMPIRES)
	p.visited = int(data[2])
	p.resources = data[3]
	p.population = data[4]
	p.plague = data[5]
	p.shields = int(data[6])
	p.colonists = data[7]
	p.colonist_side = int(data[8])
	p.distress = data[9] > 0.0
	p.ruin_t = data[10]
	p.fleet_t = data[11]
	p.standing = data.slice(12, 12 + Rules.CAPTAINS)
	p.levels = data.slice(12 + Rules.CAPTAINS, 18 + Rules.CAPTAINS)
	p.stock = data.slice(18 + Rules.CAPTAINS)
	if changed:
		sim.planet_changed.emit(p.id)


## Lo común a todos y lo privado de `captain`.
static func pack_books(sim: GameSim, captain: int) -> Array:
	var fleet: PackedInt32Array = []
	for i: int in sim.captains:
		fleet.append_array([sim.ships[i].hulls, sim.ships[i].inv[Rules.Item.ENERGY_POD], int(sim.ships[i].eliminated), sim.ships[i].inv[Rules.Item.ENGINE], sim.ships[i].worth])
	var ship: ShipState = sim.ships[captain]
	var own: PackedInt32Array = [ship.credits, int(ship.cargo), ship.colonists, int(ship.plague), ship.loan, ship.invested]
	own.append_array(ship.inv)
	var routes: PackedInt32Array = []
	for trader: ShipState in sim.routes_of(captain):
		routes.append_array([trader.id, trader.route_from, trader.route_to, trader.earned])
	var ore: PackedByteArray = []
	for rock: AsteroidState in sim.asteroids:
		ore.append(ceili(rock.ore / ORE_STEP))
	return [sim.time, sim.fallen, sim.empire_standing, fleet, own, routes, ore, sim.pacts, sim.trust, sim.offers, Secrets.pack(sim, ship.side), Dyson.pack(sim), _memory(sim, ship.side)]


static func apply_books(sim: GameSim, data: Array) -> void:
	if data.size() != 13 or typeof(data[12]) != TYPE_PACKED_INT32_ARRAY or data[12].size() != _memory(sim, sim.ships[sim.me].side).size() or typeof(data[10]) != TYPE_PACKED_FLOAT32_ARRAY or typeof(data[11]) != TYPE_PACKED_FLOAT32_ARRAY or typeof(data[7]) != TYPE_PACKED_BYTE_ARRAY or typeof(data[8]) != TYPE_PACKED_FLOAT32_ARRAY or typeof(data[9]) != TYPE_PACKED_BYTE_ARRAY:
		return
	if data[7].size() != sim.pacts.size() or data[8].size() != sim.trust.size() or data[9].size() != sim.offers.size() or typeof(data[6]) != TYPE_PACKED_BYTE_ARRAY or data[6].size() != sim.asteroids.size() or typeof(data[0]) != TYPE_FLOAT or typeof(data[1]) != TYPE_PACKED_BYTE_ARRAY or typeof(data[2]) != TYPE_PACKED_FLOAT32_ARRAY:
		return
	for i: int in range(3, 6):
		if typeof(data[i]) != TYPE_PACKED_INT32_ARRAY:
			return
	var ship: ShipState = sim.ships[sim.me]
	if data[1].size() != sim.fallen.size() or data[2].size() != sim.empire_standing.size() or data[3].size() != sim.captains * 5 or data[4].size() != 6 + ship.inv.size():
		return
	sim.time = data[0]
	sim.fallen = data[1]
	sim.empire_standing = data[2]
	sim.pacts = data[7]
	sim.trust = data[8]
	sim.offers = data[9]
	Secrets.unpack(sim, ship.side, data[10])
	Dyson.unpack(sim, data[11])
	for i: int in data[12].size():
		sim.memory[ship.side * sim.planets.size() + i] = _clean_note(sim, data[12][i])
	for i: int in sim.asteroids.size():
		sim.asteroids[i].ore = data[6][i] * ORE_STEP
	for i: int in sim.captains:
		sim.ships[i].hulls = data[3][i * 5]
		sim.ships[i].inv[Rules.Item.ENERGY_POD] = data[3][i * 5 + 1]
		sim.ships[i].eliminated = data[3][i * 5 + 2] == 1
		sim.ships[i].inv[Rules.Item.ENGINE] = data[3][i * 5 + 3]
		sim.ships[i].worth = data[3][i * 5 + 4]
	var own: PackedInt32Array = data[4]
	ship.credits = own[0]
	ship.cargo = own[1]
	ship.colonists = own[2]
	ship.plague = own[3]
	ship.loan = own[4]
	ship.invested = own[5]
	ship.inv = own.slice(6)
	var routes: PackedInt32Array = data[5]
	for i: int in range(0, routes.size() - 3, 4):
		if routes[i] >= sim.captains and routes[i] < sim.ships.size() and _planet(sim, routes[i + 1]) and _planet(sim, routes[i + 2]):
			sim.ships[routes[i]].route_from = routes[i + 1]
			sim.ships[routes[i]].route_to = routes[i + 2]
			sim.ships[routes[i]].earned = routes[i + 3]


## Lo que un bando recuerda de los planetas; vacío sin niebla.
static func _memory(sim: GameSim, side: int) -> PackedInt32Array:
	return sim.memory.slice(side * sim.planets.size(), (side + 1) * sim.planets.size())


## Un bando o un imperio que no existen se leen como planeta vacío.
static func _clean_note(sim: GameSim, note: int) -> int:
	return note if note >= 0 and note >> 5 <= Rules.EMPIRES and (note >> 2 & 7) <= sim.sides else 0


# --- Sucesos: en orden y sin pérdidas ----------------------------------------------

static func pack_shot(shot: ShotState) -> Array:
	return [&"launched", shot.id, shot.weapon, shot.owner, shot.side, shot.pos, shot.vel, shot.life, shot.armed]


static func pack_helper(ship: ShipState) -> Array:
	return [&"helper", ship.id, ship.side, ship.home, ship.trader_of, ship.route_from, ship.route_to, ship.pos, ship.mission, ship.chief, ship.flagship]


static func apply_event(sim: GameSim, event: Array) -> void:
	if event.is_empty() or typeof(event[0]) != TYPE_STRING_NAME:
		return
	var name: StringName = event[0]
	var args: Array = event.slice(1)
	if name == &"planet" and _typed(args, [TYPE_PACKED_FLOAT32_ARRAY]):
		apply_planet(sim, args[0])
	elif name == &"launched" and _typed(args, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR2, TYPE_VECTOR2, TYPE_FLOAT, TYPE_BOOL]):
		if args[1] < 0 or args[1] >= Catalog.WEAPONS.size() or args[3] < Rules.NONE or args[3] >= sim.sides:
			return
		var shot := ShotState.new()
		shot.id = args[0]
		shot.weapon = args[1]
		shot.owner = args[2]
		shot.side = args[3]
		shot.pos = args[4]
		shot.vel = args[5]
		shot.life = args[6]
		shot.armed = args[7]
		sim.shots.append(shot)
	elif name == &"shot_ended" and _typed(args, [TYPE_INT]):
		for i: int in sim.shots.size():
			if sim.shots[i].id == args[0]:
				sim.shots.remove_at(i)
				break
	elif name == &"helper" and _typed(args, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR2, TYPE_INT, TYPE_INT, TYPE_INT]):
		_add_helper(sim, args)
	elif SIGNALS.has(name) and _typed(args, SIGNALS[name]) and _in_range(sim, name, args):
		if name == &"fired" and args[0] == sim.me:
			sim.ships[sim.me].cooldowns[args[1]] = Catalog.WEAPONS[args[1]].cooldown
		if name == &"game_over":
			sim.over = true
		if name == &"revealed":
			sim.quests = args[0]
			sim.quest_now = args[1]
		sim.callv(&"emit_signal", [name] + args)


static func _add_helper(sim: GameSim, args: Array) -> void:
	var id: int = args[0]
	if id < sim.captains or id >= Rules.MAX_SHIPS or args[1] < 0 or args[1] >= sim.sides or not _planet(sim, args[2]):
		return
	if args[3] >= sim.captains or (args[3] >= 0 and not (_planet(sim, args[4]) and _planet(sim, args[5]))):
		return
	if args[7] < Rules.Mission.NONE or args[7] > Rules.Mission.BUILD or args[8] < Rules.NONE or args[8] >= sim.captains or args[9] < Rules.NONE or args[9] >= Rules.MAX_SHIPS:
		return
	while sim.ships.size() <= id:
		var gap := ShipState.new()
		gap.id = sim.ships.size()
		gap.is_drone = true
		gap.alive = false
		gap.eliminated = true
		sim.ships.append(gap)
	var ship := ShipState.new()
	ship.id = id
	ship.is_drone = true
	ship.side = args[1]
	ship.home = args[2]
	ship.trader_of = args[3]
	ship.route_from = args[4]
	ship.route_to = args[5]
	ship.pos = args[6]
	if ship.trader_of >= 0:
		ship.race = sim.ships[ship.trader_of].race
	ship.mission = args[7]
	ship.chief = args[8]
	ship.flagship = args[9]
	if ship.mission != Rules.Mission.NONE and sim.planets[ship.home].empire > 0:
		ship.race = sim.race_of(sim.planets[ship.home])
	sim.ships[id] = ship


static func _planet(sim: GameSim, id: int) -> bool:
	return id >= 0 and id < sim.planets.size()


## Los índices de un suceso apuntan a algo que existe.
static func _in_range(sim: GameSim, name: StringName, args: Array) -> bool:
	match name:
		&"exploded":
			return args[1] >= 0 and args[1] < Catalog.WEAPONS.size()
		&"fired":
			return args[0] >= -sim.planets.size() and args[0] < sim.ships.size() and args[1] >= 0 and args[1] < Catalog.WEAPONS.size()
		&"ship_hit", &"ship_destroyed", &"ship_respawned":
			return args[0] >= 0 and args[0] < sim.ships.size()
		&"planet_hit", &"planet_changed":
			return _planet(sim, args[0])
		&"trade_done":
			return args[0] >= 0 and args[0] < sim.ships.size() and _planet(sim, args[1])
		&"notice":
			return args[3] in [&"text", &"alert", &"mineral", &"energy"] and Notices.valid(sim, Notices.TEXT, args[1], args[2])
		&"game_over":
			return args[0] >= Rules.NONE and args[0] < sim.sides and Notices.valid(sim, Notices.ENDINGS, args[1], args[2])
		&"revealed":
			return args[0].size() == Rules.CAPTAINS and args[1].size() == Rules.CAPTAINS and Array(args[0]).all(func(q: int) -> bool: return q >= Rules.NONE and q < Secrets.LIST.size())
	return true


static func _typed(args: Array, types: Array) -> bool:
	if args.size() != types.size():
		return false
	for i: int in args.size():
		if typeof(args[i]) != types[i]:
			return false
	return true
