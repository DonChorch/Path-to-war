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
	for step: int in Missions.DRILL:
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
			sim.order(0, &"invest", [0])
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
			# Pelea como un principiante: solo láser y cerca de la base.
			var raider: ShipState = Missions.raider(sim)
			if ship.orbit >= 0:
				sim.order(0, &"leave_orbit")
			if raider != null and Rules.delta(ship.pos, raider.pos).length() < 4000.0:
				sim.fire(ship, Rules.Weapon.LASER, raider.pos)
		9:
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
	for row: Array in MainMenu.HELP + MainMenu.COURSES:
		names.append(row[0])
	for step: Dictionary in Missions.LIST:
		names.append(step["icon"])
	for name: StringName in names:
		ok(ResourceLoader.exists("res://resources/icons/%s.svg" % name), "ícono " + name)


func test_shop_shelves_hold_every_item_once() -> void:
	var seen: Array[int] = []
	for shelf: Array in OrbitPanel.SHELVES:
		ok((shelf[1] as Array).size() <= 6, "%s entra en una fila" % shelf[0])
		seen.append_array(shelf[1])
	seen.sort()
	eq(seen, range(Catalog.ITEMS.size()), "cada artículo está en un solo estante")


## La guía ilumina un paso por vez: partir, la pestaña, el artículo y por último la compra.
func test_guide_lights_the_next_step() -> void:
	var sim: GameSim = _practice()
	var ship: ShipState = sim.ships[0]
	var home: PlanetState = sim.planets[ship.home]
	var panel := OrbitPanel.new()
	panel.setup(sim)
	panel._planet_id = home.id
	panel.away = true
	panel._refresh(home)
	eq(panel._lit, [panel._leave] as Array[Button], "la primera misión está en otro planeta")
	sim.mission = 7
	ship.credits = 100000
	home.stock[Rules.Item.GUIDE] = 5.0
	panel.away = false
	panel._refresh(home)
	eq(panel._lit_tab, 3, "primero, la pestaña de la tienda")
	ok(panel._lit.is_empty(), "sin botones de otra pestaña")
	# Sin escena, TabContainer guarda el cambio para después; su barra no.
	panel._tabs.get_tab_bar().current_tab = 3
	panel._refresh(home)
	eq(panel._lit_tab, Rules.NONE, "la pestaña abierta ya no brilla")
	eq(panel._lit, [panel._tiles[Rules.Item.GUIDE]] as Array[Button], "después, el artículo")
	panel._pick(Rules.Item.GUIDE)
	panel._refresh(home)
	eq(panel._lit, panel._shop[Rules.Item.GUIDE]["buttons"], "y al final, la compra")
	sim.mission = 4
	ship.colonists = Rules.MIN_COLONY
	panel.away = true
	panel._refresh(home)
	eq(panel._lit, [panel._leave] as Array[Button], "la colonia no se funda en la base")
	sim.mission = Rules.NONE
	panel._refresh(home)
	ok(panel._lit.is_empty() and panel._lit_tab == Rules.NONE, "sin misiones no brilla nada")
	panel.free()


## La flota de práctica avisa antes de salir, la base se defiende sola y sin crucero se acaba la misión.
func test_practice_raid_teaches_fleets() -> void:
	var sim: GameSim = _practice()
	var home: PlanetState = sim.planets[sim.ships[0].home]
	sim.mission = Missions.DEFEND - 1
	sim.ships[0].inv[Rules.Item.GUIDE] = 1
	sim.tick(0.1)
	eq(sim.mission, Missions.DEFEND, "toca defender")
	eq(Missions.raider(sim), null, "da tiempo a leer")
	var people: float = home.population
	var raided: bool = false
	var helped: bool = false
	var waited: float = 0.0
	while sim.mission == Missions.DEFEND and waited < 100.0:
		# Al ritmo de la pantalla: con pasos más gruesos los disparos caen distinto.
		sim.tick(1.0 / 60.0)
		waited += 1.0 / 60.0
		raided = raided or Missions.raider(sim) != null
		helped = helped or sim.fleet_out(home)
	eq(sim.mission, Missions.DEFEND + 1, "termina aunque nadie dispare")
	ok(raided and helped, "atacan y el planeta responde con su flota")
	ok(home.population > people * 0.8, "la base queda en pie")
	sim = _practice()
	sim.mission = Missions.DEFEND
	for p: PlanetState in sim.planets:
		if sim.side_of(p) == 1:
			p.empire = 0
	sim.tick(0.1)
	eq(sim.mission, Missions.DEFEND + 1, "sin rival no se traba")


## Cada arma y aparato se usa de verdad, con las órdenes de siempre.
func test_drill_can_be_finished() -> void:
	var sim := GameSim.new(MainMenu.practice())
	Drill.start(sim)
	var shots: Dictionary[int, int] = _play(sim)
	# Lo que dice el libreto: tres de plasma para una nave, siete para un planeta.
	ok(shots.get(Missions.DRILL + 2) in [3, 4], "escudo de nave: %s plasmas" % shots.get(Missions.DRILL + 2))
	ok(shots.get(Missions.DRILL + 8) in [7, 8], "escudo de planeta: %s plasmas" % shots.get(Missions.DRILL + 8))
	ok(sim.ships[0].hulls == Rules.START_HULLS, "sin perder la nave")


func test_conquest_can_be_finished() -> void:
	var sim := GameSim.new(MainMenu.practice())
	Conquest.start(sim)
	var won: PlanetState = Conquest._prey(sim, 0)
	var lost: PlanetState = Conquest._prey(sim, 1)
	eq(sim.side_of(won), 1, "la colonia es del rival")
	eq(won.station(), 0, "sin estación")
	var shots: Dictionary[int, int] = _play(sim)
	ok(shots.get(Missions.CONQUEST + 5, 99) <= 2, "la bomba lo arrasa de un golpe: %s" % shots.get(Missions.CONQUEST + 5))
	eq(sim.side_of(won), 0, "el planeta queda conquistado")
	eq(won.plague, 0.0, "y curado")
	ok(lost.empire == 0 and lost.ruin_t > 600.0, "el otro, en ruinas por un solo golpe: %d s" % lost.ruin_t)
	eq(sim.over, false, "la partida sigue")


## La nodriza espera a que uno se acerque, y perder la nave no gasta el equipo ni las reservas.
func test_conquest_duel_waits() -> void:
	var sim := GameSim.new(MainMenu.practice())
	Conquest.start(sim)
	var foe: ShipState = Conquest.rival(sim)
	var at: Vector2 = foe.pos
	for i: int in 200:
		sim.tick(0.1)
	eq(foe.pos, at, "espera en su lugar")
	var ship: ShipState = sim.ships[0]
	sim.order(0, &"leave_orbit")
	ship.pos = Rules.wrap_pos(at + Vector2(3000.0, 0.0))
	sim.tick(0.1)
	eq(sim.brains[0].state, CaptainAI.State.FIGHT, "pelea al acercarse")
	sim.damage_ship(ship, 999999, 1)
	for i: int in 50:
		sim.tick(0.1)
	ok(ship.alive and ship.hulls == Rules.START_HULLS and ship.inv[Rules.Item.SHIELD] == 3, "vuelve con todo")
	eq(sim.mission, Missions.CONQUEST, "y sigue en el mismo paso")


## Juega con órdenes de verdad hasta terminar el curso. Devuelve los disparos de cada paso.
func _play(sim: GameSim) -> Dictionary[int, int]:
	var ship: ShipState = sim.ships[0]
	sim.order(0, &"leave_orbit")
	var shots: Dictionary[int, int] = {}
	for step: int in range(sim.mission, Missions.LIST.size()):
		if sim.mission == Rules.NONE:
			break
		var task: Dictionary = Missions.LIST[step]
		var waited: float = 0.0
		while sim.mission == step and waited < 120.0:
			sim.tick(0.1)
			waited += 0.1
			if sim.mission != step:
				break
			var goal: Vector2 = Missions.spot(sim)
			if Missions.target(sim) != Rules.NONE:
				goal = sim.planets[Missions.target(sim)].pos
			if goal.is_finite():
				ship.pos = Rules.wrap_pos(goal + Vector2(2000.0 if task.has("weapon") or task.get("item") == Rules.Item.DETECTOR else 500.0, 0.0))
				ship.vel = Vector2.ZERO
			if task.has("weapon"):
				if task.has("ship") or task["icon"] == &"enemy":
					goal = sim.lead(ship.pos, Drill._dummy(sim) if task.has("ship") else Conquest.rival(sim), task["weapon"])
				shots[step] = shots.get(step, 0) + int(sim.fire(ship, task["weapon"], goal))
				continue
			if not task.has("item"):
				if ship.orbit < 0:
					ship.pos = goal
					sim.order(0, &"enter_orbit")
				sim.order(0, &"colonize", [ship.colonists])
				continue
			match task["item"]:
				Rules.Item.DETECTOR:
					ok(ship.spots(goal), "el detector la descubre")
					sim.fire(ship, Rules.Weapon.LASER, goal)
				Rules.Item.STEALTH:
					if not ship.stealth:
						sim.order(0, &"stealth")
				Rules.Item.WARP:
					sim.order(0, &"warp", [Vector2(9000.0, 9000.0)])
				Rules.Item.ANTIPLAGUE:
					sim.order(0, &"antiplague")
				Rules.Item.SCREAM:
					if not ship.scream:
						sim.order(0, &"scream")
		if sim.mission == step:
			ok(false, "«%s» no se cumple en 2 minutos" % task["title"])
			return shots
	eq(sim.mission, Rules.NONE, "terminada")
	return shots


## Los blancos vuelven si faltan, no disparan y no traen a la flota rival.
func test_drill_targets_are_safe() -> void:
	var sim := GameSim.new(MainMenu.practice())
	Drill.start(sim)
	var ship: ShipState = sim.ships[0]
	sim.tick(0.1)
	ok(Missions.spot(sim).is_finite(), "hay un dron")
	sim.tick(0.5)
	eq(Missions.spot(sim), Drill._place(sim, 0.0), "quieto en el primer paso")
	eq(sim.effective_layers(Drill._dummy(sim)), 0, "y sin escudo")
	sim.damage_ship(Drill._dummy(sim), 99999, 1)
	sim.tick(0.1)
	eq(sim.mission, Missions.DRILL, "si lo rompe otro no cuenta")
	ok(Missions.spot(sim).is_finite(), "y sale uno nuevo")
	sim.mission = Missions.DRILL + 2
	Drill.begin(sim)
	var before: Vector2 = Missions.spot(sim)
	sim.tick(0.5)
	ok(Rules.delta(before, Missions.spot(sim)).length() > 100.0, "después se mueve")
	eq(sim.effective_layers(Drill._dummy(sim)), 1, "y lleva escudo")
	sim.mission = Missions.DRILL + 4
	sim.tick(0.1)
	eq(Drill._dummy(sim), null, "el dron se va")
	ok(Missions.spot(sim).is_finite(), "queda la mina")
	eq(SaveGame.thaw(SaveGame.freeze(sim)).mission, sim.mission, "se puede guardar en el medio")
	sim.mission = Missions.DRILL
	sim.tick(0.1)
	sim.damage_ship(Drill._dummy(sim), 100, 0)
	ok(not sim.fleet_out(sim.planets[1]), "la base rival no sale a defenderlo")
	ok(ship.alive, "la nave sigue")


func test_script_is_complete() -> void:
	for step: Dictionary in Missions.LIST:
		for part: String in ["title", "say", "hint", "done", "help"]:
			ok(step.get(part, "") != "", "«%s» tiene %s" % [step["title"], part])


## El radar marca lo que señala el botón: un planeta, o todas las rutas del rival.
func test_panel_points_at_targets() -> void:
	var sim: GameSim = _practice()
	var panel := OrbitPanel.new()
	panel.setup(sim)
	panel._planet_id = sim.ships[0].home
	eq(panel._aims_of(null), [] as Array[Vector2i], "sin cursor no marca nada")
	panel._targets[0].set_meta(&"id", 7)
	eq(panel._aims_of(panel._targets[0]), [Vector2i(sim.ships[0].home, 7)] as Array[Vector2i], "el planeta señalado")
	var trader: ShipState = sim._new_helper(sim.planets[sim.ships[1].home], 1)
	trader.trader_of = 1
	trader.route_from = 3
	trader.route_to = 5
	eq(panel._aims_of(panel._raids[1]), [Vector2i(3, 5)] as Array[Vector2i], "las rutas del rival")
	panel.free()


func test_colonists_do_not_make_you_wait() -> void:
	var sim: GameSim = _practice()
	sim.mission = Missions.SETTLE
	sim.tick(0.1)
	ok(sim.ships[0].colonists >= Rules.MIN_COLONY, "suben de una")
	eq(sim.planets[Missions.target(sim)].empire, 0, "y la flecha va al planeta vacío")


func test_diplomacy_course_can_be_finished() -> void:
	var sim := GameSim.new(MainMenu.practice(Missions.ENVOY))
	Envoy.start(sim)
	var ship: ShipState = sim.ships[0]
	var ward: PlanetState = Envoy.ward(sim)
	eq(sim.side_of(ward), Rules.NONE, "empieza indeciso")
	for i: int in 300:
		sim.tick(0.1)
	eq(sim.mission, Missions.ENVOY, "nadie lo resuelve por ti")
	sim.order(0, &"leave_orbit")
	ship.pos = ward.pos
	ok(sim.order(0, &"enter_orbit"), "orbita")
	var spent: int = 0
	while sim.mission == Missions.ENVOY and spent < 10:
		sim.order(0, &"invest", [spent % 6])
		sim.tick(0.1)
		spent += 1
	ok(spent in range(2, 9), "se une con pocas mejoras: %d" % spent)
	eq(sim.side_of(ward), 0, "y es tuyo")
	ok(sim.order(0, &"gift_faction", [Envoy.whom(sim)]), "regalo a la potencia")
	eq(sim.faction_stance(ward.empire, 0), Rules.Pact.ALLY, "aliada con un regalo")
	ok(sim.order(0, &"gift", [Envoy.whom(sim)]), "regalo al rival")
	for pact: int in [Rules.Pact.NEUTRAL, Rules.Pact.ALLY]:
		eq(sim.relation(0, Envoy.FRIEND), pact - 1 if pact == Rules.Pact.ALLY else Rules.Pact.ENEMY, "un escalón por vez")
		sim.order(0, &"propose", [Envoy.FRIEND])
		for i: int in 150:
			sim.tick(0.1)
		eq(sim.relation(0, Envoy.FRIEND), pact, "acepta")
	eq(sim.mission, Rules.NONE, "terminada")
	eq(sim.over, false, "la partida sigue")


func test_every_course_offers_the_next_one() -> void:
	eq(Missions.FAREWELL.size(), Missions.COURSES.size(), "un cierre por curso")
	eq(Missions.NAMES.size(), Missions.COURSES.size() - 1, "un nombre por curso")
	var sim: GameSim = _practice()
	var coach := Coach.new()
	coach.setup(sim)
	for course: int in range(1, Missions.COURSES.size()):
		sim.mission = Missions.COURSES[course] - 1
		coach._play_script(60.0)
		sim.mission = Rules.NONE
		coach._play_script(0.1)
		coach._play_script(60.0)
		ok(coach.talking(), "la tarjeta sigue")
		eq(coach._next.visible, course < Missions.NAMES.size(), "ofrece el próximo si lo hay")
		coach._ended = Rules.NONE
		coach._play_script(0.1)
		ok(not coach.talking(), "y se va al elegir")
	coach.free()
