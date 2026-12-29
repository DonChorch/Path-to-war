class_name CaptainAI
extends RefCounted
## Capitán automático. Misma máquina de estados para todos; los diferencia su misión secreta.
## Usa las mismas órdenes públicas que el jugador y solo los planetas que visitó, o todos con la Guía planetaria.

enum State { IDLE, TRAVEL, MINE, FIGHT, BOMB, SIEGE }
enum Goal { MINE, SELL, SHOP, REFUEL, INVEST, COLONIZE, BOMB, HUNT, SIEGE }

## Todos los rivales juegan igual: comercian, colonizan y pelean. Lo que cambia es la misión secreta que les tocó.
## fight: daño acumulado que tolera antes de responder. hunt/bomb: probabilidad de buscar pelea.
## invest: fracción de créditos que invierte por visita. fleet: probabilidad de mandar una flota en cada visita.
## routes: rutas comerciales que intenta mantener. mood: disposición a pactar (`Diplomacy.leaning`).
const PLAN: Dictionary[StringName, float] = {&"fight": 500.0, &"hunt": 0.1, &"bomb": 0.12, &"invest": 0.2, &"routes": 3.0, &"fleet": 0.25, &"mood": 0.0}
## Lo que cada `Rules.Quest` cambia de `PLAN`.
const QUEST_PLANS: Array[Dictionary] = [
	{&"invest": 0.9},
	{&"hunt": 0.4, &"mood": -25.0},
	{&"routes": Rules.MAX_ROUTES, &"mood": 25.0},
	{&"hunt": 0.4, &"mood": -25.0},
	{&"invest": 0.9},
	{&"mood": -25.0},
	{&"mood": 25.0},
	{&"routes": Rules.MAX_ROUTES, &"mood": 25.0},
	{&"bomb": 0.4, &"mood": -25.0},
]
## En los tutoriales, el rival no busca pelea.
const CALM: Dictionary[StringName, float] = {&"fight": 2000.0, &"hunt": 0.0, &"bomb": 0.0, &"invest": 0.4, &"routes": 5.0, &"fleet": 0.1, &"mood": 25.0}
## Segundos entre decisiones, antes de la dificultad.
const REST: float = 1.8
## Prioridad de inversión de la base.
const INVEST_ORDER: PackedInt32Array = [Rules.Cat.PORT, Rules.Cat.DEFENSE, Rules.Cat.EDUCATION, Rules.Cat.MANUFACTURING, Rules.Cat.MINING, Rules.Cat.FARMING]
## Equipo que compra, por orden, y hasta cuánto.
const SHOPPING: Array[Vector2i] = [
	Vector2i(Rules.Item.TORPEDO, 60), Vector2i(Rules.Item.SHIELD, 2), Vector2i(Rules.Item.ENERGY_POD, 2), Vector2i(Rules.Item.CARGO_POD, 1),
	Vector2i(Rules.Item.CHARGE_POD, 2), Vector2i(Rules.Item.MINE, 20), Vector2i(Rules.Item.SHIELD, 4), Vector2i(Rules.Item.ENERGY_POD, 5),
	Vector2i(Rules.Item.GUIDE, 1), Vector2i(Rules.Item.PLASMA, 60), Vector2i(Rules.Item.CARGO_POD, 5), Vector2i(Rules.Item.NEUTRON, 4), Vector2i(Rules.Item.SHIELD, 5), Vector2i(Rules.Item.CHARGE_POD, 5),
	Vector2i(Rules.Item.BOOST_TANK, 1), Vector2i(Rules.Item.ENGINE, 2), Vector2i(Rules.Item.BOOST_TANK, 3), Vector2i(Rules.Item.DETECTOR, 2),
]
## Segundos sin atacar por iniciativa propia, según la dificultad. En partidas de menos de 20 minutos, en proporción.
const PEACE: PackedFloat32Array = [360.0, 180.0, 60.0]
## Escudos y módulos de energía con los que sale a atacar: con menos, muere y vuelve peor equipado.
const WAR_SHIELDS: int = 4
const WAR_PODS: int = 3
## Lo que se supone que dura una partida sin límite, en segundos.
const OPEN_SPAN: float = 2000.0
## Entre estas partes de la partida, todos suben hasta esta probabilidad de cazar y de bombardear. Al que va muy atrás se le duplica.
const LATE_START: float = 0.3
const LATE_FULL: float = 0.6
const LATE_ANGER: float = 0.15
## Probabilidad de ir contra el que va primero cuando se avisa que un rival está por cumplir su misión.
const ALARM_ANGER: float = 0.35
## Desde esta parte de la partida, el Magnate junta y el Almirante gasta en flotas; antes crecen como todos.
const FOCUS_START: float = 0.4
## Lo básico de `SHOPPING`: es todo lo que compran el Magnate mientras junta, el Almirante, que lo gasta en flotas, y quien vive de sumar planetas.
const BASICS: int = 7
## Créditos con los que sale a invertir, y con los que sale quien vive de sumar planetas.
const INVEST_FROM: int = 60000
const SETTLE_FROM: int = 30000
## El que va primero cuenta como si estuviera a esta fracción de la distancia.
const LEADER_LURE: float = 0.4
## Y su capitán, a esta. Con la recompensa en su tope, la caza llega a esta probabilidad y dura estos segundos.
const BOUNTY_LURE: float = 0.25
const BOUNTY_ANGER: float = 0.6
const BOUNTY_TIME: float = 120.0
const HOPELESS: float = 1e18
## Distancia que descuenta, como mucho, por el mineral de un planeta conocido. A uno sin explorar se la suma: ir a ciegas termina en mundos enemigos.
const ORE_WORTH: float = 4000.0
## Con Némesis, sus marcados cuentan como si estuvieran a esta fracción de la distancia.
const MARK_LURE: float = 0.3
## Un capitán de cada tantos ahorra para la esfera, desde este segundo.
const DREAMERS: int = 2
const SAVE_START: float = 300.0
## Probabilidad de atacar una esfera ajena mientras se construye; cerrada, van siempre.
const SIEGE_CHANCE: float = 0.6
## Hasta dónde vigila su propia esfera, y con qué resistencia le manda refuerzos.
const GUARD_RANGE: float = 9000.0
const REPAIR_BELOW: float = 0.5
const FIGHT_TIME: float = 60.0
const STANDOFF: float = 2200.0

var ship: ShipState
var state: State = State.IDLE
var goal: Goal = Goal.MINE
var target: int = Rules.NONE
## Parte del tanque con la que enciende el impulso en un viaje, y la que se guarda.
const BOOST_START: float = 0.9
const BOOST_KEEP: float = 0.35

var _wait: float = 0.0
var _clock: float = 0.0


func _init(captain: ShipState) -> void:
	ship = captain


## Un valor de `PLAN` con lo que cambia su misión.
func plan(sim: GameSim, key: StringName) -> float:
	if sim.mission != Rules.NONE:
		return CALM[key]
	var quest: int = _quest(sim)
	return PLAN[key] if quest == Rules.NONE else float(QUEST_PLANS[quest].get(key, PLAN[key]))


func think(sim: GameSim, dt: float) -> void:
	ship.boost = false
	if not ship.alive:
		_rest(sim)
		return
	_clock -= dt
	_react(sim)
	match state:
		State.IDLE:
			_wait -= dt
			if _wait <= 0.0:
				_choose(sim)
		State.TRAVEL:
			_travel(sim)
		State.MINE:
			if not ship.mining:
				_rest(sim)
		State.FIGHT:
			_fight(sim, dt)
		State.BOMB:
			_bomb(sim)
		State.SIEGE:
			_siege(sim)


func low_energy() -> bool:
	return ship.energy < float(maxi(666, ship.max_energy() / 3) >> (ship.layers() / 2))


## Lo que dura la partida, en segundos: marca el ritmo de todo lo demás.
static func span(sim: GameSim) -> float:
	return sim.config.minutes * 60.0 if sim.config.minutes > 0 else OPEN_SPAN


static func at_peace(sim: GameSim) -> bool:
	return sim.time < PEACE[sim.config.difficulty] * minf(span(sim) / 1200.0, 1.0)


## Cuánto le falta para alcanzar al que va primero: 0 si es él, cerca de 1 si no tiene casi nada.
func _behind(sim: GameSim) -> float:
	return clampf(1.0 - sim.score(ship.side) / maxf(sim.score(sim.leader()), 1.0), 0.0, 1.0)


## ¿Está por cumplir su misión?
func _closing(sim: GameSim) -> bool:
	return _quest(sim) != Rules.NONE and sim.quest_now[ship.side] >= Secrets.goal(sim, ship.side, _quest(sim)) * Rules.QUEST_WARNING


## Interrupciones: huir con poca energía o contestar a quien le dispara.
func _react(sim: GameSim) -> void:
	if low_energy():
		if goal != Goal.REFUEL and ship.orbit < 0:
			_go(sim, Goal.REFUEL)
	elif ship.grudge > plan(sim, &"fight") and ship.grudge_id != Rules.NONE:
		ship.grudge = 0
		if sim.ships[ship.grudge_id].alive and sim.at_war(ship.side, sim.ships[ship.grudge_id].side) and not sim.barrier_kills(ship):
			_hunt(ship.grudge_id)


func _choose(sim: GameSim) -> void:
	_send_builders(sim)
	if low_energy():
		_go(sim, Goal.REFUEL)
	elif _ready_for_war(sim) and (_guard(sim) or _start_siege(sim)):
		return
	elif _ready_for_war(sim) and sim.rng.randf() < _anger(sim, &"hunt"):
		_go(sim, Goal.HUNT)
	elif _ready_for_war(sim) and sim.rng.randf() < _anger(sim, &"bomb"):
		_go(sim, Goal.BOMB)
	elif _wish(sim) != Rules.NONE and _go(sim, Goal.SHOP):
		return
	elif ship.colonists >= Rules.MIN_COLONY and _go(sim, Goal.COLONIZE):
		return
	elif ship.credits >= (SETTLE_FROM if _settles(sim) else INVEST_FROM) and not _saving(sim) and _go(sim, Goal.INVEST):
		return
	elif ship.cargo >= ship.max_cargo() * 0.9:
		_go(sim, Goal.SELL)
	else:
		_go(sim, Goal.MINE)


## Probabilidad de buscar pelea: la de su misión, o la que pida la partida si es mayor.
## Crece con el tiempo, con lo atrasado que va, con la recompensa y si un rival está por ganar.
func _anger(sim: GameSim, key: StringName) -> float:
	var value: float = plan(sim, key)
	if sim.mission != Rules.NONE:
		return value
	var alarm: bool = Secrets.rival_near(sim, ship.side)
	if _closing(sim):
		if value > PLAN[key]:
			return minf(value * 2.0, 1.0)
		# Le falta poco y no es peleando: no se arriesga.
		if not alarm:
			return 0.0
	value = maxf(value, LATE_ANGER * (1.0 + _behind(sim)) * clampf(inverse_lerp(LATE_START, LATE_FULL, sim.time / span(sim)), 0.0, 1.0))
	if alarm:
		value = maxf(value, ALARM_ANGER)
	return maxf(value, _bounty(sim) * BOUNTY_ANGER / Rules.MAX_BOUNTY if key == &"hunt" else 0.0)


## La recompensa más alta que puede cobrar por un capitán del bando que va primero.
func _bounty(sim: GameSim) -> int:
	var first: int = sim.leader()
	var best: int = 0
	for i: int in sim.captains:
		if sim.ships[i].side == first and sim.ships[i].alive and sim.at_war(first, ship.side):
			best = maxi(best, sim.captain_bounty(sim.ships[i]))
	return best


func _quest(sim: GameSim) -> int:
	return sim.quests[ship.side]


## ¿Le tocó esa misión y ya es hora de dedicarse a ella?
func _focused(sim: GameSim, quest: int) -> bool:
	return sim.mission == Rules.NONE and _quest(sim) == quest and sim.time >= span(sim) * FOCUS_START


## ¿Su misión es sumar planetas y gente?
func _settles(sim: GameSim) -> bool:
	return sim.mission == Rules.NONE and _quest(sim) in [Rules.Quest.DOMINION, Rules.Quest.EMPIRE]


## ¿Aspira a la esfera? Se decide por la semilla, sin gastar azar de la partida.
func _dreams(sim: GameSim) -> bool:
	return not sim.suns.is_empty() and _quest(sim) != Rules.Quest.MAGNATE and posmod(sim.config.seed_value + ship.id, DREAMERS) == 0


## Guarda los créditos: para la esfera, si puede construirla, o porque retenerlos es su misión.
func _saving(sim: GameSim) -> bool:
	if _quest(sim) == Rules.Quest.MAGNATE:
		return _focused(sim, Rules.Quest.MAGNATE) or ship.credits >= Secrets.goal(sim, ship.side, Rules.Quest.MAGNATE) * 0.2
	return sim.time >= SAVE_START and _dreams(sim) and _in_time(sim) and sim.spheres.find(ship.side) == Rules.NONE and sim.planets.any(func(p: PlanetState) -> bool: return sim.side_of(p) == ship.side and sim.can_attack(p))


## ¿Llegaría a terminar una esfera antes del final?
func _in_time(sim: GameSim) -> bool:
	var needed: float = Rules.SPHERE_BUILD[Dyson._tier(sim)] + Rules.SPHERE_HOLD[Dyson._tier(sim)] + 60.0
	return sim.config.minutes == 0 or sim.time + needed < sim.config.minutes * 60.0


## Manda la flota de construcción al sol libre más cercano, o refuerzos si la esfera está dañada.
func _send_builders(sim: GameSim) -> void:
	if not _dreams(sim) or ship.credits < Dyson.price(sim):
		return
	var own: int = sim.spheres.find(ship.side)
	if own == Rules.NONE and (not _in_time(sim) or Dyson.sun_of(sim, ship.side) != Rules.NONE):
		return
	if own != Rules.NONE and sim.sphere_hp[own] > Dyson.toughness(sim) * REPAIR_BELOW:
		return
	var best: float = HOPELESS
	var from: int = Rules.NONE
	var to: int = Rules.NONE
	for p: PlanetState in Dyson.yards(sim, ship):
		for sun: int in sim.suns.size():
			var distance: float = Rules.delta(p.pos, sim.suns[sun]).length()
			if distance < best and Dyson.open_to(sim, ship.side, sun):
				best = distance
				from = p.id
				to = sun
	Dyson.launch(sim, ship, from, to)


## Sale contra el capitán enemigo que ronda su esfera.
func _guard(sim: GameSim) -> bool:
	var own: int = sim.spheres.find(ship.side)
	if own == Rules.NONE:
		return false
	for i: int in sim.captains:
		var foe: ShipState = sim.ships[i]
		if foe.alive and sim.at_war(foe.side, ship.side) and ship.sees(foe) and Rules.delta(foe.pos, sim.suns[own]).length() < GUARD_RANGE and Fog.spots(sim, ship.side, foe, Fog.lookouts(sim, ship.side)):
			_hunt(i)
			return true
	return false


## Va contra la esfera enemiga más avanzada.
func _start_siege(sim: GameSim) -> bool:
	var found: int = Rules.NONE
	for sun: int in sim.suns.size():
		if sim.at_war(sim.spheres[sun], ship.side) and sim.spheres[sun] != Rules.NONE and (found == Rules.NONE or sim.sphere_t[sun] > sim.sphere_t[found]):
			found = sun
	if found == Rules.NONE or (Dyson.built(sim, found) < 1.0 and sim.rng.randf() >= SIEGE_CHANCE):
		return false
	target = found
	goal = Goal.SIEGE
	state = State.SIEGE
	_clock = FIGHT_TIME
	return true


func _siege(sim: GameSim) -> void:
	if _clock <= 0.0 or sim.spheres[target] == Rules.NONE or not sim.at_war(sim.spheres[target], ship.side):
		_rest(sim)
		return
	_bombard(sim, sim.suns[target])


## Armado y pasado el margen inicial de paz.
func _ready_for_war(sim: GameSim) -> bool:
	return not at_peace(sim) and ship.inv[Rules.Item.TORPEDO] >= 10 and ship.inv[Rules.Item.SHIELD] >= WAR_SHIELDS and ship.inv[Rules.Item.ENERGY_POD] >= WAR_PODS


## Fija meta y destino. Devuelve `false` si no hay dónde cumplirla.
func _go(sim: GameSim, new_goal: Goal) -> bool:
	goal = new_goal
	if goal == Goal.HUNT:
		var prey: int = _nearest_foe(sim)
		if prey == Rules.NONE:
			# Con niebla y sin nadie a la vista, los busca en un planeta enemigo que conozca.
			if sim.config.fog:
				return _go(sim, Goal.BOMB)
			_rest(sim)
			return false
		_hunt(prey)
		if prey < sim.captains and sim.ships[prey].side == sim.leader():
			_clock = BOUNTY_TIME
		return true
	target = Rules.NONE
	var best: float = HOPELESS
	var first: int = sim.leader()
	for p: PlanetState in sim.planets:
		var cost: float = _cost(sim, p, first)
		if cost < best:
			best = cost
			target = p.id
	if target == Rules.NONE:
		_rest(sim)
		return false
	state = State.BOMB if goal == Goal.BOMB else State.TRAVEL
	_clock = FIGHT_TIME
	return true


## ¿Sabe qué hay en `p`? Misma regla que el radar del jugador.
func _knows(sim: GameSim, p: PlanetState) -> bool:
	# shortcut: con niebla, lo que cambió sin que lo viera cuenta como sin explorar; no va a buscar lo que ya no está. Revisar si se la ve adivinar.
	return Fog.known(sim, ship, p) and not Fog.stale(sim, ship.side, p)


## Coste de cumplir la meta en `p`: distancia más penalización. `HOPELESS` si no sirve. `first`: el bando que va primero.
func _cost(sim: GameSim, p: PlanetState, first: int) -> float:
	if sim.barrier_kills(ship) and Rules.quadrant(ship.pos) != Rules.quadrant(p.pos):
		return HOPELESS
	var distance: float = Rules.delta(ship.pos, p.pos).length()
	if not _knows(sim, p):
		# Explora cuando el mineral conocido queda lejos: del planeta solo ve dónde está.
		return distance + ORE_WORTH if goal == Goal.MINE else HOPELESS
	match goal:
		Goal.MINE:
			return distance - minf(p.resources, ORE_WORTH) if p.empire == 0 and p.resources >= 500.0 else HOPELESS
		Goal.SELL:
			var useful: bool = sim.trades_with(ship, p) and sim.treasury[p.empire] > 2000.0
			return distance + p.resources * 0.3 if useful else HOPELESS
		Goal.SHOP:
			var item: int = _wish(sim)
			return distance if item != Rules.NONE and sim.trades_with(ship, p) and p.stock[item] >= 1.0 else HOPELESS
		Goal.REFUEL:
			return distance if p.empire > 0 and sim.stance(p, ship.side) == Rules.Pact.ALLY and p.fuel() > ship.max_energy() * 0.5 else HOPELESS
		Goal.INVEST:
			# Prefiere ganar planetas indecisos a mejorar los propios.
			var own: bool = sim.side_of(p) == ship.side
			if own and _focused(sim, Rules.Quest.ADMIRAL):
				# Primero un planeta que pueda lanzar flotas; con él listo, vuelve a buscarlas.
				return distance * MARK_LURE if p.fleet_t <= 0.0 and p.population >= Rules.FLEET_MIN_POPULATION else HOPELESS
			if _settles(sim) and sim.can_invest(ship, p):
				# Primero los indecisos con más gente; después, los propios que todavía pueden crecer.
				if not own:
					return distance - p.population
				return distance + 9000.0 if p.price(Rules.Cat.FARMING) > 0 else HOPELESS
			return distance + (9000.0 if own else 0.0) if sim.can_invest(ship, p) and p.development() < 29000.0 else HOPELESS
		Goal.COLONIZE:
			return distance if p.empire == 0 and p.ruin_t <= 0.0 else HOPELESS
		Goal.BOMB:
			var lure: float = LEADER_LURE if sim.side_of(p) == first else 1.0
			return (distance + p.shields * 6000.0 + p.population) * lure if sim.hostile_to(ship, p) else HOPELESS
	return HOPELESS


func _list(sim: GameSim) -> Array[Vector2i]:
	if _quest(sim) == Rules.Quest.MAGNATE and _saving(sim):
		return SHOPPING.slice(0, BASICS)
	if _focused(sim, Rules.Quest.ADMIRAL) or _settles(sim):
		# Sin conocer planetas no tiene a quién mandarle la flota, ni cuáles sumar.
		return [Vector2i(Rules.Item.GUIDE, 1)] + SHOPPING.slice(0, BASICS)
	return SHOPPING


## Primer ítem de la lista que falta, se puede pagar y alguien vende.
func _wish(sim: GameSim) -> int:
	for want: Vector2i in _list(sim):
		if ship.inv[want.x] * 2 < want.y or (want.y <= 5 and ship.inv[want.x] < want.y):
			if ship.credits < Catalog.ITEMS[want.x].price * maxi(1, want.y / 4):
				continue
			for p: PlanetState in sim.planets:
				if _knows(sim, p) and p.stock[want.x] >= 1.0 and sim.trades_with(ship, p):
					return want.x
	return Rules.NONE


func _travel(sim: GameSim) -> void:
	var p: PlanetState = sim.planets[target]
	if ship.orbit == p.id:
		_arrive(sim, p)
	elif Rules.in_box(ship.pos, p.pos, p.reach() * 0.9):
		ship.thrust = Vector2.ZERO
		if ship.orbit >= 0:
			sim.leave_orbit(ship)
		sim.enter_orbit(ship)
	elif _clock <= 0.0:
		_rest(sim)
	else:
		# Huye a fondo; de viaje, solo si es largo y guardando algo para huir.
		var spare: float = ship.max_boost() * (BOOST_KEEP if ship.burning else BOOST_START)
		ship.boost = low_energy() or (ship.boost_t > spare and Rules.delta(ship.pos, p.pos).length() > Rules.SECTOR)
		ship.steer_to(p.pos, 0.0)


func _arrive(sim: GameSim, p: PlanetState) -> void:
	match goal:
		Goal.MINE:
			if sim.set_mining(ship, true):
				state = State.MINE
				return
		Goal.SHOP:
			_shop(sim, p)
		Goal.INVEST:
			_improve(sim, p)
		Goal.COLONIZE:
			sim.colonize(ship, ship.colonists)
	# En cualquier parada aprovecha para vender y abrir una ruta.
	sim.sell_ore(ship)
	var routes: int = mini(sim.route_limit(ship.side), int(plan(sim, &"routes")))
	if ship.credits >= Rules.ROUTE_COST * 3 and sim.route_share(p, ship.side) > 0.0 and sim.routes_of(ship.id).size() < routes:
		_open_route(sim, p)
	var chance: float = 1.0 if _focused(sim, Rules.Quest.ADMIRAL) else (0.0 if _saving(sim) else plan(sim, &"fleet"))
	if not at_peace(sim) and sim.fleet_ready(ship) and ship.credits >= sim.fleet_cost(p) * (1.0 if _focused(sim, Rules.Quest.ADMIRAL) else 1.5) and sim.rng.randf() < chance:
		_send_fleet(sim)
	_rest(sim)


## Corta rutas o bombardea el planeta rival más fácil, a cara o cruz.
func _send_fleet(sim: GameSim) -> void:
	var admiral: bool = _quest(sim) == Rules.Quest.ADMIRAL
	if not admiral and sim.rng.randf() < 0.5:
		var first: int = sim.rng.randi_range(0, sim.sides - 1)
		for i: int in sim.sides:
			if sim.raid_routes(ship, (first + i) % sim.sides):
				return
	var best: float = HOPELESS
	var found: int = Rules.NONE
	for p: PlanetState in sim.planets:
		var side: int = sim.side_of(p)
		# El almirante busca los que su flota puede vaciar de una vez.
		var cost: float = Rules.delta(ship.pos, p.pos).length() * (0.1 if admiral else 1.0) + p.shields * 6000.0 + p.population * float(admiral) * 4.0
		var counts: bool = p.population >= Rules.ADMIRAL_PEOPLE or not _focused(sim, Rules.Quest.ADMIRAL)
		if _knows(sim, p) and counts and side != Rules.NONE and sim.at_war(side, ship.side) and cost < best:
			best = cost
			found = p.id
	sim.attack_planet(ship, found)


func _open_route(sim: GameSim, p: PlanetState) -> void:
	var best: int = 0
	var partner: int = Rules.NONE
	for other: PlanetState in sim.planets:
		if other.id != p.id:
			var income: int = sim.trade_income(ship, p, other, 0.0)
			if income > best:
				best = income
				partner = other.id
	sim.open_route(ship, partner)


func _shop(sim: GameSim, p: PlanetState) -> void:
	for want: Vector2i in _list(sim):
		var item: int = want.x
		var amount: int = mini(want.y - ship.inv[item], int(p.stock[item]))
		sim.buy(ship, item, mini(amount, ship.credits / Catalog.ITEMS[item].price))


func _improve(sim: GameSim, p: PlanetState) -> void:
	var budget: int = int(ship.credits * minf(plan(sim, &"invest") * (1.0 + _behind(sim)), 1.0)) + 5000
	if _settles(sim):
		# Agricultura hasta el tope: sin ella el planeta deja de crecer.
		budget -= sim.invest(ship, Rules.Cat.FARMING, budget)
	# Parejo: los primeros niveles son los más baratos.
	for level: int in range(1, Rules.LEVEL_COST.size() + 1):
		for category: int in INVEST_ORDER:
			if p.next_level(category) == level:
				budget -= sim.invest(ship, category, mini(budget, p.price(category)))
			if budget <= 0:
				return


func _hunt(prey: int) -> void:
	target = prey
	goal = Goal.HUNT
	state = State.FIGHT
	_clock = FIGHT_TIME


func _nearest_foe(sim: GameSim) -> int:
	var best: float = HOPELESS
	var found: int = Rules.NONE
	var first: int = sim.leader()
	var eyes: PackedVector2Array = Fog.lookouts(sim, ship.side)
	# También asalta cargueros.
	for i: int in sim.ships.size():
		var foe: ShipState = sim.ships[i]
		var distance: float = Rules.delta(ship.pos, foe.pos).length() * (1.0 if foe.side != first else (BOUNTY_LURE if i < sim.captains else LEADER_LURE))
		if _quest(sim) == Rules.Quest.NEMESIS and i in [sim.marks[ship.side * 2], sim.marks[ship.side * 2 + 1]]:
			distance *= MARK_LURE
		var builder: bool = foe.mission == Rules.Mission.BUILD and foe.flagship == i
		if not sim.at_war(foe.side, ship.side) or (foe.is_drone and foe.trader_of == Rules.NONE and not builder) or (sim.barrier_kills(ship) and Rules.quadrant(ship.pos) != Rules.quadrant(foe.pos)):
			continue
		if foe.alive and distance < best and ship.sees(foe) and Fog.spots(sim, ship.side, foe, eyes):
			best = distance
			found = i
	return found


func _fight(sim: GameSim, dt: float) -> void:
	var prey: ShipState = sim.ships[target]
	if _clock <= 0.0 or not prey.alive or not ship.sees(prey) or not sim.at_war(ship.side, prey.side) or not Fog.spots(sim, ship.side, prey, Fog.lookouts(sim, ship.side)):
		_rest(sim)
		return
	ship.steer_to(prey.pos, STANDOFF)
	# Lo alcanza con el impulso, guardando algo para huir.
	ship.boost = ship.boost_t > ship.max_boost() * (BOOST_KEEP if ship.burning else BOOST_START) and Rules.delta(ship.pos, prey.pos).length() > Rules.SECTOR
	if Rules.sector(prey.pos) != Rules.sector(ship.pos) or Rules.delta(ship.pos, prey.pos).length() > Rules.AIM_RANGE:
		return
	# Ritmos de la base por segundo: láser 6, torpedo 3 y mina 1 de cada 64 pasos.
	var roll: float = sim.rng.randf() / dt
	if roll < 1.1:
		_shoot_at(sim, prey, Rules.Weapon.LASER)
	elif roll < 1.7:
		_shoot_at(sim, prey, Rules.Weapon.TORPEDO)
	elif roll < 1.9:
		_shoot_at(sim, prey, Rules.Weapon.MINE)
	elif roll < 2.1:
		_shoot_at(sim, prey, Rules.Weapon.PLASMA)


## Dispara con adelanto y un error que baja con la dificultad.
func _shoot_at(sim: GameSim, prey: ShipState, weapon: int) -> void:
	var spread: float = [700.0, 380.0, 160.0][sim.config.difficulty]
	var miss := Vector2(sim.rng.randf_range(-spread, spread), sim.rng.randf_range(-spread, spread))
	sim.fire(ship, weapon, Rules.wrap_pos(sim.lead(ship.pos, prey, weapon) + miss))


func _bomb(sim: GameSim) -> void:
	var p: PlanetState = sim.planets[target]
	if _clock <= 0.0 or not sim.hostile_to(ship, p) or ship.inv[Rules.Item.TORPEDO] < 3:
		_rest(sim)
		return
	_bombard(sim, p.pos)


## Rodea un blanco fijo y le tira lo más pesado que lleve.
func _bombard(sim: GameSim, at: Vector2) -> void:
	ship.steer_to(at, STANDOFF)
	if Rules.delta(ship.pos, at).length() < Rules.AIM_RANGE * 0.6:
		for weapon: int in [Rules.Weapon.NEUTRON, Rules.Weapon.PLASMA, Rules.Weapon.TORPEDO]:
			if ship.inv[Catalog.WEAPONS[weapon].ammo] > 0:
				sim.fire(ship, weapon, at)
				return


func _rest(sim: GameSim) -> void:
	state = State.IDLE
	ship.thrust = Vector2.ZERO
	var pace: float = [2.0, 1.0, 0.0][sim.config.difficulty]
	_wait = REST * pace * sim.rng.randf_range(0.6, 1.4) + 0.2
