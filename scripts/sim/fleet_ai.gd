class_name FleetAI
extends RefCounted
## Vuelo y combate de una flota: el crucero guía, las escoltas viajan en cuña y juntos rodean al blanco.
## Si cae el crucero, las escoltas se retiran.


static func tick(sim: GameSim, ship: ShipState, dt: float) -> void:
	if ship.mission == Rules.Mission.BUILD:
		_build(sim, ship, dt)
		return
	var home: PlanetState = sim.planets[ship.home]
	if sim.side_of(home) != ship.side:
		sim.retire(ship)
		return
	ship.regenerate(dt)
	ship.think_t = maxf(ship.think_t - dt, 0.0)
	ship.fuel_t -= dt
	if ship.mission != Rules.Mission.RETURN and (ship.salvo <= 0 or ship.fuel_t <= 0.0 or not _guided(sim, ship) or not _has_target(sim, ship)):
		ship.mission = Rules.Mission.RETURN
	match ship.mission:
		Rules.Mission.RETURN:
			if fly(ship, home.pos, dt):
				sim.retire(ship)
		Rules.Mission.ATTACK:
			_engage(sim, ship, sim.planets[ship.goal].pos, sim.planets[ship.goal].pos, dt)
		_:
			var prey: ShipState = sim.ships[ship.prey]
			_engage(sim, ship, prey.pos, sim.lead(ship.pos, prey, Rules.Weapon.TORPEDO), dt)


## La constructora va a su sol, aunque pierda el planeta de donde salió. Las escoltas la rodean y disparan a quien se acerque.
static func _build(sim: GameSim, ship: ShipState, dt: float) -> void:
	ship.regenerate(dt)
	ship.think_t = maxf(ship.think_t - dt, 0.0)
	if ship.flagship == ship.id:
		if fly(ship, sim.suns[ship.goal], dt):
			Dyson.arrive(sim, ship)
		return
	if not _guided(sim, ship):
		ship.mission = Rules.Mission.RETURN
		return
	var guide: ShipState = sim.ships[ship.flagship]
	fly(ship, Rules.wrap_pos(guide.pos + Vector2.from_angle(guide.heading + PI / 4.0 + ship.wing * TAU / Rules.FLEET_ESCORTS) * Rules.BUILDER_RING), dt)
	if ship.think_t > 0.0 or ship.salvo <= 0:
		return
	var prey: ShipState = null
	var best: float = Rules.FLEET_STANDOFF * 2.0
	for foe: ShipState in sim.ships:
		var distance: float = Rules.delta(ship.pos, foe.pos).length()
		if distance < best and foe.alive and not foe.hidden() and sim.at_war(foe.side, ship.side):
			best = distance
			prey = foe
	if prey != null and sim.fire(ship, Rules.Weapon.TORPEDO, sim.lead(ship.pos, prey, Rules.Weapon.TORPEDO)):
		ship.salvo -= 1
		ship.think_t = Rules.FLEET_RELOAD


static func _guided(sim: GameSim, ship: ShipState) -> bool:
	var guide: ShipState = sim.ships[ship.flagship]
	return guide.alive and guide.flagship == guide.id and guide.side == ship.side


static func _has_target(sim: GameSim, ship: ShipState) -> bool:
	if ship.mission == Rules.Mission.ATTACK:
		var p: PlanetState = sim.planets[ship.goal]
		return (p.empire > 0 and not sim.spared(p, ship.side)) or Fog.believes_enemy(sim, ship.side, p)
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


## ¿Sirve `foe` como presa? La defensa sigue a quien la provocó, aunque sea neutral, y a las flotas que atacan su planeta o los cargueros de su bando.
static func _valid(sim: GameSim, ship: ShipState, foe: ShipState, current: bool) -> bool:
	if not foe.alive or foe.hidden() or sim.relation(foe.side, ship.side) == Rules.Pact.ALLY:
		return false
	if not sim.at_war(foe.side, ship.side) and not (current and ship.mission == Rules.Mission.DEFEND):
		return false
	if ship.mission == Rules.Mission.RAID:
		return foe.trader_of != Rules.NONE and foe.side == ship.goal
	if not Rules.in_box(sim.planets[ship.home].pos, foe.pos, Rules.FLEET_GUARD):
		return false
	return current or (foe.mission == Rules.Mission.ATTACK and foe.goal == ship.home) or (foe.mission == Rules.Mission.RAID and foe.goal == ship.side)


static func _engage(sim: GameSim, ship: ShipState, center: Vector2, aim: Vector2, dt: float) -> void:
	var guide: ShipState = sim.ships[ship.flagship]
	if ship.wing > 0 and Rules.delta(guide.pos, center).length() > Rules.FLEET_STANDOFF * 2.0:
		var flank: float = 750.0 if ship.wing % 2 == 0 else -750.0
		var slot := Vector2(400.0 - 850.0 * ((ship.wing - 1) / 2), flank)
		fly(ship, Rules.wrap_pos(guide.pos + slot.rotated(guide.heading)), dt)
		return
	fly(ship, Rules.wrap_pos(center + Vector2.from_angle(ship.wing * TAU / (Rules.FLEET_ESCORTS + 1) + sim.time * 0.4) * Rules.FLEET_STANDOFF), dt)
	var way: Vector2 = Rules.delta(ship.pos, center)
	if way.length() > Rules.FLEET_STANDOFF * 1.5:
		return
	ship.heading = way.angle()
	if ship.think_t <= 0.0 and sim.fire(ship, Rules.Weapon.TORPEDO, aim):
		ship.salvo -= 1
		ship.think_t = (Rules.CRUISER_RELOAD if ship.wing == 0 else Rules.FLEET_RELOAD) * sim.rng.randf_range(0.8, 1.2)


## Avanza hacia `to`. Devuelve si llegó.
static func fly(ship: ShipState, to: Vector2, dt: float) -> bool:
	var way: Vector2 = Rules.delta(ship.pos, to)
	var step: float = Rules.FLEET_NOTCH * ship.race.speed * ship.pace() * Rules.SPEED_UNIT * dt * (Rules.ESCORT_PACE if ship.wing > 0 else 1.0)
	if ship.mission == Rules.Mission.BUILD:
		step *= Rules.BUILDER_PACE
	ship.vel = way.limit_length(step) / dt
	ship.pos = Rules.wrap_pos(ship.pos + way.limit_length(step))
	if way.length() > 1.0:
		ship.heading = way.angle()
	return way.length() <= step
