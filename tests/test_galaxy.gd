extends TestCase
## Generación, economía y conquista.


static func game(rivals: int = 1, seed_value: int = 7) -> GameSim:
	var config := MatchConfig.new()
	config.rivals = rivals
	config.seed_value = seed_value
	var sim := GameSim.new(config)
	sim.brains.clear()
	return sim


## Lleva la nave del jugador a la órbita del planeta.
static func dock(sim: GameSim, id: int) -> PlanetState:
	var ship: ShipState = sim.ships[0]
	sim.leave_orbit(ship)
	ship.pos = sim.planets[id].pos
	sim.enter_orbit(ship)
	return sim.planets[id]


func test_same_seed_same_galaxy() -> void:
	var a: GameSim = game(3, 42)
	var b: GameSim = game(3, 42)
	var c: GameSim = game(3, 43)
	var same: bool = true
	var differs: bool = false
	for i: int in 64:
		same = same and a.planets[i].pos == b.planets[i].pos and a.planets[i].title == b.planets[i].title and a.planets[i].levels == b.planets[i].levels
		differs = differs or a.planets[i].pos != c.planets[i].pos
	ok(same, "misma semilla, misma galaxia")
	ok(differs, "otra semilla, otra galaxia")


func test_galaxy_invariants() -> void:
	for seed_value: int in range(1, 21):
		var sim: GameSim = game(3, seed_value)
		eq(sim.planets.size(), 64, "64 planetas")
		var quadrants: PackedInt32Array = [0, 0, 0, 0]
		var sectors: Dictionary[int, bool] = {}
		var empty: int = 0
		for p: PlanetState in sim.planets:
			quadrants[Rules.quadrant(p.pos)] += 1
			sectors[Rules.sector(p.pos)] = true
			empty += int(p.empire == 0)
			ok(p.radius >= 7 and p.radius <= 10, "radio 7-10")
		eq(quadrants, PackedInt32Array([16, 16, 16, 16]), "16 por cuadrante")
		eq(sectors.size(), 64, "un planeta por sector")
		eq(empty, 45, "45 deshabitados")
		for i: int in 4:
			eq(Rules.quadrant(sim.planets[i].pos), i, "base en su cuadrante")
			eq(sim.owner_of(sim.planets[i]), i, "dueño de la base")
			near(sim.planets[i].development(), 30000.0, "base desarrollada")
			near(sim.planets[i].population, 3000.0, "población inicial")
		eq(sim.ships[0].credits, 20000, "créditos iniciales")
		eq(sim.ships[0].hulls, 5, "cascos iniciales")


func test_mine_and_sell() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	var rock: PlanetState = dock(sim, 40)
	rock.resources = 5000.0
	ok(sim.set_mining(ship, true), "mina en deshabitado")
	for i: int in 90:
		sim.tick(1.0 / 60.0)
	near(ship.cargo, 999.0, "bodega llena")
	near(rock.resources, 4001.0, "recursos extraídos", 0.1)
	ok(not ship.mining, "se detiene sola")
	ok(not sim.set_mining(ship, true), "bodega llena: no mina")
	eq(sim.sell_ore(ship), 0, "no se vende a nadie")
	var town: PlanetState = dock(sim, 10)
	ok(not sim.set_mining(ship, true), "no se mina un planeta habitado")
	town.resources = 2767.0
	sim.treasury[town.empire] = 1000000.0
	eq(sim.sell_ore(ship), 29970, "precio (32767-2767)/10 por 100 t")
	near(ship.cargo, 0.0, "bodega vacía")
	eq(ship.credits, 49970, "cobro")


func test_poor_empire_limits_sale() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	var town: PlanetState = dock(sim, 10)
	town.resources = 2767.0
	sim.treasury[town.empire] = 300.0
	ship.cargo = 999.0
	eq(sim.sell_ore(ship), 300, "solo paga lo que tiene")
	near(sim.treasury[town.empire], 0.0, "tesoro no negativo")
	eq(sim.sell_ore(ship), 0, "sin tesoro no compra")
	near(ship.cargo, 989.0, "conserva el resto")


func test_buy_limits() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	var home: PlanetState = sim.planets[0]
	home.stock.fill(1000.0)
	ok(sim.buy(ship, Rules.Item.TORPEDO, 10), "compra torpedos")
	eq(ship.credits, 18900, "10 x 110")
	ok(not sim.buy(ship, Rules.Item.SHIELD), "sin fondos")
	ship.credits = 90000000
	ok(not sim.buy(ship, Rules.Item.TORPEDO, 0), "cantidad 0")
	ok(not sim.buy(ship, Rules.Item.TORPEDO, -5), "cantidad negativa")
	ok(not sim.buy(ship, 99), "ítem inexistente")
	ok(not sim.buy(ship, Rules.Item.TORPEDO, 9000000000000), "cantidad que desborda")
	ok(sim.buy(ship, Rules.Item.SHIELD, 4), "hasta 5 escudos")
	ok(not sim.buy(ship, Rules.Item.SHIELD), "tope a bordo")
	ok(sim.buy(ship, Rules.Item.HULL), "casco de reserva")
	eq(ship.hulls, 6, "suma casco")
	home.stock[Rules.Item.PLASMA] = 0.5
	ok(not sim.buy(ship, Rules.Item.PLASMA), "sin existencias")
	home.standing[0] = -20000.0
	sim.empire_standing[home.empire * Rules.CAPTAINS] = 0.0
	ok(not sim.buy(ship, Rules.Item.TORPEDO), "hostil no comercia")
	sim.leave_orbit(ship)
	ok(not sim.buy(ship, Rules.Item.TORPEDO), "fuera de órbita")


func test_upgrade_limits() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	var town: PlanetState = dock(sim, 10)
	ship.credits = 100000
	town.kind = 0
	town.levels[Rules.Cat.PORT] = Rules.LEVEL * 4.9
	eq(sim.invest(ship, Rules.Cat.PORT, 50000), 1000, "tope 30000 por categoría")
	eq(sim.invest(ship, Rules.Cat.PORT, 1), 0, "ya completa")
	eq(sim.invest(ship, 6, 100), 0, "categoría inexistente")
	eq(sim.invest(ship, 0, -100), 0, "negativo")
	eq(ship.credits, 99000, "gasto exacto")
	near(town.standing[0], 100.0, "afinidad += importe/10")
	near(sim.empire_standing[town.empire * Rules.CAPTAINS], 25.0, "y 1/4 al imperio")
	ship.loan = 100000
	eq(sim.invest(ship, 0, 100), 0, "con deuda no se invierte")


func test_investment_converts_planet() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	var town: PlanetState = dock(sim, 10)
	town.kind = 0
	ship.credits = 200000
	eq(sim.side_of(town), Rules.NONE, "empieza indeciso")
	for c: int in 6:
		sim.invest(ship, c, 30000)
	eq(sim.side_of(town), Rules.Side.GREEN, "la inversión lo gana")
	ok(town.development() >= 29999.0, "desarrollo completo")


func test_colonize_rules() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	var rock: PlanetState = dock(sim, 40)
	ship.colonists = 500
	ok(not sim.colonize(ship, 199), "mínimo 200")
	ok(not sim.colonize(ship, 501), "más de los que hay")
	ok(sim.colonize(ship, 300), "coloniza")
	eq(ship.colonists, 200, "descuenta")
	eq(sim.owner_of(rock), 0, "es del jugador")
	eq(sim.side_of(rock), Rules.Side.GREEN, "y de su bando")
	dock(sim, 10)
	ok(not sim.colonize(ship, 200), "imperio ajeno los rechaza")


func test_bombard_then_capture() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	var target: PlanetState = sim.planets[1]
	sim.leave_orbit(sim.ships[1])
	sim.ships[1].pos = sim.planets[2].pos
	sim.leave_orbit(ship)
	ship.pos = Rules.wrap_pos(target.pos + Vector2(3000.0, 0.0))
	ship.inv[Rules.Item.NEUTRON] = 1
	ok(sim.fire(ship, Rules.Weapon.NEUTRON, target.pos), "lanza neutrones")
	for i: int in 60:
		sim.tick(1.0 / 60.0)
	eq(target.empire, 0, "población 0: deshabitado")
	near(target.development(), 0.0, "sin desarrollo")
	ok(target.ruin_t > 0.0, "arrasado por la bomba")
	target.ruin_t = 0.0
	near(target.resources, 32767.0, "los recursos absorben el desarrollo")
	ship.colonists = 400
	ship.thrust = Vector2.ZERO
	ship.pos = target.pos
	ok(sim.enter_orbit(ship), "entra en órbita")
	ok(sim.colonize(ship, 400), "captura colonizando")
	eq(sim.owner_of(target), 0, "cambia de dueño")


func test_crowded_planets_lose_more_people() -> void:
	near(Rules.survivors(3000.0, 1000.0), 2900.0, "hasta 3.000, un misil mata 100", 0.01)
	ok(Rules.survivors(100.0, 1000.0) < 1.0, "y vacía a los últimos 100")
	near(Rules.survivors(20000.0, 1000.0), 19344.0, "con 20.000 mata 656", 1.0)
	var many: float = 20000.0
	for _i: int in 80:
		many = Rules.survivors(many, 1000.0)
	near(many, Rules.survivors(20000.0, 80000.0), "muchos golpes chicos valen lo mismo que uno grande", 0.5)
	near(Rules.survivors(5000.0, 0.0), 5000.0, "sin daño no muere nadie", 0.01)
	var bomb: float = Catalog.WEAPONS[Rules.Weapon.NEUTRON].power
	ok(Rules.survivors(3300.0, bomb) > 1.0, "una bomba de neutrones no arrasa más de lo que arrasaba")
	ok(Rules.survivors(3200.0, bomb) < 1.0, "y sigue vaciando a 3.200")


func test_planet_shields_reduce_bombing() -> void:
	var sim: GameSim = game()
	var home: PlanetState = sim.planets[1]
	home.shields = 3
	sim._launch(0, Rules.Side.GREEN, Rules.Weapon.PLASMA, 4000, home.pos, home.pos)
	sim.tick(0.001)
	near(home.population, 2950.0, "4000 >> 3 = 500; población -50")
	near(home.levels[0], 29500.0, "cada categoría -500")
	near(home.shield_heat, 4000.0, "la capa acumula el daño íntegro")


func test_planet_turn_numbers() -> void:
	var sim: GameSim = game()
	var home: PlanetState = sim.planets[0]
	sim._planet_turn(home)
	near(home.population, 3035.156, "crece 1/128, y la mitad más con Agricultura en 5", 0.01)
	near(home.colonists + sim.ships[0].colonists, 48.828, "25000/512 colonos, y suben a la nave que orbita")
	near(home.stock[Rules.Item.TORPEDO], 240.74, "reposición", 0.1)
	home.plague = 6400.0
	var before: float = home.population
	sim._planet_turn(home)
	near(home.plague, 6500.0, "la plaga crece 1/64")
	near(home.population, (before + before / 128.0 * 1.5) * (1.0 - 100.0 / 3000.0), "y mata plaga/64 cada 3.000 habitantes", 0.1)


func test_plague_kills_by_share_of_people() -> void:
	var left: Array[float] = []
	for people: float in [1000.0, 20000.0]:
		var sim: GameSim = game()
		var town: PlanetState = sim.planets[40]
		Galaxy.settle_home(town, 2, 1)
		town.population = people
		town.plague = Rules.SCALE
		for _i: int in 6:
			sim._planet_turn(town)
		left.append(town.population / people)
	near(left[0], left[1], "muere la misma parte en un planeta chico y en uno lleno", 0.01)
	ok(left[0] > 0.3 and left[0] < 0.5, "en un minuto de plaga máxima queda algo más de un tercio")


func test_powers_are_few_and_grow_fast() -> void:
	var sim: GameSim = game()
	var powers: Array = sim.planets.filter(func(p: PlanetState) -> bool: return p.empire > sim.captains)
	eq(powers.size(), (64 - sim.captains) / 4, "una civilización cada cuatro planetas libres")
	for p: PlanetState in powers:
		ok(p.max_population() >= 4000.0, "tienen lugar para crecer")
	var town: PlanetState = powers[0]
	town.population = 1280.0
	sim._planet_turn(town)
	near(town.population, 1280.0 + 30.0 * sim.race_of(town).growth * town.fertility(), "neutral: el triple", 0.01)
	town.standing[0] = Rules.ALIGNED
	town.population = 1280.0
	sim._planet_turn(town)
	near(town.population, 1280.0 + 10.0 * sim.race_of(town).growth * town.fertility(), "con bando, lo normal", 0.01)


func test_loans_need_collateral() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	ok(not sim.borrow(ship), "sin inversión no hay préstamo")
	ship.invested = 150000
	var bank: PlanetState = sim.planets[ship.orbit]
	var owner: int = bank.empire
	bank.empire = 0
	ok(not sim.borrow(ship), "un planeta sin habitantes no presta")
	bank.empire = owner
	ok(sim.borrow(ship), "un tramo")
	ok(not sim.borrow(ship), "no cubre el segundo")
	eq(ship.credits, 120000, "abona")
	ok(sim.repay(ship), "devuelve")
	eq(ship.loan, 0, "saldado")
	ok(not sim.repay(ship), "nada que devolver")


func test_refuel_only_with_friends() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	ship.energy = 50.0
	dock(sim, 10)
	near(ship.energy, 50.0, "neutral no reabastece")
	dock(sim, 0)
	near(ship.energy, 999.0, "la base sí")


func test_map_sizes() -> void:
	for map_size: int in Rules.MAP_SIZES:
		var closest: float = INF
		for seed_value: int in range(1, 21):
			var config := MatchConfig.new()
			config.rivals = 5
			config.seed_value = seed_value
			config.map_size = map_size
			var sim := GameSim.new(MatchConfig.unpack(config.pack()))
			eq(sim.planets.size(), map_size * map_size, "un planeta por sector")
			var sectors: Dictionary[int, bool] = {}
			for p: PlanetState in sim.planets:
				sectors[Rules.sector(p.pos)] = true
				ok(p.pos.x < Rules.world and p.pos.y < Rules.world, "dentro del mapa")
			eq(sectors.size(), map_size * map_size, "sin sectores repetidos")
			for i: int in 6:
				for k: int in i:
					closest = minf(closest, Rules.delta(sim.planets[i].pos, sim.planets[k].pos).length())
		print("SIM mapa %d: bases a %d como mínimo" % [map_size, closest])
	var old: Array = MatchConfig.new().pack()
	old.pop_back()
	eq(MatchConfig.unpack(old).fog, false, "partida guardada antes: sin niebla")
	old.pop_back()
	eq(MatchConfig.unpack(old).goals.count(0), 9, "partida guardada antes: metas recomendadas")
	old.pop_back()
	eq(MatchConfig.unpack(old).map_size, 8, "partida guardada antes: mapa grande")
	eq(MatchConfig.unpack(old + [5]), null, "tamaño inválido")
	game()
	eq(Rules.world, 65536.0, "la partida siguiente vuelve al suyo")


func test_tribute_matches_what_is_paid() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	var due: float = 0.0
	for p: PlanetState in sim.planets:
		due += sim.tribute(p) if sim.side_of(p) == ship.side else 0.0
	var before: int = ship.credits
	sim._collect_taxes()
	ok(due > 1.0, "hay tributo")
	near(ship.credits - before, due, "lo que se muestra es lo que se cobra", 1.0)


func test_levels_are_whole_for_every_world() -> void:
	var p := PlanetState.new()
	for kind: int in Catalog.WORLDS.size():
		p.kind = kind
		for c: int in p.levels.size():
			near(p.top_level(c) * Rules.LEVEL, p.world().cap(c), "%s: tope entero" % Catalog.WORLDS[kind].title)
			p.levels[c] = p.world().cap(c)
			eq(p.level(c), p.top_level(c), "lleno es el último nivel")
	p.levels[0] = Rules.LEVEL - 1.0
	eq(p.level(0), 1, "un nivel apenas dañado se conserva")
	eq(p.next_level(0), 1, "y se repara antes de seguir")
	ok(p.price(0) > 0 and p.price(0) < 10, "por muy poco")
	p.levels[0] = Rules.LEVEL * 0.7
	eq(p.level(0), 0, "muy dañado se pierde")


func test_each_level_costs_more_and_is_bought_whole() -> void:
	var sim: GameSim = game()
	var ship: ShipState = sim.ships[0]
	var town: PlanetState = dock(sim, 10)
	town.kind = 0
	town.levels.fill(0.0)
	ship.credits = 30000
	var paid: Array = []
	for level: int in range(1, 6):
		var before: int = ship.credits
		ok(sim.order(0, &"invest", [Rules.Cat.FARMING]), "sube al %d" % level)
		eq(town.level(Rules.Cat.FARMING), level, "un nivel por compra")
		paid.append(before - ship.credits)
	eq(paid, Array(Rules.LEVEL_COST), "cada uno cuesta más; 30.000 en total")
	ship.credits = 1999
	ok(not sim.order(0, &"invest", [Rules.Cat.FARMING]), "completa: no se compra")
	ok(not sim.order(0, &"invest", [Rules.Cat.PORT]), "sin fondos para el nivel, nada")
	eq(ship.credits, 1999, "y no cobra")
	eq(sim.invest(ship, Rules.Cat.PORT, 1000), 1000, "la IA puede pagar una parte")
	near(town.levels[Rules.Cat.PORT], Rules.LEVEL / 2.0, "medio nivel")
	eq(town.price(Rules.Cat.PORT), 1000, "falta la otra mitad")


func test_education_raises_tribute() -> void:
	var sim: GameSim = game()
	var p: PlanetState = sim.planets[0]
	p.levels[Rules.Cat.EDUCATION] = 0.0
	near(sim.tribute(p), p.population + p.development() / 4.0, "sin educación, el tributo de siempre", 1.0)
	p.levels[Rules.Cat.EDUCATION] = Rules.SCALE
	near(sim.tribute(p), (p.population + p.development() / 4.0) * 2.0, "al máximo, el doble", 1.0)
