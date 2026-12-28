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
	sim.game_over.connect(func(winner: int, reason: StringName, _args: Dictionary) -> void: over.append([winner, reason]))
	sim.planets[1].clear_society()
	sim._check_end()
	ok(sim.fallen[1] and sim.ships[1].eliminated, "sin planetas, cae")
	ok(over.is_empty(), "la partida sigue")
	sim.planets[2].clear_society()
	sim.planets[3].clear_society()
	sim._check_end()
	eq(over, [[0, &"no_planets"]], "gana quien queda en pie")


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


func test_radar_route_joins_planets_and_warns() -> void:
	var sim: GameSim = _empire()
	sim.ships[0].credits = 200000
	sim.open_route(sim.ships[0], 40)
	var trader: ShipState = sim.routes_of(0)[0]
	var map := Minimap.new()
	map.size = Vector2.ONE * Minimap.SIDE
	map.setup(sim)
	for b: int in range(1, sim.planets.size()):
		var parts: Array[PackedVector2Array] = map.lane(0, b)
		var length: float = 0.0
		for part: PackedVector2Array in parts:
			length += part[0].distance_to(part[-1])
		near(length, Rules.delta(sim.planets[0].pos, sim.planets[b].pos).length() / Rules.world * Minimap.SIDE, "la línea mide lo que separa los planetas 0 y %d" % b, 0.6)
	sim.ship_hit.emit(0, 5, false)
	ok(map._raided.is_empty(), "un golpe a la nave no avisa de la ruta")
	sim.ship_hit.emit(trader.id, 5, false)
	ok(map._raided.has(trader.id), "un golpe al carguero sí")
	map._process(5.0)
	ok(map._raided.is_empty(), "y el aviso se apaga")
	map.free()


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


func test_trader_docks_at_station() -> void:
	var sim: GameSim = _empire()
	var from: PlanetState = sim.planets[0]
	var far: PlanetState = sim.planets[40]
	from.levels.fill(0.0)
	far.levels.fill(Rules.SCALE * 0.7)
	eq(far.station(), 2, "el destino tiene estación")
	sim.open_route(sim.ships[0], 40)
	var trader: ShipState = sim.routes_of(0)[0]
	eq(trader.pos, from.pos, "sin estación, sale del planeta")
	while trader.earned == 0 and sim.time < 50.0:
		sim.tick(0.05)
	var gap: Vector2 = Rules.delta(trader.pos, far.station_pos())
	near(gap.length(), Rules.STATION_SIZE[2] + Rules.TRADER_NOSE, "atraca contra la estación", 1.0)
	ok(Rules.delta(trader.pos, far.pos).length() > far.reach(), "sin tapar el planeta")
	while trader.think_t > 0.0:
		sim.tick(0.05)
	var end: Vector2 = Rules.delta(trader.pos, far.station_pos())
	near(end.length(), gap.length(), "sigue enganchado", 1.0)
	near(angle_difference(gap.angle(), end.angle()), -Rules.STATION_SPIN * Rules.TRADER_STOP, "y gira con la estación", 0.03)
	near(angle_difference(trader.heading, end.angle()), 0.0, "de proa a ella", 0.05)
	ok(Rules.delta(trader.pos, far.pos).length() > far.reach(), "sin tapar el planeta tampoco al final")
	for i: int in 25:
		sim.tick(0.05)
	near(angle_difference(trader.heading, trader.vel.angle()), 0.0, "se va de proa", 0.05)
	trader.earned = 0
	while trader.earned == 0 and sim.time < 100.0:
		sim.tick(0.05)
	near(Rules.delta(trader.pos, from.pos).length(), 0.0, "y vuelve al planeta sin estación", 1.0)


func test_traders_take_free_berths() -> void:
	for tier: int in [1, 2, 3]:
		var sim: GameSim = _empire()
		var hub: PlanetState = sim.planets[0]
		hub.levels.fill(Rules.SCALE * [0.0, 0.4, 0.7, 1.0][tier])
		sim.ships[0].credits = 900000
		var ends: Array[int] = [40, 41, 42]
		for id: int in ends:
			Galaxy.settle_home(sim.planets[id], 1, 0)
			ok(sim.open_route(sim.ships[0], id), "abre la ruta %d" % id)
		var traders: Array[ShipState] = sim.routes_of(0)
		for i: int in traders.size():
			# Los tres vienen del mismo planeta, uno detrás de otro.
			traders[i].route_from = 40
			traders[i].route_to = 0
			traders[i].think_t = -1.0
			traders[i].pos = Rules.wrap_pos(hub.pos + Rules.delta(hub.pos, sim.planets[40].pos).normalized() * (2500.0 + 1000.0 * i))
		var met: int = 0
		for step: int in 200:
			for ship: ShipState in traders:
				sim._tick_trader(ship, 0.05)
			for a: ShipState in traders:
				for b: ShipState in traders:
					if a.id < b.id and a.think_t > 0.0 and b.think_t > 0.0 and a.route_from == 0 and b.route_from == 0:
						met += 1
						ok(Rules.delta(a.pos, b.pos).length() > Rules.BERTH_GAP * 0.9, "no se enciman, nivel %d" % tier)
		ok(met > 0, "coinciden atracados")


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
	eq(ShipForge.RACES.size(), Catalog.RACES.size(), "un juego de naves por raza")
	for race: int in Catalog.RACES.size():
		eq(Catalog.RACES[race].resource_path.get_file().get_basename(), ShipForge.RACES[race], "mismo orden que las razas")
		for kind: int in [ShipForge.MOTHER, ShipForge.ESCORT, ShipForge.CRUISER, ShipForge.TRADER, ShipForge.DRONE, ShipForge.MINER, ShipForge.BUILDER, ShipForge.MINE]:
			var design: int = kind + race
			var node: MeshInstance3D = ShipForge.build(design, Palette.captain(0))
			var box: AABB = node.mesh.get_aabb()
			ok(box.size.x > 15.0 and box.size.x < 115.0 and box.size.z < 90.0, "tamaño del diseño %d: %s" % [design, box.size])
			eq(ShipForge.jets(design).is_empty(), kind == ShipForge.MINE, "toberas del diseño %d" % design)
			for map: StringName in [&"skin", &"relief"]:
				ok((node.material_override as ShaderMaterial).get_shader_parameter(map) is Texture2D, "%s del diseño %d" % [map, design])
			node.free()


func test_every_kind_of_ship_flies_its_own_race() -> void:
	var ship := ShipState.new()
	ship.race = Catalog.RACES[4]
	eq(FleetView.design_of(ship), ShipForge.MOTHER + 4, "nodriza")
	ship.is_drone = true
	eq(FleetView.design_of(ship), ShipForge.DRONE + 4, "dron")
	ship.trader_of = 1
	eq(FleetView.design_of(ship), ShipForge.TRADER + 4, "carguero")
	ship.trader_of = Rules.NONE
	ship.mission = Rules.Mission.MINE
	eq(FleetView.design_of(ship), ShipForge.MINER + 4, "minera")
	ship.mission = Rules.Mission.BUILD
	ship.flagship = ship.id
	eq(FleetView.design_of(ship), ShipForge.BUILDER + 4, "constructora")


func test_planet_shield_shows_one_emitter_per_layer() -> void:
	var p := PlanetState.new()
	eq(WorldView.emitters(p), 0, "sin Defensa, ninguno")
	p.levels[Rules.Cat.DEFENSE] = Rules.LEVEL * 3.0
	eq(WorldView.emitters(p), 3, "uno por nivel")
	p.shields = 5
	eq(WorldView.emitters(p), 5, "la Defensa baja, los escudos siguen")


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
			var node: MeshInstance3D = ShipForge.build(ShipForge.STATION + tier * ShipForge.TIER + race, Palette.captain(0))
			var size: Vector3 = node.mesh.get_aabb().size
			ok(maxf(size.x, size.z) / 2.0 <= Rules.STATION_SIZE[tier] / 10.0 + 6.0 and size.x > Rules.STATION_SIZE[tier - 1] / 10.0, "tamaño %d nivel %d" % [race, tier])
			node.free()
