class_name Fog
extends RefCounted
## Niebla de batalla: de los planetas ajenos, cada bando solo sabe lo que vio la última vez que pasó una nave suya,
## y de las naves ajenas, solo las que tiene cerca.
## Vive en `GameSim.memory`, un número por bando y planeta (`bando * planetas + planeta`); vacío si la partida va sin niebla.
## Bits: 0 habitado al empezar, 1 arrasado, 2 a 4 bando + 1, y de ahí en más el imperio.

const ORIGIN: int = 1
const RUINED: int = 2


static func start(sim: GameSim) -> void:
	sim.memory.clear()
	if not sim.config.fog:
		return
	for side: int in sim.sides:
		for p: PlanetState in sim.planets:
			sim.memory.append(_now(sim, p) | (ORIGIN if p.empire > 0 else 0))


## Cada segundo: lo propio, lo recién perdido y lo que está a la vista de alguna nave del bando.
static func tick(sim: GameSim) -> void:
	if sim.memory.is_empty():
		return
	var now: PackedInt32Array = []
	for p: PlanetState in sim.planets:
		now.append(_now(sim, p))
		for side: int in sim.sides:
			if sim.side_of(p) == side or _side(sim.memory[_at(sim, side, p)]) == side:
				_note(sim, side, p, now[p.id])
	for ship: ShipState in sim.ships:
		if ship.alive:
			for p: PlanetState in sim.planets:
				if _near(ship, p):
					_note(sim, ship.side, p, now[p.id])


## ¿Está `p` en el radar de este capitán? Sin niebla, la guía los muestra todos; con niebla, los habitados al empezar.
static func known(sim: GameSim, ship: ShipState, p: PlanetState) -> bool:
	if p.visited & 1 << ship.id:
		return true
	return ship.inv[Rules.Item.GUIDE] > 0 and (sim.memory.is_empty() or sim.memory[_at(sim, ship.side, p)] & ORIGIN != 0)


## ¿Ve `side` ahora mismo lo que pasa en `p`?
static func sees(sim: GameSim, side: int, p: PlanetState) -> bool:
	return sim.memory.is_empty() or sim.side_of(p) == side or sim.ships.any(func(ship: ShipState) -> bool: return ship.alive and ship.side == side and _near(ship, p))


## Desde dónde mira `side`: sus naves, sus planetas y su esfera. Vacío sin niebla. Se arma una vez y sirve para varias naves.
static func lookouts(sim: GameSim, side: int) -> PackedVector2Array:
	var out: PackedVector2Array = []
	if sim.memory.is_empty():
		return out
	for ship: ShipState in sim.ships:
		if ship.alive and ship.side == side:
			out.append(ship.pos)
	for p: PlanetState in sim.planets:
		if sim.side_of(p) == side:
			out.append(p.pos)
	for sun: int in sim.suns.size():
		if sim.spheres[sun] == side:
			out.append(sim.suns[sun])
	return out


## ¿Sabe `side` dónde está `ship`? Lo propio, lo aliado y las naves constructoras, siempre; el resto, cerca de un vigía de `lookouts`.
static func spots(sim: GameSim, side: int, ship: ShipState, eyes: PackedVector2Array) -> bool:
	if sim.memory.is_empty() or sim.relation(ship.side, side) == Rules.Pact.ALLY or (ship.mission == Rules.Mission.BUILD and ship.flagship == ship.id):
		return true
	for eye: Vector2 in eyes:
		if _close(eye, ship.pos):
			return true
	return false


## ¿Cambió algo desde la última vez que `side` lo vio?
static func stale(sim: GameSim, side: int, p: PlanetState) -> bool:
	return not sim.memory.is_empty() and sim.memory[_at(sim, side, p)] & ~ORIGIN != _now(sim, p)


## Bando, imperio y ruina de `p` hasta donde sabe `side`.
static func side_of(sim: GameSim, side: int, p: PlanetState) -> int:
	return sim.side_of(p) if sim.memory.is_empty() else _side(sim.memory[_at(sim, side, p)])


static func empire_of(sim: GameSim, side: int, p: PlanetState) -> int:
	return p.empire if sim.memory.is_empty() else sim.memory[_at(sim, side, p)] >> 5


static func ruined(sim: GameSim, side: int, p: PlanetState) -> bool:
	return p.ruin_t > 0.0 if sim.memory.is_empty() else sim.memory[_at(sim, side, p)] & RUINED != 0


static func count_planets(sim: GameSim, side: int, owner: int) -> int:
	return sim.planets.reduce(func(sum: int, p: PlanetState) -> int: return sum + int(side_of(sim, side, p) == owner), 0)


## Planeta que `side` cree de un enemigo: se le puede mandar una flota aunque ya no lo sea. Vuelve al ver que no hay nada.
static func believes_enemy(sim: GameSim, side: int, p: PlanetState) -> bool:
	var owner: int = side_of(sim, side, p)
	return not sim.memory.is_empty() and owner != Rules.NONE and sim.at_war(owner, side)


static func _note(sim: GameSim, side: int, p: PlanetState, now: int) -> void:
	var i: int = _at(sim, side, p)
	sim.memory[i] = sim.memory[i] & ORIGIN | now


static func _now(sim: GameSim, p: PlanetState) -> int:
	return (RUINED if p.ruin_t > 0.0 else 0) | (sim.side_of(p) + 1) << 2 | p.empire << 5


static func _side(note: int) -> int:
	return (note >> 2 & 7) - 1


static func _at(sim: GameSim, side: int, p: PlanetState) -> int:
	return side * sim.planets.size() + p.id


static func _near(ship: ShipState, p: PlanetState) -> bool:
	return _close(ship.pos, p.pos)


static func _close(a: Vector2, b: Vector2) -> bool:
	return Rules.delta(a, b).length_squared() < Rules.FOG_SIGHT * Rules.FOG_SIGHT
