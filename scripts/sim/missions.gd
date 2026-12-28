class_name Missions
extends RefCounted
## Primeros pasos: una misión por vez, siempre del capitán 0. `GameSim.mission` dice cuál toca.
## Hay cuatro cursos en la misma lista: «Primer vuelo», «Práctica de armas» desde `DRILL`, «Conquista» desde `CONQUEST` y «Diplomacia» desde `ENVOY`.

## tab: pestaña del panel orbital donde se cumple, o NONE. weapon / item: arma o aparato que hay que usar.
## El libreto: `say` presenta el paso, `hint` es la orden, `done` festeja y `help` sale si tarda.
## shows: ícono del dato de la nave que hay que mirar.
## ship / planet: el blanco de la práctica; moves y shield, cómo se comporta. prey: cuál de los dos planetas de «Conquista». ask: orden que pide «Diplomacia»; pact, el trato que se busca.
const LIST: Array[Dictionary] = [
	{"icon": &"planet", "title": "Orbita un planeta vacío", "tab": 0,
		"say": "Soy Vega, tu control de vuelo. Vamos despacio: primero, salir de casa.", "hint": "Sigue la flecha y pulsa E al llegar.",
		"done": "Buena maniobra.", "help": "WASD para volar y Mayús para ir más rápido. El radar marca el destino."},
	{"icon": &"mining", "title": "Mina 300 t", "tab": 0, "shows": &"ore",
		"say": "Bajo tus pies hay mineral. Es el dinero de los que recién empiezan.", "hint": "Pulsa Minar. Tu mineral sube abajo a la izquierda.",
		"done": "Bodega cargada. Ahora hay que venderlo.", "help": "Mientras minas bajan tus escudos. Si te mueves lejos, vuelve a orbitar."},
	{"icon": &"credits", "title": "Vende el mineral", "tab": 0, "shows": &"ore",
		"say": "Los planetas con menos mineral pagan mejor.", "hint": "Orbita el planeta marcado y pulsa Vender.",
		"done": "Primeros créditos. Gástalos bien.", "help": "Sigue la flecha hasta un planeta habitado y pulsa E."},
	{"icon": &"upgrades", "title": "Mejora un planeta", "tab": 1,
		"say": "Aquí no se conquista solo a tiros: un planeta indeciso se une a quien lo ayuda.", "hint": "Orbita un planeta indeciso y paga una mejora.",
		"done": "Ya te miran con otros ojos.", "help": "Cualquier mejora sirve. Están en la segunda pestaña."},
	{"icon": &"colonists", "title": "Funda una colonia", "tab": 0, "shows": &"colonists",
		"say": "En tu base hay gente que quiere mudarse. Ya te subí 200 colonos.", "hint": "Déjalos en un planeta vacío. Los cuentas abajo a la izquierda.",
		"done": "Un mundo nuevo, y es tuyo.", "help": "Sigue la flecha y orbita. En una partida, los colonos suben solos al orbitar tus planetas."},
	{"icon": &"routes", "title": "Abre una ruta", "tab": 2,
		"say": "Dos planetas tuyos: hora de que el dinero venga solo.", "hint": "Desde tu base, abre una ruta.",
		"done": "El carguero ya salió. Te paga en cada viaje.", "help": "Está en la pestaña Rutas, orbitando tu base."},
	{"icon": &"torpedo", "title": "Compra misiles", "tab": 3,
		"say": "Tanta riqueza llama la atención. Mejor ir armados.", "hint": "En la tienda, compra misiles.",
		"done": "Se eligen con la tecla 2.", "help": "En la tienda de tu base, primer ícono de Armamento."},
	{"icon": &"guide", "title": "Compra la carta de lealtades", "tab": 3,
		"say": "Para pelear hay que saber contra quién.", "hint": "En la tienda, compra la carta.",
		"done": "Ahora el radar muestra de quién es cada planeta. Espera… veo algo.", "help": "Está en Utilitarios. Cuesta 25.000 créditos."},
	{"icon": &"target", "title": "Defiende tu base", "tab": Rules.NONE,
		"say": "¡Vienen por nosotros! Tu planeta lanzará su flota solo: así responde cuando lo atacan.", "hint": "Derriba el crucero, la nave grande.",
		"done": "¡Cayó! Sin crucero que las guíe, las escoltas se retiran.", "help": "Apunta un poco adelante del crucero y no te quedes quieto."},
	{"icon": &"fleets", "title": "Lanza una flota", "tab": 4,
		"say": "Ahora les toca a ellos. Pero ojo: mientras tu flota está afuera, nadie cuida la base.", "hint": "Desde tu base, lanza una flota contra un planeta rival.",
		"done": "Ahí van. Lo debilitan, pero no lo conquistan: eso viene después.", "help": "Si el hangar está vacío, espera a que descanse. La flota cuesta créditos."},
	{"icon": &"laser", "title": "Láser: blanco quieto", "tab": Rules.NONE, "weapon": Rules.Weapon.LASER, "ship": true,
		"say": "Bienvenido al campo de tiro, soy Vega. Empezamos fácil: ese dron no se mueve.", "hint": "Apunta con el ratón y haz clic sobre el dron.",
		"done": "Justo en el centro.", "help": "Tecla 1 para el láser. Acércate siguiendo la flecha."},
	{"icon": &"torpedo", "title": "Misiles: blanco en movimiento", "tab": Rules.NONE, "weapon": Rules.Weapon.TORPEDO, "ship": true, "moves": true,
		"say": "Ahora se mueve. Los misiles pegan el doble que el láser, pero tardan en llegar.", "hint": "Tecla 2. Dispara adelante del dron, no encima.",
		"done": "Eso es anticiparse.", "help": "Mira hacia dónde va y apunta a unos dos cuerpos de distancia. De cerca es más fácil."},
	{"icon": &"plasma", "title": "Lanza solar: romper escudos", "tab": Rules.NONE, "weapon": Rules.Weapon.PLASMA, "ship": true, "moves": true, "shield": true,
		"say": "Le puse escudo. Cada capa reduce el daño a la mitad, y se rompe a fuerza de golpes.", "hint": "Tecla 4. Rompe su escudo con la lanza solar.",
		"done": "¡Escudo roto! Ahora sí duele todo lo que le tires.", "help": "Una capa aguanta dos impactos de la lanza solar y cae al tercero. Con misiles harían falta nueve."},
	{"icon": &"mine", "title": "Mina: cortar el paso", "tab": Rules.NONE, "weapon": Rules.Weapon.MINE, "ship": true, "moves": true,
		"say": "Siempre da la misma vuelta. A los que se repiten se los espera.", "hint": "Tecla 3. Deja una mina en su camino.",
		"done": "Cayó solo. Además, la mina lo deja a media velocidad.", "help": "Se arma donde haces clic. Aléjate de ella: también te daña a ti."},
	{"icon": &"detector", "title": "Rompevelos", "tab": Rules.NONE, "item": Rules.Item.DETECTOR,
		"say": "Otros también ponen minas, y camufladas. El rompevelos funciona solo.", "hint": "Acércate a la marca y destruye la mina de lejos.",
		"done": "Limpio. Sin rompevelos, la habrías encontrado con el casco.", "help": "La descubres al entrar en el círculo punteado. Dispárale con el láser, tecla 1."},
	{"icon": &"stealth", "title": "Velo espectral", "tab": Rules.NONE, "item": Rules.Item.STEALTH,
		"say": "Ahora tú eres el que no se ve.", "hint": "Tecla C. Espera dos segundos.",
		"done": "Desapareciste. Bajo el velo, el primer disparo solo te delata.", "help": "Gasta carga y baja tus escudos. Se apaga con la misma tecla."},
	{"icon": &"warp", "title": "Motor de grieta", "tab": Rules.NONE, "item": Rules.Item.WARP,
		"say": "Para llegar antes que nadie, o para irte.", "hint": "Tecla G y clic en el radar.",
		"done": "¿Mareado? Se pasa.", "help": "Necesita carga: si no salta, espera unos segundos."},
	{"icon": &"scream", "title": "Banshee: bajar escudos", "tab": Rules.NONE, "item": Rules.Item.SCREAM, "planet": true,
		"say": "Los planetas también llevan escudos. El Campo Banshee los corta a la mitad en todo el sector, los tuyos también.", "hint": "Tecla X, junto al planeta marcado.",
		"done": "Escudos a la mitad. Lo apago, que se come la carga.", "help": "Tienes que estar en el mismo sector que el planeta. Gasta mucha carga."},
	{"icon": &"plasma", "title": "Lanza solar: escudo de planeta", "tab": Rules.NONE, "weapon": Rules.Weapon.PLASMA, "planet": true, "shield": true,
		"say": "Un planeta aguanta más que una nave. Sin parar, o su escudo se recupera.", "hint": "Tecla 4. Dispara al planeta hasta romper su escudo.",
		"done": "¡Escudo planetario abajo!", "help": "Una capa cae al séptimo impacto seguido de la lanza solar. Con misiles serían más de veinte."},
	{"icon": &"enemy", "title": "Nave nodriza", "tab": Rules.NONE, "weapon": Rules.Weapon.PLASMA,
		"say": "Esta no es un dron: es el capitán rival, y dispara. Muévete siempre de costado.", "hint": "Tecla 4. Rompe sus dos escudos con la lanza solar y remátala.",
		"done": "¡Nodriza abajo! Cobras la recompensa. Volverá en otra nave, pero con menos equipo.", "help": "No la dejes respirar: sus escudos se recuperan. Si pierdes la nave, sales de nuevo con todo."},
	{"icon": &"plague", "title": "Guerra biológica", "tab": Rules.NONE, "weapon": Rules.Weapon.PLAGUE, "prey": 0,
		"say": "Sin su capitán cerca, vamos por su colonia. La plaga mata de a poco y no la frenan los escudos.", "hint": "Tecla 6. Infecta el planeta marcado.",
		"done": "Infectado. Cuanta más gente hay, más mueren.", "help": "La semilla es muy lenta: dispara cerca y espera a que llegue. El planeta se defiende."},
	{"icon": &"plasma", "title": "Vacía el planeta", "tab": Rules.NONE, "weapon": Rules.Weapon.PLASMA, "prey": 0,
		"say": "Una flota lo debilita, pero no lo conquista. Para que sea tuyo tiene que quedar sin gente.", "hint": "Tecla 4. Dispara hasta dejarlo en cero habitantes.",
		"done": "Vacío. Ahora no es de nadie.", "help": "Primero cae el escudo, al séptimo impacto seguido de la lanza solar; después, la gente. Mira su cartel."},
	{"icon": &"colonists", "title": "Conquístalo", "tab": 0, "shows": &"colonists", "prey": 0,
		"say": "Apúrate, antes de que llegue otro. Ya te subí 500 colonos.", "hint": "Orbita el planeta y pulsa Dejar colonos.",
		"done": "¡Es tuyo! Así se conquista: vaciar y poblar.", "help": "Hacen falta al menos 200 colonos. En una partida suben solos al orbitar tus planetas."},
	{"icon": &"antiplague", "title": "Cura tu planeta", "tab": Rules.NONE, "item": Rules.Item.ANTIPLAGUE, "prey": 0,
		"say": "Quedaron focos de tu propia plaga, y ahora la gente es tuya.", "hint": "Quédate en órbita y pulsa la tecla V.",
		"done": "Curado. Curar también te gana el cariño de los indecisos.", "help": "La luz dura 8 segundos y alcanza a todo el sector. Si no alcanza, úsala otra vez."},
	{"icon": &"neutron", "title": "Rompemundos", "tab": Rules.NONE, "weapon": Rules.Weapon.NEUTRON, "prey": 1,
		"say": "Queda otra colonia rival. Esta no la queremos: la vamos a arrasar de un solo golpe.", "hint": "Tecla 5. Dispara al planeta desde lejos.",
		"done": "En ruinas: nadie podrá habitarlo por un buen rato. La lanza solar conquista; esto solo arrasa.", "help": "Los escudos lo frenan: bájalos antes. Y aléjate, la explosión también te alcanza."},
	{"icon": &"neutral", "title": "Planeta indeciso", "tab": 1,
		"say": "Soy Vega. Ese planeta no es de ningún capitán: está indeciso. No hace falta conquistarlo, hay que convencerlo.", "hint": "Orbítalo y paga mejoras hasta que se una a ti.",
		"done": "Se unió a ti sin un solo tiro.", "help": "Se une con 5.000 de ventaja sobre el rival más querido: la ves en la pestaña Planeta. Curarle la plaga también suma."},
	{"icon": &"gift", "title": "Potencia neutral", "tab": Rules.NONE, "ask": &"gift_faction",
		"say": "Los indecisos responden a una potencia neutral. Si ella te quiere, todos sus planetas te reciben mejor.", "hint": "Abre Diplomacia (Q) y hazle el regalo marcado.",
		"done": "Ya es tu aliada: sus planetas te recargan y te refugian.", "help": "Si atacas sus planetas se vuelve enemiga: te disparan y no comercian contigo."},
	{"icon": &"affinity", "title": "Confianza", "tab": Rules.NONE, "ask": &"gift",
		"say": "Con los otros capitanes empiezas en guerra. Antes de pedir la paz, gánate su confianza.", "hint": "En Diplomacia (Q), hazle un regalo al rival marcado.",
		"done": "Ahora confía más en ti. En paz sube sola; cada golpe la baja.", "help": "La confianza es el número junto al corazón. Va de -60 a 100."},
	{"icon": &"diplomacy", "title": "La paz", "tab": Rules.NONE, "ask": &"propose", "pact": Rules.Pact.NEUTRAL,
		"say": "Enemigo, neutral, aliado: se sube un escalón por vez, y tienen que querer los dos.", "hint": "En Diplomacia (Q), pulsa Proponer paz y espera.",
		"done": "En paz: no se atacan y puedes comerciar en sus planetas.", "help": "Contesta en unos 10 segundos. En una partida puede decir que no, si desconfía de ti."},
	{"icon": &"ally", "title": "La alianza", "tab": Rules.NONE, "ask": &"propose", "pact": Rules.Pact.ALLY,
		"say": "Un aliado te recarga y te refugia. Puedes tener uno solo, y mientras quede un tercero en pie.", "hint": "En Diplomacia (Q), pulsa Proponer alianza y espera.",
		"done": "¡Aliados! Quien le declare la guerra a uno, la tiene con los dos. Si quedan solo ustedes, ganan juntos.", "help": "Contesta en unos 10 segundos. Romper un trato no pide permiso, pero cuesta mucha confianza."},
]
const ORE: float = 300.0
## Misión de fundar una colonia.
const SETTLE: int = 4
## Misión en la que ataca una flota de práctica.
const DEFEND: int = 8
## Primera misión de «Práctica de armas».
const DRILL: int = 10
## Primera misión de «Conquista».
const CONQUEST: int = 19
## Primera misión de «Diplomacia».
const ENVOY: int = 25
## Con la que empieza cada curso, y el final de la lista.
const COURSES: PackedInt32Array = [0, DRILL, CONQUEST, ENVOY, 30]
## Nombre de cada curso, en el orden de `COURSES`.
const NAMES: PackedStringArray = ["Primer vuelo", "Práctica de armas", "Conquista", "Diplomacia"]
## Lo que dice Vega al terminar el curso anterior a cada corte de `COURSES`.
const FAREWELL: PackedStringArray = ["", "Tu flota ya va en camino y vuelve sola. Con esto sabes ganar dinero y defenderte: ahora te enseño a disparar.", "Ya dominas tu arsenal. Toca usarlo de verdad: un capitán rival y sus planetas.", "Ya sabes conquistar. Falta lo más barato: sumar planetas sin pelear.", "Ya sabes negociar, y con eso terminas la academia. Elige bien a tus amigos."]


## Mira si la misión actual se cumplió, sola o por la orden `name` recién obedecida.
static func check(sim: GameSim, name: StringName = &"", args: Array = []) -> void:
	if sim.mission == DEFEND and name == &"":
		_raid(sim)
	elif sim.mission == SETTLE and name == &"":
		# Sin esperas: en el tutorial ya suben con el mínimo, también si se pierde la nave.
		sim.ships[0].colonists = maxi(sim.ships[0].colonists, Rules.MIN_COLONY)
	elif sim.mission >= ENVOY and name == &"":
		Envoy.prepare(sim)
	elif sim.mission >= CONQUEST and name == &"":
		Conquest.prepare(sim)
	elif sim.mission >= DRILL and name == &"":
		Drill.prepare(sim)
	if sim.mission < 0 or sim.mission >= LIST.size() or not _met(sim, name, args):
		return
	sim.reward(sim.ships[0], Rules.MISSION_PAY[sim.mission])
	sim.mission += 1
	if sim.mission == DEFEND and raid_base(sim) != null:
		# Tiempo para leer la tarjeta antes de que salga la flota.
		raid_base(sim).fleet_t = maxf(raid_base(sim).fleet_t, Rules.PRACTICE_WAIT)
	if sim.mission in COURSES:
		sim.mission = Rules.NONE
	elif sim.mission > ENVOY:
		Envoy.begin(sim)
	elif sim.mission > CONQUEST:
		Conquest.begin(sim)
	elif sim.mission > DRILL:
		Drill.begin(sim)


## Paso y total del curso en marcha.
static func progress(sim: GameSim) -> Vector2i:
	var first: int = 0
	for i: int in COURSES.size() - 1:
		if sim.mission >= COURSES[i]:
			first = i
	return Vector2i(sim.mission - COURSES[first] + 1, COURSES[first + 1] - COURSES[first])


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
		DEFEND:
			# Sin un rival en guerra no hay quien ataque: se da por cumplida.
			return raid_base(sim) == null or (name == &"cruiser_down" and sim.at_war(args[0], ship.side))
		9:
			return name in [&"attack_planet", &"raid_routes"]
	if sim.mission >= ENVOY:
		return Envoy.met(sim, LIST[sim.mission], name, args)
	if sim.mission >= CONQUEST:
		return Conquest.met(sim, LIST[sim.mission], name, args)
	return sim.mission >= DRILL and Drill.met(sim, LIST[sim.mission], name, args)


## Planeta en guerra más cercano a la base del jugador, o `null`.
static func raid_base(sim: GameSim) -> PlanetState:
	var home: PlanetState = sim.planets[sim.ships[0].home]
	var best: PlanetState = null
	for p: PlanetState in sim.planets:
		var side: int = sim.side_of(p)
		if side == Rules.NONE or not sim.at_war(side, sim.ships[0].side):
			continue
		if best == null or Rules.delta(home.pos, p.pos).length() < Rules.delta(home.pos, best.pos).length():
			best = p
	return best


## Manda una flota chica contra la base. Si se vuelve entera, sale otra enseguida.
static func _raid(sim: GameSim) -> void:
	var from: PlanetState = raid_base(sim)
	var home: int = sim.ships[0].home
	if from == null or raider(sim) != null or sim.fleet_out(from):
		return
	from.fleet_t = minf(from.fleet_t, Rules.PRACTICE_WAIT)
	if from.fleet_t > 0.0:
		return
	if not sim._launch_fleet(from, sim.side_of(from), Rules.Mission.ATTACK, home):
		return
	for ship: ShipState in sim.ships:
		if ship.alive and ship.home == from.id and ship.in_fleet():
			if ship.flagship == ship.id:
				ship.energy = Rules.PRACTICE_CRUISER
			if ship.wing > Rules.PRACTICE_ESCORTS:
				sim.retire(ship)
	sim.tell_side(sim.ships[0].side, &"fleet_coming", {"planet": home}, &"alert")


## Crucero que viene a la base en la misión de defensa, o `null`.
static func raider(sim: GameSim) -> ShipState:
	if sim.mission != DEFEND:
		return null
	for ship: ShipState in sim.ships:
		if ship.alive and ship.mission == Rules.Mission.ATTACK and ship.flagship == ship.id and ship.goal == sim.ships[0].home:
			return ship
	return null


## Blanco que no es un planeta: el crucero que ataca o lo que hay que romper en la práctica. `Vector2.INF` si no hay.
static func spot(sim: GameSim) -> Vector2:
	var prey: ShipState = raider(sim)
	if prey != null:
		return prey.pos
	if sim.mission >= ENVOY:
		return Vector2.INF
	if sim.mission >= CONQUEST:
		return Conquest.spot(sim)
	return Drill.spot(sim) if sim.mission >= DRILL else Vector2.INF


## Planeta al que conviene ir, o NONE.
static func target(sim: GameSim) -> int:
	var ship: ShipState = sim.ships[0]
	var empty: bool = sim.mission in [0, 1] or (sim.mission == 4 and ship.colonists >= Rules.MIN_COLONY)
	if sim.mission < 0:
		return Rules.NONE
	if sim.mission >= ENVOY:
		return Envoy.ward(sim).id if sim.mission == ENVOY else Rules.NONE
	if sim.mission >= CONQUEST:
		return Conquest.planet(sim)
	if sim.mission >= DRILL:
		return Drill.planet(sim)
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
