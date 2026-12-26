extends TestCase
## Armas, escudos, disparos, destrucción y reaparición.

const Game: GDScript = preload("res://tests/test_galaxy.gd")


## Dos capitanes en mitad de ninguna parte, lejos de planetas.
func _duel() -> GameSim:
	var sim: GameSim = Game.game()
	for i: int in 2:
		sim.leave_orbit(sim.ships[i])
		sim.ships[i].pos = Vector2(100.0 + i * 2000.0, 100.0)
	return sim


func test_weapon_table_matches_original() -> void:
	var powers: PackedInt32Array = []
	var speeds: PackedFloat32Array = []
	for def: WeaponDef in Catalog.WEAPONS:
		powers.append(def.power)
		speeds.append(def.speed)
	eq(powers, PackedInt32Array([500, 1000, 2000, 4000, 32000, 3000]), "potencias")
	eq(speeds, PackedFloat32Array([9216.0, 4608.0, 4608.0, 4608.0, 4608.0, 1152.0]), "velocidades")
	var prices: PackedInt32Array = []
	for def: ItemDef in Catalog.ITEMS:
		prices.append(def.price)
	eq(prices, PackedInt32Array([110, 230, 1000, 100000, 200000, 25000, 53000, 147000, 27000, 1500000, 22350, 37500, 12500, 25000, 3000000]), "precios")


func test_blast_falloff() -> void:
	var o := Vector2(500.0, 500.0)
	eq(Rules.blast(1000, o, o), 1000, "en el centro, sin dividir por cero")
	eq(Rules.blast(1000, o, o + Vector2(181.0, 0.0)), 1000, "daño pleno a 181")
	eq(Rules.blast(1000, o, o + Vector2(512.0, 0.0)), 125, "512² >> 15 = 8")
	eq(Rules.blast(32000, o, o + Vector2(1000.0, 0.0)), 0, "fuera de la caja")


func test_fire_costs_and_edges() -> void:
	var sim: GameSim = _duel()
	var ship: ShipState = sim.ships[0]
	ok(sim.fire(ship, Rules.Weapon.LASER, Vector2(5000.0, 100.0)), "láser")
	near(ship.charge, 833.0, "gasta 166")
	ok(not sim.fire(ship, Rules.Weapon.LASER, Vector2(5000.0, 100.0)), "cadencia")
	ok(not sim.fire(ship, Rules.Weapon.TORPEDO, Vector2.ZERO), "sin munición")
	ship.inv[Rules.Item.TORPEDO] = 1
	ok(sim.fire(ship, Rules.Weapon.TORPEDO, Vector2(5000.0, 100.0)), "torpedo")
	eq(ship.inv[Rules.Item.TORPEDO], 0, "gasta munición")
	ok(not sim.fire(ship, -1, Vector2.ZERO), "arma inválida")
	ok(not sim.fire(ship, 6, Vector2.ZERO), "arma inválida")
	ok(not sim.fire(ship, 0, Vector2(NAN, 0.0)), "objetivo inválido")
	ship.cooldowns.fill(0.0)
	ship.charge = 166.0
	ok(not sim.fire(ship, 0, Vector2.ZERO), "sin carga suficiente")
	ship.charge = 900.0
	ship.set_stealth(true)
	ok(not sim.fire(ship, 0, Vector2.ZERO), "en sigilo no dispara")
	ok(not ship.stealth, "pero lo desactiva")


func test_shield_math() -> void:
	var sim: GameSim = _duel()
	var ship: ShipState = sim.ships[0]
	ship.inv[Rules.Item.ENERGY_POD] = 5
	ship.energy = 5999.0
	ship.inv[Rules.Item.SHIELD] = 3
	sim.damage_ship(ship, 4000, 1)
	near(ship.energy, 5499.0, "4000 >> 3")
	near(ship.shield_pool, 4000.0, "la capa absorbe el daño íntegro")
	sim.damage_ship(ship, 4001, 1)
	eq(ship.inv[Rules.Item.SHIELD], 2, "la capa revienta")
	near(ship.shield_pool, 8000.0, "y se rellena")
	sim.damage_ship(ship, 19, 1)
	near(ship.energy, 4999.0, "menos de 20 se ignora")
	sim.ships[1].scream = true
	eq(sim.effective_layers(ship), 1, "disruptor en el sector")
	ship.scream = true
	eq(sim.effective_layers(ship), 0, "se acumula")
	ship.scream = false
	sim.ships[1].pos.x += 9000.0
	eq(sim.effective_layers(ship), 2, "fuera del sector no afecta")
	ship.shields_up = false
	eq(sim.effective_layers(ship), 0, "bajados")


func test_torpedo_hits_and_mine_arms() -> void:
	var sim: GameSim = _duel()
	var foe: ShipState = sim.ships[1]
	foe.inv[Rules.Item.SHIELD] = 0
	foe.energy = 999.0
	foe.hulls = 5
	sim.ships[0].inv[Rules.Item.TORPEDO] = 1
	sim.fire(sim.ships[0], Rules.Weapon.TORPEDO, Vector2(5000.0, 100.0))
	for i: int in 60:
		sim.tick(1.0 / 60.0)
	ok(not foe.alive, "1000 de daño sin escudo destruye")
	eq(foe.hulls, 4, "gasta un casco")
	ok(sim.ships[0].credits >= 520000, "recompensa mínima 500000")
	for i: int in 180:
		sim.tick(1.0 / 60.0)
	ok(foe.alive and foe.orbit == foe.home, "reaparece en su base")
	eq(foe.inv[Rules.Item.SHIELD], 1, "con un escudo")
	sim.ships[0].inv[Rules.Item.MINE] = 1
	sim.fire(sim.ships[0], Rules.Weapon.MINE, Vector2(4000.0, 100.0))
	for i: int in 120:
		sim.tick(1.0 / 60.0)
	eq(sim.shots.size(), 1, "la mina espera")
	ok(sim.shots[0].armed, "armada")
	sim.leave_orbit(foe)
	foe.pos = Vector2(4200.0, 100.0)
	sim.tick(1.0 / 60.0)
	eq(sim.shots.size(), 0, "estalla por contacto")


func test_last_hull_ends_game() -> void:
	var sim: GameSim = _duel()
	var result: Array = []
	sim.game_over.connect(func(winner: int, reason: String) -> void: result.append_array([winner, reason]))
	sim.ships[1].hulls = 0
	sim.damage_ship(sim.ships[1], 32000, 0)
	ok(sim.ships[1].eliminated, "eliminado")
	for i: int in 11:
		sim.tick(1.0)
	eq(result, [Rules.Side.GREEN, "sin naves"], "gana Verde")
	var stamp: float = sim.time
	sim.tick(1.0)
	eq(sim.time, stamp, "la partida terminada no avanza")


func test_respawn_inventory_by_difficulty() -> void:
	for level: int in [Rules.Difficulty.NORMAL, Rules.Difficulty.HARD]:
		var sim: GameSim = _duel()
		sim.config.difficulty = level
		var ship: ShipState = sim.ships[0]
		ship.inv[Rules.Item.TORPEDO] = 100
		ship.inv[Rules.Item.WARP] = 1
		ship.cargo = 500.0
		sim.damage_ship(ship, 32000, 1)
		for i: int in 4:
			sim.tick(1.0)
		var hard: bool = level == Rules.Difficulty.HARD
		eq(ship.inv[Rules.Item.TORPEDO], 0 if hard else 50, "munición")
		eq(ship.inv[Rules.Item.WARP], 0 if hard else 1, "equipo especial")
		near(ship.cargo, 0.0, "bodega perdida")


func test_hostile_planet_fights_back() -> void:
	var sim: GameSim = Game.game()
	var foe: PlanetState = sim.planets[1]
	var ship: ShipState = sim.ships[0]
	sim.leave_orbit(ship)
	ship.pos = Rules.wrap_pos(foe.pos + Vector2(900.0, 0.0))
	var shots: Array[int] = [0]
	sim.fired.connect(func(id: int, _weapon: int) -> void: shots[0] += int(id == Rules.NONE))
	for i: int in 30:
		ship.energy = 999.0
		sim.tick(1.0)
	eq(shots[0], 0, "no ataca a quien nunca lo orbitó")
	foe.visited |= 1
	for i: int in 200:
		ship.energy = 999.0
		ship.alive = true
		sim.tick(1.0)
	ok(shots[0] > 5, "responde")
	ok(sim.ships.size() > 2, "y lanza drones")
	ok(sim.ships.size() <= 32, "con tope de naves")
