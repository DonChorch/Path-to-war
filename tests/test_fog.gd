extends TestCase
## Niebla de batalla: cada bando recuerda los planetas como los vio por última vez.


## Capitanes sin IA que valga: se mueven a mano.
func _sim(fog: bool = true, rivals: int = 2) -> GameSim:
	var config := MatchConfig.new()
	config.rivals = rivals
	config.fog = fog
	var sim := GameSim.new(config)
	sim.brains.clear()
	return sim


func _raze(sim: GameSim, p: PlanetState) -> void:
	p.clear_society()
	p.ruin_t = 500.0


func test_a_third_player_learns_only_by_passing_again() -> void:
	var sim: GameSim = _sim()
	var foe: PlanetState = sim.planets[1]
	sim.ships[0].pos = foe.pos
	sim.ships[0].orbit = Rules.NONE
	_raze(sim, foe)
	sim.tick(1.1)
	ok(Fog.ruined(sim, 0, foe), "quien lo arrasó lo sabe")
	ok(Fog.ruined(sim, 1, foe), "y quien lo perdió también")
	ok(not Fog.ruined(sim, 2, foe), "el tercero no")
	eq(Fog.side_of(sim, 2, foe), 1, "lo sigue viendo del dueño anterior")
	eq(Fog.count_planets(sim, 2, 1), 1, "y lo sigue contando")
	eq(Fog.count_planets(sim, 0, 1), 0, "el primero ya no")
	ok(Fog.stale(sim, 2, foe) and not Fog.sees(sim, 2, foe), "dato viejo")
	sim.ships[2].orbit = Rules.NONE
	sim.ships[2].pos = Rules.wrap_pos(foe.pos + Vector2(Rules.FOG_SIGHT * 0.9, 0.0))
	sim.tick(1.1)
	ok(Fog.ruined(sim, 2, foe), "al pasar de nuevo se entera")


func test_guide_marks_who_lived_there_at_the_start() -> void:
	var sim: GameSim = _sim()
	var ship: ShipState = sim.ships[0]
	var empty: PlanetState = sim.planets.filter(func(p: PlanetState) -> bool: return p.empire == 0)[0]
	var neutral: PlanetState = sim.planets.filter(func(p: PlanetState) -> bool: return p.empire > sim.captains)[0]
	ok(not Fog.known(sim, ship, neutral), "sin guía, nada")
	ship.inv[Rules.Item.GUIDE] = 1
	ok(Fog.known(sim, ship, neutral) and Fog.known(sim, ship, sim.planets[1]), "neutrales y rivales")
	ok(not Fog.known(sim, ship, empty), "los vacíos no")
	Galaxy.settle_home(empty, 2, 1)
	sim.tick(1.1)
	ok(not Fog.known(sim, ship, empty), "ni lo que se funda después")


func test_without_fog_nothing_changes() -> void:
	var sim: GameSim = _sim(false)
	eq(sim.memory.size(), 0, "sin memoria")
	sim.ships[0].inv[Rules.Item.GUIDE] = 1
	ok(sim.planets.all(func(p: PlanetState) -> bool: return Fog.known(sim, sim.ships[0], p)), "la guía muestra todo")
	_raze(sim, sim.planets[1])
	ok(Fog.ruined(sim, 2, sim.planets[1]) and Fog.sees(sim, 2, sim.planets[1]), "y todos se enteran")


func test_fleet_flies_to_an_old_target_and_returns() -> void:
	var sim: GameSim = _sim()
	var ship: ShipState = sim.ships[0]
	ship.credits = 1000000
	sim.planets[0].levels.fill(Rules.SCALE)
	sim.planets[0].population = 9000.0
	_raze(sim, sim.planets[1])
	sim.tick(1.1)
	ok(sim.attack_planet(ship, 1), "sale: cree que sigue ahí")
	sim.tick(0.1)
	ok(sim.ships.any(func(s: ShipState) -> bool: return s.alive and s.mission == Rules.Mission.ATTACK), "y no se vuelve apenas sale")
	for i: int in 1800:
		sim.tick(0.1)
		if Fog.ruined(sim, 0, sim.planets[1]):
			break
	ok(Fog.ruined(sim, 0, sim.planets[1]), "la flota avisa lo que ve")
	sim.tick(0.1)
	ok(not sim.ships.any(func(s: ShipState) -> bool: return s.alive and s.mission == Rules.Mission.ATTACK), "y regresa")
	ok(not sim.attack_planet(ship, 1), "ya no es un blanco")


func test_rival_ships_show_only_near_something_of_yours() -> void:
	var sim: GameSim = _sim()
	var foe: ShipState = sim.ships[1]
	var spots := func(side: int) -> bool: return Fog.spots(sim, side, foe, Fog.lookouts(sim, side))
	# Lo más lejos posible de los tres hogares.
	var far: PlanetState = sim.planets.reduce(func(a: PlanetState, b: PlanetState) -> PlanetState: return a if _gap(sim, a) > _gap(sim, b) else b)
	ok(_gap(sim, far) > Rules.FOG_SIGHT * 1.5, "hay un rincón lejano")
	foe.orbit = Rules.NONE
	foe.pos = far.pos
	ok(not spots.call(0), "lejos no se ve")
	ok(spots.call(1), "la propia siempre")
	sim.ships[0].pos = Rules.wrap_pos(foe.pos + Vector2(Rules.FOG_SIGHT * 0.9, 0.0))
	ok(spots.call(0), "cerca de tu nave, sí")
	ok(not spots.call(2), "y el tercero sigue sin verla")
	foe.pos = sim.planets[2].pos
	sim.ships[2].pos = far.pos
	ok(spots.call(2), "tus planetas también vigilan")
	sim.ships[0].pos = sim.planets[0].pos
	foe.pos = far.pos
	sim.ships[2].pos = sim.planets[2].pos
	sim.pacts[Diplomacy.at(1, 0)] = Rules.Pact.ALLY
	ok(spots.call(0), "la de un aliado, siempre")
	sim.pacts[Diplomacy.at(1, 0)] = Rules.Pact.ENEMY
	foe.mission = Rules.Mission.BUILD
	foe.flagship = foe.id
	ok(spots.call(0), "y la constructora de una esfera, también")
	foe.mission = Rules.Mission.NONE
	sim.memory.clear()
	ok(spots.call(0), "sin niebla se ven todas")


## Distancia de `p` al hogar más cercano.
func _gap(sim: GameSim, p: PlanetState) -> float:
	return range(3).map(func(i: int) -> float: return Rules.delta(p.pos, sim.planets[i].pos).length()).min()


func test_memory_travels_and_saves() -> void:
	var sim: GameSim = _sim()
	_raze(sim, sim.planets[1])
	sim.tick(1.1)
	var copy: GameSim = _sim()
	copy.me = 2
	NetSync.apply_planet(copy, NetSync.pack_planet(sim.planets[1]))
	NetSync.apply_books(copy, bytes_to_var(var_to_bytes(NetSync.pack_books(sim, 2))))
	near(copy.time, sim.time, "llega")
	ok(not Fog.ruined(copy, 2, copy.planets[1]), "en red tampoco se entera")
	copy.me = 0
	var bad: Array = NetSync.pack_books(sim, 0)
	bad[12] = PackedInt32Array([1])
	bad[0] = 99.0
	NetSync.apply_books(copy, bad)
	ok(copy.time < 99.0, "rechaza una memoria de otro tamaño")
	bad = NetSync.pack_books(sim, 0)
	bad[12].fill(-1)
	NetSync.apply_books(copy, bad)
	eq(Fog.empire_of(copy, 0, copy.planets[1]), 0, "y limpia lo que no existe")
	var data: Dictionary = bytes_to_var(var_to_bytes(SaveGame.freeze(sim)))
	eq(SaveGame.thaw(data).memory, sim.memory, "se guarda")
	var old: Dictionary = bytes_to_var(var_to_bytes(SaveGame.freeze(_sim(false))))
	(old["sim"] as Dictionary).erase("memory")
	(old["config"] as Array).pop_back()
	ok(SaveGame.thaw(old) != null, "las de antes cargan sin niebla")


func test_rivals_play_under_fog() -> void:
	var config := MatchConfig.new()
	config.rivals = 5
	config.fog = true
	config.player_is_bot = true
	config.map_size = 4
	var sim := GameSim.new(config)
	for i: int in 3000:
		sim.tick(0.1)
	var owned: int = range(sim.sides).reduce(func(sum: int, side: int) -> int: return sum + sim.count_planets(side), 0)
	ok(owned > sim.sides, "la IA sigue creciendo: %d planetas" % owned)
