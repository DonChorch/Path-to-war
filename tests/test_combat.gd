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


func test_weapon_table_matches_base() -> void:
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
	eq(prices, PackedInt32Array([110, 230, 1000, 100000, 200000, 25000, 53000, 147000, 27000, 1500000, 22350, 37500, 12500, 25000, 3000000, 45000, 30000, 20000]), "precios")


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
	near(ship.charge, ship.max_charge() - 166.0, "gasta 166")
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
	# Un golpe fuerte puede romper un módulo: con esta semilla, no.
	sim.rng.seed = 1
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
	var credits: int = sim.ships[0].credits
	var prize: int = sim.captain_bounty(foe)
	sim.ships[0].inv[Rules.Item.TORPEDO] = 1
	sim.fire(sim.ships[0], Rules.Weapon.TORPEDO, Vector2(5000.0, 100.0))
	for i: int in 60:
		sim.tick(1.0 / 60.0)
	ok(not foe.alive, "1000 de daño sin escudo destruye")
	eq(foe.hulls, 4, "gasta un casco")
	eq(sim.ships[0].credits, credits + prize, "cobra la recompensa")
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
	sim.game_over.connect(func(winner: int, reason: StringName, _args: Dictionary) -> void: result.append_array([winner, reason]))
	sim.ships[1].hulls = 0
	sim.damage_ship(sim.ships[1], 32000, 0)
	ok(sim.ships[1].eliminated, "eliminado")
	for i: int in 11:
		sim.tick(1.0)
	eq(result, [Rules.Side.GREEN, &"no_ships"], "gana Verde")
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
	sim.fired.connect(func(id: int, _weapon: int) -> void: shots[0] += int(id < 0))
	for i: int in 30:
		ship.energy = 999.0
		sim.tick(1.0)
	eq(shots[0], 0, "no ataca a quien nunca lo orbitó")
	foe.visited |= 1
	for i: int in 200:
		ship.hulls = 5
		ship.energy = 999.0
		ship.alive = true
		sim.tick(1.0)
	ok(shots[0] > 5, "responde")
	ok(sim.ships.size() > 2, "y lanza drones")
	ok(sim.ships.size() <= 32, "con tope de naves")


func test_plague_and_cure() -> void:
	var sim: GameSim = Game.game()
	var ship: ShipState = sim.ships[0]
	var town: PlanetState = sim.planets[10]
	sim._launch(0, 0, Rules.Weapon.PLAGUE, 3000, town.pos, town.pos)
	var people: float = town.population
	sim.tick(0.001)
	near(town.plague, 3000.0, "infecta un 10 %")
	near(town.population, people, "sin matar al impactar")
	ok(town.standing[0] < 0.0, "y ofende")
	sim.leave_orbit(ship)
	ship.pos = town.pos
	ok(not sim.use_antiplague(ship), "sin rayo no cura")
	ship.inv[Rules.Item.ANTIPLAGUE] = 1
	var liking: float = town.standing[0]
	ok(sim.use_antiplague(ship), "activa el rayo")
	sim.tick(1.0)
	near(town.plague, 1500.0, "divide por 2 cada segundo")
	near(town.standing[0], liking + 500.0, "y suma afinidad")
	eq(ship.inv[Rules.Item.ANTIPLAGUE], 0, "se gasta")


func test_warp_costs_and_limits() -> void:
	var sim: GameSim = Game.game()
	var ship: ShipState = sim.ships[0]
	ok(not sim.warp(ship, Vector2.ZERO), "sin motor")
	ship.inv[Rules.Item.WARP] = 1
	ok(not sim.warp(ship, Vector2(INF, 0.0)), "destino inválido")
	ok(sim.warp(ship, Vector2(70000.0, 5.0)), "salta")
	eq(ship.pos, Vector2(4464.0, 5.0), "dentro del mundo")
	near(ship.charge, ship.max_charge() - 543.0, "gasta 543")
	ship.charge = 542.0
	ok(not sim.warp(ship, Vector2.ZERO), "sin carga")


func test_drone_life() -> void:
	var sim: GameSim = _duel()
	var ship: ShipState = sim.ships[0]
	sim.planets[1].pos = Vector2(3000.0, 3000.0)
	ok(sim._launch_drone(sim.planets[1], ship), "lanza")
	var drone: ShipState = sim.ships[2]
	near(drone.energy, 2000.0, "energía = desarrollo con tope 2000")
	eq(drone.side, Rules.Side.RED, "del bando contrario a su presa")
	var fired: Array[int] = [0]
	sim.fired.connect(func(id: int, _w: int) -> void: fired[0] += int(id == 2))
	for i: int in 1200:
		ship.energy = 999.0
		ship.inv[Rules.Item.SHIELD] = 5
		# Su propia onda también lo daña: aquí solo se mide que dispare.
		drone.energy = 2000.0
		sim.tick(0.05)
	ok(fired[0] > 3, "dispara")
	var before: int = ship.credits
	sim.damage_ship(drone, 5000, 0)
	ok(drone.eliminated, "destruido no reaparece")
	eq(ship.credits - before, 19500, "7000 + 25000/2")


func test_losing_pod_trims_reserves() -> void:
	var sim: GameSim = _duel()
	var ship: ShipState = sim.ships[0]
	ship.shields_up = false
	for i: int in 200:
		ship.inv[Rules.Item.ENERGY_POD] = 5
		ship.inv[Rules.Item.CHARGE_POD] = 5
		ship.energy = 5999.0
		ship.charge = 5999.0
		sim.damage_ship(ship, 501, 1)
		ok(ship.energy <= ship.max_energy() and ship.charge <= ship.max_charge(), "reservas dentro del máximo")


func test_barrier_only_hurts_player_on_hard() -> void:
	for level: int in [Rules.Difficulty.NORMAL, Rules.Difficulty.HARD]:
		var sim: GameSim = _duel()
		sim.config.difficulty = level
		for ship: ShipState in sim.ships:
			ship.pos = Vector2(32700.0, 100.0)
			ship.thrust = Vector2.RIGHT
		for i: int in 60:
			sim.tick(1.0 / 60.0)
		eq(sim.ships[0].alive, level != Rules.Difficulty.HARD, "jugador")
		ok(sim.ships[1].alive, "rival intacto")


func test_radar_hears_the_blow_that_takes_the_planet() -> void:
	var sim: GameSim = Game.game()
	var home: PlanetState = sim.planets[0]
	var sides: Array[int] = []
	sim.planet_hit.connect(func(id: int, _who: int) -> void: sides.append(sim.side_of(sim.planets[id])))
	sim._launch(1, 1, Rules.Weapon.NEUTRON, 32000, home.pos, home.pos)
	sim.tick(0.001)
	sim.tick(0.001)
	eq(home.empire, 0, "queda vacío de un golpe")
	eq(sides[0], Rules.Side.GREEN, "la señal llega cuando aún era tuyo")
	sim.planet_hit.disconnect(sim.planet_hit.get_connections()[0]["callable"])


func test_nuked_planet_needs_time() -> void:
	for weapon: int in [Rules.Weapon.NEUTRON, Rules.Weapon.PLASMA]:
		var nuke: bool = weapon == Rules.Weapon.NEUTRON
		var sim: GameSim = Game.game(1)
		var p: PlanetState = sim.planets[40]
		Galaxy.settle_home(p, 2, 1)
		p.population = 100.0
		p.shields = 0
		var shot := ShotState.new()
		shot.weapon = weapon
		shot.owner = 0
		sim._strike_planet(p, Catalog.WEAPONS[weapon].power, shot)
		eq(p.empire, 0, "queda vacío")
		eq(p.ruin_t, 50.0 if nuke else 0.0, "segundos de ruina")
		var ship: ShipState = sim.ships[0]
		ship.orbit = 40
		ship.pos = p.pos
		ship.colonists = 500
		eq(sim.colonize(ship, 200), not nuke, "colonizar enseguida")
		if nuke:
			eq(ship.colonists, 500, "no pierde colonos")
			for _i: int in 49:
				sim._every_second()
			ok(not sim.colonize(ship, 200), "a los 49 s todavía no")
			sim._every_second()
			ok(sim.colonize(ship, 200), "a los 50 s sí")


func test_station_shelters_only_its_own_side() -> void:
	var sim: GameSim = Game.game()
	var ship: ShipState = sim.ships[0]
	var p: PlanetState = sim.planets[ship.orbit]
	ship.inv[Rules.Item.SHIELD] = 2
	for step: Array in [[0.1, 1.0], [0.34, 1.5], [0.67, 3.0], [1.0, 4.5]]:
		p.levels.fill(Rules.SCALE * step[0])
		near(sim.shelter(ship), step[1], "desarrollo %s" % step[0])
	ship.energy = 999.0
	ship.shield_pool = Rules.SHIELD_POOL
	sim.damage_ship(ship, 1800, 1)
	near(ship.energy, 899.0, "1800 / 4,5 >> 2")
	near(ship.shield_pool, 7600.0, "la capa también se gasta 4,5 veces menos")
	ship.shields_up = false
	sim.damage_ship(ship, 100, 1)
	near(ship.energy, 799.0, "sin escudos no hay refuerzo")
	sim.ships[1].orbit = p.id
	near(sim.shelter(sim.ships[1]), 1.0, "a un rival no lo protege")
	sim.leave_orbit(ship)
	near(sim.shelter(ship), 1.0, "fuera de órbita tampoco")


func test_station_shoots_attackers() -> void:
	var sim: GameSim = Game.game()
	var home: PlanetState = sim.planets[1]
	var ship: ShipState = sim.ships[0]
	sim.leave_orbit(ship)
	ship.pos = Rules.wrap_pos(home.station_pos() + Vector2(3000.0, 0.0))
	home.levels.fill(Rules.SCALE)
	sim._station_fires(home)
	eq(sim.shots.size(), 0, "no dispara a quien nunca lo orbitó")
	home.react_every = Rules.REACT_MAX - 1.0
	sim._station_fires(home)
	eq(sim.shots.size(), 1, "si lo atacan, dispara")
	ship.stealth = true
	sim._station_fires(home)
	eq(sim.shots.size(), 1, "no ve el sigilo")
	ship.stealth = false
	for i: int in 30:
		sim._tick_shots(1.0 / 60.0)
	ok(ship.energy < ship.max_energy(), "y acierta")
	home.levels.fill(0.0)
	sim._station_fires(home)
	eq(sim.shots.size(), 0, "sin estación no dispara")


func test_detector_reveals_stealth_by_level() -> void:
	var sim: GameSim = _duel()
	var ship: ShipState = sim.ships[0]
	var foe: ShipState = sim.ships[1]
	foe.pos = Rules.wrap_pos(ship.pos + Vector2(4000.0, 0.0))
	ok(ship.sees(foe), "sin sigilo se ve")
	foe.stealth = true
	for level: int in 4:
		ship.inv[Rules.Item.DETECTOR] = level
		eq(ship.sees(foe), level >= 2, "a 4000 con nivel %d" % level)
	var shot := ShotState.new()
	shot.owner = 0
	shot.pos = foe.pos
	ok(sim._touched(shot, foe.pos, foe.pos), "descubierta, se le puede dar")
	ship.inv[Rules.Item.DETECTOR] = 0
	ok(not sim._touched(shot, foe.pos, foe.pos), "oculta, la atraviesa")


func test_leader_is_worth_more() -> void:
	var sim: GameSim = _duel()
	for side: int in 2:
		for p: PlanetState in sim.planets:
			if sim.side_of(p) == side:
				p.population = 90000.0
			elif sim.side_of(p) == 1 - side:
				p.population = 1000.0
		eq(sim.leader(), side, "va primero")
		for ship: ShipState in sim.ships:
			ship.inv.fill(0)
			ship.inv[Rules.Item.TORPEDO] = 500
			ship.worth = ship.gear()
		eq(sim.captain_bounty(sim.ships[side]), 20000, "sin equipo, solo la base; la munición no cuenta")
		for ship: ShipState in sim.ships:
			ship.inv[Rules.Item.SHIELD] = 4
			ship.worth = ship.gear()
		eq(sim.captain_bounty(sim.ships[side]), 50000, "el líder: 30 % de su equipo")
		eq(sim.captain_bounty(sim.ships[1 - side]), 30000, "el resto: 10 %")
		sim.ships[side].worth = 9999999
		eq(sim.captain_bounty(sim.ships[side]), 500000, "con tope")


func test_balance_factors() -> void:
	Balance.apply({"TORPEDO": 2.0, "PLANET_LAYER": 0.5, "HULL": 99.0, "nada": 2.0, "MINE": "x", "LASER": NAN})
	var tuned: Dictionary = Balance.pack()
	var sim: GameSim = _duel()
	var ship: ShipState = sim.ships[0]
	sim._launch(0, 0, Rules.Weapon.TORPEDO, 1000, ship.pos, ship.pos + Vector2(500.0, 0.0))
	var power: int = sim.shots.back().power
	var p: PlanetState = sim.planets[sim.captains]
	p.empire = Rules.EMPIRES
	p.shields = 3
	p.shield_heat = 0.0
	sim._strike_planet(p, 1000, sim.shots.back())
	Balance.apply({"HULL": 2.0, "SHIELD": 2.0, "RECHARGE": 2.0})
	ship.inv[Rules.Item.SHIELD] = 0
	ship.energy = 900.0
	sim.damage_ship(ship, 400, Rules.NONE)
	var energy: float = ship.energy
	ship.inv[Rules.Item.SHIELD] = 1
	ship.shield_pool = Rules.SHIELD_POOL
	sim.damage_ship(ship, 400, Rules.NONE)
	var pool: float = ship.shield_pool
	ship.charge = 0.0
	ship.regenerate(1.0)
	Balance.apply()
	eq(tuned, {"TORPEDO": 2.0, "PLANET_LAYER": 0.5, "HULL": Balance.HIGHEST}, "solo valores válidos y acotados")
	eq(power, 2000, "torpedo al doble")
	near(p.shield_heat, 2000.0, "la capa aguanta la mitad")
	near(energy, 900.0 - 200.0 * ship.race.damage, "el casco aguanta el doble", 1.0)
	near(pool, Rules.SHIELD_POOL - 200.0, "el escudo aguanta el doble")
	near(ship.charge, Rules.CHARGE_REGEN * 2.0 * ship.race.regen, "recarga el doble")
	eq(Balance.pack(), {}, "sin datos vuelve a ×1")
	for weapon: int in Rules.Weapon.values():
		eq(Balance.Part.keys()[weapon], Rules.Weapon.keys()[weapon], "mismo orden que las armas")


func _mine(sim: GameSim, side: int, at: Vector2) -> ShotState:
	sim._launch(side, side, Rules.Weapon.MINE, 2000, at, at)
	var mine: ShotState = sim.shots.back()
	mine.armed = true
	mine.life = Rules.MINE_LIFE
	return mine


func test_mine_slows_what_it_hits() -> void:
	var sim: GameSim = _duel()
	var ship: ShipState = sim.ships[0]
	ship.inv[Rules.Item.SHIELD] = 5
	var fast: float = ship.speed_limit()
	_mine(sim, 1, ship.pos + Vector2(300.0, 0.0))
	sim.tick(1.0 / 60.0)
	eq(sim.shots.size(), 0, "estalla")
	near(ship.speed_limit(), fast * Rules.MINE_PACE, "frenada aun con escudos")
	eq(sim.ships[1].slow_t, 0.0, "la que está lejos no")
	ship.vel = Vector2(fast * Rules.SPEED_UNIT, 0.0)
	ship.thrust = Vector2.RIGHT
	for i: int in 60:
		sim.tick(1.0 / 60.0)
	ok(ship.notch() < fast * 0.55, "pierde la velocidad que traía")
	for i: int in 200:
		sim.tick(1.0 / 60.0)
	near(ship.speed_limit(), fast, "a los 4 s la recupera")


func test_mines_can_be_destroyed() -> void:
	var sim: GameSim = _duel()
	var ship: ShipState = sim.ships[0]
	sim.ships[1].pos = Vector2(100.0, 9000.0)
	var ended: Array[int] = []
	sim.shot_ended.connect(func(id: int) -> void: ended.append(id))
	var own: ShotState = _mine(sim, 0, ship.pos + Vector2(1500.0, 0.0))
	var near_foe: ShotState = _mine(sim, 1, ship.pos + Vector2(3000.0, 60.0))
	var chained: ShotState = _mine(sim, 1, ship.pos + Vector2(3450.0, 60.0))
	var apart: ShotState = _mine(sim, 1, ship.pos + Vector2(4400.0, 60.0))
	sim.fire(ship, Rules.Weapon.LASER, ship.pos + Vector2(5000.0, 0.0))
	for i: int in 60:
		sim.tick(1.0 / 60.0)
	ok(sim.shots.has(own), "el disparo pasa sobre las minas propias")
	ok(ended.has(near_foe.id) and ended.has(chained.id), "destruye la que toca y la de al lado")
	eq(ended.size(), 3, "cada una estalla una sola vez, más el disparo")
	ok(sim.shots.has(apart), "la separada sigue")
	eq(ship.slow_t, 0.0, "desde lejos no afecta a quien dispara")
	sim._launch(0, 0, Rules.Weapon.PLAGUE, 3000, apart.pos, apart.pos)
	sim.tick(1.0 / 60.0)
	ok(sim.shots.has(apart), "la plaga no las toca")
