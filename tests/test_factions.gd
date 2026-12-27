extends TestCase
## Facciones, razas y rutas comerciales.

const Game: GDScript = preload("res://tests/test_galaxy.gd")


## Partida con otra colonia del jugador en el planeta 40.
func _empire() -> GameSim:
	var sim: GameSim = Game.game(3)
	Galaxy.settle_home(sim.planets[40], 1, 0)
	return sim


func test_six_factions_start_apart() -> void:
	for seed_value: int in range(1, 11):
		var sim: GameSim = Game.game(5, seed_value)
		eq(sim.sides, 6, "seis facciones")
		for i: int in 6:
			eq(sim.side_of(sim.planets[i]), i, "cada base es de su facción")
			for k: int in i:
				ok(Rules.delta(sim.planets[i].pos, sim.planets[k].pos).length() > 6000.0, "bases separadas")


func test_alliance_shares_one_side() -> void:
	var config := MatchConfig.new()
	config.rivals = 3
	config.alliance = true
	var sim := GameSim.new(config)
	eq(sim.sides, 2, "dos bandos")
	eq(sim.ships[3].side, Rules.Side.RED, "los rivales comparten bando")
	eq(sim.count_planets(Rules.Side.RED), 3, "y planetas")


func test_undecided_until_clear_lead() -> void:
	var sim: GameSim = Game.game(3)
	var town: PlanetState = sim.planets[10]
	sim.sway(town, 2, 8000.0)
	eq(sim.side_of(town), 2, "gana la facción 2")
	sim.sway(town, 1, 6000.0)
	eq(sim.side_of(town), Rules.NONE, "otra pretendiente: indeciso")
	ok(sim.trades_with(sim.ships[0], town), "indeciso comercia con todos")


func test_rival_home_can_be_won_by_influence() -> void:
	var sim: GameSim = Game.game(3)
	var home: PlanetState = sim.planets[2]
	for i: int in 30:
		sim.sway(home, 0, 2000.0)
	eq(sim.side_of(home), 0, "la influencia le quita la base")
	for value: float in home.standing:
		ok(absf(value) <= Rules.MAX_AFFINITY, "dentro del máximo")


func test_offended_neutral_refuses_only_the_offender() -> void:
	var sim: GameSim = Game.game(3)
	var town: PlanetState = sim.planets[10]
	sim.sway(town, 0, -8000.0)
	ok(sim.hostile_to(sim.ships[0], town), "hostil a quien lo atacó")
	ok(not sim.hostile_to(sim.ships[1], town), "no a los demás")


func test_factions_fall_one_by_one() -> void:
	var sim: GameSim = Game.game(3)
	var over: Array = []
	sim.game_over.connect(func(winner: int, reason: String) -> void: over.append([winner, reason]))
	sim.planets[1].clear_society()
	sim._check_end()
	ok(sim.fallen[1] and sim.ships[1].eliminated, "sin planetas, cae")
	ok(over.is_empty(), "la partida sigue")
	sim.planets[2].clear_society()
	sim.planets[3].clear_society()
	sim._check_end()
	eq(over, [[0, "sin planetas afines"]], "gana quien queda en pie")


func test_player_fall_ends_match() -> void:
	var sim: GameSim = Game.game(3)
	sim.planets[0].clear_society()
	sim._check_end()
	ok(sim.over, "si cae el jugador, termina")


func test_races_change_the_numbers() -> void:
	eq(Catalog.RACES.size(), 6, "seis razas")
	var sim: GameSim = Game.game()
	var ship: ShipState = sim.ships[0]
	ship.shields_up = false
	ship.race = Catalog.RACES[1]
	sim.damage_ship(ship, 400, Rules.NONE)
	near(ship.energy, 699.0, "Krath recibe 3/4 del daño")
	ship.race = Catalog.RACES[3]
	eq(ship.max_cargo(), 1598, "Dromar carga un 60 % más")
	ship.race = Catalog.RACES[4]
	near(ship.cruise(), 3.6, "Syndar es un 20 % más veloz")
	ship.race = Catalog.RACES[5]
	var town: PlanetState = Game.dock(sim, 10)
	ship.credits = 10000
	sim.invest(ship, 0, 1000)
	near(town.standing[0], 140.0, "Oolu influye un 40 % más")


func test_route_rules() -> void:
	var sim: GameSim = _empire()
	var ship: ShipState = sim.ships[0]
	ship.credits = 200000
	ok(not sim.open_route(ship, 0), "no consigo mismo")
	ok(not sim.open_route(ship, 1), "no con otra facción")
	ok(not sim.open_route(ship, 999), "destino inexistente")
	ok(sim.open_route(ship, 40), "entre planetas propios")
	eq(ship.credits, 190000, "cuesta 10.000")
	ok(not sim.open_route(ship, 40), "sin duplicados")
	ship.credits = 9999
	Galaxy.settle_home(sim.planets[41], 1, 0)
	ok(not sim.open_route(ship, 41), "sin fondos")
	ok(not sim.close_route(sim.ships[1], sim.routes_of(0)[0].id), "un rival no la cierra")
	ok(sim.close_route(ship, sim.routes_of(0)[0].id), "se cierra")
	eq(sim.routes_of(0).size(), 0, "sin rutas")


func test_routes_follow_planets_and_affinity() -> void:
	var sim: GameSim = _empire()
	var ship: ShipState = sim.ships[0]
	var town: PlanetState = sim.planets[41]
	eq(sim.route_limit(0), 3, "una, más dos planetas propios")
	Galaxy.settle_home(town, 9, 0)
	var whole: int = sim.trade_income(ship, sim.planets[0], town, 0.0)
	eq(sim.route_limit(0), 4, "otro planeta, otra ruta")
	town.standing[0] = 999.0
	eq(sim.route_limit(0), 3, "un poco de afinidad no alcanza")
	ok(not sim.open_route(ship, 41), "ni abre rutas")
	town.standing[0] = 1000.0
	eq(sim.side_of(town), Rules.NONE, "afín, sin ser de la facción")
	eq(sim.route_limit(0), 4, "también suma")
	near(sim.trade_income(ship, sim.planets[0], town, 0.0), whole / 2.0, "y paga la mitad", 1.0)
	ship.credits = 100000
	ok(sim.open_route(ship, 41), "se abre")
	town.standing[0] = 0.0
	sim._tick_trader(sim.routes_of(0)[0], 0.05)
	eq(sim.routes_of(0).size(), 0, "y se pierde con la afinidad")
	for i: int in range(20, 40):
		Galaxy.settle_home(sim.planets[i], 1, 0)
	eq(sim.route_limit(0), Rules.MAX_ROUTES, "con tope")


func test_trader_pays_and_develops() -> void:
	var sim: GameSim = _empire()
	var ship: ShipState = sim.ships[0]
	var far: PlanetState = sim.planets[40]
	far.levels.fill(3000.0)
	far.resources = 1000.0
	sim.planets[0].resources = 10000.0
	sim.open_route(ship, 40)
	near(sim.planets[0].resources, 9500.0, "carga 500 t")
	var income: int = sim.trade_income(ship, sim.planets[0], far, 500.0)
	ok(income > 5000, "la carga vale")
	var paid: Array[int] = []
	sim.trade_done.connect(func(_id: int, _planet: int, amount: int) -> void: paid.append(amount))
	while paid.is_empty() and sim.time < 50.0:
		sim.tick(0.05)
	ok(not paid.is_empty() and paid[0] >= income, "cobra al llegar")
	ok(far.levels[Rules.Cat.PORT] >= 3120.0, "y desarrolla el destino")
	ok(far.resources > 1400.0, "que recibe el mineral")


func test_trader_can_be_robbed_and_lost() -> void:
	var sim: GameSim = _empire()
	sim.open_route(sim.ships[0], 40)
	var trader: ShipState = sim.routes_of(0)[0]
	trader.cargo = 100.0
	var before: int = sim.ships[1].credits
	sim.damage_ship(trader, 5000, 1)
	eq(sim.ships[1].credits - before, 14000, "botín: 12.000 + 20 por tonelada")
	eq(sim.routes_of(0).size(), 0, "la ruta se pierde")
	sim.open_route(sim.ships[0], 40)
	sim.planets[40].clear_society()
	sim.tick(0.05)
	eq(sim.routes_of(0).size(), 0, "sin destino propio, se retira")


func test_every_design_has_a_solid_mesh() -> void:
	for design: int in [0, 1, 2, 3, 4, 5, 200, 201, 202, 203, 204, 205, 300, 301, 302, 303, 304, 305, ShipForge.TRADER, ShipForge.BUILDER, ShipForge.DRONE]:
		var node: MeshInstance3D = ShipForge.build(design, Palette.captain(0))
		var box: AABB = node.mesh.get_aabb()
		ok(box.size.x > 15.0 and box.size.x < 110.0 and box.size.z < 90.0, "tamaño del diseño %d: %s" % [design, box.size])
		ok(ShipForge.ENGINES.has(design), "toberas del diseño %d" % design)
		node.free()


func test_stations_grow_every_third_of_development() -> void:
	var p := PlanetState.new()
	p.levels.fill(Rules.SCALE)
	eq(p.station(), 0, "sin habitantes no hay estación")
	p.empire = 1
	for step: Array in [[0.0, 0], [32.9, 0], [33.1, 1], [65.9, 1], [66.1, 2], [98.9, 2], [99.1, 3], [100.0, 3]]:
		p.levels.fill(Rules.SCALE * step[0] / 100.0)
		eq(p.station(), step[1], "nivel con %s %%" % step[0])
	for kind: int in Catalog.WORLDS.size():
		p.kind = kind
		for c: int in p.levels.size():
			p.levels[c] = p.world().cap(c)
		ok(p.station() >= 2, "todo mundo llega al nivel 2: " + p.world().title)
	for race: int in Catalog.RACES.size():
		for tier: int in range(1, Rules.STATION_TIERS + 1):
			var node: MeshInstance3D = StationForge.station(race, tier, Palette.captain(0))
			var size: Vector3 = node.mesh.get_aabb().size
			ok(maxf(size.x, size.z) / 2.0 <= Rules.STATION_SIZE[tier] / 10.0 + 6.0 and size.x > Rules.STATION_SIZE[tier - 1] / 10.0, "tamaño %d nivel %d" % [race, tier])
			node.free()
