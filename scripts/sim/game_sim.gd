class_name GameSim
extends RefCounted
## Partida completa sin nodos: se avanza con `tick(dt)` y se le dan órdenes.
## Las señales están descritas en docs/RULEBOOK.md §9.

signal exploded(pos: Vector2, weapon: int, power: int)
signal fired(ship_id: int, weapon: int)
signal ship_hit(ship_id: int, damage: int, shield_lost: bool)
signal ship_destroyed(ship_id: int, killer_id: int)
signal ship_respawned(ship_id: int)
signal planet_hit(planet_id: int, attacker_id: int)
signal planet_changed(planet_id: int)
signal notice(text: String, kind: StringName)
signal game_over(winner_side: int, reason: String)

## Sorteo de respuesta planetaria: 20 casos, los que faltan son drones.
const PLANET_ARMS: PackedInt32Array = [0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4]

var config: MatchConfig
var rng := RandomNumberGenerator.new()
var time: float = 0.0
var over: bool = false
var ships: Array[ShipState] = []
var planets: Array[PlanetState] = []
var shots: Array[ShotState] = []
## Índice por imperio; el 0 no se usa.
var empire_affinity: PackedFloat32Array = []
var treasury: PackedFloat64Array = []
var brains: Array[CaptainAI] = []
var captains: int
var _seconds: int = 0


func _init(match_config: MatchConfig) -> void:
	config = match_config
	captains = clampi(config.rivals, 1, Rules.CAPTAINS - 1) + 1
	rng.seed = config.seed_value
	planets = Galaxy.generate(rng, captains)
	empire_affinity.resize(Rules.EMPIRES + 1)
	treasury.resize(Rules.EMPIRES + 1)
	for i: int in captains:
		var ship := ShipState.new()
		ship.id = i
		ship.side = Rules.Side.GREEN if i == 0 else Rules.Side.RED
		ship.empire = i + 1
		ship.home = i
		ships.append(ship)
		Galaxy.settle_home(planets[i], ship.empire, ship.side)
		empire_affinity[ship.empire] = Rules.MAX_AFFINITY * Rules.side_sign(ship.side)
		treasury[ship.empire] = 100000.0
		_dock(ship, planets[i])
		if i > 0 or config.player_is_bot:
			brains.append(CaptainAI.new(ship, config.styles[i]))
	for p: PlanetState in planets:
		if p.empire > captains:
			treasury[p.empire] += p.population * 6.0


func tick(dt: float) -> void:
	if over or dt <= 0.0:
		return
	time += dt
	for brain: CaptainAI in brains:
		brain.think(self, dt)
	for ship: ShipState in ships.duplicate():
		if ship.alive:
			_tick_ship(ship, dt)
		elif not ship.eliminated:
			ship.respawn_t -= dt
			if ship.respawn_t <= 0.0:
				_respawn(ship)
	_tick_shots(dt)
	while _seconds < int(time) and not over:
		_seconds += 1
		_every_second()
		if _seconds % Rules.PLANET_TURN == 0:
			for p: PlanetState in planets:
				if p.empire > 0:
					_planet_turn(p)
			if _seconds % Rules.TAX_TURN == 0:
				_collect_taxes()
			_check_end()


# --- Consultas ---------------------------------------------------------------

func total_affinity(p: PlanetState) -> float:
	return 0.0 if p.empire == 0 else p.affinity + empire_affinity[p.empire] / 4.0


## Bando del planeta, o `Rules.NONE` si está indeciso o vacío.
func side_of(p: PlanetState) -> int:
	var value: float = total_affinity(p)
	if value >= Rules.ALIGNED:
		return Rules.Side.GREEN
	return Rules.Side.RED if value <= -Rules.ALIGNED else Rules.NONE


## Capitán cuyo imperio posee el planeta, o `Rules.NONE`.
func owner_of(p: PlanetState) -> int:
	return p.empire - 1 if p.empire > 0 and p.empire <= captains else Rules.NONE


func hostile_to(ship: ShipState, p: PlanetState) -> bool:
	return side_of(p) == 1 - ship.side


func trades_with(ship: ShipState, p: PlanetState) -> bool:
	return p.empire > 0 and not hostile_to(ship, p)


func docked_planet(ship: ShipState) -> PlanetState:
	return planets[ship.orbit] if ship.alive and ship.orbit >= 0 else null


## Planeta cuya caja de órbita contiene el punto.
func planet_at(pos: Vector2) -> PlanetState:
	for p: PlanetState in planets:
		if Rules.in_box(p.pos, pos, p.reach()):
			return p
	return null


func effective_layers(ship: ShipState) -> int:
	return ship.layers() >> _screams_in(Rules.sector(ship.pos)) if ship.layers() > 0 else 0


## ¿Cruzar de cuadrante destruiría ahora mismo esta nave?
func barrier_kills(ship: ShipState) -> bool:
	return _barrier_active(ship) and Rules.BARRIER_DAMAGE >> effective_layers(ship) >= int(ship.energy)


func score(side: int) -> float:
	var sum: float = 0.0
	for p: PlanetState in planets:
		if side_of(p) == side:
			sum += p.population + p.development() / 4.0 + Rules.SCORE_PER_PLANET
	return sum


func count_planets(side: int) -> int:
	var count: int = 0
	for p: PlanetState in planets:
		count += int(side_of(p) == side)
	return count


# --- Órdenes -----------------------------------------------------------------

func fire(ship: ShipState, weapon: int, target: Vector2) -> bool:
	if weapon < 0 or weapon >= Catalog.WEAPONS.size() or not target.is_finite():
		return false
	if not ship.alive or ship.mining or ship.cooldowns[weapon] > 0.0:
		return false
	if ship.stealth or ship.stealth_t > 0.0:
		ship.set_stealth(false)
		return false
	var def: WeaponDef = Catalog.WEAPONS[weapon]
	if not ship.is_drone:
		if ship.charge <= Rules.SHOT_COST or (def.ammo >= 0 and ship.inv[def.ammo] <= 0):
			return false
		ship.charge -= Rules.SHOT_COST
		if def.ammo >= 0:
			ship.inv[def.ammo] -= 1
	ship.cooldowns[weapon] = def.cooldown
	_launch(ship.id, ship.side, weapon, def.power, ship.pos, target)
	fired.emit(ship.id, weapon)
	return true


func enter_orbit(ship: ShipState) -> bool:
	if not ship.alive or ship.orbit >= 0:
		return false
	var p: PlanetState = planet_at(ship.pos)
	if p == null:
		return false
	_dock(ship, p)
	return true


func leave_orbit(ship: ShipState) -> void:
	ship.orbit = Rules.NONE
	ship.mining = false


func set_mining(ship: ShipState, on: bool) -> bool:
	var p: PlanetState = docked_planet(ship)
	if on and (p == null or p.empire > 0 or p.resources < 1.0 or ship.cargo >= ship.max_cargo()):
		return false
	ship.mining = on
	return true


## Vende todo el mineral que el imperio pueda pagar. Devuelve los créditos.
func sell_ore(ship: ShipState) -> int:
	var p: PlanetState = docked_planet(ship)
	if p == null or not trades_with(ship, p) or ship.cargo < 1.0:
		return 0
	var price: int = Rules.ore_price(p.resources)
	var tons: float = floorf(minf(ship.cargo, treasury[p.empire] * 100.0 / price))
	var income: int = int(tons * price / 100.0)
	if income <= 0:
		return 0
	treasury[p.empire] -= income
	ship.cargo -= tons
	p.resources = minf(p.resources + tons, Rules.MAX_RESOURCES)
	_add_credits(ship, income)
	if p.distress:
		p.distress = false
		sway(p, ship.side, 100.0)
	return income


func buy(ship: ShipState, item: int, amount: int = 1) -> bool:
	var p: PlanetState = docked_planet(ship)
	if p == null or not trades_with(ship, p) or amount <= 0 or item < 0 or item >= Catalog.ITEMS.size():
		return false
	var def: ItemDef = Catalog.ITEMS[item]
	var cost: int = def.price * amount
	var owned: int = ship.hulls if item == Rules.Item.HULL else ship.inv[item]
	if amount > def.max_carry or p.stock[item] < amount or ship.credits < cost or owned + amount > def.max_carry:
		return false
	ship.credits -= cost
	p.stock[item] -= amount
	treasury[p.empire] += cost * 2.0
	if item == Rules.Item.HULL:
		ship.hulls += amount
	else:
		ship.inv[item] += amount
	return true


## Mejora una categoría del planeta. Devuelve lo realmente invertido.
func invest(ship: ShipState, category: int, amount: int) -> int:
	var p: PlanetState = docked_planet(ship)
	if p == null or not trades_with(ship, p) or ship.loan > 0 or category < 0 or category >= p.levels.size():
		return 0
	var spent: int = mini(mini(amount, ship.credits), int(Rules.SCALE - p.levels[category]))
	if spent <= 0:
		return 0
	p.levels[category] += spent
	treasury[p.empire] += spent * 0.9
	ship.credits -= spent
	ship.invested += spent
	sway(p, ship.side, spent / 10.0)
	return spent


func colonize(ship: ShipState, amount: int) -> bool:
	var p: PlanetState = docked_planet(ship)
	if p == null or amount < Rules.MIN_COLONY or amount > ship.colonists:
		return false
	if p.empire != 0 and p.empire != ship.empire:
		return false
	ship.colonists -= amount
	p.population = minf(p.population + amount, Rules.MAX_POPULATION)
	p.plague = maxf(p.plague, (p.plague + ship.plague) / 2.0)
	if p.empire == 0:
		p.empire = ship.empire
		p.affinity = Rules.ALIGNED * Rules.side_sign(ship.side)
		planet_changed.emit(p.id)
	return true


func borrow(ship: ShipState) -> bool:
	if docked_planet(ship) == null or ship.loan + Rules.LOAN_STEP > ship.invested:
		return false
	ship.loan += Rules.LOAN_STEP
	_add_credits(ship, Rules.LOAN_STEP)
	return true


func repay(ship: ShipState) -> bool:
	if docked_planet(ship) == null or ship.loan <= 0 or ship.credits < Rules.LOAN_STEP:
		return false
	ship.loan -= Rules.LOAN_STEP
	ship.credits -= Rules.LOAN_STEP
	return true


func toggle_stealth(ship: ShipState) -> bool:
	if not ship.alive or ship.inv[Rules.Item.STEALTH] == 0 or (not ship.stealth and ship.charge < Rules.DEVICE_MIN_CHARGE):
		return false
	ship.set_stealth(not ship.stealth)
	return true


func toggle_scream(ship: ShipState) -> bool:
	if not ship.alive or ship.inv[Rules.Item.SCREAM] == 0 or (not ship.scream and ship.charge < Rules.DEVICE_MIN_CHARGE):
		return false
	ship.scream = not ship.scream
	return true


func use_antiplague(ship: ShipState) -> bool:
	if not ship.alive or ship.inv[Rules.Item.ANTIPLAGUE] == 0 or ship.beam_t > 0.0:
		return false
	ship.inv[Rules.Item.ANTIPLAGUE] -= 1
	ship.beam_t = Rules.ANTIPLAGUE_TIME
	ship.plague = 0.0
	return true


func warp(ship: ShipState, target: Vector2) -> bool:
	if not ship.alive or ship.inv[Rules.Item.WARP] == 0 or ship.charge < Rules.WARP_COST or not target.is_finite():
		return false
	leave_orbit(ship)
	ship.charge -= Rules.WARP_COST
	ship.pos = Rules.wrap_pos(target)
	ship.vel = Vector2.ZERO
	return true


## Acerca (o aleja, con `amount` negativo) la afinidad de un planeta a un bando.
func sway(p: PlanetState, side: int, amount: float) -> void:
	if p.empire == 0:
		return
	var before: int = side_of(p)
	var change: float = amount * Rules.side_sign(side)
	p.affinity = clampf(p.affinity + change, -Rules.MAX_AFFINITY, Rules.MAX_AFFINITY)
	empire_affinity[p.empire] = clampf(empire_affinity[p.empire] + change / 4.0, -Rules.MAX_AFFINITY, Rules.MAX_AFFINITY)
	if side_of(p) != before:
		planet_changed.emit(p.id)


func _barrier_active(ship: ShipState) -> bool:
	return ship.id == 0 and config.difficulty == Rules.Difficulty.HARD


# --- Naves -------------------------------------------------------------------

func _tick_ship(ship: ShipState, dt: float) -> void:
	if ship.is_drone:
		_tick_drone(ship, dt)
	if ship.orbit >= 0:
		if ship.thrust != Vector2.ZERO:
			leave_orbit(ship)
		else:
			_tick_orbit(ship, dt)
	if ship.orbit < 0:
		var before: int = Rules.quadrant(ship.pos)
		ship.fly(dt)
		if _barrier_active(ship) and Rules.quadrant(ship.pos) != before:
			notice.emit("Barrera de energía", &"alert")
			damage_ship(ship, Rules.BARRIER_DAMAGE, Rules.NONE)
	ship.regenerate(dt)


func _tick_orbit(ship: ShipState, dt: float) -> void:
	var p: PlanetState = planets[ship.orbit]
	var arm: Vector2 = Rules.delta(p.pos, ship.pos)
	if arm.length_squared() < 1.0:
		arm = Vector2.RIGHT
	arm = arm.normalized().rotated(0.35 * dt) * move_toward(arm.length(), p.reach() * 0.95, 600.0 * dt)
	ship.pos = Rules.wrap_pos(p.pos + arm)
	ship.heading = arm.angle() + PI / 2.0
	ship.vel = Vector2.ZERO
	if ship.mining:
		var tons: float = minf(minf(Rules.MINE_RATE * dt, p.resources), ship.max_cargo() - ship.cargo)
		ship.cargo += tons
		p.resources -= tons
		if p.empire > 0 or p.resources < 1.0 or ship.cargo >= ship.max_cargo():
			ship.mining = false


func _dock(ship: ShipState, p: PlanetState) -> void:
	ship.orbit = p.id
	ship.vel = Vector2.ZERO
	ship.thrust = Vector2.ZERO
	if Rules.delta(p.pos, ship.pos).length() > p.reach() * 2.0:
		ship.pos = Rules.wrap_pos(p.pos + Vector2(p.reach() * 0.95, 0.0))
	p.visited |= 1 << ship.id
	if p.empire == 0:
		return
	if p.distress:
		p.distress = false
		sway(p, ship.side, 100.0)
	if side_of(p) == ship.side:
		ship.energy = maxf(ship.energy, minf(p.fuel(), ship.max_energy()))
		ship.charge = ship.max_charge()
	if trades_with(ship, p):
		if ship.plague < p.plague:
			ship.plague += (p.plague - ship.plague) / 4.0
		else:
			p.plague += (ship.plague - p.plague) / 2.0
	var sign: float = Rules.side_sign(ship.side)
	var boarding: int = mini(int(p.colonists * sign), Rules.MAX_COLONISTS - ship.colonists)
	if boarding > 0:
		ship.colonists += boarding
		p.colonists -= boarding * sign


func damage_ship(ship: ShipState, raw: int, attacker: int) -> void:
	if not ship.alive or raw < Rules.MIN_DAMAGE:
		return
	var layers: int = effective_layers(ship)
	var hull: int = raw >> layers
	var lost: bool = false
	if layers > 0:
		ship.shield_pool -= raw
		if ship.shield_pool < 0.0:
			ship.shield_pool = Rules.SHIELD_POOL
			ship.inv[Rules.Item.SHIELD] -= 1
			lost = true
	ship.energy -= hull
	if attacker >= 0 and attacker < ships.size() and ships[attacker].side != ship.side:
		ship.grudge += raw
		ship.grudge_id = attacker if not ships[attacker].is_drone else ship.grudge_id
	ship_hit.emit(ship.id, hull, lost)
	if ship.energy < 1.0:
		_destroy(ship, attacker)
	elif raw > Rules.BIG_HIT and not ship.is_drone and rng.randi_range(0, 15) < 3:
		var pod: int = rng.randi_range(Rules.Item.CARGO_POD, Rules.Item.CHARGE_POD)
		if ship.inv[pod] > 0:
			ship.inv[pod] -= 1
			ship.energy = minf(ship.energy, ship.max_energy())
			ship.charge = minf(ship.charge, ship.max_charge())
			ship.cargo = minf(ship.cargo, ship.max_cargo())
			if ship.id == 0:
				notice.emit("Perdiste: " + Catalog.ITEMS[pod].title, &"alert")


func _destroy(ship: ShipState, attacker: int) -> void:
	ship.energy = 0.0
	ship.alive = false
	ship.respawn_t = Rules.RESPAWN_TIME
	leave_orbit(ship)
	if attacker >= 0 and attacker < captains and ships[attacker].side != ship.side:
		var bounty: int = 500000 + rng.randi_range(0, 32767) * 32
		if ship.is_drone:
			bounty = 7000 + int(absf(total_affinity(planets[ship.home])) / 2.0)
		_add_credits(ships[attacker], bounty)
		if attacker == 0:
			notice.emit("Recompensa: %d créditos" % bounty, &"mineral")
	ship_destroyed.emit(ship.id, attacker)
	if ship.is_drone:
		ship.eliminated = true
	elif ship.hulls <= 0:
		ship.eliminated = true
		notice.emit("Capitán %d fuera de combate" % (ship.id + 1), &"text")
	else:
		ship.hulls -= 1


func _respawn(ship: ShipState) -> void:
	var keep: PackedInt32Array = [Rules.Item.STEALTH, Rules.Item.SCREAM, Rules.Item.ANTIPLAGUE, Rules.Item.WARP, Rules.Item.GUIDE]
	for i: int in ship.inv.size():
		if config.difficulty == Rules.Difficulty.HARD:
			ship.inv[i] = 0
		elif not keep.has(i):
			ship.inv[i] /= 2
	ship.inv[Rules.Item.SHIELD] = maxi(ship.inv[Rules.Item.SHIELD], 1)
	ship.cargo = 0.0
	ship.colonists = 0
	ship.plague = 0.0
	ship.shield_pool = Rules.SHIELD_POOL
	ship.shields_up = true
	ship.stealth = false
	ship.stealth_t = 0.0
	ship.scream = false
	ship.beam_t = 0.0
	ship.boost = false
	ship.grudge = 0
	ship.energy = ship.max_energy()
	ship.charge = ship.max_charge()
	ship.alive = true
	_dock(ship, planets[ship.home])
	ship_respawned.emit(ship.id)


func _add_credits(ship: ShipState, amount: int) -> void:
	ship.credits = mini(ship.credits + amount, Rules.MAX_CREDITS)


func _screams_in(sector: int) -> int:
	var count: int = 0
	for i: int in captains:
		count += int(ships[i].alive and ships[i].scream and Rules.sector(ships[i].pos) == sector)
	return count


# --- Drones ------------------------------------------------------------------

func _launch_drone(p: PlanetState, prey: ShipState) -> bool:
	var slot: int = Rules.NONE
	for i: int in range(captains, ships.size()):
		if ships[i].eliminated:
			slot = i
			break
	if slot == Rules.NONE:
		if ships.size() >= Rules.MAX_SHIPS:
			return false
		slot = ships.size()
		ships.append(null)
	var drone := ShipState.new()
	drone.id = slot
	drone.is_drone = true
	drone.side = 1 - prey.side
	drone.empire = p.empire
	drone.home = p.id
	drone.prey = prey.id
	drone.pos = p.pos
	drone.energy = clampf(p.development(), 500.0, 2000.0)
	drone.think_t = 2.0
	ships[slot] = drone
	return true


func _tick_drone(drone: ShipState, dt: float) -> void:
	var prey: ShipState = ships[drone.prey]
	if prey.eliminated or planets[drone.home].empire == 0:
		drone.alive = false
		drone.eliminated = true
		return
	drone.think_t -= dt
	if drone.think_t > 0.0:
		return
	drone.think_t = rng.randi_range(1, 8) * 0.5
	if not prey.alive or prey.hidden() or not Rules.in_box(drone.pos, prey.pos, 10000.0):
		drone.thrust = Vector2.ZERO
	elif rng.randi_range(0, 7) < 3:
		# Velocidad 2: el empuje compensa justo el rozamiento a ese ritmo.
		drone.vel = Rules.delta(drone.pos, prey.pos).normalized() * 2.0 * Rules.SPEED_UNIT
		drone.heading = drone.vel.angle()
		drone.thrust = Vector2.from_angle(drone.heading) * 0.001
	elif Rules.sector(drone.pos) == Rules.sector(prey.pos):
		fire(drone, Rules.Weapon.TORPEDO, lead(drone.pos, prey, Rules.Weapon.TORPEDO))


## Punto donde estará `prey` cuando llegue el proyectil.
func lead(from: Vector2, prey: ShipState, weapon: int) -> Vector2:
	var flight: float = Rules.delta(from, prey.pos).length() / Catalog.WEAPONS[weapon].speed
	return Rules.wrap_pos(prey.pos + prey.vel * flight)


# --- Proyectiles -------------------------------------------------------------

func _launch(owner: int, side: int, weapon: int, power: int, from: Vector2, target: Vector2) -> void:
	var path: Vector2 = Rules.delta(from, target).limit_length(Rules.AIM_RANGE)
	var shot := ShotState.new()
	shot.weapon = weapon
	shot.owner = owner
	shot.side = side
	shot.power = power
	shot.pos = from
	shot.vel = path.normalized() * Catalog.WEAPONS[weapon].speed
	shot.life = path.length() / Catalog.WEAPONS[weapon].speed
	shots.append(shot)


func _tick_shots(dt: float) -> void:
	var live: Array[ShotState] = []
	var done: Array[ShotState] = []
	for shot: ShotState in shots:
		var step: float = minf(dt, shot.life) if not shot.armed else 0.0
		var from: Vector2 = shot.pos
		shot.pos = Rules.wrap_pos(shot.pos + shot.vel * step)
		shot.life -= dt
		if shot.armed:
			(done if shot.life <= 0.0 or _touched(shot, shot.pos, shot.pos) else live).append(shot)
		elif shot.life <= 0.0 and shot.weapon == Rules.Weapon.MINE:
			shot.armed = true
			shot.vel = Vector2.ZERO
			shot.life = Rules.MINE_LIFE
			live.append(shot)
		elif shot.life <= 0.0 or _touched(shot, from, shot.pos):
			done.append(shot)
		else:
			live.append(shot)
	shots = live
	for shot: ShotState in done:
		_explode(shot)


## ¿Toca una nave? Las minas armadas, cualquiera; el resto, solo hostiles.
func _touched(shot: ShotState, from: Vector2, to: Vector2) -> bool:
	if shot.weapon == Rules.Weapon.PLAGUE or (shot.weapon == Rules.Weapon.MINE and not shot.armed):
		return false
	var path: Vector2 = Rules.delta(from, to)
	for ship: ShipState in ships:
		if not ship.alive:
			continue
		if shot.armed:
			if Rules.in_box(shot.pos, ship.pos, Rules.MINE_CONTACT):
				return true
		elif ship.side != shot.side and not ship.hidden():
			var to_ship: Vector2 = Rules.delta(from, ship.pos)
			var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(to_ship, Vector2.ZERO, path)
			if nearest.distance_squared_to(to_ship) < Rules.CONTACT * Rules.CONTACT:
				shot.pos = Rules.wrap_pos(from + nearest)
				return true
	return false


func _explode(shot: ShotState) -> void:
	exploded.emit(shot.pos, shot.weapon, shot.power)
	if shot.weapon != Rules.Weapon.PLAGUE:
		for ship: ShipState in ships.duplicate():
			damage_ship(ship, Rules.blast(shot.power, shot.pos, ship.pos), shot.owner)
	for p: PlanetState in planets:
		var damage: int = Rules.blast(shot.power, shot.pos, p.pos)
		if damage > 100 and shot.owner != -(p.id + 1):
			_strike_planet(p, damage, shot)


func _strike_planet(p: PlanetState, raw: int, shot: ShotState) -> void:
	p.react_every = maxf(p.react_every - raw / 1000.0, Rules.REACT_MIN)
	if p.empire == 0:
		return
	# Antes del daño: quien escucha necesita saber de quién era.
	planet_hit.emit(p.id, shot.owner)
	var by_captain: bool = shot.owner >= 0 and shot.owner < captains
	if shot.weapon == Rules.Weapon.PLAGUE:
		p.plague = minf(p.plague + raw, Rules.SCALE)
	else:
		var damage: int = raw
		if p.shields > 0:
			damage = raw >> (p.shields >> _screams_in(Rules.sector(p.pos)))
			if p.shield_heat < Rules.PLANET_LAYER_HEAT:
				p.shield_heat += raw
			else:
				p.shields -= 1
				p.shield_heat = 0.0
		# Primero la gente: si muere, los recursos recuperan el desarrollo aún intacto.
		_grow(p, -damage / 10.0)
		for c: int in p.levels.size():
			p.levels[c] = maxf(p.levels[c] - damage, 0.0)
		if p.population > 0.0 and p.population < Rules.DISTRESS_POPULATION and by_captain:
			_ask_help(p)
	if by_captain:
		sway(p, shot.side, -raw)


# --- Planetas ----------------------------------------------------------------

func _grow(p: PlanetState, change: float) -> void:
	p.population = minf(p.population + change, Rules.MAX_POPULATION)
	if p.population < 1.0:
		p.clear_society()
		planet_changed.emit(p.id)


func _ask_help(p: PlanetState) -> void:
	if not p.distress:
		p.distress = true
		if p.visited & 1:
			notice.emit("%s pide auxilio" % p.title, &"alert")


func _every_second() -> void:
	for p: PlanetState in planets:
		p.shield_heat = maxf(p.shield_heat - Rules.PLANET_COOLING, 0.0)
		p.react_every = minf(p.react_every + Rules.REACT_RECOVER, Rules.REACT_MAX)
		p.react_t += 1.0
		if p.empire > 0 and p.react_t >= p.react_every:
			_planet_reacts(p)
	for i: int in captains:
		var ship: ShipState = ships[i]
		if ship.alive and ship.beam_t > 0.0:
			for p: PlanetState in planets:
				if p.plague > 0.0 and Rules.sector(p.pos) == Rules.sector(ship.pos):
					p.plague = floorf(p.plague / 2.0)
					sway(p, ship.side, 500.0)


func _planet_reacts(p: PlanetState) -> void:
	var side: int = side_of(p)
	if side == Rules.NONE:
		return
	for i: int in captains:
		var ship: ShipState = ships[i]
		if not ship.alive or ship.side == side or ship.hidden() or not p.visited & 1 << i:
			continue
		if Rules.sector(ship.pos) != Rules.sector(p.pos):
			continue
		p.react_t = 0.0
		var roll: int = rng.randi_range(0, 19)
		if roll >= PLANET_ARMS.size():
			_launch_drone(p, ship)
			return
		var weapon: int = PLANET_ARMS[roll]
		var def: WeaponDef = Catalog.WEAPONS[weapon]
		if weapon >= Rules.Weapon.MINE:
			if p.stock[def.ammo] < 1.0:
				return
			p.stock[def.ammo] -= 1.0
		var power: int = Rules.PLANET_LASER_POWER if weapon == Rules.Weapon.LASER else def.power
		_launch(-(p.id + 1), side, weapon, power, p.pos, lead(p.pos, ship, weapon))
		fired.emit(Rules.NONE, weapon)
		return


func _planet_turn(p: PlanetState) -> void:
	var development: float = p.development()
	var affinity: float = total_affinity(p)
	if p.distress:
		sway(p, Rules.Side.GREEN, 50.0 if affinity < 1.0 else -50.0)
	if p.shields < int(p.percent(Rules.Cat.DEFENSE) / 20.0) and p.stock[Rules.Item.SHIELD] >= 10.0:
		p.shields += 1
		p.stock[Rules.Item.SHIELD] -= 10.0
	var use: float = maxf(floorf((p.population - development / 4.0) / 1024.0), 0.0)
	p.resources = clampf(p.resources - use, 0.0, Rules.MAX_RESOURCES)
	if p.resources < 1.0:
		_ask_help(p)
		_grow(p, -maxf(p.population / 128.0, 1.0))
	elif p.population < p.max_population():
		_grow(p, minf(p.population / 128.0, p.max_population() - p.population))
	if p.empire == 0:
		return
	p.resources = minf(p.resources + floorf(p.levels[Rules.Cat.MINING] / 8192.0), Rules.MAX_RESOURCES)
	var cap: float = minf(500.0, p.population / 8.0)
	p.colonists = clampf(p.colonists + affinity / 512.0, -cap, cap)
	if p.plague >= 1.0:
		var toll: float = maxf(p.plague / 64.0, 1.0)
		p.plague = minf(p.plague + toll, Rules.SCALE)
		_grow(p, -toll)
		if p.empire == 0:
			return
		if p.plague > 7500.0:
			_ask_help(p)
	treasury[p.empire] += p.population / 64.0
	_restock(p, development)


func _restock(p: PlanetState, development: float) -> void:
	for i: int in Catalog.ITEMS.size():
		var def: ItemDef = Catalog.ITEMS[i]
		if development >= def.min_development and p.stock[i] < def.max_stock:
			var made: float = def.restock_rate * (development + p.resources / 4.0) / 100.0
			made *= p.percent(Rules.Cat.MANUFACTURING) / Rules.SCALE / 256.0
			p.stock[i] = minf(p.stock[i] + made, def.max_stock)


func _collect_taxes() -> void:
	for side: int in 2:
		var payees: Array[ShipState] = []
		for i: int in captains:
			if ships[i].side == side and not ships[i].eliminated:
				payees.append(ships[i])
		if payees.is_empty():
			continue
		var income: float = 0.0
		for p: PlanetState in planets:
			if side_of(p) == side:
				income += p.population + p.development() / 4.0
		for ship: ShipState in payees:
			_add_credits(ship, int(income / payees.size()))


func _check_end() -> void:
	var alive: PackedInt32Array = [0, 0]
	for i: int in captains:
		alive[ships[i].side] += int(not ships[i].eliminated)
	for side: int in 2:
		if alive[side] == 0:
			_finish(1 - side, "sin naves")
			return
		if count_planets(side) == 0:
			_finish(1 - side, "sin planetas afines")
			return
	if config.minutes > 0 and time >= config.minutes * 60.0:
		_finish(Rules.Side.GREEN if score(Rules.Side.GREEN) > score(Rules.Side.RED) else Rules.Side.RED, "fin del tiempo")


func _finish(winner: int, reason: String) -> void:
	over = true
	game_over.emit(winner, reason)
