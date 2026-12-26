class_name Missions
extends RefCounted
## Primeros pasos: una misión por vez, siempre del capitán 0. `GameSim.mission` dice cuál toca.

## tab: pestaña del panel orbital donde se cumple, o NONE.
const LIST: Array[Dictionary] = [
	{"icon": &"planet", "title": "Orbita un planeta vacío", "hint": "Sigue la flecha y pulsa E al llegar.", "tab": 0},
	{"icon": &"mining", "title": "Mina 300 t", "hint": "En órbita, pulsa Minar. Bajan tus escudos.", "tab": 0},
	{"icon": &"credits", "title": "Vende el mineral", "hint": "Orbita un planeta habitado y pulsa Vender.", "tab": 0},
	{"icon": &"upgrades", "title": "Mejora un planeta", "hint": "Uno indeciso: con cada mejora te quiere más, hasta unirse a ti.", "tab": 1},
	{"icon": &"colonists", "title": "Funda una colonia", "hint": "Junta 200 colonos orbitando tu base: suben solos. Déjalos en un planeta vacío.", "tab": 0},
	{"icon": &"routes", "title": "Abre una ruta", "hint": "Entre dos planetas tuyos. Paga en cada viaje.", "tab": 2},
	{"icon": &"torpedo", "title": "Compra torpedos", "hint": "Se eligen con la tecla 2.", "tab": 3},
	{"icon": &"guide", "title": "Compra la guía planetaria", "hint": "Muestra de quién es cada planeta.", "tab": 3},
	{"icon": &"fleets", "title": "Lanza una flota", "hint": "Desde tu base, contra un planeta rival.", "tab": 4},
]
const ORE: float = 300.0


## Mira si la misión actual se cumplió, sola o por la orden `name` recién obedecida.
static func check(sim: GameSim, name: StringName = &"", args: Array = []) -> void:
	if sim.mission < 0 or sim.mission >= LIST.size() or not _met(sim, name, args):
		return
	sim.reward(sim.ships[0], Rules.MISSION_PAY[sim.mission])
	sim.mission += 1
	if sim.mission == LIST.size():
		sim.mission = Rules.NONE
		sim.notice.emit(0, "Ya sabes lo básico. ¡Conquista la galaxia!", &"mineral")


static func _met(sim: GameSim, name: StringName, args: Array) -> bool:
	var ship: ShipState = sim.ships[0]
	match sim.mission:
		0:
			return ship.orbit >= 0 and sim.planets[ship.orbit].empire == 0
		1:
			return ship.cargo >= ORE
		2:
			return name == &"sell"
		3:
			return name == &"invest"
		4:
			return name == &"colonize"
		5:
			return name == &"open_route"
		6:
			return name == &"buy" and args[0] == Rules.Item.TORPEDO
		7:
			return ship.inv[Rules.Item.GUIDE] > 0
		8:
			return name in [&"attack_planet", &"raid_routes"]
	return false


## Planeta al que conviene ir, o NONE.
static func target(sim: GameSim) -> int:
	var ship: ShipState = sim.ships[0]
	var empty: bool = sim.mission in [0, 1] or (sim.mission == 4 and ship.colonists >= Rules.MIN_COLONY)
	if sim.mission < 0:
		return Rules.NONE
	if not empty and sim.mission not in [2, 3]:
		return ship.home
	var best: float = INF
	var found: int = Rules.NONE
	for p: PlanetState in sim.planets:
		var fits: bool = false
		if empty:
			fits = p.empire == 0 and p.ruin_t <= 0.0 and p.resources >= ORE
		elif sim.mission == 2:
			fits = sim.trades_with(ship, p) and sim.treasury[p.empire] > 2000.0
		else:
			# La base ya nace con todas las mejoras al máximo.
			fits = sim.trades_with(ship, p) and sim.side_of(p) == Rules.NONE
		var distance: float = Rules.delta(ship.pos, p.pos).length()
		if fits and distance < best:
			best = distance
			found = p.id
	return found
