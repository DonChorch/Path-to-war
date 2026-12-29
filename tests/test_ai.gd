extends TestCase
## Transiciones de la IA y partidas completas.

const Stress: GDScript = preload("res://tests/stress.gd")
const Game: GDScript = preload("res://tests/test_galaxy.gd")


func _brain(sim: GameSim) -> CaptainAI:
	return CaptainAI.new(sim.ships[1])


func test_full_matches_keep_invariants() -> void:
	var captures: int = 0
	var invested: int = 0
	for i: int in 3:
		var stats: Dictionary = Stress.play(500 + i, i + 1, i, 12)
		ok(stats["ended"], "la partida termina")
		eq(stats["broken"], "", "invariantes")
		captures += stats["captures"]
		invested += stats["invested"]
	ok(captures > 0, "hay capturas")
	ok(invested > 0, "hay mejoras")


func test_same_seed_same_match() -> void:
	eq(Stress.play(9, 2, 1, 5), Stress.play(9, 2, 1, 5), "determinista")


func test_flees_when_low() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim)
	sim.leave_orbit(ai.ship)
	ai.ship.energy = 100.0
	ai.think(sim, 0.1)
	eq(ai.goal, CaptainAI.Goal.REFUEL, "huye")
	eq(ai.target, 1, "a su base")
	eq(ai.state, CaptainAI.State.TRAVEL, "viajando")


func test_answers_when_hurt() -> void:
	for calm: bool in [false, true]:
		var sim: GameSim = Game.game()
		sim.mission = 0 if calm else Rules.NONE
		var ai: CaptainAI = _brain(sim)
		ai.ship.grudge = 1000
		ai.ship.grudge_id = 0
		ai.think(sim, 0.01)
		eq(ai.state == CaptainAI.State.FIGHT, not calm, "contesta, salvo en un tutorial")


func test_quest_drives_the_captain() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim)
	eq(CaptainAI.QUEST_PLANS.size(), Secrets.LIST.size(), "un plan por misión")
	for quest: int in Secrets.LIST.size():
		for key: StringName in CaptainAI.QUEST_PLANS[quest]:
			ok(CaptainAI.PLAN.has(key), "cambia algo que existe")
	sim.quests[1] = Rules.NONE
	eq(ai.plan(sim, &"hunt"), CaptainAI.PLAN[&"hunt"], "sin misión, lo de todos")
	sim.quests[1] = Rules.Quest.HUNTER
	ok(ai.plan(sim, &"hunt") > CaptainAI.PLAN[&"hunt"], "el cazador caza más")
	eq(ai.plan(sim, &"bomb"), CaptainAI.PLAN[&"bomb"], "y en lo demás es como todos")
	sim.mission = 0
	eq(ai._anger(sim, &"hunt"), 0.0, "en un tutorial no busca pelea")


func test_loses_hidden_target() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim)
	ai._hunt(0)
	ai.think(sim, 0.01)
	eq(ai.state, CaptainAI.State.FIGHT, "persigue")
	sim.ships[0].stealth = true
	ai.think(sim, 0.01)
	eq(ai.state, CaptainAI.State.IDLE, "el sigilo lo despista")


func test_shops_at_home() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim)
	sim.planets[1].stock.fill(100.0)
	eq(ai._wish(sim), Rules.Item.TORPEDO, "primero torpedos")
	ai._shop(sim, sim.planets[1])
	eq(ai.ship.inv[Rules.Item.TORPEDO], 60, "compra 60")


func test_no_war_during_peace() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim)
	ai.ship.inv[Rules.Item.TORPEDO] = 50
	ai.ship.inv[Rules.Item.SHIELD] = CaptainAI.WAR_SHIELDS
	ai.ship.inv[Rules.Item.ENERGY_POD] = CaptainAI.WAR_PODS
	ok(not ai._ready_for_war(sim), "paz inicial")
	sim.time = 181.0
	ok(ai._ready_for_war(sim), "después, guerra")
	ai.ship.inv[Rules.Item.SHIELD] -= 1
	ok(not ai._ready_for_war(sim), "mal equipado no ataca")


func test_everyone_gets_angry_late() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim)
	sim.quests[1] = Rules.Quest.MAGNATE
	sim.planets[1].population = 90000.0
	sim.time = CaptainAI.LATE_START * CaptainAI.span(sim)
	near(ai._anger(sim, &"hunt"), CaptainAI.PLAN[&"hunt"], "empieza tranquilo")
	sim.time = CaptainAI.span(sim)
	near(ai._anger(sim, &"hunt"), CaptainAI.LATE_ANGER, "al final caza más")
	sim.quests[1] = Rules.Quest.HUNTER
	near(ai._anger(sim, &"hunt"), 0.4, "el cazador no se calma")


func test_adapts_to_the_match() -> void:
	var sim: GameSim = Game.game(2)
	var ai: CaptainAI = _brain(sim)
	sim.quests.fill(Rules.NONE)
	# Ritmo: una partida corta se calienta antes.
	sim.time = 360.0
	sim.config.minutes = 40
	var slow: float = ai._anger(sim, &"bomb")
	sim.config.minutes = 10
	ok(ai._anger(sim, &"bomb") > slow, "en 10 minutos pelea antes que en 40")
	sim.time = 100.0
	ok(not CaptainAI.at_peace(sim), "y la paz inicial dura la mitad")
	sim.config.minutes = 40
	ok(CaptainAI.at_peace(sim), "en una larga, entera")
	# Marcador: el que va atrás arriesga más.
	sim.time = 2400.0
	sim.planets[1].population = 90000.0
	var first: float = ai._anger(sim, &"bomb")
	sim.planets[2].population = 200000.0
	sim.planets[1].population = 3000.0
	ok(ai._anger(sim, &"bomb") > first * 1.5, "atrasado, se juega más")
	# Misiones: si un rival está por ganar, va a frenarlo; si le falta poco a él, se cuida.
	sim.time = 200.0
	sim.quest_warned[2] = 1
	near(ai._anger(sim, &"bomb"), CaptainAI.ALARM_ANGER, "va contra el que está por ganar")
	sim.quest_warned[2] = 0
	sim.quests[1] = Rules.Quest.ROUTES
	sim.quest_now[1] = 1e9
	eq(ai._anger(sim, &"bomb"), 0.0, "por ganar sin pelear, no se arriesga")
	sim.quests[1] = Rules.Quest.SCOURGE
	near(ai._anger(sim, &"bomb"), 0.8, "por ganar peleando, aprieta")


func test_focuses_on_its_quest_midway() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim)
	for quest: int in [Rules.Quest.MAGNATE, Rules.Quest.ADMIRAL]:
		sim.quests[1] = quest
		sim.time = 100.0
		eq(ai._list(sim).size(), CaptainAI.SHOPPING.size(), "al principio se equipa como todos")
		sim.time = CaptainAI.FOCUS_START * CaptainAI.span(sim)
		ok(ai._list(sim).size() <= CaptainAI.BASICS + 1, "después guarda el dinero para su misión")
	var home: PlanetState = sim.planets[ai.ship.home]
	home.population = Rules.FLEET_MIN_POPULATION
	home.fleet_t = 0.0
	ai.goal = CaptainAI.Goal.INVEST
	ok(ai._cost(sim, home, 0) < CaptainAI.HOPELESS, "el Almirante vuelve a su base por una flota")
	home.fleet_t = 30.0
	eq(ai._cost(sim, home, 0), CaptainAI.HOPELESS, "salvo con el hangar en descanso")


func test_empire_gathers_people() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim)
	sim.quests[1] = Rules.Quest.EMPIRE
	eq(ai._list(sim)[0].x, Rules.Item.GUIDE, "compra la Guía para saber qué planetas sumar")
	var home: PlanetState = sim.planets[ai.ship.home]
	home.levels.fill(0.0)
	ai.ship.orbit = home.id
	ai.ship.credits = 40000
	ai._improve(sim, home)
	eq(home.price(Rules.Cat.FARMING), 0, "primero Agricultura, hasta el tope")
	ai.goal = CaptainAI.Goal.INVEST
	eq(ai._cost(sim, home, 0), CaptainAI.HOPELESS, "y no vuelve a un planeta que ya no crece")


func test_prefers_the_leader() -> void:
	var sim: GameSim = Game.game(2)
	var ai: CaptainAI = _brain(sim)
	for i: int in 3:
		sim.leave_orbit(sim.ships[i])
		sim.planets[i].population = 90000.0 if i == 2 else 3000.0
	eq(sim.leader(), 2, "va primero")
	ai.ship.pos = Vector2(20000.0, 20000.0)
	sim.ships[0].pos = ai.ship.pos + Vector2(4000.0, 0.0)
	sim.ships[2].pos = ai.ship.pos + Vector2(0.0, 8000.0)
	eq(ai._nearest_foe(sim), 2, "caza al líder aunque esté más lejos")
	sim.ships[2].pos = ai.ship.pos + Vector2(0.0, 18000.0)
	eq(ai._nearest_foe(sim), 0, "pero no a cualquier distancia")
	var a: PlanetState = sim.planets[0]
	var b: PlanetState = sim.planets[2]
	b.pos = a.pos
	b.shields = a.shields
	b.population = a.population
	a.visited |= 1 << ai.ship.id
	b.visited |= 1 << ai.ship.id
	ai.goal = CaptainAI.Goal.BOMB
	ok(ai._cost(sim, b, 2) < ai._cost(sim, a, 2), "y bombardea antes sus planetas")


func test_hunts_more_as_the_bounty_grows() -> void:
	var sim: GameSim = Game.game(2)
	var ai: CaptainAI = _brain(sim)
	sim.planets[2].population = 90000.0
	sim.ships[2].worth = 100000
	var low: float = ai._anger(sim, &"hunt")
	sim.ships[2].worth = 1000000
	ok(ai._anger(sim, &"hunt") > low * 3.0, "la recompensa tienta a cualquiera")
	sim.planets[ai.ship.home].population = 200000.0
	near(ai._anger(sim, &"hunt"), CaptainAI.PLAN[&"hunt"], "si va primero, no se caza a sí mismo")


func test_uses_only_known_planets() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim)
	var foe: PlanetState = sim.planets[0]
	ai.goal = CaptainAI.Goal.BOMB
	eq(ai._cost(sim, foe, 0), CaptainAI.HOPELESS, "no bombardea lo que no exploró")
	ai.goal = CaptainAI.Goal.MINE
	ok(ai._cost(sim, foe, 0) < CaptainAI.HOPELESS, "pero puede ir a ver si hay mineral")
	foe.visited |= 1 << ai.ship.id
	eq(ai._cost(sim, foe, 0), CaptainAI.HOPELESS, "ya sabe que está habitado")
	ai.goal = CaptainAI.Goal.BOMB
	ok(ai._cost(sim, foe, 0) < CaptainAI.HOPELESS, "conocido, es un blanco")
	foe.visited = 0
	ai.ship.inv[Rules.Item.GUIDE] = 1
	ok(ai._cost(sim, foe, 0) < CaptainAI.HOPELESS, "la Guía los muestra todos")


func test_blocked_investment_does_not_stall() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim)
	sim.quests[1] = Rules.Quest.EMPIRE
	var home: PlanetState = sim.planets[ai.ship.home]
	home.levels.fill(0.0)
	ai.ship.orbit = home.id
	ai.ship.credits = 2000000
	ai.ship.loan = 1
	var start: int = Time.get_ticks_msec()
	ai._improve(sim, home)
	var spent: int = Time.get_ticks_msec() - start
	ok(spent < 100, "sin poder invertir, sigue enseguida: %d ms" % spent)
	eq(ai.ship.credits, 2000000, "no gastó")
