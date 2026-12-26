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
		base.levels[c] = Rules.SCALE / 2.0
		ok(not sim.attack_planet(sim.ships[0], 1), "%s al 50 %% justo no alcanza" % Catalog.CATEGORIES[c])
	base.levels.fill(Rules.SCALE / 2.0 + 1.0)
	base.population = 1999.0
	ok(not sim.attack_planet(sim.ships[0], 1), "con 1.999 habitantes no")
	base.population = 2000.0
	eq(sim.fleet_ready(sim.ships[0]), 3, "defensa sobre 50 %: 3 naves")
	ok(sim.attack_planet(sim.ships[0], 1), "con 2.000 sí")
	eq(sim.ships[0].credits, 1000000 - 3 * Rules.FLEET_SHIP_COST, "cuesta por nave")
	ok(not sim.attack_planet(sim.ships[0], 1), "el hangar queda vacío un rato")


func test_bad_targets_cost_nothing() -> void:
	var sim: GameSim = _sim()
	for target: int in [-1, 64, 0, 40]:
		ok(not sim.order(0, &"attack_planet", [target]), "blanco inválido %d" % target)
	for side: int in [-1, 0, 1, 9]:
		ok(not sim.order(0, &"raid_routes", [side]), "bando sin cargueros %d" % side)
	sim.ships[0].credits = Rules.FLEET_SHIP_COST * 4 - 1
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
	eq(guard.size(), 1, "sale una nave")
	eq(guard[0].race, sim.ships[1].race, "de la raza del planeta")
	_run(sim, 8.0)
	ok(ship.energy < 4500.0, "y le dispara al agresor")
	ship.pos = Rules.wrap_pos(town.pos + Vector2(30000.0, 0.0))
	_run(sim, 25.0)
	eq(_fleet(sim, Rules.Mission.DEFEND).size() + _fleet(sim, Rules.Mission.RETURN).size(), 0, "vuelve a casa si huye")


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
	eq(_fleet(sim, Rules.Mission.ATTACK).size(), Rules.FLEET_LIMIT, "tope por bando")
