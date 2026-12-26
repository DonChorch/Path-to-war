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
	ai.ship.inv[Rules.Item.SHIELD] = 3
	ok(not ai._ready_for_war(sim), "paz inicial")
	sim.time = 181.0
	ok(ai._ready_for_war(sim), "después, guerra")
