class_name Diplomacy
extends RefCounted
## Pactos entre bandos: propuestas, guerra, regalos y lo que decide la IA.
## El estado vive en `GameSim`: `pacts`, `trust` y `offers`, con índice `bando * CAPTAINS + otro`.

const NAMES: PackedStringArray = ["Enemigo", "Neutral", "Aliado"]


static func at(a: int, b: int) -> int:
	return a * Rules.CAPTAINS + b


static func ally_of(sim: GameSim, side: int) -> int:
	for other: int in sim.sides:
		if other != side and sim.relation(side, other) == Rules.Pact.ALLY:
			return other
	return Rules.NONE


static func rival(sim: GameSim, side: int, other: int) -> bool:
	return other >= 0 and other < sim.sides and other != side and not sim.fallen[side] and not sim.fallen[other]


## Trato al que pasarían si ambos aceptan, o NONE. Un aliado por bando, y siempre contra un tercero.
static func next_pact(sim: GameSim, side: int, other: int) -> int:
	if not rival(sim, side, other):
		return Rules.NONE
	match sim.relation(side, other):
		Rules.Pact.ENEMY:
			return Rules.Pact.NEUTRAL
		Rules.Pact.NEUTRAL:
			if sim.fallen.count(0) > 2 and ally_of(sim, side) == Rules.NONE and ally_of(sim, other) == Rules.NONE:
				return Rules.Pact.ALLY
	return Rules.NONE


## Propone el siguiente trato, o acepta el que el otro ya propuso.
static func propose(sim: GameSim, side: int, other: int) -> bool:
	var pact: int = next_pact(sim, side, other)
	if pact == Rules.NONE or sim.offers[at(side, other)] > 0:
		return false
	if sim.offers[at(other, side)] > 0:
		_sign(sim, side, other, pact)
		return true
	sim.offers[at(side, other)] = Rules.OFFER_TIME
	sim.tell_side(other, "%s te propone %s. Diplomacia: tecla Q" % [sim.side_title(side), _word(pact)], &"energy")
	return true


## Baja un escalón: de aliados a neutrales, de neutrales a la guerra.
static func step_down(sim: GameSim, side: int, other: int) -> bool:
	if not rival(sim, side, other) or sim.relation(side, other) == Rules.Pact.ENEMY:
		return false
	if sim.relation(side, other) == Rules.Pact.NEUTRAL:
		declare_war(sim, side, other)
		return true
	_agree(sim, side, other, Rules.Pact.NEUTRAL)
	_trust(sim, other, side, -Rules.BREAK_TRUST)
	sim.notice.emit(Rules.NONE, "%s rompe su alianza con %s" % [sim.side_title(side), sim.side_title(other)], &"alert")
	return true


## El aliado del agredido entra en la guerra.
static func declare_war(sim: GameSim, side: int, other: int) -> void:
	_agree(sim, side, other, Rules.Pact.ENEMY)
	_trust(sim, other, side, -Rules.WAR_TRUST)
	sim.notice.emit(Rules.NONE, "%s declara la guerra a %s" % [sim.side_title(side), sim.side_title(other)], &"alert")
	var friend: int = ally_of(sim, other)
	if friend != Rules.NONE and sim.relation(side, friend) != Rules.Pact.ENEMY:
		_agree(sim, side, friend, Rules.Pact.ENEMY)
		_trust(sim, friend, side, -Rules.BREAK_TRUST)
		sim.notice.emit(Rules.NONE, "%s entra en guerra junto a %s" % [sim.side_title(friend), sim.side_title(other)], &"alert")


## Todo golpe gasta la confianza de quien lo recibe. Si se agota habiendo pacto, es la guerra.
static func hurt(sim: GameSim, victim: int, attacker: int, raw: int) -> void:
	if not rival(sim, victim, attacker):
		return
	_trust(sim, victim, attacker, -raw / Rules.HIT_TRUST)
	if sim.relation(victim, attacker) != Rules.Pact.ENEMY and sim.trust[at(victim, attacker)] < Rules.TRUST_BREAK:
		declare_war(sim, attacker, victim)


static func gift(sim: GameSim, ship: ShipState, other: int) -> bool:
	if not rival(sim, ship.side, other) or ship.credits < Rules.GIFT:
		return false
	ship.credits -= Rules.GIFT
	sim.pay(sim.ships[sim.head_of(other)], Rules.GIFT)
	_trust(sim, other, ship.side, Rules.GIFT_TRUST)
	sim.tell_side(other, "%s te regala %d créditos" % [sim.side_title(ship.side), Rules.GIFT], &"mineral")
	return true


static func gift_faction(sim: GameSim, ship: ShipState, empire: int) -> bool:
	if empire <= sim.captains or empire > Rules.EMPIRES or ship.credits < Rules.GIFT or sim.faction_planets(empire) == 0:
		return false
	ship.credits -= Rules.GIFT
	sim.treasury[empire] += Rules.GIFT
	sim.please(empire, ship.side, Rules.FACTION_GIFT)
	return true


static func forget(sim: GameSim, side: int) -> void:
	for other: int in sim.sides:
		if other != side:
			_agree(sim, side, other, Rules.Pact.ENEMY)


## Cada segundo: las propuestas caducan.
static func tick_offers(sim: GameSim) -> void:
	for i: int in sim.offers.size():
		sim.offers[i] = maxi(sim.offers[i] - 1, 0)


## Cada turno: el rencor se olvida, la convivencia da confianza y la IA decide.
static func turn(sim: GameSim) -> void:
	for side: int in sim.sides:
		for other: int in sim.sides:
			if rival(sim, side, other):
				var i: int = at(side, other)
				if sim.trust[i] < 0.0:
					sim.trust[i] = minf(sim.trust[i] + Rules.TRUST_HEAL, 0.0)
				elif sim.relation(side, other) != Rules.Pact.ENEMY and sim.trust[i] < Rules.PEACE_TRUST:
					sim.trust[i] += Rules.TRUST_GROWTH
	for brain: CaptainAI in sim.brains:
		if brain.ship.id == sim.head_of(brain.ship.side) and not sim.fallen[brain.ship.side]:
			_think(sim, brain)


## Cuánto le conviene a `side` llevarse bien con `other`: confianza, carácter, fuerzas y enemigos en común.
## Teme al más fuerte, salvo al que va primero: contra ese conviene unirse.
static func leaning(sim: GameSim, side: int, other: int, style: int) -> float:
	var mine: float = sim.score(side)
	var theirs: float = sim.score(other)
	var value: float = sim.trust[at(side, other)] + float(CaptainAI.TRAITS[style]["mood"])
	if other == sim.leader() and sim.fallen.count(0) > 2:
		value -= Rules.LEADER_GRUDGE
	else:
		value += Rules.FEAR * (theirs - mine) / maxf(theirs + mine, 1.0)
	# Con quien está por ganar con su esfera no hay paz que valga.
	if sim.spheres.has(other):
		value -= Rules.SPHERE_FEAR
	var foes: int = 0
	var shared: bool = false
	for third: int in sim.sides:
		if third != other and rival(sim, side, third) and sim.at_war(side, third):
			foes += 1
			shared = shared or sim.at_war(other, third)
	if foes == 0:
		return value - Rules.LAST_FOE
	return value + (Rules.SHARED_FOE if shared else 0.0)


static func _think(sim: GameSim, brain: CaptainAI) -> void:
	var side: int = brain.ship.side
	for other: int in sim.sides:
		if not rival(sim, side, other):
			continue
		var wish: float = leaning(sim, side, other, brain.style)
		var pact: int = next_pact(sim, side, other)
		var wants: bool = pact == Rules.Pact.NEUTRAL and wish >= Rules.TRUCE_WISH
		if pact == Rules.Pact.ALLY:
			wants = wish >= Rules.ALLY_WISH and sim.trust[at(side, other)] >= Rules.ALLY_TRUST
		if sim.offers[at(other, side)] > 0:
			if wants:
				propose(sim, side, other)
			else:
				sim.offers[at(other, side)] = 0
				sim.tell_side(other, "%s rechaza tu propuesta" % sim.side_title(side), &"alert")
		elif sim.relation(side, other) != Rules.Pact.ENEMY and wish <= Rules.WAR_WISH and sim.time >= CaptainAI.PEACE[sim.config.difficulty]:
			step_down(sim, side, other)
		elif wants and sim.offers[at(side, other)] == 0 and sim.rng.randf() < Rules.OFFER_CHANCE:
			propose(sim, side, other)


static func _sign(sim: GameSim, side: int, other: int, pact: int) -> void:
	_agree(sim, side, other, pact)
	for i: int in [at(side, other), at(other, side)]:
		sim.trust[i] = maxf(sim.trust[i], 0.0)
	sim.notice.emit(Rules.NONE, "%s y %s acuerdan %s" % [sim.side_title(side), sim.side_title(other), _word(pact)], &"energy")


static func _agree(sim: GameSim, a: int, b: int, pact: int) -> void:
	for i: int in [at(a, b), at(b, a)]:
		sim.pacts[i] = pact
		sim.offers[i] = 0


static func _trust(sim: GameSim, side: int, toward: int, amount: float) -> void:
	sim.trust[at(side, toward)] = clampf(sim.trust[at(side, toward)] + amount, Rules.MIN_TRUST, Rules.MAX_TRUST)


static func _word(pact: int) -> String:
	return "una alianza" if pact == Rules.Pact.ALLY else "la paz"
