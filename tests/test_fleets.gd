extends TestCase
## Flotas de los planetas: requisitos, defensa, ataque y corte de rutas.

const Game: GDScript = preload("res://tests/test_galaxy.gd")


## Dos capitanes; el 0 está en su base, con dinero.
func _sim() -> GameSim:
	var sim: GameSim = Game.game()
	sim.ships[0].credits = 1000000
	return sim


func _fleet(sim: GameSim, mission: int) -> Array[ShipState]:
	return sim.ships.filter(func(s: ShipState) -> bool: return s.alive and s.mission == mission)


func _run(sim: GameSim, seconds: float) -> void:
	for _i: int in int(seconds * 20.0):
		sim.tick(0.05)


func test_only_developed_and_populated_planets_attack() -> void:
	var sim: GameSim = _sim()
	var base: PlanetState = sim.planets[0]
	for c: int in base.levels.size():
		base.levels.fill(Rules.SCALE)
		base.levels[c] = Rules.LEVEL * 2.0
		ok(not sim.attack_planet(sim.ships[0], 1), "%s por debajo del nivel 3 no alcanza" % Catalog.CATEGORIES[c])
	base.levels.fill(Rules.LEVEL * 3.0)
	base.population = 1999.0
	ok(not sim.attack_planet(sim.ships[0], 1), "con 1.999 habitantes no")
	base.population = 2000.0
	ok(sim.fleet_ready(sim.ships[0]), "lista")
	eq(sim.fleet_cost(base), 44000, "defensa en nivel 3: crucero y 3 escoltas")
	ok(sim.attack_planet(sim.ships[0], 1), "con 2.000 sí")
	eq(sim.ships[0].credits, 1000000 - 44000, "se paga entera")
	ok(not sim.attack_planet(sim.ships[0], 1), "el hangar queda vacío un rato")


func test_bad_targets_cost_nothing() -> void:
	var sim: GameSim = _sim()
	for target: int in [-1, 64, 0, 40]:
		ok(not sim.order(0, &"attack_planet", [target]), "blanco inválido %d" % target)
	for side: int in [-1, 0, 1, 9]:
		ok(not sim.order(0, &"raid_routes", [side]), "bando sin cargueros %d" % side)
	sim.ships[0].credits = sim.fleet_cost(sim.planets[0]) - 1
	ok(not sim.attack_planet(sim.ships[0], 1), "sin fondos")
	eq(sim.ships.size(), 2, "no salió nada")


func test_poor_planet_still_defends() -> void:
	var sim: GameSim = _sim()
	var town: PlanetState = sim.planets[40]
	Galaxy.settle_home(town, 2, 1)
	town.levels.fill(1000.0)
	town.population = 1500.0
	ok(not sim.can_attack(town), "no puede atacar")
	var ship: ShipState = sim.ships[0]
	sim.leave_orbit(ship)
	ship.pos = Rules.wrap_pos(town.pos + Vector2(2500.0, 0.0))
	ship.shields_up = false
	ship.inv[Rules.Item.ENERGY_POD] = 5
	ship.energy = 5000.0
	sim.fire(ship, Rules.Weapon.LASER, town.pos)
	_run(sim, 1.0)
	var guard: Array[ShipState] = _fleet(sim, Rules.Mission.DEFEND)
	eq(guard.size(), 2, "salen un crucero y una escolta")
	eq(guard[0].flagship, guard[0].id, "el crucero se guía solo")
	eq(guard[1].flagship, guard[0].id, "y guía a la escolta")
	eq(guard[0].race, sim.ships[1].race, "de la raza del planeta")
	_run(sim, 8.0)
	ok(ship.energy < 4500.0, "y le dispara al agresor")
	ship.pos = Rules.wrap_pos(town.pos + Vector2(30000.0, 0.0))
	_run(sim, 25.0)
	eq(_fleet(sim, Rules.Mission.DEFEND).size() + _fleet(sim, Rules.Mission.RETURN).size(), 0, "vuelve a casa si huye")


## El capitán 1 vuela cerca del planeta 40 y el 0 le dispara. Devuelve cuántas naves salen a defenderlo.
func _ambush(sim: GameSim, away: float, side: int = 1) -> int:
	var town: PlanetState = sim.planets[40]
	Galaxy.settle_home(town, side + 1, side)
	for i: int in 2:
		sim.leave_orbit(sim.ships[i])
	sim.ships[1].pos = Rules.wrap_pos(town.pos + Vector2(away, 0.0))
	sim.ships[0].pos = Rules.wrap_pos(sim.ships[1].pos + Vector2(3000.0, 0.0))
	sim.damage_ship(sim.ships[1], 100, 0)
	return _fleet(sim, Rules.Mission.DEFEND).size()


func test_planet_defends_ships_in_its_influence() -> void:
	var sim: GameSim = _sim()
	var town: PlanetState = sim.planets[40]
	Galaxy.settle_home(town, 2, 1)
	var zone: float = sim.influence(town)
	ok(zone > town.reach() * 2.0 * 3.0, "varios planetas de ancho")
	eq(_ambush(sim, zone + 50.0), 0, "afuera no llega")
	ok(_ambush(sim, zone - 50.0) >= 2, "adentro sale la flota")
	var out: int = _fleet(sim, Rules.Mission.DEFEND).size()
	eq(_ambush(sim, 1000.0), out, "una sola: el hangar queda vacío")
	var hits: Array[int] = [0]
	sim.ship_hit.connect(func(id: int, _hull: int, _layer: bool) -> void: hits[0] += int(id == 0))
	_run(sim, 14.0)
	ok(hits[0] > 0, "y le pega al agresor")


func test_planet_ignores_fights_that_are_not_its_own() -> void:
	eq(_ambush(_sim(), 1000.0, 0), 0, "no defiende a un enemigo de su bando")
	var sim: GameSim = _sim()
	sim.ships[0].stealth = true
	sim.ships[0].stealth_t = 0.0
	eq(_ambush(sim, 1000.0), 0, "no gasta la flota en quien no ve")
	eq(sim.planets[40].fleet_t, 0.0, "y el hangar sigue listo")
	sim = _sim()
	Diplomacy._agree(sim, 0, 1, Rules.Pact.ALLY)
	eq(_ambush(sim, 1000.0), 0, "ni contra un aliado")


func test_planet_defends_allies_and_answers_neutrals() -> void:
	var sim: GameSim = Game.game(2)
	Diplomacy._agree(sim, 1, 2, Rules.Pact.ALLY)
	Diplomacy._agree(sim, 0, 2, Rules.Pact.NEUTRAL)
	ok(_ambush(sim, 1000.0, 2) >= 2, "el planeta del 2 defiende a su aliado de un neutral")
	var hits: Array[int] = [0]
	sim.ship_hit.connect(func(id: int, _hull: int, _layer: bool) -> void: hits[0] += int(id == 0))
	_run(sim, 14.0)
	ok(hits[0] > 0, "y le pega aunque no estén en guerra")
	eq(sim.relation(0, 2), Rules.Pact.NEUTRAL, "sin romper el trato")


func test_hangar_rests_longer_for_each_lost_ship() -> void:
	var sim: GameSim = _sim()
	var town: PlanetState = sim.planets[40]
	_ambush(sim, 1000.0)
	var fleet: Array[ShipState] = _fleet(sim, Rules.Mission.DEFEND)
	eq(fleet.size(), 5, "crucero y cuatro escoltas")
	ok(sim.fleet_out(town), "está afuera")
	sim.ships[0].pos = Rules.wrap_pos(town.pos + Vector2(11500.0, 0.0))
	_run(sim, 1.5)
	eq(town.fleet_t, Rules.FLEET_REST, "no descansa hasta que vuelven")
	sim._destroy(fleet[4], Rules.NONE)
	eq(town.fleet_t, Rules.FLEET_REST + Rules.ESCORT_REST, "una escolta perdida")
	sim._destroy(fleet[0], Rules.NONE)
	eq(town.fleet_t, Rules.FLEET_REST + Rules.ESCORT_REST + Rules.CRUISER_REST, "el crucero pesa más")
	sim.ships[0].pos = Rules.wrap_pos(town.pos + Vector2(30000.0, 0.0))
	_run(sim, 20.0)
	ok(not sim.fleet_out(town), "volvieron las demás")
	ok(town.fleet_t < Rules.FLEET_REST + Rules.ESCORT_REST + Rules.CRUISER_REST, "y empieza a descansar")
	_run(sim, 70.0)
	eq(town.fleet_t, 0.0, "hasta quedar lista")


func test_defence_level_sets_fleet_strength() -> void:
	for row: Array in [[0, 3500.0, 8, 17500], [1, 3500.0, 8, 17500], [3, 5000.0, 12, 25000], [5, 6500.0, 16, 32500]]:
		var sim: GameSim = _sim()
		var town: PlanetState = sim.planets[0]
		town.levels[Rules.Cat.DEFENSE] = Rules.LEVEL * float(row[0])
		ok(sim._launch_fleet(town, 0, Rules.Mission.DEFEND, 0, Rules.NONE, 1), "sale")
		var cruiser: ShipState = _fleet(sim, Rules.Mission.DEFEND)[0]
		near(cruiser.energy, row[1], "vida con defensa %d" % row[0])
		eq(cruiser.salvo, row[2], "torpedos con defensa %d" % row[0])
		var purse: int = sim.ships[1].credits
		sim._destroy(cruiser, 1)
		eq(sim.ships[1].credits - purse, row[3], "recompensa con defensa %d" % row[0])


func test_attack_hurts_and_wakes_the_defence() -> void:
	var sim: GameSim = _sim()
	var town: PlanetState = sim.planets[40]
	Galaxy.settle_home(town, 2, 1)
	var before: float = town.standing[0]
	ok(sim.attack_planet(sim.ships[0], 40), "sale")
	var hits: Array[int] = [0]
	sim.planet_hit.connect(func(id: int, _who: int) -> void: hits[0] += int(id == 40))
	var defended: bool = false
	for _i: int in 90:
		_run(sim, 1.0)
		defended = defended or not _fleet(sim, Rules.Mission.DEFEND).is_empty()
	ok(hits[0] > 3, "bombardea")
	ok(town.population < 3000.0 or town.empire == 0, "muere gente")
	ok(town.standing[0] < before or town.empire == 0, "el planeta culpa al capitán que la mandó")
	ok(defended, "el planeta se defiende")
	_run(sim, 60.0)
	eq(_fleet(sim, Rules.Mission.ATTACK).size(), 0, "la flota no queda para siempre")


func test_raid_cuts_routes_and_pays() -> void:
	var sim: GameSim = _sim()
	Galaxy.settle_home(sim.planets[41], 2, 1)
	sim.ships[1].credits = 100000
	ok(sim.open_route(sim.ships[1], 41), "ruta rival")
	ok(sim.raid_routes(sim.ships[0], 1), "sale")
	var credits: int = sim.ships[0].credits
	_run(sim, 100.0)
	eq(sim.routes_of(1).size(), 0, "ruta cortada")
	ok(sim.ships[0].credits >= credits + Rules.TRADER_BOUNTY, "y deja botín")


func test_limit_of_ships_abroad() -> void:
	var sim: GameSim = _sim()
	for _i: int in 5:
		sim.planets[0].fleet_t = 0.0
		sim.attack_planet(sim.ships[0], 1)
	eq(_fleet(sim, Rules.Mission.ATTACK).size(), Rules.FLEET_LIMIT * 5, "tope de flotas por bando")


func test_escorts_retreat_without_cruiser() -> void:
	var sim: GameSim = _sim()
	ok(sim.attack_planet(sim.ships[0], 1), "sale")
	_run(sim, 1.0)
	var fleet: Array[ShipState] = _fleet(sim, Rules.Mission.ATTACK)
	eq(fleet.size(), 5, "crucero y cuatro escoltas")
	sim._destroy(fleet[0], 1)
	_run(sim, 0.1)
	eq(_fleet(sim, Rules.Mission.ATTACK).size(), 0, "sin crucero nadie sigue atacando")
	eq(_fleet(sim, Rules.Mission.RETURN).size(), 4, "las escoltas se vuelven")


func test_worlds_limit_growth() -> void:
	var sim: GameSim = _sim()
	eq(sim.planets[0].kind, 0, "la base es templada")
	var seen: Dictionary[int, bool] = {}
	for p: PlanetState in sim.planets:
		seen[p.kind] = true
		for c: int in p.levels.size():
			ok(p.levels[c] <= p.world().cap(c), "%s respeta su tope" % p.title)
	eq(seen.size(), Catalog.WORLDS.size(), "salen todos los tipos")
	for def: WorldDef in Catalog.WORLDS:
		eq(def.limits.size(), Catalog.CATEGORIES.size(), "%s: un tope por mejora" % def.title)
	var base: PlanetState = sim.planets[0]
	base.kind = 1
	base.levels.fill(0.0)
	eq(sim.invest(sim.ships[0], Rules.Cat.MANUFACTURING, 50000), 6000, "un mundo de agua no pasa del nivel 2 en industria")
	eq(sim.invest(sim.ships[0], Rules.Cat.MANUFACTURING, 50000), 0, "ni aunque se insista")
	eq(sim.invest(sim.ships[0], Rules.Cat.FARMING, 50000), 30000, "pero cultiva sin límite")
