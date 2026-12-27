class_name Envoy
extends RefCounted
## «Diplomacia»: un planeta indeciso, su potencia y un trato con un rival. Hay un tercero en guerra: sin él no se puede pactar una alianza.

## Bando con el que se trata.
const FRIEND: int = 1


static func start(sim: GameSim) -> void:
	sim.mission = Missions.ENVOY
	begin(sim)


static func begin(sim: GameSim) -> void:
	var p: PlanetState = ward(sim)
	match Missions.LIST[sim.mission].get("ask", &""):
		&"":
			p.levels.fill(Rules.LEVEL)
			p.standing.fill(0.0)
			for side: int in sim.sides:
				sim.empire_standing[Diplomacy.at(p.empire, side)] = 0.0
			p.standing[0] = Rules.WARD_LIKING
			p.visited |= 1
			sim.planet_changed.emit(p.id)
		&"gift_faction":
			# Con un regalo más, la potencia pasa a ser aliada.
			var i: int = Diplomacy.at(p.empire, 0)
			sim.empire_standing[i] = maxf(sim.empire_standing[i], Rules.FACTION_EDGE - Rules.FACTION_GIFT)


## En cada instante: dinero para probar, y que nadie firme ni ataque antes de su paso.
static func prepare(sim: GameSim) -> void:
	var ship: ShipState = sim.ships[0]
	ship.credits = maxi(ship.credits, Rules.GIFT * 2)
	var asked: bool = Missions.LIST[sim.mission].get("ask", &"") == &"propose"
	for a: int in sim.sides:
		for b: int in range(a + 1, sim.sides):
			if not (asked and a == 0 and b == FRIEND):
				Diplomacy._agree(sim, a, b, Rules.Pact.ENEMY)
	for i: int in range(1, sim.captains):
		var home: PlanetState = sim.planets[sim.ships[i].home]
		home.fleet_t = maxf(home.fleet_t, 1.0)
	if asked:
		# Que diga que sí: lo que se enseña es cómo se pide.
		sim.trust[Diplomacy.at(FRIEND, 0)] = Rules.MAX_TRUST


static func met(sim: GameSim, step: Dictionary, name: StringName, args: Array) -> bool:
	match step.get("ask", &""):
		&"":
			return sim.side_of(ward(sim)) == 0
		&"propose":
			return sim.relation(0, FRIEND) >= int(step["pact"])
	return name == step["ask"] and args[0] == whom(sim)


## A quién va dirigido lo que pide el paso: una potencia o un bando.
static func whom(sim: GameSim) -> int:
	return ward(sim).empire if Missions.LIST[sim.mission].get("ask") == &"gift_faction" else FRIEND


## El planeta neutral habitado más cercano a la base.
static func ward(sim: GameSim) -> PlanetState:
	var home: Vector2 = sim.planets[sim.ships[0].home].pos
	var best: PlanetState = null
	for p: PlanetState in sim.planets:
		if p.empire > sim.captains and (best == null or Rules.delta(home, p.pos).length() < Rules.delta(home, best.pos).length()):
			best = p
	return best
