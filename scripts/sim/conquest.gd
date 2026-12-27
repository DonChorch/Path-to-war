class_name Conquest
extends RefCounted
## «Conquista»: la nave nodriza rival y dos planetas suyos, en el orden de una campaña de verdad. Las reglas son las de siempre.


static func start(sim: GameSim) -> void:
	Drill.start(sim, Missions.CONQUEST)
	for i: int in 2:
		_settle(sim, i)
	begin(sim)


## Al empezar un paso: repara la nave y deja el blanco como lo pide el libreto.
static func begin(sim: GameSim) -> void:
	var ship: ShipState = sim.ships[0]
	ship.energy = ship.max_energy()
	ship.charge = ship.max_charge()
	var foe: ShipState = rival(sim)
	var p: PlanetState = sim.planets[planet(sim)] if planet(sim) != Rules.NONE else null
	match Missions.LIST[sim.mission]["icon"]:
		&"enemy":
			if foe != null:
				sim.leave_orbit(foe)
				foe.pos = _arena(sim)
				foe.vel = Vector2.ZERO
				foe.inv[Rules.Item.SHIELD] = Rules.DUEL_SHIELDS
				foe.inv[Rules.Item.TORPEDO] = Rules.DUEL_TORPEDOES
				foe.inv[Rules.Item.ENERGY_POD] = Rules.DUEL_PODS
				foe.energy = foe.max_energy()
		&"plasma":
			p.shields = 1
			p.shield_heat = 0.0
			p.population = minf(p.population, Rules.SIEGE_PEOPLE)
		&"colonists":
			p.ruin_t = 0.0
		&"antiplague":
			p.plague = maxf(p.plague, Rules.DUMMY_PLAGUE)
		&"neutron":
			# Lo poco que queda no se ve: el cartel no puede decir «plaga» en un planeta que se dio por curado.
			_prey(sim, 0).plague = 0.0
			p.shields = 0
			p.population = minf(p.population, Rules.NUKE_PEOPLE)


## En cada instante: munición, y que nadie más se meta con los planetas del curso.
static func prepare(sim: GameSim) -> void:
	Drill.supply(sim)
	var foe: ShipState = rival(sim)
	if foe == null:
		return
	# Si no, colonizaría el planeta vacío antes que el jugador.
	foe.colonists = 0
	for i: int in 2:
		_prey(sim, i).fleet_t = maxf(_prey(sim, i).fleet_t, 1.0)
	var step: Dictionary = Missions.LIST[sim.mission]
	match step["icon"]:
		&"enemy":
			# Es un duelo: la flota de la base no se mete.
			var home: PlanetState = sim.planets[sim.ships[0].home]
			home.fleet_t = maxf(home.fleet_t, 1.0)
			_duel(sim, foe)
		&"plague":
			if _prey(sim, 0).empire != foe.empire:
				_settle(sim, 0)
		&"colonists":
			sim.ships[0].colonists = maxi(sim.ships[0].colonists, Rules.SIEGE_CREW)
		&"antiplague":
			# La colonia recién fundada no se muere mientras llega la cura.
			_prey(sim, 0).population = maxf(_prey(sim, 0).population, Rules.MIN_COLONY)
		&"neutron":
			if _prey(sim, 1).empire != foe.empire and _prey(sim, 1).ruin_t <= 0.0:
				_settle(sim, 1)


## La nodriza espera en su lugar y pelea cuando el jugador se acerca, sin escapar a reparar.
static func _duel(sim: GameSim, foe: ShipState) -> void:
	for brain: CaptainAI in sim.brains:
		if brain.ship != foe or not foe.alive:
			continue
		if sim.ships[0].alive and Rules.delta(foe.pos, sim.ships[0].pos).length() < Rules.AIM_RANGE:
			brain.state = CaptainAI.State.FIGHT
			brain.target = 0
			brain._clock = CaptainAI.FIGHT_TIME
		else:
			brain.state = CaptainAI.State.IDLE
			brain._wait = 1.0
			foe.thrust = Vector2.ZERO


static func met(sim: GameSim, step: Dictionary, name: StringName, args: Array) -> bool:
	# Sin un rival en guerra no hay a quién conquistar: se da por cumplida.
	var foe: ShipState = rival(sim)
	if foe == null:
		return true
	match step["icon"]:
		&"enemy":
			return name == &"mother_down" and args[0] == foe.id
		&"plague":
			return name == &"strike" and args[0] == Rules.Weapon.PLAGUE and args[1] == planet(sim)
		&"plasma":
			return _prey(sim, 0).empire == 0
		&"colonists":
			return name == &"colonize" and sim.ships[0].orbit == planet(sim)
		&"antiplague":
			return Drill.cured(sim)
		&"neutron":
			return _prey(sim, 1).ruin_t > 0.0
	return false


## Capitán rival, o `null`.
static func rival(sim: GameSim) -> ShipState:
	var from: PlanetState = Missions.raid_base(sim)
	return sim.ships[sim.head_of(sim.side_of(from))] if from != null else null


static func spot(sim: GameSim) -> Vector2:
	var foe: ShipState = rival(sim)
	return foe.pos if Missions.LIST[sim.mission]["icon"] == &"enemy" and foe != null and foe.alive else Vector2.INF


static func planet(sim: GameSim) -> int:
	return _prey(sim, Missions.LIST[sim.mission]["prey"]).id if Missions.LIST[sim.mission].has("prey") else Rules.NONE


## Los dos planetas del curso: los más cercanos a la base que no son la de nadie. Dependen solo del mapa.
static func _prey(sim: GameSim, i: int) -> PlanetState:
	var homes: Array = range(sim.captains).map(func(c: int) -> int: return sim.ships[c].home)
	var home: Vector2 = sim.planets[sim.ships[0].home].pos
	var free: Array[PlanetState] = sim.planets.filter(func(p: PlanetState) -> bool: return p.id not in homes)
	free.sort_custom(func(a: PlanetState, b: PlanetState) -> bool: return Rules.delta(home, a.pos).length_squared() < Rules.delta(home, b.pos).length_squared())
	return free[i]


## Colonia rival chica: sin estación y sin flota.
static func _settle(sim: GameSim, i: int) -> void:
	var foe: ShipState = rival(sim)
	if foe == null:
		return
	var p: PlanetState = _prey(sim, i)
	p.clear_society()
	p.empire = foe.empire
	p.standing[foe.side] = Rules.MAX_AFFINITY
	p.population = Rules.PREY_PEOPLE
	p.levels.fill(Rules.LEVEL)
	p.visited |= 1
	sim.planet_changed.emit(p.id)


## Lejos de la base, para que su estación no gane la pelea sola, y en medio de un sector: las naves de la IA no disparan de uno a otro.
static func _arena(sim: GameSim) -> Vector2:
	var home: Vector2 = sim.planets[sim.ships[0].home].pos
	var at: Vector2 = Rules.wrap_pos(home + Rules.delta(Missions.raid_base(sim).pos, home).normalized() * Rules.DUEL_RANGE)
	return ((at / Rules.SECTOR).floor() + Vector2(0.5, 0.5)) * Rules.SECTOR
