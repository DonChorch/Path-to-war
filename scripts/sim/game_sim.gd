class_name GameSim
extends RefCounted
## Partida completa sin nodos: se avanza con `tick(dt)` y se le dan órdenes.
## Las señales están descritas en docs/RULEBOOK.md §9.

signal exploded(pos: Vector2, weapon: int, power: int)
## `ship_id` negativo: disparó el planeta `-ship_id - 1`.
signal fired(ship_id: int, weapon: int)
signal ship_hit(ship_id: int, damage: int, shield_lost: bool)
signal ship_destroyed(ship_id: int, killer_id: int)
signal ship_respawned(ship_id: int)
signal planet_hit(planet_id: int, attacker_id: int)
signal planet_changed(planet_id: int)
signal trade_done(trader_id: int, planet_id: int, income: int)
## `captain`: a quién va dirigido, o `Rules.NONE` para todos.
signal notice(captain: int, text: String, kind: StringName)
signal launched(shot: ShotState)
signal shot_ended(shot_id: int)
## Dron o carguero nuevo, ya completo.
signal helper_added(ship_id: int)
## Al terminar, antes de `game_over`: misión y progreso de cada bando.
signal revealed(chosen: PackedInt32Array, progress: PackedFloat32Array)
signal game_over(winner_side: int, reason: String)

## Sorteo de respuesta planetaria: 20 casos, los que faltan son drones.
const PLANET_ARMS: PackedInt32Array = [0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4]

## Órdenes que acepta `order` y los tipos exactos de sus datos.
const ORDERS: Dictionary[StringName, Array] = {
	&"enter_orbit": [], &"leave_orbit": [], &"shields": [], &"stealth": [], &"scream": [], &"antiplague": [],
	&"warp": [TYPE_VECTOR2], &"mining": [], &"sell": [], &"buy": [TYPE_INT, TYPE_INT], &"invest": [TYPE_INT],
	&"colonize": [TYPE_INT], &"borrow": [], &"repay": [], &"open_route": [TYPE_INT], &"close_route": [TYPE_INT],
	&"attack_planet": [TYPE_INT], &"raid_routes": [TYPE_INT], &"skip_missions": [],
	&"propose": [TYPE_INT], &"break_pact": [TYPE_INT], &"gift": [TYPE_INT], &"gift_faction": [TYPE_INT],
	&"choose_quest": [TYPE_INT], &"build_sphere": [TYPE_INT, TYPE_INT],
}

var config: MatchConfig
## Capitán que mira esta copia de la partida. No afecta a las reglas.
var me: int = 0
var rng := RandomNumberGenerator.new()
var time: float = 0.0
var over: bool = false
var ships: Array[ShipState] = []
var planets: Array[PlanetState] = []
var asteroids: Array[AsteroidState] = []
var shots: Array[ShotState] = []
## Afinidad de cada imperio con cada bando: `imperio * CAPTAINS + bando`. El imperio 0 no se usa.
var empire_standing: PackedFloat32Array = []
var treasury: PackedFloat64Array = []
var brains: Array[CaptainAI] = []
var captains: int
## Bandos en juego y cuáles cayeron.
var sides: int
var fallen: PackedByteArray = []
## Trato, confianza y segundos de cada propuesta entre bandos: ver `Diplomacy`.
var pacts: PackedByteArray = []
var trust: PackedFloat32Array = []
var offers: PackedByteArray = []
## Misión de `Missions.LIST` que toca, o NONE si no hay.
var mission: int = Rules.NONE
## Misiones secretas, por bando: ver `Secrets`. `deals`, `marks` y `mark_kills` llevan dos por bando.
var deals: PackedInt32Array = []
var quests: PackedInt32Array = []
var quest_sum: PackedFloat32Array = []
var quest_now: PackedFloat32Array = []
var quest_hold: PackedFloat32Array = []
## 0 sin avisar, 1 cerca de cumplir ahora, 2 ya se avisó pero bajó.
var quest_warned: PackedByteArray = []
var marks: PackedInt32Array = []
var mark_kills: PackedInt32Array = []
## Soles y esferas: ver `Dyson`.
var suns: PackedVector2Array = []
var spheres: PackedInt32Array = []
var sphere_hp: PackedFloat32Array = []
var sphere_t: PackedFloat32Array = []
## Lo que cada bando recuerda de los planetas: ver `Fog`.
var memory: PackedInt32Array = []
var _seconds: int = 0
var _shot_count: int = 0


func _init(match_config: MatchConfig) -> void:
	config = match_config
	captains = clampi(config.rivals, 1, Rules.CAPTAINS - 1) + 1
	sides = 2 if config.alliance and config.humans < captains else captains
	fallen.resize(sides)
	pacts.resize(Rules.CAPTAINS * Rules.CAPTAINS)
	trust.resize(pacts.size())
	offers.resize(pacts.size())
	rng.seed = config.seed_value
	Rules.world = config.map_size * Rules.SECTOR
	planets = Galaxy.generate(rng, captains, config.map_size)
	asteroids = Galaxy.asteroids(config.seed_value, planets)
	empire_standing.resize((Rules.EMPIRES + 1) * Rules.CAPTAINS)
	treasury.resize(Rules.EMPIRES + 1)
	for i: int in captains:
		var ship := ShipState.new()
		ship.id = i
		ship.side = i if sides == captains else int(i >= config.humans)
		if i < config.names.size():
			ship.pilot = config.names[i]
		ship.race = Catalog.RACES[clampi(config.races[i], 0, Catalog.RACES.size() - 1)]
		ship.empire = i + 1
		ship.home = i
		ship.worth = ship.gear()
		ships.append(ship)
		Galaxy.settle_home(planets[i], ship.empire, ship.side)
		empire_standing[ship.empire * Rules.CAPTAINS + ship.side] = Rules.MAX_AFFINITY
		treasury[ship.empire] = 100000.0
		_dock(ship, planets[i])
		if i >= config.humans or config.player_is_bot:
			brains.append(CaptainAI.new(ship, config.styles[i]))
	for p: PlanetState in planets:
		if p.empire > captains:
			treasury[p.empire] += p.population * 6.0
	Dyson.place(self)
	Secrets.deal(self)
	Fog.start(self)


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
	Missions.check(self)
	while _seconds < int(time) and not over:
		_seconds += 1
		_every_second()
		if _seconds % Rules.PLANET_TURN == 0:
			for p: PlanetState in planets:
				if p.empire > 0:
					_planet_turn(p)
			for p: PlanetState in planets:
				if p.empire > 0:
					MinerAI.launch(self, p)
			for rock: AsteroidState in asteroids:
				rock.ore = minf(rock.ore + Rules.ASTEROID_REGROWTH, rock.size)
			Diplomacy.turn(self)
			if _seconds % Rules.TAX_TURN == 0:
				_collect_taxes()
			_check_end()


# --- Consultas ---------------------------------------------------------------

func standing(p: PlanetState, side: int) -> float:
	return 0.0 if p.empire == 0 else p.standing[side] + empire_standing[p.empire * Rules.CAPTAINS + side] / 4.0


## Bando preferido (x) y su ventaja sobre el segundo (y). x = `Rules.NONE` si hay empate o está vacío.
func favourite(p: PlanetState) -> Vector2:
	var best: float = -INF
	var second: float = -INF
	var side: int = Rules.NONE
	if p.empire > 0:
		for s: int in sides:
			var value: float = -INF if fallen[s] else standing(p, s)
			if value > best:
				second = best
				best = value
				side = s
			elif value > second:
				second = value
	if side == Rules.NONE or best == second:
		return Vector2(Rules.NONE, 0.0)
	return Vector2(side, best - (second if is_finite(second) else 0.0))


## Bando del planeta, o `Rules.NONE` si está indeciso o vacío.
func side_of(p: PlanetState) -> int:
	var liked: Vector2 = favourite(p)
	return int(liked.x) if liked.y >= Rules.ALIGNED else Rules.NONE


## Raza que habita el planeta, o `null` si está vacío.
func race_of(p: PlanetState) -> RaceDef:
	if p.empire == 0:
		return null
	return ships[p.empire - 1].race if p.empire <= captains else Catalog.RACES[(p.empire - 1) % Catalog.RACES.size()]


## Capitán cuyo imperio posee el planeta, o `Rules.NONE`.
func owner_of(p: PlanetState) -> int:
	return p.empire - 1 if p.empire > 0 and p.empire <= captains else Rules.NONE


## Primer capitán del bando: le da color y nombre.
func head_of(side: int) -> int:
	return side if side < 1 or sides == captains else config.humans


## Nombre de un capitán: el de la persona o su raza, con una letra si es un rival.
func captain_title(id: int) -> String:
	if ships[id].pilot != "":
		return ships[id].pilot
	return ships[id].race.title + ("" if id == 0 else " " + "ABCDE"[id - 1])


func side_title(side: int) -> String:
	return captain_title(head_of(side))


## Trato entre dos bandos (`Rules.Pact`). Un planeta sin bando no tiene pactos.
func relation(a: int, b: int) -> int:
	if a == b:
		return Rules.Pact.ALLY
	return Rules.Pact.ENEMY if a < 0 or b < 0 else int(pacts[Diplomacy.at(a, b)])


func at_war(a: int, b: int) -> bool:
	return relation(a, b) == Rules.Pact.ENEMY


## Trato de una potencia neutral con un bando, según su afinidad.
func faction_stance(empire: int, side: int) -> int:
	var liking: float = empire_standing[empire * Rules.CAPTAINS + side]
	if empire <= captains or absf(liking) < Rules.FACTION_EDGE:
		return Rules.Pact.NEUTRAL
	return Rules.Pact.ALLY if liking > 0.0 else Rules.Pact.ENEMY


func faction_planets(empire: int) -> int:
	return planets.reduce(func(sum: int, p: PlanetState) -> int: return sum + int(p.empire == empire), 0)


## Trato de un planeta con un bando: el de su bando, o el de su potencia si está indeciso.
func stance(p: PlanetState, side: int) -> int:
	var owner: int = side_of(p)
	if owner != Rules.NONE:
		return relation(owner, side)
	if p.empire == 0:
		return Rules.Pact.NEUTRAL
	return Rules.Pact.ENEMY if standing(p, side) <= -Rules.ALIGNED else faction_stance(p.empire, side)


## ¿Es de un bando con el que hay pacto, o propio? No se le mandan flotas.
func spared(p: PlanetState, side: int) -> bool:
	var owner: int = side_of(p)
	return owner != Rules.NONE and not at_war(owner, side)


func hostile_to(ship: ShipState, p: PlanetState) -> bool:
	return stance(p, ship.side) == Rules.Pact.ENEMY


func trades_with(ship: ShipState, p: PlanetState) -> bool:
	return p.empire > 0 and not hostile_to(ship, p)


## Mejorar el planeta de otro bando se lo quitaría: solo propios e indecisos.
func can_invest(ship: ShipState, p: PlanetState) -> bool:
	return trades_with(ship, p) and side_of(p) in [Rules.NONE, ship.side]


func docked_planet(ship: ShipState) -> PlanetState:
	return planets[ship.orbit] if ship.alive and ship.orbit >= 0 else null


## Planeta cuya caja de órbita contiene el punto.
func planet_at(pos: Vector2) -> PlanetState:
	for p: PlanetState in planets:
		if Rules.in_box(p.pos, pos, p.reach()):
			return p
	return null


## Asteroide con mineral más cercano al alcance de una nave, o `null`.
func asteroid_at(pos: Vector2) -> AsteroidState:
	var best: float = Rules.ASTEROID_REACH
	var found: AsteroidState = null
	for rock: AsteroidState in asteroids:
		var distance: float = Rules.delta(pos, rock.pos).length()
		if rock.ore >= 1.0 and distance < best:
			best = distance
			found = rock
	return found


## Radio de la zona de influencia de un planeta.
func influence(p: PlanetState) -> float:
	return Rules.INFLUENCE + Rules.INFLUENCE_GROWTH * p.development() / Rules.SCALE


## Bando que domina un punto del espacio, o `Rules.NONE`. Misma cuenta que pinta el radar.
func influence_at(pos: Vector2) -> int:
	var reach: PackedFloat32Array = []
	reach.resize(sides)
	for p: PlanetState in planets:
		var side: int = side_of(p)
		if side != Rules.NONE:
			reach[side] += exp(-Rules.delta(pos, p.pos).length_squared() / (influence(p) * influence(p)))
	var found: int = Rules.NONE
	var best: float = Rules.INFLUENCE_EDGE
	for side: int in sides:
		if reach[side] > best:
			best = reach[side]
			found = side
	return found


func effective_layers(ship: ShipState) -> int:
	return ship.layers() >> _screams_in(Rules.sector(ship.pos)) if ship.layers() > 0 else 0


## Colonos que se ofrecen cada `Rules.PLANET_TURN` segundos, para el bando que el planeta prefiere.
func colonist_rate(p: PlanetState) -> float:
	return favourite(p).y / Rules.COLONIST_SHARE if p.empire > 0 else 0.0


## Cuántos pueden estar esperando a la vez.
func colonist_room(p: PlanetState) -> float:
	return minf(500.0, p.population / 8.0)


## Cuántas veces más aguantan sus escudos por orbitar junto a una estación propia o aliada.
func shelter(ship: ShipState) -> float:
	var p: PlanetState = docked_planet(ship)
	if p == null or p.station() == 0 or stance(p, ship.side) != Rules.Pact.ALLY:
		return 1.0
	return Rules.STATION_SHELTER * p.station()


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

## Entrada única para interfaz y red: comprueba capitán, nombre y tipos antes de obedecer.
func order(captain: int, name: StringName, args: Array = []) -> bool:
	if over or captain < 0 or captain >= captains or not ORDERS.has(name) or args.size() != ORDERS[name].size():
		return false
	for i: int in args.size():
		if typeof(args[i]) != ORDERS[name][i]:
			return false
	var done: bool = _obey(ships[captain], name, args)
	if done and captain == 0:
		Missions.check(self, name, args)
	return done


func _obey(ship: ShipState, name: StringName, args: Array) -> bool:
	match name:
		&"enter_orbit":
			return enter_orbit(ship)
		&"leave_orbit":
			leave_orbit(ship)
			return true
		&"shields":
			ship.shields_up = not ship.shields_up
			return true
		&"stealth":
			return toggle_stealth(ship)
		&"scream":
			return toggle_scream(ship)
		&"antiplague":
			return use_antiplague(ship)
		&"warp":
			return warp(ship, args[0])
		&"mining":
			return set_mining(ship, not ship.mining)
		&"sell":
			return sell_ore(ship) > 0
		&"buy":
			return buy(ship, args[0], args[1])
		&"invest":
			return improve(ship, args[0])
		&"colonize":
			return colonize(ship, args[0])
		&"borrow":
			return borrow(ship)
		&"repay":
			return repay(ship)
		&"open_route":
			return open_route(ship, args[0])
		&"close_route":
			return close_route(ship, args[0])
		&"attack_planet":
			return attack_planet(ship, args[0])
		&"raid_routes":
			return raid_routes(ship, args[0])
		&"propose":
			return Diplomacy.propose(self, ship.side, args[0])
		&"break_pact":
			return Diplomacy.step_down(self, ship.side, args[0])
		&"gift":
			return Diplomacy.gift(self, ship, args[0])
		&"gift_faction":
			return Diplomacy.gift_faction(self, ship, args[0])
		&"choose_quest":
			return ship.id == head_of(ship.side) and Secrets.choose(self, ship.side, args[0])
		&"build_sphere":
			return Dyson.launch(self, ship, args[0], args[1])
		&"skip_missions":
			if ship.id == 0:
				mission = Rules.NONE
			return ship.id == 0
	return false


## Premio de una misión cumplida.
func reward(ship: ShipState, amount: int) -> void:
	pay(ship, amount)
	notice.emit(ship.id, "Misión cumplida: +%d créditos" % amount, &"mineral")


## Copia remota: mueve lo que se ve entre dos estados del anfitrión, sin aplicar reglas.
func coast(dt: float) -> void:
	time += dt
	for ship: ShipState in ships:
		if not ship.alive:
			continue
		if ship.is_drone:
			ship.pos = Rules.wrap_pos(ship.pos + ship.vel * dt)
			continue
		if ship.orbit >= 0 and ship.thrust != Vector2.ZERO:
			leave_orbit(ship)
		if ship.orbit >= 0:
			_circle(ship, dt)
		else:
			ship.fly(dt)
		ship.regenerate(dt)
	for shot: ShotState in shots:
		if not shot.armed:
			shot.pos = Rules.wrap_pos(shot.pos + shot.vel * minf(dt, maxf(shot.life, 0.0)))
			shot.armed = shot.weapon == Rules.Weapon.MINE and shot.life <= dt
		shot.life -= dt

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
	if on and (not ship.alive or ship.cargo >= ship.max_cargo()):
		return false
	if on and p == null:
		if asteroid_at(ship.pos) == null:
			return false
		ship.vel = Vector2.ZERO
	elif on and (p.empire > 0 or p.resources < 1.0):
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
	Secrets.add(self, ship.side, Rules.Quest.ORE_BARON, tons)
	p.resources = minf(p.resources + tons, Rules.MAX_RESOURCES)
	pay(ship, income)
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
## Compra de una vez el próximo nivel de una mejora.
func improve(ship: ShipState, category: int) -> bool:
	var p: PlanetState = docked_planet(ship)
	if p == null or category < 0 or category >= p.levels.size() or ship.credits < p.price(category):
		return false
	return invest(ship, category, p.price(category)) > 0


## Gasta hasta `amount` en una mejora, nivel por nivel. Devuelve lo gastado.
func invest(ship: ShipState, category: int, amount: int) -> int:
	var p: PlanetState = docked_planet(ship)
	if p == null or not can_invest(ship, p) or ship.loan > 0 or category < 0 or category >= p.levels.size():
		return 0
	var budget: int = mini(amount, ship.credits)
	var spent: int = 0
	while spent < budget and p.price(category) > 0:
		var next: int = p.next_level(category)
		var price: int = p.price(category)
		var paid: int = mini(price, budget - spent)
		p.levels[category] = next * Rules.LEVEL if paid == price else p.levels[category] + paid * Rules.LEVEL / Rules.LEVEL_COST[next - 1]
		spent += paid
	if spent == 0:
		return 0
	treasury[p.empire] += spent * 0.9
	ship.credits -= spent
	ship.invested += spent
	sway(p, ship.side, spent / 10.0 * ship.race.influence)
	return spent


func colonize(ship: ShipState, amount: int) -> bool:
	var p: PlanetState = docked_planet(ship)
	if p == null or amount < Rules.MIN_COLONY or amount > ship.colonists:
		return false
	if p.ruin_t > 0.0 or (p.empire != 0 and p.empire != ship.empire):
		return false
	ship.colonists -= amount
	p.population = minf(p.population + amount, Rules.MAX_POPULATION)
	p.plague = maxf(p.plague, (p.plague + ship.plague) / 2.0)
	if p.empire == 0:
		p.empire = ship.empire
		p.standing[ship.side] = Rules.ALIGNED
		planet_changed.emit(p.id)
	return true


## Presta un planeta habitado que comercie con la nave.
func can_borrow(ship: ShipState) -> bool:
	var p: PlanetState = docked_planet(ship)
	return p != null and trades_with(ship, p) and ship.loan + Rules.LOAN_STEP <= ship.invested


func borrow(ship: ShipState) -> bool:
	if not can_borrow(ship):
		return false
	ship.loan += Rules.LOAN_STEP
	pay(ship, Rules.LOAN_STEP)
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


## Escoltas que acompañan al crucero, según la defensa del planeta.
func fleet_size(p: PlanetState) -> int:
	return p.escorts()


## ¿Le queda alguna nave de su flota afuera? El hangar descansa recién cuando vuelven todas.
func fleet_out(p: PlanetState) -> bool:
	return ships.any(func(s: ShipState) -> bool: return s.alive and s.home == p.id and s.in_fleet())


func fleet_cost(p: PlanetState) -> int:
	return Rules.CRUISER_COST + fleet_size(p) * Rules.FLEET_SHIP_COST


## Solo un planeta desarrollado y poblado ataca; los demás solo se defienden.
func can_attack(p: PlanetState) -> bool:
	for c: int in p.levels.size():
		if p.level(c) < Rules.FLEET_MIN_LEVEL:
			return false
	return p.population >= Rules.FLEET_MIN_POPULATION


## ¿Puede `ship` mandar una flota desde donde está?
func fleet_ready(ship: ShipState) -> bool:
	var p: PlanetState = docked_planet(ship)
	if p == null or side_of(p) != ship.side or p.fleet_t > 0.0 or not can_attack(p) or ship.credits < fleet_cost(p):
		return false
	var out: int = 0
	for other: ShipState in ships:
		out += int(other.alive and other.side == ship.side and other.chief != Rules.NONE and other.flagship == other.id and other.mission != Rules.Mission.BUILD)
	return out < Rules.FLEET_LIMIT


func attack_planet(ship: ShipState, target: int) -> bool:
	if target < 0 or target >= planets.size():
		return false
	if (planets[target].empire == 0 or spared(planets[target], ship.side)) and not Fog.believes_enemy(self, ship.side, planets[target]):
		return false
	if not _send_fleet(ship, Rules.Mission.ATTACK, target):
		return false
	tell_side(side_of(planets[target]), "Una flota enemiga va hacia %s" % planets[target].title, &"alert")
	return true


## Manda una flota contra los cargueros de un bando rival.
func raid_routes(ship: ShipState, side: int) -> bool:
	if side < 0 or side >= sides or not at_war(side, ship.side) or not has_traders(side):
		return false
	if not _send_fleet(ship, Rules.Mission.RAID, side):
		return false
	tell_side(side, "Una flota enemiga busca tus cargueros", &"alert")
	return true


func has_traders(side: int) -> bool:
	return ships.any(func(s: ShipState) -> bool: return s.alive and s.side == side and s.trader_of != Rules.NONE)


## Parte de lo que paga una ruta con este planeta: entera si es del bando, menos si solo es afín, 0 si no se puede.
func route_share(p: PlanetState, side: int) -> float:
	var liked: Vector2 = favourite(p)
	if int(liked.x) != side or liked.y < Rules.FRIENDLY or stance(p, side) == Rules.Pact.ENEMY:
		return 0.0
	return 1.0 if liked.y >= Rules.ALIGNED else Rules.FRIENDLY_TRADE


## Rutas que puede tener a la vez cada capitán del bando.
func route_limit(side: int) -> int:
	var count: int = Rules.BASE_ROUTES
	for p: PlanetState in planets:
		count += int(route_share(p, side) > 0.0)
	return mini(count, Rules.MAX_ROUTES)


## Abre una ruta desde el planeta donde está la nave hasta otro de su bando o afín.
func open_route(ship: ShipState, to: int) -> bool:
	var p: PlanetState = docked_planet(ship)
	if p == null or to < 0 or to >= planets.size() or to == p.id or ship.credits < Rules.ROUTE_COST:
		return false
	if minf(route_share(p, ship.side), route_share(planets[to], ship.side)) == 0.0:
		return false
	var mine: Array[ShipState] = routes_of(ship.id)
	if mine.size() >= route_limit(ship.side):
		return false
	for other: ShipState in mine:
		if (other.route_from == p.id and other.route_to == to) or (other.route_from == to and other.route_to == p.id):
			return false
	var trader: ShipState = _new_helper(p, ship.side)
	if trader == null:
		return false
	ship.credits -= Rules.ROUTE_COST
	trader.trader_of = ship.id
	trader.race = ship.race
	trader.route_from = p.id
	trader.route_to = to
	trader.energy = Rules.TRADER_ENERGY
	trader.pos = _berth(trader, p, planets[to].pos)
	trader.heading = Rules.delta(trader.pos, p.station_pos() if p.station() > 0 else planets[to].pos).angle()
	_load(trader)
	helper_added.emit(trader.id)
	return true


func close_route(ship: ShipState, trader_id: int) -> bool:
	if trader_id < captains or trader_id >= ships.size() or ships[trader_id].trader_of != ship.id or not ships[trader_id].alive:
		return false
	retire(ships[trader_id])
	return true


func routes_of(captain: int) -> Array[ShipState]:
	var found: Array[ShipState] = []
	for i: int in range(captains, ships.size()):
		if ships[i].alive and ships[i].trader_of == captain:
			found.append(ships[i])
	return found


## Pago al capitán o carguero `ship` por entregar en `to` una carga de `tons` traída de `from`.
func trade_income(ship: ShipState, from: PlanetState, to: PlanetState, tons: float) -> int:
	var wealth: float = (from.development() + to.development()) / 2.0 / Rules.SCALE
	var goods: float = Rules.delta(from.pos, to.pos).length() * Rules.TRADE_GOODS * wealth
	return int((goods + tons * Rules.ore_price(to.resources) / 200.0) * ship.race.trade * minf(route_share(from, ship.side), route_share(to, ship.side)))


## Acerca (o aleja, con `amount` negativo) la afinidad de un planeta a un bando.
## Lo que pasa del máximo se descuenta a los demás: así un planeta ajeno se puede ganar.
func sway(p: PlanetState, side: int, amount: float) -> void:
	if p.empire == 0:
		return
	var before: int = side_of(p)
	_shift(p.standing, 0, side, amount)
	_shift(empire_standing, p.empire * Rules.CAPTAINS, side, amount / 4.0)
	if side_of(p) != before:
		planet_changed.emit(p.id)


## Acerca una potencia entera a un bando.
func please(empire: int, side: int, amount: float) -> void:
	var before: Array = planets.map(side_of)
	_shift(empire_standing, empire * Rules.CAPTAINS, side, amount)
	for p: PlanetState in planets:
		if side_of(p) != before[p.id]:
			planet_changed.emit(p.id)


func _shift(values: PackedFloat32Array, base: int, side: int, amount: float) -> void:
	var wanted: float = values[base + side] + amount
	values[base + side] = clampf(wanted, -Rules.MAX_AFFINITY, Rules.MAX_AFFINITY)
	var excess: float = wanted - Rules.MAX_AFFINITY
	if excess > 0.0:
		for s: int in sides:
			if s != side:
				values[base + s] = maxf(values[base + s] - excess, -Rules.MAX_AFFINITY)


func _barrier_active(ship: ShipState) -> bool:
	return ship.id < config.humans and config.difficulty == Rules.Difficulty.HARD


# --- Naves -------------------------------------------------------------------

func _tick_ship(ship: ShipState, dt: float) -> void:
	ship.slow_t = maxf(ship.slow_t - dt, 0.0)
	if ship.trader_of != Rules.NONE:
		_tick_trader(ship, dt)
		return
	if ship.mission == Rules.Mission.MINE:
		MinerAI.tick(self, ship, dt)
		return
	if ship.mission != Rules.Mission.NONE:
		FleetAI.tick(self, ship, dt)
		return
	if ship.is_drone:
		_tick_drone(ship, dt)
	if ship.orbit >= 0:
		if ship.thrust != Vector2.ZERO:
			leave_orbit(ship)
		else:
			_tick_orbit(ship, dt)
	if ship.orbit < 0:
		if ship.mining:
			_dig(ship, dt)
		var before: int = Rules.quadrant(ship.pos)
		ship.fly(dt)
		if _barrier_active(ship) and Rules.quadrant(ship.pos) != before:
			notice.emit(ship.id, "Barrera de energía", &"alert")
			damage_ship(ship, Rules.BARRIER_DAMAGE, Rules.NONE)
	ship.regenerate(dt)


func _tick_orbit(ship: ShipState, dt: float) -> void:
	_circle(ship, dt)
	var p: PlanetState = planets[ship.orbit]
	if ship.mining:
		var tons: float = minf(minf(Rules.MINE_RATE * dt, p.resources), ship.max_cargo() - ship.cargo)
		ship.cargo += tons
		p.resources -= tons
		if p.empire > 0 or p.resources < 1.0 or ship.cargo >= ship.max_cargo():
			ship.mining = false


## Minar un asteroide: moverse lo interrumpe.
func _dig(ship: ShipState, dt: float) -> void:
	var rock: AsteroidState = asteroid_at(ship.pos)
	if rock == null or ship.thrust != Vector2.ZERO:
		ship.mining = false
		return
	var tons: float = minf(minf(Rules.ASTEROID_RATE * dt, rock.ore), ship.max_cargo() - ship.cargo)
	ship.cargo += tons
	rock.ore -= tons
	if ship.cargo >= ship.max_cargo():
		ship.mining = false


func _circle(ship: ShipState, dt: float) -> void:
	var p: PlanetState = planets[ship.orbit]
	var arm: Vector2 = Rules.delta(p.pos, ship.pos)
	if arm.length_squared() < 1.0:
		arm = Vector2.RIGHT
	arm = arm.normalized().rotated(0.35 * dt) * move_toward(arm.length(), p.reach() * 0.95, 600.0 * dt)
	ship.pos = Rules.wrap_pos(p.pos + arm)
	ship.heading = arm.angle() + PI / 2.0
	ship.vel = Vector2.ZERO


func _dock(ship: ShipState, p: PlanetState) -> void:
	ship.orbit = p.id
	ship.mining = false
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
	if stance(p, ship.side) == Rules.Pact.ALLY:
		ship.energy = maxf(ship.energy, minf(p.fuel(), ship.max_energy()))
		ship.charge = ship.max_charge()
		ship.boost_t = ship.max_boost()
	if trades_with(ship, p):
		if ship.plague < p.plague:
			ship.plague += (p.plague - ship.plague) / 4.0
		else:
			p.plague += (ship.plague - p.plague) / 2.0
	var boarded: int = _board(ship, p)
	if boarded > 0:
		notice.emit(ship.id, "Suben %d colonos" % boarded, &"text")


## Sube a los colonos que esperan. Devuelve cuántos.
func _board(ship: ShipState, p: PlanetState) -> int:
	var boarding: int = mini(int(p.colonists), Rules.MAX_COLONISTS - ship.colonists)
	if boarding <= 0 or p.colonist_side != ship.side:
		return 0
	ship.colonists += boarding
	p.colonists -= boarding
	return boarding


func damage_ship(ship: ShipState, raw: int, attacker: int) -> void:
	if not ship.alive or raw < Rules.MIN_DAMAGE:
		return
	var layers: int = effective_layers(ship)
	var felt: int = int(raw / shelter(ship)) if layers > 0 else raw
	var hull: int = int((felt >> layers) * ship.race.damage / Balance.of(Balance.Part.FLEET_HULL if ship.is_drone else Balance.Part.HULL))
	var lost: bool = false
	if layers > 0:
		ship.shield_pool -= felt / Balance.of(Balance.Part.SHIELD)
		if ship.shield_pool < 0.0:
			ship.shield_pool = Rules.SHIELD_POOL
			ship.inv[Rules.Item.SHIELD] -= 1
			lost = true
	if ship.mission == Rules.Mission.BUILD and ship.flagship == ship.id:
		hull = int(mini(hull, Rules.SPHERE_MAX_HIT) * Rules.BUILDER_ARMOR)
	ship.energy -= hull
	if attacker >= 0 and attacker < ships.size() and ships[attacker].side != ship.side:
		ship.grudge += raw
		if chief_of(attacker) != Rules.NONE:
			Diplomacy.hurt(self, ship.side, ships[attacker].side, raw)
		ship.grudge_id = attacker if not ships[attacker].is_drone else ship.grudge_id
		_rally(ship, attacker)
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
			notice.emit(ship.id, "Perdiste: " + Catalog.ITEMS[pod].title, &"alert")


func _destroy(ship: ShipState, attacker: int) -> void:
	ship.energy = 0.0
	ship.alive = false
	ship.respawn_t = Rules.RESPAWN_TIME
	leave_orbit(ship)
	if attacker >= 0 and attacker < captains and at_war(ships[attacker].side, ship.side):
		var bounty: int = captain_bounty(ship)
		if ship.trader_of != Rules.NONE:
			bounty = Rules.TRADER_BOUNTY + int(ship.cargo) * 20
		elif ship.flagship == ship.id:
			bounty = int(Rules.CRUISER_BOUNTY * planets[ship.home].fleet_grade())
		elif ship.is_drone:
			bounty = 7000 + int(favourite(planets[ship.home]).y / 2.0)
		pay(ships[attacker], bounty)
		notice.emit(attacker, "Recompensa: %d créditos" % bounty, &"mineral")
	elif ship.trader_of != Rules.NONE and chief_of(attacker) != Rules.NONE and at_war(ships[attacker].side, ship.side):
		pay(ships[chief_of(attacker)], Rules.TRADER_BOUNTY)
		notice.emit(chief_of(attacker), "Tu flota hundió un carguero: %d créditos" % Rules.TRADER_BOUNTY, &"mineral")
	var chief: int = chief_of(attacker)
	if not ship.is_drone:
		if chief != Rules.NONE and at_war(ships[chief].side, ship.side):
			Secrets.killed(self, ships[chief].side, ship)
		if quests[ship.side] == Rules.Quest.MAGNATE:
			var lost: int = int(ship.credits * Rules.MAGNATE_LOSS)
			ship.credits -= lost
			notice.emit(ship.id, "Perdiste %d créditos con tu nave" % lost, &"alert")
	elif ship.mission == Rules.Mission.BUILD and ship.flagship == ship.id:
		notice.emit(Rules.NONE, "Destruyeron la nave constructora de %s" % side_title(ship.side), &"mineral")
	ship_destroyed.emit(ship.id, attacker)
	if ship.mission == Rules.Mission.ATTACK and ship.flagship == ship.id:
		Missions.check(self, &"cruiser_down", [ship.side])
	if ship.is_drone:
		ship.eliminated = true
		if ship.in_fleet() and side_of(planets[ship.home]) == ship.side:
			planets[ship.home].fleet_t += Rules.CRUISER_REST if ship.flagship == ship.id else Rules.ESCORT_REST
		if ship.trader_of != Rules.NONE:
			notice.emit(ship.trader_of, "Destruyeron tu carguero a %s" % planets[ship.route_to].title, &"alert")
		elif ship.mission == Rules.Mission.MINE:
			tell_side(ship.side, "Destruyeron la nave minera de %s" % planets[ship.home].title, &"alert")
	else:
		Missions.check(self, &"mother_down", [ship.id])
	if ship.is_drone:
		return
	if ship.hulls <= 0:
		ship.eliminated = true
		notice.emit(Rules.NONE, "%s: capitán sin naves" % (ship.pilot if ship.pilot != "" else ship.race.title), &"text")
	else:
		ship.hulls -= 1


func _respawn(ship: ShipState) -> void:
	var keep: PackedInt32Array = [Rules.Item.STEALTH, Rules.Item.SCREAM, Rules.Item.ANTIPLAGUE, Rules.Item.WARP, Rules.Item.GUIDE, Rules.Item.DETECTOR, Rules.Item.ENGINE, Rules.Item.BOOST_TANK]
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
	ship.slow_t = 0.0
	ship.boost = false
	ship.grudge = 0
	ship.energy = ship.max_energy()
	ship.charge = ship.max_charge()
	ship.boost_t = ship.max_boost()
	ship.alive = true
	_dock(ship, planets[ship.home])
	ship_respawned.emit(ship.id)


func pay(ship: ShipState, amount: int) -> void:
	ship.credits = mini(ship.credits + amount, Rules.MAX_CREDITS)


func _screams_in(sector: int) -> int:
	var count: int = 0
	for i: int in captains:
		count += int(ships[i].alive and ships[i].scream and Rules.sector(ships[i].pos) == sector)
	return count


# --- Drones ------------------------------------------------------------------

## Dron o carguero nuevo en órbita de `p`, en un hueco libre. `null` si no caben más.
func _new_helper(p: PlanetState, side: int) -> ShipState:
	var slot: int = Rules.NONE
	for i: int in range(captains, ships.size()):
		if ships[i].eliminated:
			slot = i
			break
	if slot == Rules.NONE:
		if ships.size() >= Rules.MAX_SHIPS:
			return null
		slot = ships.size()
		ships.append(null)
	var helper := ShipState.new()
	helper.id = slot
	helper.is_drone = true
	helper.side = side
	helper.empire = p.empire
	helper.home = p.id
	helper.pos = p.pos
	helper.think_t = 2.0
	ships[slot] = helper
	return helper


func _launch_drone(p: PlanetState, prey: ShipState) -> bool:
	var drone: ShipState = _new_helper(p, side_of(p))
	if drone == null:
		return false
	drone.prey = prey.id
	drone.energy = clampf(p.development(), 500.0, 2000.0)
	helper_added.emit(drone.id)
	return true


func _send_fleet(ship: ShipState, mission: int, goal: int) -> bool:
	if not fleet_ready(ship):
		return false
	var p: PlanetState = docked_planet(ship)
	if not _launch_fleet(p, ship.side, mission, goal, ship.id):
		return false
	ship.credits -= fleet_cost(p)
	return true


## Un crucero y sus escoltas. Sin lugar para el crucero no sale nadie.
func _launch_fleet(p: PlanetState, side: int, mission: int, goal: int, chief: int = Rules.NONE, prey: int = Rules.NONE) -> bool:
	var flagship: int = Rules.NONE
	var building: bool = mission == Rules.Mission.BUILD
	var grade: float = 1.0 if building else p.fleet_grade()
	for i: int in 1 + (Rules.FLEET_ESCORTS if building else fleet_size(p)):
		var ship: ShipState = _new_helper(p, side)
		if ship == null:
			break
		if i == 0:
			flagship = ship.id
		p.fleet_t = Rules.BUILDER_REST if building else Rules.FLEET_REST
		ship.pos = Rules.wrap_pos(p.pos + Vector2.from_angle(i * 2.4) * 900.0 * minf(i, 1.0))
		ship.race = race_of(p)
		ship.energy = grade * (Rules.FLEET_ENERGY if i > 0 else (Dyson.toughness(self) if building else Rules.CRUISER_ENERGY))
		ship.salvo = roundi(grade * (Rules.CRUISER_SALVO if i == 0 else Rules.FLEET_SALVO))
		ship.flagship = flagship
		ship.wing = i
		ship.mission = mission
		ship.goal = goal
		ship.chief = chief
		ship.prey = prey
		ship.fuel_t = Rules.FLEET_FUEL
		ship.think_t = 0.5 * i
		helper_added.emit(ship.id)
	return flagship != Rules.NONE


## Los planetas de su bando, o aliados, que tienen a `ship` en su zona de influencia la defienden de quien le disparó.
func _rally(ship: ShipState, attacker: int) -> void:
	for p: PlanetState in planets:
		var side: int = side_of(p)
		if side != Rules.NONE and relation(side, ship.side) == Rules.Pact.ALLY and Rules.delta(p.pos, ship.pos).length() < influence(p):
			_defend(p, attacker)


## El planeta saca su flota contra quien disparó, sea enemigo o neutral. No la gasta en quien no puede alcanzar.
func _defend(p: PlanetState, attacker: int) -> void:
	var side: int = side_of(p)
	if side == Rules.NONE or p.fleet_t > 0.0 or attacker < 0 or attacker >= ships.size():
		return
	var foe: ShipState = ships[attacker]
	if not foe.alive or foe.hidden() or relation(foe.side, side) == Rules.Pact.ALLY or not Rules.in_box(p.pos, foe.pos, Rules.FLEET_GUARD):
		return
	if _launch_fleet(p, side, Rules.Mission.DEFEND, p.id, Rules.NONE, attacker):
		tell_side(side, "%s lanza su flota de defensa" % p.title, &"text")


## Capitán responsable de lo que hace una nave: él mismo, o quien mandó la flota.
func chief_of(id: int) -> int:
	if id < 0 or id >= ships.size():
		return Rules.NONE
	return id if id < captains else ships[id].chief


## Baja sin explosión ni recompensa.
func retire(helper: ShipState) -> void:
	helper.alive = false
	helper.eliminated = true


func _tick_drone(drone: ShipState, dt: float) -> void:
	var prey: ShipState = ships[drone.prey]
	if prey.eliminated or planets[drone.home].empire == 0 or not at_war(drone.side, prey.side):
		retire(drone)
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


func _tick_trader(ship: ShipState, dt: float) -> void:
	var to: PlanetState = planets[ship.route_to]
	if minf(route_share(to, ship.side), route_share(planets[ship.route_from], ship.side)) == 0.0:
		notice.emit(ship.trader_of, "Ruta perdida: %s ya no es de tu facción ni afín" % (to.title if route_share(to, ship.side) == 0.0 else planets[ship.route_from].title), &"alert")
		retire(ship)
		return
	if ship.think_t > 0.0:
		ship.think_t -= dt
		var here: PlanetState = planets[ship.route_from]
		if here.station() > 0:
			# Atracado: gira enganchado a la estación, de proa a ella.
			var arm: Vector2 = Rules.delta(here.station_pos(), ship.pos).rotated(-Rules.STATION_SPIN * dt)
			ship.pos = Rules.wrap_pos(here.station_pos() + arm)
			ship.heading = rotate_toward(ship.heading, (-arm).angle(), Rules.TRADER_TURN * dt)
		return
	var berth: Vector2 = _berth(ship, to, planets[ship.route_from].pos)
	var way: Vector2 = Rules.delta(ship.pos, berth)
	var step: float = Rules.TRADER_NOTCH * ship.race.speed * ship.pace() * Rules.SPEED_UNIT * dt
	ship.vel = way.normalized() * step / dt
	# Al soltarse retrocede y da la vuelta lejos de la estación, sin cruzar a los demás.
	var last: PlanetState = planets[ship.route_from]
	if last.station() > 0 and ship.think_t > -Rules.TRADER_UNDOCK:
		ship.think_t -= dt
		var off: Vector2 = Rules.delta(last.station_pos(), ship.pos).normalized()
		ship.vel = off * step / dt
		ship.heading = rotate_toward(ship.heading, off.angle(), Rules.TRADER_TURN * dt)
		ship.pos = Rules.wrap_pos(ship.pos + off * step)
		return
	ship.heading = rotate_toward(ship.heading, way.angle(), Rules.TRADER_TURN * dt) if way.length() > 1.0 else ship.heading
	if way.length() > step:
		ship.pos = Rules.wrap_pos(ship.pos + way.normalized() * step)
		return
	ship.pos = berth
	ship.vel = Vector2.ZERO
	ship.think_t = Rules.TRADER_STOP
	var income: int = trade_income(ship, planets[ship.route_from], to, ship.cargo)
	to.resources = minf(to.resources + ship.cargo, Rules.MAX_RESOURCES)
	for c: int in [Rules.Cat.PORT, Rules.Cat.MANUFACTURING]:
		to.levels[c] = maxf(to.levels[c], minf(to.levels[c] + Rules.TRADE_GROWTH, to.world().cap(c)))
	ship.earned += income
	pay(ships[ship.trader_of], income)
	Secrets.add(self, ship.side, Rules.Quest.ROUTES, income)
	trade_done.emit(ship.id, to.id, income)
	ship.route_to = ship.route_from
	ship.route_from = to.id
	_load(ship)


## Muelle de `p` para un carguero que viene de `from`: el suyo o, si va a estar ocupado cuando llegue, otro.
func _berth(ship: ShipState, p: PlanetState, from: Vector2) -> Vector2:
	# Cada uno prefiere un muelle distinto.
	var step: float = (ship.id % 3 - 1) * PI / 4.0
	var own: Vector2 = p.berth(from, step)
	if p.station() == 0:
		return own
	var dock: Vector2 = p.station_pos()
	var wait: float = Rules.delta(ship.pos, own).length() / (Rules.TRADER_NOTCH * ship.race.speed * Rules.SPEED_UNIT)
	# Dónde van a estar los atracados: giran con la estación.
	var taken: PackedVector2Array = []
	for i: int in range(captains, ships.size()):
		var other: ShipState = ships[i]
		if other != ship and other.alive and other.trader_of != Rules.NONE and other.route_from == p.id and other.think_t > wait:
			taken.append(Rules.delta(dock, other.pos).rotated(-Rules.STATION_SPIN * wait))
	for i: int in 13:
		@warning_ignore("integer_division")
		var spot: Vector2 = p.berth(from, step + (i + 1) / 2 * PI / 6.0 * (1.0 if i % 2 else -1.0))
		var arm: Vector2 = Rules.delta(dock, spot)
		var free: bool = true
		for busy: Vector2 in taken:
			free = free and arm.distance_to(busy) > Rules.BERTH_GAP
		if free:
			return spot
	return own


## Solo exporta mineral el extremo que tiene más.
func _load(trader: ShipState) -> void:
	var from: PlanetState = planets[trader.route_from]
	var spare: float = minf(from.resources - Rules.TRADE_RESERVE, from.resources - planets[trader.route_to].resources) / 2.0
	trader.cargo = clampf(spare, 0.0, Rules.TRADER_HOLD)
	from.resources -= trader.cargo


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
	shot.power = roundi(power * Balance.of(weapon))
	shot.pos = from
	shot.vel = path.normalized() * Catalog.WEAPONS[weapon].speed
	shot.life = path.length() / Catalog.WEAPONS[weapon].speed
	_shot_count += 1
	shot.id = _shot_count
	shots.append(shot)
	launched.emit(shot)


func _tick_shots(dt: float) -> void:
	var live: Array[ShotState] = []
	var done: Array[ShotState] = []
	var mines: Array[ShotState] = shots.filter(func(s: ShotState) -> bool: return s.armed)
	for shot: ShotState in shots:
		var step: float = minf(dt, shot.life) if not shot.armed else 0.0
		var from: Vector2 = shot.pos
		shot.pos = Rules.wrap_pos(shot.pos + shot.vel * step)
		shot.life -= dt
		if shot.armed:
			(done if shot.life <= 0.0 or _touched(shot, shot.pos, shot.pos, mines) else live).append(shot)
		elif shot.life <= 0.0 and shot.weapon == Rules.Weapon.MINE:
			shot.armed = true
			shot.vel = Vector2.ZERO
			shot.life = Rules.MINE_LIFE
			live.append(shot)
		elif shot.life <= 0.0 or _touched(shot, from, shot.pos, mines):
			done.append(shot)
		else:
			live.append(shot)
	shots = live
	while not done.is_empty():
		var shot: ShotState = done.pop_front()
		_explode(shot)
		done.append_array(_set_off(shot))


## Saca de juego las minas que hace estallar una explosión, estén como estén de camufladas.
func _set_off(shot: ShotState) -> Array[ShotState]:
	var hit: Array[ShotState] = []
	if shot.weapon != Rules.Weapon.PLAGUE:
		hit = shots.filter(func(s: ShotState) -> bool: return s.armed and Rules.blast(shot.power, shot.pos, s.pos) >= Rules.MINE_HULL)
	for mine: ShotState in hit:
		shots.erase(mine)
	return hit


## ¿Toca una nave? Las minas armadas, cualquiera; el resto, solo hostiles. Los disparos también tocan minas que no sean aliadas.
func _touched(shot: ShotState, from: Vector2, to: Vector2, mines: Array[ShotState] = []) -> bool:
	if shot.weapon == Rules.Weapon.PLAGUE or (shot.weapon == Rules.Weapon.MINE and not shot.armed):
		return false
	var path: Vector2 = Rules.delta(from, to)
	var gunner: ShipState = ships[shot.owner] if shot.owner >= 0 and shot.owner < ships.size() else null
	for ship: ShipState in ships:
		if not ship.alive:
			continue
		if shot.armed:
			if Rules.in_box(shot.pos, ship.pos, Rules.MINE_CONTACT):
				return true
		elif at_war(ship.side, shot.side) and (not ship.hidden() or (gunner != null and gunner.sees(ship))):
			var to_ship: Vector2 = Rules.delta(from, ship.pos)
			var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(to_ship, Vector2.ZERO, path)
			if nearest.distance_squared_to(to_ship) < Rules.CONTACT * Rules.CONTACT:
				shot.pos = Rules.wrap_pos(from + nearest)
				return true
	if not shot.armed:
		for mine: ShotState in mines:
			var to_mine: Vector2 = Rules.delta(from, mine.pos)
			var spot: Vector2 = Geometry2D.get_closest_point_to_segment(to_mine, Vector2.ZERO, path)
			if spot.distance_squared_to(to_mine) < Rules.CONTACT * Rules.CONTACT and relation(shot.side, mine.side) != Rules.Pact.ALLY:
				shot.pos = Rules.wrap_pos(from + spot)
				return true
	return false


func _explode(shot: ShotState) -> void:
	shot_ended.emit(shot.id)
	exploded.emit(shot.pos, shot.weapon, shot.power)
	if shot.weapon != Rules.Weapon.PLAGUE:
		for ship: ShipState in ships.duplicate():
			var raw: int = Rules.blast(shot.power, shot.pos, ship.pos)
			damage_ship(ship, raw, shot.owner)
			if shot.owner == 0 and raw >= Rules.MIN_DAMAGE:
				Missions.check(self, &"hit", [shot.weapon, ship.id])
			if shot.weapon == Rules.Weapon.MINE and ship.alive and raw >= Rules.MIN_DAMAGE:
				ship.slow_t = Rules.MINE_SLOW * Balance.of(Balance.Part.MINE_SLOW)
	for p: PlanetState in planets:
		var damage: int = Rules.blast(shot.power, shot.pos, p.pos)
		if damage > 100 and shot.owner != -(p.id + 1):
			_strike_planet(p, damage, shot)
			if shot.owner == 0:
				Missions.check(self, &"strike", [shot.weapon, p.id])
	if shot.life == INF:
		Missions.check(self, &"mine_gone")
	if shot.weapon != Rules.Weapon.PLAGUE:
		for sun: int in suns.size():
			Dyson.strike(self, sun, Rules.blast(shot.power, shot.pos, suns[sun]), shot)


func _strike_planet(p: PlanetState, raw: int, shot: ShotState) -> void:
	p.react_every = maxf(p.react_every - raw / 1000.0, Rules.REACT_MIN)
	if p.empire == 0:
		return
	# Antes del daño: quien escucha necesita saber de quién era.
	planet_hit.emit(p.id, shot.owner)
	var by_captain: bool = chief_of(shot.owner) != Rules.NONE
	if shot.weapon == Rules.Weapon.PLAGUE:
		p.plague = minf(p.plague + raw, Rules.SCALE)
	else:
		var damage: int = raw
		if p.shields > 0:
			damage = raw >> (p.shields >> _screams_in(Rules.sector(p.pos)))
			if p.shield_heat < Rules.PLANET_LAYER_HEAT:
				p.shield_heat += raw / Balance.of(Balance.Part.PLANET_LAYER)
			else:
				p.shields -= 1
				p.shield_heat = 0.0
		# Primero la gente: si muere, los recursos recuperan el desarrollo aún intacto.
		var left: float = Rules.survivors(p.population, damage)
		if shot.weapon == Rules.Weapon.NEUTRON and left < 1.0:
			p.ruin_t = p.population / Rules.RUIN_PEOPLE_PER_SECOND
			_tell_visitors(p, "%s arrasado: inhabitable por %d s" % [p.title, ceili(p.ruin_t)], &"alert")
		var people: float = p.population
		var victim: int = side_of(p)
		_grow(p, left - people)
		if by_captain and at_war(victim, shot.side) and victim != Rules.NONE:
			Secrets.add(self, shot.side, Rules.Quest.SCOURGE, people - p.population)
			if p.empire == 0 and shot.owner >= captains:
				Secrets.add(self, shot.side, Rules.Quest.ADMIRAL, 1.0)
		for c: int in p.levels.size():
			p.levels[c] = maxf(p.levels[c] - damage, 0.0)
		if p.population > 0.0 and p.population < Rules.DISTRESS_POPULATION and by_captain:
			_ask_help(p)
	if by_captain:
		Diplomacy.hurt(self, side_of(p), shot.side, raw)
		sway(p, shot.side, -raw)
	_defend(p, shot.owner)


# --- Planetas ----------------------------------------------------------------

func _grow(p: PlanetState, change: float) -> void:
	p.population = minf(p.population + change, Rules.MAX_POPULATION)
	if p.population < 1.0:
		p.clear_society()
		planet_changed.emit(p.id)


func _ask_help(p: PlanetState) -> void:
	if not p.distress:
		p.distress = true
		_tell_visitors(p, "%s pide auxilio" % p.title, &"alert")


func tell_side(side: int, text: String, kind: StringName) -> void:
	for i: int in config.humans:
		if ships[i].side == side:
			notice.emit(i, text, kind)


func _tell_visitors(p: PlanetState, text: String, kind: StringName) -> void:
	for i: int in config.humans:
		if p.visited & 1 << i and Fog.sees(self, ships[i].side, p):
			notice.emit(i, text, kind)


func _every_second() -> void:
	Diplomacy.tick_offers(self)
	for p: PlanetState in planets:
		p.shield_heat = maxf(p.shield_heat - Rules.PLANET_COOLING * Balance.of(Balance.Part.PLANET_RECOVERY), 0.0)
		p.react_every = minf(p.react_every + Rules.REACT_RECOVER, Rules.REACT_MAX)
		p.react_t += 1.0
		if p.fleet_t > 0.0 and not fleet_out(p):
			p.fleet_t = maxf(p.fleet_t - 1.0, 0.0)
		if p.ruin_t > 0.0:
			p.ruin_t = maxf(p.ruin_t - 1.0, 0.0)
			if p.ruin_t == 0.0:
				planet_changed.emit(p.id)
				_tell_visitors(p, "%s vuelve a ser habitable" % p.title, &"text")
		if p.empire > 0 and p.react_t >= p.react_every:
			_planet_reacts(p)
		_station_fires(p)
	for i: int in captains:
		var ship: ShipState = ships[i]
		if ship.alive:
			ship.worth = ship.gear()
		if ship.alive and ship.beam_t > 0.0:
			for p: PlanetState in planets:
				if p.plague > 0.0 and Rules.sector(p.pos) == Rules.sector(ship.pos):
					p.plague = floorf(p.plague / 2.0)
					sway(p, ship.side, 500.0)
	Dyson.tick(self)
	Secrets.tick(self)
	Fog.tick(self)


func _planet_reacts(p: PlanetState) -> void:
	var side: int = side_of(p)
	for i: int in captains:
		var ship: ShipState = ships[i]
		if not ship.alive or not hostile_to(ship, p) or ship.hidden() or not p.visited & 1 << i:
			continue
		if Rules.sector(ship.pos) != Rules.sector(p.pos):
			continue
		p.react_t = 0.0
		var roll: int = rng.randi_range(0, 19)
		if roll >= PLANET_ARMS.size():
			# Los drones necesitan bando: un planeta indeciso no los tiene.
			if side != Rules.NONE:
				_launch_drone(p, ship)
			return
		var weapon: int = PLANET_ARMS[roll]
		var def: WeaponDef = Catalog.WEAPONS[weapon]
		if weapon >= Rules.Weapon.MINE:
			if p.stock[def.ammo] < 1.0:
				return
			p.stock[def.ammo] -= 1.0
		var power: int = roundi(Rules.PLANET_LASER_POWER * Balance.of(Balance.Part.PLANET_LASER)) if weapon == Rules.Weapon.LASER else def.power
		_launch(-(p.id + 1), side, weapon, power, p.pos, lead(p.pos, ship, weapon))
		fired.emit(-(p.id + 1), weapon)
		return


## La estación dispara al hostil más cercano: capitanes que ya orbitaron el planeta, cualquiera
## si lo están atacando, y las flotas que vienen por él.
func _station_fires(p: PlanetState) -> void:
	var tier: int = p.station()
	if tier == 0 or (_seconds + p.id) % (Rules.STATION_TIERS + 1 - tier) != 0:
		return
	var from: Vector2 = p.station_pos()
	var best: float = Rules.STATION_RANGE
	var prey: ShipState = null
	for ship: ShipState in ships:
		if not ship.alive or ship.hidden() or not hostile_to(ship, p):
			continue
		var distance: float = Rules.delta(from, ship.pos).length()
		var foe: bool = ship.mission == Rules.Mission.ATTACK and ship.goal == p.id
		if ship.id < captains:
			foe = p.visited & 1 << ship.id or p.react_every < Rules.REACT_MAX
		if foe and distance < best:
			best = distance
			prey = ship
	if prey != null:
		_launch(-(p.id + 1), side_of(p), Rules.Weapon.LASER, roundi(Rules.STATION_POWER * Balance.of(Balance.Part.STATION)), from, lead(from, prey, Rules.Weapon.LASER))
		fired.emit(-(p.id + 1), Rules.Weapon.LASER)


func _planet_turn(p: PlanetState) -> void:
	var development: float = p.development()
	var liked: Vector2 = favourite(p)
	if p.distress and liked.x >= 0.0:
		sway(p, int(liked.x), -50.0)
	if p.shields < p.level(Rules.Cat.DEFENSE) and p.stock[Rules.Item.SHIELD] >= 10.0:
		p.shields += 1
		p.stock[Rules.Item.SHIELD] -= 10.0
	var use: float = maxf(floorf((p.population - development / 4.0) / 1024.0), 0.0)
	p.resources = clampf(p.resources - use, 0.0, Rules.MAX_RESOURCES)
	if p.resources < 1.0:
		_ask_help(p)
		_grow(p, -maxf(p.population / 128.0, 1.0))
	elif p.population < p.max_population():
		var pace: float = race_of(p).growth * p.fertility() * (Rules.POWER_GROWTH if p.empire > captains and side_of(p) == Rules.NONE else 1.0)
		_grow(p, minf(p.population / 128.0 * pace, p.max_population() - p.population))
	if p.empire == 0:
		return
	p.resources = minf(p.resources + p.level(Rules.Cat.MINING), Rules.MAX_RESOURCES)
	if liked.x >= 0.0 and p.colonist_side != int(liked.x):
		p.colonist_side = int(liked.x)
		p.colonists = 0.0
	p.colonists = minf(p.colonists + colonist_rate(p), colonist_room(p))
	for i: int in captains:
		if ships[i].alive and ships[i].orbit == p.id:
			_board(ships[i], p)
	if p.plague >= 1.0:
		var toll: float = maxf(p.plague / 64.0, 1.0)
		p.plague = minf(p.plague + toll, Rules.SCALE)
		# Se contagia más donde hay más gente.
		_grow(p, -toll * p.population / Rules.CROWD)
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
			made *= p.level(Rules.Cat.MANUFACTURING) * 100.0 * Rules.LEVEL / Rules.SCALE / Rules.SCALE / 256.0
			p.stock[i] = minf(p.stock[i] + made, def.max_stock)


## Tributo de un planeta para cada capitán en pie de su bando.
func tribute(p: PlanetState) -> float:
	var payees: int = 0
	for i: int in captains:
		payees += int(ships[i].side == side_of(p) and not ships[i].eliminated)
	var taught: float = 1.0 + Rules.EDUCATION_TAX * p.level(Rules.Cat.EDUCATION)
	return (p.population + p.development() / 4.0) * taught / payees if payees > 0 else 0.0


func _collect_taxes() -> void:
	var income: PackedFloat32Array = []
	income.resize(sides)
	for p: PlanetState in planets:
		if side_of(p) != Rules.NONE:
			income[side_of(p)] += tribute(p)
	for i: int in captains:
		if not ships[i].eliminated:
			pay(ships[i], int(income[ships[i].side]))


## Un bando cae sin capitanes o sin planetas afines. Termina si no queda ninguna persona, queda uno solo
## o los dos últimos son aliados.
func _check_end() -> void:
	var reason: String = ""
	for side: int in sides:
		if fallen[side]:
			continue
		var alive: int = 0
		for i: int in captains:
			alive += int(ships[i].side == side and not ships[i].eliminated)
		var lost: String = "sin naves" if alive == 0 else ("sin planetas afines" if count_planets(side) == 0 else "")
		if lost != "":
			reason = lost
			_fall(side)
	var people: int = 0
	for i: int in config.humans:
		people += int(not fallen[ships[i].side])
	var standing_sides: int = fallen.count(0)
	if people == 0 or standing_sides == 1 or (standing_sides == 2 and Diplomacy.ally_of(self, leader()) != Rules.NONE):
		_finish(leader(), reason)
	elif config.minutes > 0 and time >= config.minutes * 60.0:
		_finish(leader(), "fin del tiempo")


## Bando en pie con más puntuación. En empate no gana el jugador.
func leader() -> int:
	var best: float = -1.0
	var found: int = Rules.NONE
	for side: int in range(sides - 1, -1, -1):
		var points: float = score(side)
		if not fallen[side] and points > best:
			best = points
			found = side
	return found


## Premio por destruir a un capitán: crece con su equipo, y más si su bando va primero.
func captain_bounty(ship: ShipState) -> int:
	return mini(Rules.BASE_BOUNTY + int(ship.worth * (Rules.LEADER_BOUNTY if ship.side == leader() else Rules.CAPTAIN_BOUNTY)), Rules.MAX_BOUNTY)


func _fall(side: int) -> void:
	fallen[side] = 1
	Diplomacy.forget(self, side)
	if spheres.has(side):
		Dyson.fall(self, spheres.find(side))
	for ship: ShipState in ships:
		if ship.side == side and not ship.eliminated:
			retire(ship)
	notice.emit(Rules.NONE, "%s: facción derrotada" % side_title(side), &"mineral")
	for p: PlanetState in planets:
		if p.empire > 0:
			planet_changed.emit(p.id)


func _finish(winner: int, reason: String) -> void:
	if over:
		return
	over = true
	revealed.emit(quests, quest_now)
	game_over.emit(winner, reason)
