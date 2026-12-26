class_name FleetAI
extends RefCounted
## Vuelo y combate de una nave de flota. Cada nave decide sola; juntas rodean al blanco.


static func tick(sim: GameSim, ship: ShipState, dt: float) -> void:
	var home: PlanetState = sim.planets[ship.home]
	if sim.side_of(home) != ship.side:
		sim.retire(ship)
		return
	ship.regenerate(dt)
	ship.think_t = maxf(ship.think_t - dt, 0.0)
	ship.fuel_t -= dt
	if ship.mission != Rules.Mission.RETURN and (ship.salvo <= 0 or ship.fuel_t <= 0.0 or not _has_target(sim, ship)):
		ship.mission = Rules.Mission.RETURN
	match ship.mission:
		Rules.Mission.RETURN:
			if _fly(ship, home.pos, dt):
				sim.retire(ship)
		Rules.Mission.ATTACK:
			_engage(sim, ship, sim.planets[ship.goal].pos, sim.planets[ship.goal].pos, dt)
		_:
			var prey: ShipState = sim.ships[ship.prey]
			_engage(sim, ship, prey.pos, sim.lead(ship.pos, prey, Rules.Weapon.TORPEDO), dt)


static func _has_target(sim: GameSim, ship: ShipState) -> bool:
	if ship.mission == Rules.Mission.ATTACK:
		var p: PlanetState = sim.planets[ship.goal]
		return p.empire > 0 and sim.side_of(p) != ship.side
	if ship.prey != Rules.NONE and _valid(sim, ship, sim.ships[ship.prey], true):
		return true
	ship.prey = Rules.NONE
	var best: float = INF
	for foe: ShipState in sim.ships:
		var distance: float = Rules.delta(ship.pos, foe.pos).length_squared()
		if distance < best and _valid(sim, ship, foe, false):
			best = distance
			ship.prey = foe.id
	return ship.prey != Rules.NONE


## ¿Sirve `foe` como presa? La defensa sigue a quien la provocó y a las flotas que atacan su planeta.
static func _valid(sim: GameSim, ship: ShipState, foe: ShipState, current: bool) -> bool:
	if not foe.alive or foe.side == ship.side or foe.hidden():
		return false
	if ship.mission == Rules.Mission.RAID:
		return foe.trader_of != Rules.NONE and foe.side == ship.goal
	if not Rules.in_box(sim.planets[ship.home].pos, foe.pos, Rules.FLEET_GUARD):
		return false
	return current or (foe.mission == Rules.Mission.ATTACK and foe.goal == ship.home)


static func _engage(sim: GameSim, ship: ShipState, center: Vector2, aim: Vector2, dt: float) -> void:
	_fly(ship, Rules.wrap_pos(center + Vector2.from_angle(ship.id * 2.4 + sim.time * 0.4) * Rules.FLEET_STANDOFF), dt)
	var way: Vector2 = Rules.delta(ship.pos, center)
	if way.length() > Rules.FLEET_STANDOFF * 1.5:
		return
	ship.heading = way.angle()
	if ship.think_t <= 0.0 and sim.fire(ship, Rules.Weapon.TORPEDO, aim):
		ship.salvo -= 1
		ship.think_t = Rules.FLEET_RELOAD * sim.rng.randf_range(0.8, 1.2)


## Avanza hacia `to`. Devuelve si llegó.
static func _fly(ship: ShipState, to: Vector2, dt: float) -> bool:
	var way: Vector2 = Rules.delta(ship.pos, to)
	var step: float = Rules.FLEET_NOTCH * ship.race.speed * Rules.SPEED_UNIT * dt
	ship.vel = way.limit_length(step) / dt
	ship.pos = Rules.wrap_pos(ship.pos + way.limit_length(step))
	if way.length() > 1.0:
		ship.heading = way.angle()
	return way.length() <= step
