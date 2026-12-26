extends TestCase
## Misiones, colonos a bordo, motor y consejos.


func _practice() -> GameSim:
	var sim := GameSim.new(MainMenu.practice())
	sim.mission = 0
	return sim


func test_practice_can_be_finished() -> void:
	var sim: GameSim = _practice()
	var ship: ShipState = sim.ships[0]
	eq(Rules.MISSION_PAY.size(), Missions.LIST.size(), "un premio por misión")
	ok(sim.order(0, &"leave_orbit"), "sale")
	for step: int in Missions.LIST.size():
		eq(sim.mission, step, "misión %d" % step)
		var waited: float = 0.0
		while sim.mission == step and waited < 600.0:
			_follow(sim, ship, step)
			sim.tick(0.1)
			waited += 0.1
		if sim.mission == step:
			ok(false, "la misión %d no se cumple en 10 minutos" % step)
			return
	eq(sim.mission, Rules.NONE, "terminadas")
	ok(not sim.over, "y la partida sigue")


## Hace lo que pide la tarjeta: ir al objetivo y pulsar el botón.
func _follow(sim: GameSim, ship: ShipState, step: int) -> void:
	var goal: int = Missions.target(sim)
	ok(goal != Rules.NONE, "hay a dónde ir")
	ship.energy = maxf(ship.energy, 500.0)
	if ship.orbit != goal:
		if ship.orbit >= 0 and not ship.mining:
			sim.order(0, &"leave_orbit")
		if ship.orbit < 0:
			ship.pos = sim.planets[goal].pos
			sim.order(0, &"enter_orbit")
		return
	match step:
		1:
			if not ship.mining:
				sim.order(0, &"mining")
		2:
			sim.order(0, &"sell")
		3:
			sim.order(0, &"invest", [0, 1000])
		4:
			if ship.colonists >= Rules.MIN_COLONY:
				sim.order(0, &"colonize", [ship.colonists])
		5:
			for p: PlanetState in sim.planets:
				if sim.order(0, &"open_route", [p.id]):
					return
		6:
			sim.order(0, &"buy", [Rules.Item.TORPEDO, 1])
		7:
			sim.order(0, &"buy", [Rules.Item.GUIDE, 1])
		8:
			sim.order(0, &"attack_planet", [1])


func test_missions_pay_once_and_can_be_skipped() -> void:
	var sim: GameSim = _practice()
	var ship: ShipState = sim.ships[0]
	var before: int = ship.credits
	sim.tick(0.05)
	eq(sim.mission, 0, "en la base no cuenta")
	for p: PlanetState in sim.planets:
		if p.empire == 0:
			ship.orbit = p.id
			ship.pos = p.pos
			break
	sim.tick(0.05)
	sim.tick(0.05)
	eq(sim.mission, 1, "avanza una")
	eq(ship.credits - before, Rules.MISSION_PAY[0], "y paga una vez")
	ok(not sim.order(1, &"skip_missions"), "otro capitán no la toca")
	ok(sim.order(0, &"skip_missions"), "se saltan")
	eq(sim.mission, Rules.NONE, "sin misión")
	eq(Missions.target(sim), Rules.NONE, "ni flecha")


func test_saves_without_missions_still_load() -> void:
	var data: Dictionary = SaveGame.freeze(_practice())
	eq(SaveGame.thaw(data).mission, 0, "recuerda la misión")
	(data["sim"] as Dictionary).erase("mission")
	for pair: Array in data["ships"]:
		(pair[1] as Dictionary).erase("burning")
		(pair[1] as Dictionary).erase("slow_t")
	var old: GameSim = SaveGame.thaw(data)
	ok(old != null and old.mission == Rules.NONE, "las de antes cargan sin misiones")


func test_colonists_board_while_orbiting() -> void:
	var sim: GameSim = _practice()
	var ship: ShipState = sim.ships[0]
	ship.colonists = 0
	var rate: float = sim.colonist_rate(sim.planets[ship.orbit])
	ok(rate > 10.0, "la base ofrece colonos")
	for i: int in 25:
		sim.tick(1.0)
	ok(ship.colonists >= int(rate * 2.0) - 1, "suben sin salir de órbita: %d" % ship.colonists)
	var rival: PlanetState = sim.planets[1]
	rival.colonists = 100.0
	rival.colonist_side = 1
	eq(sim._board(ship, rival), 0, "los de otro bando no")


func test_engine_raises_speed() -> void:
	var ship := ShipState.new()
	var slow: float = ship.cruise()
	ship.inv[Rules.Item.ENGINE] = 3
	near(ship.cruise(), slow + 3.0, "un punto por nivel")
	ship.burning = true
	near(ship.speed_limit(), 17.0, "y el impulso también sube")


func test_every_icon_exists() -> void:
	var names: Array[StringName] = []
	for i: int in Catalog.ITEMS.size():
		names.append(Ui.item_icon(i))
	for key: String in Rules.Weapon.keys() + Rules.Cat.keys():
		names.append(StringName(key.to_lower()))
	for table: Array in [Coach.TIPS, OrbitPanel.TABS]:
		for row: Array in table:
			names.append(row[1])
	for row: Array in MainMenu.HELP:
		names.append(row[0])
	for step: Dictionary in Missions.LIST:
		names.append(step["icon"])
	for name: StringName in names:
		ok(ResourceLoader.exists("res://resources/icons/%s.svg" % name), "ícono " + name)
