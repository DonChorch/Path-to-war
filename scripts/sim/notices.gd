class_name Notices
extends RefCounted
## Avisos de la partida: la simulación emite una clave y números, nunca una frase. Cada jugador los lee en su idioma (`Hud.say`).

## Lo que va entre llaves dice qué es el número: `who` y `foe`, capitán; `race`, capitán por su raza; `planet`, `item`, `sun` y `quest`,
## su índice; `time`, segundos; `n`, una cantidad.
const TEXT: Dictionary[StringName, String] = {
	&"paid": "Misión cumplida: +{n} créditos",
	&"fleet_coming": "Una flota enemiga va hacia {planet}",
	&"raiders_coming": "Una flota enemiga busca tus cargueros",
	&"barrier": "Barrera de energía",
	&"boarded": "Suben {n} colonos",
	&"item_lost": "Perdiste: {item}",
	&"bounty": "Recompensa: {n} créditos",
	&"freighter_sunk": "Tu flota hundió un carguero: {n} créditos",
	&"credits_lost": "Perdiste {n} créditos con tu nave",
	&"builder_down": "Destruyeron la nave constructora de {who}",
	&"freighter_lost": "Destruyeron tu carguero a {planet}",
	&"miner_lost": "Destruyeron la nave minera de {planet}",
	&"captain_out": "{race}: capitán sin naves",
	&"fleet_defends": "{planet} lanza su flota de defensa",
	&"route_lost": "Ruta perdida: {planet} ya no es de tu facción ni afín",
	&"razed": "{planet} arrasado: inhabitable por {n} s",
	&"distress": "{planet} pide auxilio",
	&"habitable": "{planet} vuelve a ser habitable",
	&"faction_out": "{who}: facción derrotada",
	&"offline": "{who} se desconectó: la IA toma su nave",
	&"online": "{who} volvió a su nave",
	&"quest_near": "Alguien está por cumplir su objetivo",
	&"new_mark": "Tu nuevo marcado es {who}",
	&"offer_peace": "{who} te propone la paz. Diplomacia: tecla Q",
	&"offer_alliance": "{who} te propone una alianza. Diplomacia: tecla Q",
	&"offer_refused": "{who} rechaza tu propuesta",
	&"peace": "{who} y {foe} acuerdan la paz",
	&"alliance": "{who} y {foe} acuerdan una alianza",
	&"alliance_broken": "{who} rompe su alianza con {foe}",
	&"war": "{who} declara la guerra a {foe}",
	&"war_joined": "{who} entra en guerra junto a {foe}",
	&"gift": "{who} te regala {n} créditos",
	&"builder_sent": "{who} envía una flota de construcción al sol {sun}",
	&"sphere_begun": "{who} construye una Esfera de Dyson en {sun}",
	&"sphere_rushed": "Llegó otra flota a {sun}: la esfera avanza más rápido",
	&"sphere_mended": "Llegó otra flota a {sun}: la esfera quedó reparada en parte",
	&"sphere_closed": "{who} cerró su esfera en {sun}: gana en {time} si nadie la destruye",
	&"sphere_minute": "Falta 1 minuto para que gane la esfera de {who}",
	&"sphere_down": "¡Destruyeron la esfera de {who} en {sun}!",
}
## Motivos del fin de la partida.
const ENDINGS: Dictionary[StringName, String] = {
	&"quest": "misión secreta cumplida, {quest}",
	&"sphere": "completó la Esfera de Dyson en {sun}",
	&"time": "fin del tiempo",
	&"no_ships": "sin naves",
	&"no_planets": "sin planetas afines",
}


## Lo que llega de otro equipo: clave conocida, justo los datos que pide su frase y cada índice dentro de rango.
static func valid(sim: GameSim, table: Dictionary[StringName, String], key: StringName, args: Dictionary) -> bool:
	if not table.has(key) or args.size() != table[key].count("{"):
		return false
	for name: Variant in args:
		if not name is String or not table[key].contains("{%s}" % name) or not args[name] is int:
			return false
		if args[name] < 0 or args[name] >= _limit(sim, name):
			return false
	return true


static func _limit(sim: GameSim, name: String) -> int:
	match name:
		"who", "foe", "race":
			return sim.captains
		"planet":
			return sim.planets.size()
		"item":
			return Catalog.ITEMS.size()
		"sun":
			return Dyson.NAMES.size()
		"quest":
			return Secrets.LIST.size()
	return 1 << 31
