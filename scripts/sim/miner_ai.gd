class_name MinerAI
extends RefCounted
## Naves mineras: salen de un planeta equipado, cargan mineral y vuelven a dejarlo en su depósito.
## `goal` es el asteroide y `route_to` el planeta deshabitado; sin ninguno, la nave regresa.


## Con minería, fábricas y puerto suficientes, el planeta construye su nave.
static func equipped(p: PlanetState) -> bool:
	for c: int in [Rules.Cat.MINING, Rules.Cat.MANUFACTURING, Rules.Cat.PORT]:
		if p.levels[c] < Rules.MINER_MIN_LEVEL:
			return false
	return true


## ¿Llegó cada mejora hasta donde su mundo lo permite?
static func maxed(p: PlanetState) -> bool:
	for c: int in p.levels.size():
		if p.levels[c] < p.world().cap(c) - 1.0:
			return false
	return true


## Nave minera que tiene fuera el planeta, o `null`.
static func miner_of(sim: GameSim, p: PlanetState) -> ShipState:
	for ship: ShipState in sim.ships:
		if ship.alive and ship.mission == Rules.Mission.MINE and ship.home == p.id:
			return ship
	return null


static func launch(sim: GameSim, p: PlanetState) -> bool:
	var side: int = sim.side_of(p)
	if side == Rules.NONE or not equipped(p) or p.resources > Rules.MAX_RESOURCES - Rules.MINER_HOLD:
		return false
	var taken: Dictionary[int, bool] = {}
	var out: int = 0
	for ship: ShipState in sim.ships:
		if ship.alive and ship.mission == Rules.Mission.MINE and ship.side == side:
			if ship.home == p.id:
				return false
			out += 1
			taken[ship.goal] = true
	if out >= Rules.MINER_LIMIT:
		return false
	var rock: int = Rules.NONE
	var empty: int = Rules.NONE
	var best: float = Rules.MINER_RANGE
	for i: int in sim.asteroids.size():
		var distance: float = Rules.delta(p.pos, sim.asteroids[i].pos).length()
		if distance < best and sim.asteroids[i].ore >= Rules.MINER_HOLD / 2.0 and not taken.has(i):
			best = distance
			rock = i
	if maxed(p):
		for other: PlanetState in sim.planets:
			var distance: float = Rules.delta(p.pos, other.pos).length()
			if distance < best and other.empire == 0 and other.resources >= Rules.TRADE_RESERVE + Rules.MINER_HOLD and sim.influence_at(other.pos) == side:
				best = distance
				empty = other.id
				rock = Rules.NONE
	if rock == Rules.NONE and empty == Rules.NONE:
		return false
	var miner: ShipState = sim._new_helper(p, side)
	if miner == null:
		return false
	miner.race = sim.race_of(p)
	miner.energy = Rules.MINER_ENERGY
	miner.mission = Rules.Mission.MINE
	miner.goal = rock
	miner.route_to = empty
	sim.helper_added.emit(miner.id)
	return true


static func tick(sim: GameSim, ship: ShipState, dt: float) -> void:
	var home: PlanetState = sim.planets[ship.home]
	if sim.side_of(home) != ship.side:
		sim.retire(ship)
		return
	var rock: AsteroidState = sim.asteroids[ship.goal] if ship.goal != Rules.NONE else null
	var world: PlanetState = sim.planets[ship.route_to] if ship.route_to != Rules.NONE else null
	var left: float = 0.0
	if rock != null:
		left = rock.ore
	elif world != null and world.empire == 0:
		# Deja una reserva: si no, nadie podría vivir después ahí.
		left = world.resources - Rules.TRADE_RESERVE
	if left < 1.0 or ship.cargo >= Rules.MINER_HOLD:
		ship.goal = Rules.NONE
		ship.route_to = Rules.NONE
		if FleetAI.fly(ship, home.pos, dt):
			home.resources = minf(home.resources + ship.cargo, Rules.MAX_RESOURCES)
			Secrets.add(sim, ship.side, Rules.Quest.ORE_BARON, ship.cargo)
			sim.retire(ship)
		return
	var center: Vector2 = rock.pos if rock != null else world.pos
	var stand: float = Rules.ASTEROID_REACH / 2.0 if rock != null else world.reach() * 0.95
	if not FleetAI.fly(ship, Rules.wrap_pos(center + Rules.delta(center, ship.pos).normalized() * stand), dt):
		return
	var tons: float = minf(minf(Rules.MINER_RATE * dt, left), Rules.MINER_HOLD - ship.cargo)
	ship.cargo += tons
	if rock != null:
		rock.ore -= tons
	else:
		world.resources -= tons
