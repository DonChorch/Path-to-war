class_name Drill
extends RefCounted
## «Práctica de armas»: pone los blancos de cada paso y repone lo que se gasta. El resto son las reglas de siempre.


## Equipo para empezar, sin pasar por la tienda.
static func start(sim: GameSim, mission: int = Missions.DRILL) -> void:
	var ship: ShipState = sim.ships[0]
	sim.mission = mission
	ship.inv[Rules.Item.SHIELD] = 3
	ship.inv[Rules.Item.ENERGY_POD] = 2
	ship.inv[Rules.Item.CHARGE_POD] = 3
	ship.energy = ship.max_energy()
	ship.charge = ship.max_charge()


## Al empezar un paso: el blanco como lo pide el libreto.
static func begin(sim: GameSim) -> void:
	var step: Dictionary = Missions.LIST[sim.mission]
	var dummy: ShipState = _dummy(sim)
	if dummy != null:
		_dress(dummy, step)
	# Encendidos gastan la carga, y en sigilo el primer disparo solo te descubre.
	sim.ships[0].set_stealth(false)
	sim.ships[0].scream = false
	var p: int = planet(sim)
	if p == Rules.NONE:
		return
	sim.planets[p].population = maxf(sim.planets[p].population, Rules.DUMMY_PEOPLE)
	match step["icon"]:
		&"scream":
			sim.planets[p].shields = Rules.DUMMY_SHIELDS
		&"plasma":
			sim.planets[p].shields = 1
			sim.planets[p].shield_heat = 0.0


## Repone lo que se usa y lo que se pierde con la nave: al reaparecer queda la mitad. Devuelve el artículo del paso.
static func supply(sim: GameSim) -> int:
	var step: Dictionary = Missions.LIST[sim.mission]
	var ship: ShipState = sim.ships[0]
	var weapon: int = step.get("weapon", Rules.NONE)
	var item: int = Catalog.WEAPONS[weapon].ammo if weapon != Rules.NONE else step.get("item", Rules.NONE)
	if item >= 0:
		ship.inv[item] = maxi(ship.inv[item], mini(5, Catalog.ITEMS[item].max_carry) if weapon != Rules.NONE else 1)
	if not ship.alive:
		ship.hulls = Rules.START_HULLS
		ship.inv[Rules.Item.SHIELD] = 6
		ship.inv[Rules.Item.ENERGY_POD] = 4
		ship.inv[Rules.Item.CHARGE_POD] = 6
	return item


## En cada instante: que nunca falte el blanco ni la munición.
static func prepare(sim: GameSim) -> void:
	var step: Dictionary = Missions.LIST[sim.mission]
	var item: int = supply(sim)
	var target: int = planet(sim)
	if target != Rules.NONE:
		# Sin rencor: a los pocos impactos se iría con el rival y dejaría de ser el blanco.
		sim.planets[target].standing.fill(0.0)
		for side: int in sim.sides:
			sim.empire_standing[sim.planets[target].empire * Rules.CAPTAINS + side] = 0.0
	var from: PlanetState = Missions.raid_base(sim)
	var dummy: ShipState = _dummy(sim)
	if step.has("ship") and from != null:
		if dummy == null:
			dummy = sim._new_helper(from, sim.side_of(from))
			if dummy == null:
				return
			dummy.dummy = true
			dummy.pos = _place(sim, 0.0)
			dummy.prey = 0
			# Nunca piensa: no persigue ni dispara.
			dummy.think_t = INF
			_dress(dummy, step)
			sim.helper_added.emit(dummy.id)
		dummy.energy = Rules.DUMMY_ENERGY
		_circle(sim, dummy, step.has("moves"))
	elif dummy != null:
		sim.retire(dummy)
	if item == Rules.Item.DETECTOR and from != null and _mine(sim) == null:
		sim._launch(sim.head_of(sim.side_of(from)), sim.side_of(from), Rules.Weapon.MINE, Catalog.WEAPONS[Rules.Weapon.MINE].power, _place(sim, 0.9), _place(sim, 0.9))
		var mine: ShotState = sim.shots.back()
		mine.armed = true
		mine.life = INF


static func _dress(dummy: ShipState, step: Dictionary) -> void:
	dummy.inv[Rules.Item.SHIELD] = int(step.has("shield"))
	dummy.shield_pool = Rules.SHIELD_POOL


## Vueltas parejas alrededor de un punto: siempre pasa por el mismo camino. `fuel_t` guarda cuándo arrancó.
static func _circle(sim: GameSim, dummy: ShipState, moves: bool) -> void:
	var start: Vector2 = _place(sim, 0.0)
	if not moves:
		dummy.pos = start
		dummy.fuel_t = sim.time
		return
	var angle: float = (sim.time - dummy.fuel_t) * Rules.DUMMY_TURN
	dummy.pos = Rules.wrap_pos(start + (Vector2.from_angle(angle) - Vector2.RIGHT) * Rules.DUMMY_ORBIT)
	dummy.vel = Vector2.from_angle(angle + PI / 2.0) * Rules.DUMMY_TURN * Rules.DUMMY_ORBIT
	dummy.heading = dummy.vel.angle()


static func met(sim: GameSim, step: Dictionary, name: StringName, args: Array) -> bool:
	var ship: ShipState = sim.ships[0]
	# Sin un rival en guerra, o sin un neutral habitado, no hay blanco: se da por cumplida.
	if (step.has("planet") and planet(sim) == Rules.NONE) or (not step.has("planet") and step.get("item", Rules.NONE) not in [Rules.Item.STEALTH, Rules.Item.WARP] and Missions.raid_base(sim) == null):
		return true
	if step.has("weapon"):
		if step.has("planet"):
			return name == &"strike" and args[0] == step["weapon"] and args[1] != ship.home and (not step.has("shield") or sim.planets[args[1]].shields == 0)
		if name != &"hit" or args[0] != step["weapon"] or not sim.ships[args[1]].dummy:
			return false
		return not step.has("shield") or sim.ships[args[1]].inv[Rules.Item.SHIELD] == 0
	match step["item"]:
		Rules.Item.DETECTOR:
			return name == &"mine_gone"
		Rules.Item.STEALTH:
			return ship.hidden()
		Rules.Item.WARP:
			return name == &"warp"
		Rules.Item.SCREAM:
			return ship.scream and _beside(sim)
	return false


## Planeta de prueba: el neutral habitado más cercano a la base. NONE si el paso no lo usa o no queda ninguno.
static func planet(sim: GameSim) -> int:
	if not Missions.LIST[sim.mission].has("planet"):
		return Rules.NONE
	var home: Vector2 = sim.planets[sim.ships[0].home].pos
	var best: float = INF
	var found: int = Rules.NONE
	for p: PlanetState in sim.planets:
		var distance: float = Rules.delta(home, p.pos).length()
		if p.empire > sim.captains and sim.side_of(p) == Rules.NONE and distance < best:
			best = distance
			found = p.id
	return found


static func spot(sim: GameSim) -> Vector2:
	var dummy: ShipState = _dummy(sim)
	if dummy != null and Missions.LIST[sim.mission].has("ship"):
		return dummy.pos
	var mine: ShotState = _mine(sim) if Missions.LIST[sim.mission].get("item", Rules.NONE) == Rules.Item.DETECTOR else null
	return mine.pos if mine != null else Vector2.INF


static func _dummy(sim: GameSim) -> ShipState:
	for ship: ShipState in sim.ships:
		if ship.alive and ship.dummy:
			return ship
	return null


## La mina de la práctica no vence: así se distingue de las demás.
static func _mine(sim: GameSim) -> ShotState:
	for shot: ShotState in sim.shots:
		if shot.life == INF:
			return shot
	return null


## Cerca de la base, del lado opuesto al rival para que no salga a defender.
static func _place(sim: GameSim, turn: float) -> Vector2:
	var home: Vector2 = sim.planets[sim.ships[0].home].pos
	var from: PlanetState = Missions.raid_base(sim)
	return Rules.wrap_pos(home + Rules.delta(from.pos, home).normalized().rotated(turn) * Rules.DUMMY_RANGE)


static func cured(sim: GameSim) -> bool:
	return sim.ships[0].beam_t > 0.0 and _beside(sim) and sim.planets[Missions.target(sim)].plague < Rules.DUMMY_CURED


static func _beside(sim: GameSim) -> bool:
	return Rules.sector(sim.ships[0].pos) == Rules.sector(sim.planets[Missions.target(sim)].pos)
