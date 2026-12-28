class_name Secrets
extends RefCounted
## Misiones secretas: cada bando recibe dos, elige una y gana la partida al cumplirla.
## El estado vive en `GameSim`, por bando: `deals`, `quests`, `quest_sum`, `quest_now`, `quest_hold`, `marks` y `mark_kills`.

## Ícono, título, qué hacer (`one` si la meta es 1) y qué tener en cuenta en cada `Rules.Quest`; %s es la cantidad.
const LIST: Array[Dictionary] = [
	{"icon": &"planet", "title": "Dominio", "text": "Ten %s planetas habitados durante 3 minutos seguidos.", "one": "Ten un planeta habitado durante 3 minutos seguidos.", "tip": "Si bajas de esa cantidad, el tiempo vuelve a empezar."},
	{"icon": &"target", "title": "Cazador", "text": "Destruye %s naves de capitanes rivales.", "one": "Destruye la nave de un capitán rival.", "tip": "Sus flotas y cargueros no cuentan."},
	{"icon": &"credits", "title": "Magnate", "text": "Junta %s créditos y no bajes de ahí por 2 minutos.", "tip": "Si destruyen tu nave, pierdes un cuarto de tu dinero."},
	{"icon": &"enemy", "title": "Némesis", "text": "Destruye %s naves entre tus dos rivales marcados.", "tip": "Hay un mínimo de cada uno."},
	{"icon": &"city", "title": "Imperio", "text": "Llega a %s habitantes entre todos tus planetas.", "tip": "Suman tus colonias chicas y grandes."},
	{"icon": &"fleets", "title": "Almirante", "text": "Deja sin habitantes %s planetas rivales con tus flotas.", "one": "Deja sin habitantes un planeta rival con tus flotas.", "tip": "Si lo vacía tu propia nave, no cuenta."},
	{"icon": &"ore", "title": "Barón del mineral", "text": "Reúne %s toneladas de mineral.", "tip": "Cuenta lo que vendes y lo que traen tus naves mineras."},
	{"icon": &"routes", "title": "Rey de las rutas", "text": "Gana %s créditos con tus rutas comerciales.", "tip": "Cuenta lo que cobras por cada entrega."},
	{"icon": &"neutron", "title": "Azote", "text": "Mata a %s habitantes de planetas rivales.", "tip": "Cuentan tus ataques y los de tus flotas. La plaga no."},
]
## Lo que prefiere cada carácter de la IA, en orden.
const TASTES: Array[Array] = [
	[Rules.Quest.NEMESIS, Rules.Quest.HUNTER, Rules.Quest.SCOURGE, Rules.Quest.ADMIRAL],
	[Rules.Quest.ROUTES, Rules.Quest.MAGNATE, Rules.Quest.ORE_BARON, Rules.Quest.EMPIRE],
	[Rules.Quest.DOMINION, Rules.Quest.EMPIRE, Rules.Quest.ORE_BARON, Rules.Quest.SCOURGE],
]


## Reparte dos misiones posibles a cada bando, con su propio azar: no altera la galaxia de una semilla.
static func deal(sim: GameSim) -> void:
	clear(sim)
	var rng := RandomNumberGenerator.new()
	rng.seed = sim.config.seed_value ^ 0x5EC7
	if sim.config.humans > 1:
		# En red todos conocen la semilla: el reparto no puede salir de ella.
		rng.randomize()
	for side: int in sim.sides:
		var foes: PackedInt32Array = _foes(sim, side)
		for i: int in mini(2, foes.size()):
			var pick_: int = rng.randi_range(0, foes.size() - 1)
			sim.marks[side * 2 + i] = foes[pick_]
			foes.remove_at(pick_)
		var fit: PackedInt32Array = []
		for quest: int in LIST.size():
			if feasible(sim, side, quest):
				fit.append(quest)
		for i: int in 2:
			var pick_: int = rng.randi_range(0, fit.size() - 1)
			sim.deals[side * 2 + i] = fit[pick_]
			fit.remove_at(pick_)


## Sin misiones para nadie: partidas viejas, y la copia remota hasta que el anfitrión mande la suya.
static func clear(sim: GameSim) -> void:
	for list: PackedInt32Array in [sim.deals, sim.marks, sim.mark_kills]:
		list.resize(Rules.CAPTAINS * 2)
	sim.quests.resize(Rules.CAPTAINS)
	sim.quest_warned.resize(Rules.CAPTAINS)
	sim.quest_sum.resize(Rules.CAPTAINS)
	sim.quest_now.resize(Rules.CAPTAINS)
	sim.quest_hold.resize(Rules.CAPTAINS)
	sim.deals.fill(Rules.NONE)
	sim.marks.fill(Rules.NONE)
	sim.mark_kills.fill(0)
	sim.quests.fill(Rules.NONE)
	sim.quest_warned.fill(0)
	sim.quest_sum.fill(0.0)
	sim.quest_now.fill(0.0)
	sim.quest_hold.fill(0.0)


## No sale una que no tenga blanco, ni una que el bando ya traiga medio hecha.
static func feasible(sim: GameSim, side: int, quest: int) -> bool:
	if quest == Rules.Quest.NEMESIS:
		return sim.marks[side * 2 + 1] != Rules.NONE and goal(sim, side, quest) <= 2 * (Rules.START_HULLS + 1)
	if quest == Rules.Quest.HUNTER and goal(sim, side, quest) > _foes(sim, side).size() * (Rules.START_HULLS + 1):
		return false
	return measure(sim, side, quest) * 2.0 < goal(sim, side, quest)


## Mínimo, valor recomendado y máximo de una misión en esta partida, por capitán. El de Dominio, en %.
static func bounds(config: MatchConfig, quest: int) -> Vector3i:
	var found: Vector3i = Rules.QUEST_GOALS[quest][Rules.length_tier(config.minutes)]
	var map: int = Rules.MAP_SIZES.find(config.map_size)
	match quest:
		Rules.Quest.DOMINION:
			found.y = Rules.DOMINION_SHARE[map]
		Rules.Quest.HUNTER:
			# Nunca más de la mitad de las naves con que empiezan los rivales.
			var foes: int = config.rivals + 1 - (config.humans if config.alliance else 1)
			found = found.min(Vector3i.ONE * maxi(foes * (Rules.START_HULLS + 1) / 2, 1))
		Rules.Quest.MAGNATE, Rules.Quest.EMPIRE, Rules.Quest.ORE_BARON:
			for i: int in 3:
				found[i] = _round(found[i] * Rules.QUEST_MAP[map])
			if quest == Rules.Quest.EMPIRE:
				found.x = maxi(found.x, Rules.EMPIRE_FLOOR)
	return found


## La meta elegida para esta partida, por capitán.
static func amount(config: MatchConfig, quest: int) -> int:
	var limit: Vector3i = bounds(config, quest)
	var step: float = config.goals[quest] / float(Rules.QUEST_STEPS)
	return _round(lerpf(limit.y, limit.z if step > 0.0 else limit.x, absf(step)))


## Dos cifras y media: 1.250.000 y no 1.273.418.
static func _round(value: float) -> int:
	var step: int = 1
	while value >= step * 100.0:
		step *= 10
	return roundi(value) if step == 1 else roundi(value * 2.0 / step) * step / 2


## En alianza, lo que suman entre todos se multiplica por los capitanes del bando.
static func goal(sim: GameSim, side: int, quest: int) -> float:
	if quest == Rules.Quest.DOMINION:
		var lived: int = sim.planets.reduce(func(sum: int, p: PlanetState) -> int: return sum + int(p.empire > 0), 0)
		return maxf(ceilf(lived * amount(sim.config, quest) / 100.0), 1.0)
	var crew: int = 0
	for i: int in sim.captains:
		crew += int(sim.ships[i].side == side)
	return amount(sim.config, quest) * (1 if quest == Rules.Quest.MAGNATE else crew)


## Segundos que hay que conservar lo logrado; 0 si basta con llegar.
static func hold_time(quest: int) -> float:
	return Rules.DOMINION_HOLD if quest == Rules.Quest.DOMINION else (Rules.MAGNATE_HOLD if quest == Rules.Quest.MAGNATE else 0.0)


## Naves que hay que quitarle, como mínimo, a cada marcado.
static func mark_minimum(sim: GameSim) -> int:
	return mini(Rules.NEMESIS_EACH[Rules.length_tier(sim.config.minutes)], amount(sim.config, Rules.Quest.NEMESIS) / 2)


## Cuánto lleva un bando de una misión.
static func measure(sim: GameSim, side: int, quest: int) -> float:
	match quest:
		Rules.Quest.DOMINION:
			return sim.count_planets(side)
		Rules.Quest.MAGNATE:
			var most: int = 0
			for i: int in sim.captains:
				if sim.ships[i].side == side:
					most = maxi(most, sim.ships[i].credits)
			return most
		Rules.Quest.EMPIRE:
			var people: float = 0.0
			for p: PlanetState in sim.planets:
				if sim.side_of(p) == side:
					people += p.population
			return floorf(people)
		Rules.Quest.NEMESIS:
			# Lo que falte del mínimo de un marcado no se puede compensar con el otro.
			var missing: int = 0
			for i: int in [side * 2, side * 2 + 1]:
				if sim.marks[i] != Rules.NONE and not sim.ships[sim.marks[i]].eliminated:
					missing += maxi(mark_minimum(sim) - sim.mark_kills[i], 0)
			return minf(sim.quest_sum[side], goal(sim, side, quest) - missing)
	return sim.quest_sum[side]


static func choose(sim: GameSim, side: int, option: int) -> bool:
	if side < 0 or side >= sim.sides or option < 0 or option > 1 or sim.quests[side] != Rules.NONE or sim.deals[side * 2] == Rules.NONE:
		return false
	sim.quests[side] = sim.deals[side * 2 + option]
	return true


## Suma a la cuenta de un bando, si es de su misión.
static func add(sim: GameSim, side: int, quest: int, amount: float) -> void:
	if side >= 0 and sim.quests[side] == quest:
		sim.quest_sum[side] += amount


## Un capitán, o su flota, destruyó la nave de otro capitán.
static func killed(sim: GameSim, side: int, victim: ShipState) -> void:
	add(sim, side, Rules.Quest.HUNTER, 1.0)
	for i: int in [side * 2, side * 2 + 1]:
		if sim.marks[i] == victim.id and sim.quests[side] == Rules.Quest.NEMESIS:
			sim.mark_kills[i] += 1
			sim.quest_sum[side] += 1.0


## Cada segundo: elige por quien no eligió, mide, avisa y corona.
static func tick(sim: GameSim) -> void:
	for side: int in sim.sides:
		if sim.over or sim.fallen[side] or sim.deals[side * 2] == Rules.NONE:
			continue
		if sim.quests[side] == Rules.NONE:
			for brain: CaptainAI in sim.brains:
				if brain.ship.id == sim.head_of(side):
					choose(sim, side, _taste(sim, side, brain.style))
			if sim.time >= Rules.QUEST_PICK_TIME:
				choose(sim, side, 0)
			if sim.quests[side] == Rules.NONE:
				continue
		var quest: int = sim.quests[side]
		if quest == Rules.Quest.NEMESIS:
			_remark(sim, side)
		var target: float = goal(sim, side, quest)
		var value: float = measure(sim, side, quest)
		sim.quest_now[side] = value
		sim.quest_hold[side] = sim.quest_hold[side] + 1.0 if value >= target else 0.0
		if value >= target * Rules.QUEST_WARNING:
			if sim.quest_warned[side] == 0:
				sim.notice.emit(Rules.NONE, "Alguien está por cumplir su objetivo", &"alert")
			sim.quest_warned[side] = 1
		elif sim.quest_warned[side] == 1:
			sim.quest_warned[side] = 2
		if value >= target and sim.quest_hold[side] >= hold_time(quest):
			sim._finish(side, "misión secreta cumplida, %s" % LIST[quest]["title"])


## Si algún rival de ese bando está ahora cerca de cumplir su misión.
static func rival_near(sim: GameSim, side: int) -> bool:
	for other: int in sim.sides:
		if other != side and sim.quest_warned[other] == 1 and not sim.fallen[other]:
			return true
	return false


static func _taste(sim: GameSim, side: int, style: int) -> int:
	for quest: int in TASTES[style]:
		for option: int in 2:
			if sim.deals[side * 2 + option] == quest:
				return option
	return 0


static func _foes(sim: GameSim, side: int) -> PackedInt32Array:
	var found: PackedInt32Array = []
	for i: int in sim.captains:
		if sim.ships[i].side != side and not sim.ships[i].eliminated:
			found.append(i)
	return found


## Si los dos marcados quedaron fuera, toca otro rival.
static func _remark(sim: GameSim, side: int) -> void:
	for i: int in [side * 2, side * 2 + 1]:
		if sim.marks[i] != Rules.NONE and not sim.ships[sim.marks[i]].eliminated:
			return
	var foes: PackedInt32Array = _foes(sim, side)
	if foes.is_empty():
		return
	sim.marks[side * 2] = foes[sim.rng.randi_range(0, foes.size() - 1)]
	sim.mark_kills[side * 2] = 0
	sim.tell_side(side, "Tu nuevo marcado es %s" % sim.captain_title(sim.marks[side * 2]), &"alert")


# --- Red: solo viaja la misión propia --------------------------------------------

static func pack(sim: GameSim, side: int) -> PackedFloat32Array:
	return [sim.quests[side], sim.quest_now[side], sim.quest_hold[side], sim.deals[side * 2], sim.deals[side * 2 + 1],
		sim.marks[side * 2], sim.marks[side * 2 + 1], sim.mark_kills[side * 2], sim.mark_kills[side * 2 + 1], int(rival_near(sim, side))]


static func unpack(sim: GameSim, side: int, data: PackedFloat32Array) -> void:
	if data.size() != 10:
		return
	for i: int in [0, 3, 4]:
		if int(data[i]) < Rules.NONE or int(data[i]) >= LIST.size():
			return
	for i: int in [5, 6]:
		if int(data[i]) < Rules.NONE or int(data[i]) >= sim.captains:
			return
	sim.quests[side] = int(data[0])
	sim.quest_now[side] = data[1]
	sim.quest_hold[side] = data[2]
	# Llega que hay un rival cerca, no cuál: se anota en todos los demás.
	for other: int in sim.sides:
		if other != side:
			sim.quest_warned[other] = int(data[9] > 0.0)
	for i: int in 2:
		sim.deals[side * 2 + i] = int(data[3 + i])
		sim.marks[side * 2 + i] = int(data[5 + i])
		sim.mark_kills[side * 2 + i] = int(data[7 + i])
