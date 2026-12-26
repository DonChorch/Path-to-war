extends TestCase
## Transiciones de la IA y partidas completas.

const Stress: GDScript = preload("res://tests/stress.gd")
const Game: GDScript = preload("res://tests/test_galaxy.gd")


func _brain(sim: GameSim, style: int) -> CaptainAI:
	return CaptainAI.new(sim.ships[1], style)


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
	var ai: CaptainAI = _brain(sim, CaptainAI.Style.CORSAIR)
	sim.leave_orbit(ai.ship)
	ai.ship.energy = 100.0
	ai.think(sim, 0.1)
	eq(ai.goal, CaptainAI.Goal.REFUEL, "huye")
	eq(ai.target, 1, "a su base")
	eq(ai.state, CaptainAI.State.TRAVEL, "viajando")


func test_personalities_answer_differently() -> void:
	for style: int in CaptainAI.Style.values():
		var sim: GameSim = Game.game()
		var ai: CaptainAI = _brain(sim, style)
		ai.ship.grudge = 1000
		ai.ship.grudge_id = 0
		ai.think(sim, 0.01)
		var fights: bool = ai.state == CaptainAI.State.FIGHT
		eq(fights, style != CaptainAI.Style.MERCHANT, "respuesta de " + str(CaptainAI.TRAITS[style]["title"]))


func test_loses_hidden_target() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim, CaptainAI.Style.CORSAIR)
	ai._hunt(0)
	ai.think(sim, 0.01)
	eq(ai.state, CaptainAI.State.FIGHT, "persigue")
	sim.ships[0].stealth = true
	ai.think(sim, 0.01)
	eq(ai.state, CaptainAI.State.IDLE, "el sigilo lo despista")


func test_shops_at_home() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim, CaptainAI.Style.MERCHANT)
	sim.planets[1].stock.fill(100.0)
	eq(ai._wish(sim), Rules.Item.TORPEDO, "primero torpedos")
	ai._shop(sim, sim.planets[1])
	eq(ai.ship.inv[Rules.Item.TORPEDO], 60, "compra 60")


func test_no_war_during_peace() -> void:
	var sim: GameSim = Game.game()
	var ai: CaptainAI = _brain(sim, CaptainAI.Style.CORSAIR)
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
	var merchant: CaptainAI = _brain(sim, CaptainAI.Style.MERCHANT)
	var corsair: CaptainAI = _brain(sim, CaptainAI.Style.CORSAIR)
	sim.time = CaptainAI.LATE_START
	eq(merchant._anger(sim, "hunt"), 0.0, "el mercader empieza tranquilo")
	sim.time = CaptainAI.LATE_FULL * 2.0
	near(merchant._anger(sim, "hunt"), CaptainAI.LATE_ANGER, "al final también caza")
	eq(corsair._anger(sim, "hunt"), 0.25, "el corsario no se calma")


func test_prefers_the_leader() -> void:
	var sim: GameSim = Game.game(2)
	var ai: CaptainAI = _brain(sim, CaptainAI.Style.CORSAIR)
	for i: int in 3:
		sim.leave_orbit(sim.ships[i])
		sim.planets[i].population = 90000.0 if i == 2 else 3000.0
	eq(sim.leader(), 2, "va primero")
	ai.ship.pos = Vector2(20000.0, 20000.0)
	sim.ships[0].pos = ai.ship.pos + Vector2(4000.0, 0.0)
	sim.ships[2].pos = ai.ship.pos + Vector2(0.0, 8000.0)
	eq(ai._nearest_foe(sim), 2, "caza al líder aunque esté más lejos")
	sim.ships[2].pos = ai.ship.pos + Vector2(0.0, 12000.0)
	eq(ai._nearest_foe(sim), 0, "pero no a cualquier distancia")
	var a: PlanetState = sim.planets[0]
	var b: PlanetState = sim.planets[2]
	b.pos = a.pos
	b.shields = a.shields
	b.population = a.population
	ai.goal = CaptainAI.Goal.BOMB
	ok(ai._cost(sim, b, 2) < ai._cost(sim, a, 2), "y bombardea antes sus planetas")
