extends TestCase
## Pactos entre bandos, trato con las potencias neutrales y decisiones de la IA.

const Game: GDScript = preload("res://tests/test_galaxy.gd")


## Deja a dos bandos con ese trato, por las órdenes de siempre.
func _pact(sim: GameSim, a: int, b: int, steps: int = 1) -> void:
	for _i: int in steps:
		ok(sim.order(a, &"propose", [b]), "propone")
		ok(sim.order(b, &"propose", [a]), "acepta")


## Pone a un bando primero y empata al resto.
func _lead(sim: GameSim, side: int) -> void:
	for i: int in sim.sides:
		sim.planets[sim.ships[i].home].population = 90000.0 if i == side else 3000.0
	eq(sim.leader(), side, "va primero")


func test_offers_need_both() -> void:
	var sim: GameSim = Game.game(2)
	ok(sim.at_war(0, 1), "se empieza en guerra")
	ok(sim.order(0, &"propose", [1]), "propone la paz")
	ok(sim.at_war(0, 1), "uno solo no alcanza")
	ok(not sim.order(0, &"propose", [1]), "no se repite")
	for _i: int in Rules.OFFER_TIME:
		Diplomacy.tick_offers(sim)
	ok(sim.order(1, &"propose", [0]), "caducó: esta es una propuesta nueva")
	ok(sim.at_war(0, 1), "y no una respuesta")
	ok(sim.order(0, &"propose", [1]), "responde")
	eq(sim.relation(1, 0), Rules.Pact.NEUTRAL, "paz para los dos")
	for bad: int in [-1, 0, 3, 99]:
		for name: StringName in [&"propose", &"break_pact", &"gift"]:
			ok(not sim.order(0, name, [bad]), "%s rechaza %d" % [name, bad])


func test_only_one_ally_and_a_third() -> void:
	var sim: GameSim = Game.game(3)
	_pact(sim, 0, 1, 2)
	eq(sim.relation(0, 1), Rules.Pact.ALLY, "aliados")
	_pact(sim, 0, 2)
	ok(not sim.order(0, &"propose", [2]), "un solo aliado")
	var duel: GameSim = Game.game(1)
	_pact(duel, 0, 1)
	ok(not duel.order(0, &"propose", [1]), "sin un tercero no hay alianza")


func test_war_drags_the_ally() -> void:
	var sim: GameSim = Game.game(3)
	_pact(sim, 0, 1, 2)
	_pact(sim, 0, 2)
	_pact(sim, 1, 2)
	ok(sim.order(2, &"break_pact", [0]), "declara la guerra")
	ok(sim.at_war(2, 0) and sim.at_war(2, 1), "y le toca también al aliado")
	ok(sim.order(0, &"break_pact", [1]), "rompe la alianza")
	eq(sim.relation(0, 1), Rules.Pact.NEUTRAL, "baja un escalón")


func test_betrayal_means_war() -> void:
	var sim: GameSim = Game.game(2)
	_pact(sim, 0, 1)
	sim.damage_ship(sim.ships[1], 1000, 0)
	eq(sim.relation(0, 1), Rules.Pact.NEUTRAL, "un golpe suelto se perdona")
	for _i: int in 6:
		sim.ships[1].energy = 999.0
		sim.damage_ship(sim.ships[1], 1000, 0)
	ok(sim.at_war(0, 1), "varios, no")


func test_pact_stops_fire_and_opens_trade() -> void:
	var sim: GameSim = Game.game(2)
	var ship: ShipState = sim.ships[0]
	var home: PlanetState = sim.planets[1]
	var shot := ShotState.new()
	shot.side = 1
	shot.owner = 1
	sim.leave_orbit(ship)
	ship.pos = home.pos
	ok(sim._touched(shot, ship.pos, ship.pos), "en guerra lo toca")
	ok(not sim.trades_with(ship, home), "ni comercia")
	_pact(sim, 0, 1)
	ok(not sim._touched(shot, ship.pos, ship.pos), "en paz lo atraviesa")
	ok(sim.trades_with(ship, home), "y comercia")
	ok(not sim.can_invest(ship, home), "pero no le gana el planeta con mejoras")
	home.levels.fill(Rules.SCALE)
	sim.enter_orbit(ship)
	eq(sim.shelter(ship), 1.0, "un neutral no refugia")
	for _i: int in 30:
		sim._seconds += 1
		sim._station_fires(home)
		sim._planet_reacts(home)
	eq(sim.shots.size(), 0, "ni dispara")
	_pact(sim, 0, 1)
	ok(sim.shelter(ship) > 1.0, "un aliado sí refugia")


func test_factions_take_sides() -> void:
	var sim: GameSim = Game.game(1)
	var ship: ShipState = sim.ships[0]
	var p: PlanetState = sim.planets[sim.planets.find_custom(func(q: PlanetState) -> bool: return q.empire > sim.captains)]
	eq(sim.stance(p, 0), Rules.Pact.NEUTRAL, "empieza neutral")
	ship.credits = Rules.GIFT * 4
	for _i: int in 4:
		ok(sim.order(0, &"gift_faction", [p.empire]), "regala")
	eq(sim.stance(p, 0), Rules.Pact.ALLY, "aliada")
	ok(not sim.order(0, &"gift_faction", [p.empire]), "sin créditos no hay regalo")
	ship.credits = Rules.GIFT
	ok(not sim.order(0, &"gift_faction", [1]), "el imperio de un capitán no es potencia neutral")
	ok(not sim.order(0, &"gift_faction", [99]), "ni una que no existe")
	sim.please(p.empire, 0, -Rules.MAX_AFFINITY)
	eq(sim.side_of(p), Rules.NONE, "sigue indeciso")
	ok(sim.hostile_to(ship, p), "enemiga")
	p.levels.fill(Rules.SCALE)
	p.visited = 1
	sim.leave_orbit(ship)
	ship.pos = Rules.wrap_pos(p.station_pos() + Vector2(1000.0, 0.0))
	sim._seconds = Rules.STATION_TIERS
	sim._station_fires(p)
	ok(sim.shots.size() == 1 and sim.shots[0].side == Rules.NONE, "y dispara aunque no tenga bando")


func test_allies_win_together() -> void:
	var sim: GameSim = Game.game(2)
	_pact(sim, 0, 1, 2)
	sim._check_end()
	ok(not sim.over, "queda un rival")
	sim.ships[2].eliminated = true
	sim._check_end()
	ok(sim.over, "sin él, ganan los dos")


func test_ai_answers_by_quest() -> void:
	for quest: int in [Rules.Quest.HUNTER, Rules.Quest.EMPIRE, Rules.Quest.ROUTES]:
		var sim: GameSim = Game.game(2)
		_lead(sim, 2)
		sim.brains.append(CaptainAI.new(sim.ships[1]))
		sim.quests[1] = quest
		sim.order(0, &"propose", [1])
		Diplomacy.turn(sim)
		eq(sim.at_war(0, 1), quest != Rules.Quest.ROUTES, "respuesta con " + str(Secrets.LIST[quest]["title"]))
		eq(sim.offers[Diplomacy.at(0, 1)], 0, "siempre contesta")


func test_gifts_change_a_mind() -> void:
	var sim: GameSim = Game.game(2)
	_lead(sim, 2)
	sim.brains.append(CaptainAI.new(sim.ships[1]))
	sim.quests[1] = Rules.Quest.HUNTER
	sim.ships[0].credits = Rules.GIFT * 4
	var before: int = sim.ships[1].credits
	for _i: int in 4:
		ok(sim.order(0, &"gift", [1]), "regala")
	eq(sim.ships[1].credits, before + Rules.GIFT * 4, "los recibe")
	eq(sim.ships[0].credits, 0, "y los paga")
	sim.order(0, &"propose", [1])
	Diplomacy.turn(sim)
	ok(not sim.at_war(0, 1), "el cazador acepta")


func test_ai_distrusts_the_leader() -> void:
	var sim: GameSim = Game.game(2)
	sim.brains.append(CaptainAI.new(sim.ships[1]))
	sim.quests[1] = Rules.Quest.ROUTES
	_lead(sim, 0)
	sim.order(0, &"propose", [1])
	Diplomacy.turn(sim)
	ok(sim.at_war(0, 1), "ni quien vive de sus rutas hace las paces con el que va primero")
	_lead(sim, 2)
	sim.order(0, &"propose", [1])
	Diplomacy.turn(sim)
	ok(not sim.at_war(0, 1), "con otro sí")


func test_ai_does_not_stay_without_rivals() -> void:
	var sim: GameSim = Game.game(1)
	sim.brains.append(CaptainAI.new(sim.ships[1]))
	_pact(sim, 0, 1)
	Diplomacy.turn(sim)
	ok(not sim.at_war(0, 1), "respeta la paz inicial")
	sim.time = 9999.0
	Diplomacy.turn(sim)
	ok(sim.at_war(0, 1), "después vuelve a la guerra")


func test_pacts_travel_and_save() -> void:
	var sim: GameSim = Game.game(2)
	_pact(sim, 0, 1, 2)
	sim.order(2, &"propose", [0])
	var copy: GameSim = Game.game(2)
	NetSync.apply_books(copy, bytes_to_var(var_to_bytes(NetSync.pack_books(sim, 0))))
	var loaded: GameSim = SaveGame.thaw(SaveGame.freeze(sim))
	for other: GameSim in [copy, loaded]:
		eq([other.pacts, other.trust, other.offers], [sim.pacts, sim.trust, sim.offers], "igual")
	var old: Dictionary = SaveGame.freeze(sim)
	for name: String in ["pacts", "trust", "offers"]:
		(old["sim"] as Dictionary).erase(name)
	var migrated: GameSim = SaveGame.thaw(old)
	ok(migrated != null and migrated.at_war(0, 1), "una partida vieja sigue en guerra")
	var broken: Dictionary = SaveGame.freeze(sim)
	broken["sim"]["pacts"] = PackedByteArray([1])
	eq(SaveGame.thaw(broken), null, "rechaza una tabla incompleta")
