extends TestCase
## Asteroides y naves mineras de los planetas.


## Capitán solo, con su base lista y un asteroide y un planeta vacío a mano.
func _setup() -> GameSim:
	var config := MatchConfig.new()
	config.seed_value = 5
	var sim := GameSim.new(config)
	sim.brains.clear()
	return sim


func _run(sim: GameSim, seconds: float) -> void:
	for _i: int in int(seconds * 20.0):
		sim.tick(0.05)


func test_fields_are_deterministic_and_clear_of_planets() -> void:
	for map_size: int in Rules.MAP_SIZES:
		var config := MatchConfig.new()
		config.map_size = map_size
		var a := GameSim.new(config)
		var b := GameSim.new(config)
		eq(a.asteroids.size(), map_size * map_size / 4 * Rules.FIELD_ROCKS, "rocas")
		for i: int in a.asteroids.size():
			eq(a.asteroids[i].pos, b.asteroids[i].pos, "misma semilla, mismas rocas")
			ok(a.asteroids[i].size / NetSync.ORE_STEP <= 255.0, "cabe en un byte")
			ok(a.planet_at(a.asteroids[i].pos) == null, "fuera de los planetas")


func test_captain_mines_an_asteroid() -> void:
	var sim: GameSim = _setup()
	var ship: ShipState = sim.ships[0]
	sim.leave_orbit(ship)
	ok(not sim.order(0, &"mining"), "lejos no se puede")
	var rock: AsteroidState = sim.asteroids[0]
	rock.ore = 600.0
	ship.pos = rock.pos
	ok(sim.order(0, &"mining"), "cerca sí")
	_run(sim, 1.0)
	near(ship.cargo, 250.0, "carga", 15.0)
	near(rock.ore + ship.cargo, 600.0, "lo que sale de la roca entra en la bodega", 0.5)
	ok(not sim.fire(ship, 0, ship.pos + Vector2.RIGHT), "minando no se dispara")
	ship.thrust = Vector2.RIGHT
	_run(sim, 0.1)
	ok(not ship.mining, "moverse lo interrumpe")
	ship.thrust = Vector2.ZERO
	ship.vel = Vector2.ZERO
	ship.pos = rock.pos
	ship.cargo = ship.max_cargo()
	ok(not sim.order(0, &"mining"), "con la bodega llena no")


func test_planet_sends_a_miner_and_stores_the_ore() -> void:
	var sim: GameSim = _setup()
	var home: PlanetState = sim.planets[0]
	home.levels[Rules.Cat.DEFENSE] = 0.0
	var rock: AsteroidState = sim.asteroids[0]
	rock.pos = Rules.wrap_pos(home.pos + Vector2(4000.0, 0.0))
	home.resources = 5000.0
	home.levels[Rules.Cat.PORT] = 100.0
	ok(not MinerAI.launch(sim, home), "sin puerto no sale")
	home.levels[Rules.Cat.PORT] = Rules.MINER_MIN_LEVEL * Rules.LEVEL
	ok(MinerAI.launch(sim, home), "con todo, sale")
	ok(not MinerAI.launch(sim, home), "una por planeta")
	var miner: ShipState = MinerAI.miner_of(sim, home)
	eq(miner.goal, 0, "va a la roca cercana")
	var before: float = home.resources
	while miner.alive and sim.time < 60.0:
		MinerAI.tick(sim, miner, 0.05)
		sim.time += 0.05
	near(home.resources, before + Rules.MINER_HOLD, "descarga completa", 1.0)
	near(rock.ore, rock.size - Rules.MINER_HOLD, "sale de la roca", 1.0)


func test_only_maxed_planets_mine_empty_worlds_in_their_zone() -> void:
	var sim: GameSim = _setup()
	var home: PlanetState = sim.planets[0]
	sim.asteroids.clear()
	home.resources = 5000.0
	var empty: PlanetState = sim.planets[60]
	eq(empty.empire, 0, "deshabitado")
	empty.pos = Rules.wrap_pos(home.pos + Vector2(3000.0, 0.0))
	empty.resources = Rules.TRADE_RESERVE + 600.0
	for p: PlanetState in sim.planets:
		if p != empty and p.empire == 0:
			p.resources = 0.0
	eq(sim.influence_at(empty.pos), 0, "en zona propia")
	home.levels[Rules.Cat.EDUCATION] -= Rules.LEVEL
	ok(not MinerAI.launch(sim, home), "sin estar al máximo no")
	home.levels[Rules.Cat.EDUCATION] = Rules.SCALE
	ok(MinerAI.launch(sim, home), "al máximo sí")
	var miner: ShipState = MinerAI.miner_of(sim, home)
	eq(miner.route_to, 60, "al planeta vacío")
	while miner.alive and sim.time < 60.0:
		MinerAI.tick(sim, miner, 0.05)
		sim.time += 0.05
	near(empty.resources, Rules.TRADE_RESERVE + 100.0, "se lleva una bodega y respeta la reserva", 1.0)
	empty.resources = 20000.0
	empty.pos = Rules.wrap_pos(home.pos + Vector2(14000.0, 0.0))
	ok(sim.influence_at(empty.pos) != 0, "fuera de la zona")
	ok(not MinerAI.launch(sim, home), "fuera de la zona no va")


func test_miners_are_limited_and_return_when_colonized() -> void:
	var sim: GameSim = _setup()
	for i: int in 9:
		var p: PlanetState = sim.planets[i * 4]
		Galaxy.settle_home(p, 1, 0)
		sim.asteroids[i].pos = Rules.wrap_pos(p.pos + Vector2(3500.0, 0.0))
		MinerAI.launch(sim, p)
	var out: Array = sim.ships.filter(func(s: ShipState) -> bool: return s.alive and s.mission == Rules.Mission.MINE and s.side == 0)
	eq(out.size(), Rules.MINER_LIMIT, "límite por bando")
	var miner: ShipState = out[0]
	miner.goal = Rules.NONE
	miner.route_to = 40
	sim.planets[40].empire = 2
	MinerAI.tick(sim, miner, 0.05)
	eq(miner.route_to, Rules.NONE, "si lo colonizan, vuelve")


func test_ore_travels_and_saves() -> void:
	var sim: GameSim = _setup()
	sim.asteroids[3].ore = 80.0
	var copy: GameSim = _setup()
	NetSync.apply_books(copy, NetSync.pack_books(sim, 0))
	near(copy.asteroids[3].ore, 80.0, "por la red", 8.0)
	near(SaveGame.thaw(SaveGame.freeze(sim)).asteroids[3].ore, 80.0, "en el archivo")
	var old: Dictionary = SaveGame.freeze(sim)
	old.erase("asteroids")
	ok(SaveGame.thaw(old) != null, "una partida anterior sigue abriendo")
