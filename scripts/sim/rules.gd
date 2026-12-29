class_name Rules
extends RefCounted
## Constantes y fórmulas puras. Unidades del mundo; ver docs/RULEBOOK.md.

## Bandos: el índice del capitán que lo encabeza. Verde es siempre el jugador.
enum Side { GREEN, RED }
enum Cat { MINING, EDUCATION, PORT, MANUFACTURING, FARMING, DEFENSE }
enum Item {
	TORPEDO, MINE, PLASMA, NEUTRON, PLAGUE, SHIELD, STEALTH, SCREAM, ANTIPLAGUE, WARP,
	CARGO_POD, ENERGY_POD, CHARGE_POD, GUIDE, HULL, DETECTOR, ENGINE, BOOST_TANK,
}
enum Weapon { LASER, TORPEDO, MINE, PLASMA, NEUTRON, PLAGUE }
## Encargo de una nave de flota; NONE es cualquier otra nave.
enum Mission { NONE, DEFEND, ATTACK, RAID, RETURN, MINE, BUILD }
enum Difficulty { EASY, NORMAL, HARD }
enum Pact { ENEMY, NEUTRAL, ALLY }
## Misiones secretas: ver `Secrets`.
enum Quest { DOMINION, HUNTER, MAGNATE, NEMESIS, EMPIRE, ADMIRAL, ORE_BARON, ROUTES, SCOURGE }

const NONE: int = -1
const SECTOR: float = 8192.0
## Sectores por lado que admite un mapa: chico, mediano y grande (el de base). Un planeta por sector.
const MAP_SIZES: PackedInt32Array = [4, 6, 8]
const CAPTAINS: int = 6
const MAX_SHIPS: int = 96
const EMPIRES: int = 12
const SCALE: float = 30000.0
## Puntos de cada nivel de una mejora, y créditos que cuesta llegar a cada uno desde el anterior.
const LEVEL: float = SCALE / 5.0
const LEVEL_COST: PackedInt32Array = [2000, 4000, 6000, 8000, 10000]
## Parte de un nivel que puede faltar por daños sin perderlo.
const LEVEL_SLACK: float = 0.25
## Energía que recarga el puerto por nivel, y tributo que suma Educación.
const PORT_ENERGY: float = 1200.0
const EDUCATION_TAX: float = 0.2

const SPEED_UNIT: float = 256.0
const MAX_NOTCH: float = 10.0
const BASE_NOTCH: float = 3.0
const SHIELDED_NOTCH: float = 5.0
const ACCEL: float = 3000.0
const DRAG: float = 1.6
const TURN_RATE: float = 3.49
## Impulso: tope, empuje y su tanque, en segundos: lo que dura, lo que suma cada mejora, lo que repone por segundo apagado
## y lo mínimo para encenderlo.
const BOOST_NOTCH: float = 14.0
const BOOST_ACCEL: float = 7500.0
const BOOST_TIME: float = 4.0
const BOOST_TANK_TIME: float = 0.5
const BOOST_REFILL: float = 0.4
const BOOST_MIN: float = 1.0
const LOW_ENERGY: float = 400.0
const BARRIER_DAMAGE: int = 8001

const ENERGY_REGEN: float = 5.0
## Carga máxima frente a la de base.
const CHARGE_BONUS: float = 1.15
const CHARGE_REGEN: float = 41.0
const STEALTH_DRAIN: float = 66.0
const SCREAM_DRAIN: float = 264.0
const DEVICE_MIN_CHARGE: float = 660.0
const STEALTH_SHIFT: float = 2.0
const ANTIPLAGUE_TIME: float = 8.0
const SHOT_COST: float = 166.0
const WARP_COST: float = 543.0
const SHIELD_POOL: float = 8000.0
const SHIELD_REGEN: float = 133.0
const MIN_DAMAGE: int = 20
const BIG_HIT: int = 500

const BLAST_BOX: float = 1000.0
const AIM_RANGE: float = 6000.0
const CONTACT: float = 120.0
const MINE_CONTACT: float = 320.0
const MINE_LIFE: float = 120.0
## Lo que alcanza la explosión de una mina vuela a esta fracción de su velocidad, durante estos segundos.
const MINE_PACE: float = 0.5
const MINE_SLOW: float = 4.0
## Daño de onda que hace estallar una mina armada.
const MINE_HULL: int = 250
const PLANET_LASER_POWER: int = 2000

const START_CREDITS: int = 20000
const START_HULLS: int = 5
const RESPAWN_TIME: float = 3.0
const MAX_CREDITS: int = 100000000
const MAX_COLONISTS: int = 1999
const MIN_COLONY: int = 200
const LOAN_STEP: int = 100000
const MINE_RATE: float = 999.0

const MAX_RESOURCES: float = 32767.0
## Habitantes que admite un planeta con Agricultura al máximo, y crecimiento que suma cada nivel.
const MAX_POPULATION: float = 20000.0
## Daño que mata a una persona, y población desde la que cada impacto mata más, porque están amontonados.
const DAMAGE_PER_PERSON: float = 10.0
const CROWD: float = 3000.0
const FARMING_GROWTH: float = 0.1
## De cada cuántos planetas sin capitán nace uno con una civilización neutral, y su mínimo de Agricultura.
const PLANETS_PER_POWER: int = 4
const POWER_FARMING: int = 2
## Cuánto más rápido crece un planeta neutral que todavía no eligió bando.
const POWER_GROWTH: float = 3.0
## Habitantes que equivalen a un segundo de ruina cuando los borra una bomba de neutrones.
const RUIN_PEOPLE_PER_SECOND: float = 2.0
const MAX_AFFINITY: float = 20000.0
const ALIGNED: float = 5000.0
## Ventaja desde la que un planeta sin bando es afín: ya admite rutas.
const FRIENDLY: float = 1000.0

# Diplomacia (RULEBOOK §6b). La confianza va de MIN_TRUST a MAX_TRUST.
const MIN_TRUST: float = -60.0
const MAX_TRUST: float = 100.0
## Por debajo de esto, un pacto se rompe solo.
const TRUST_BREAK: float = -25.0
## Daño que cuesta un punto de confianza.
const HIT_TRUST: float = 200.0
const BREAK_TRUST: float = 20.0
const WAR_TRUST: float = 40.0
## Por turno planetario: lo que se olvida, y lo que se gana en paz hasta PEACE_TRUST.
const TRUST_HEAL: float = 2.0
const TRUST_GROWTH: float = 1.0
const PEACE_TRUST: float = 50.0
## Segundos que espera respuesta una propuesta.
const OFFER_TIME: int = 45
const GIFT: int = 20000
const GIFT_TRUST: float = 10.0
## Afinidad de una potencia neutral con un bando: aliada o enemiga al pasar FACTION_EDGE.
const FACTION_EDGE: float = 4000.0
const FACTION_GIFT: float = 1000.0
## Lo que la IA suma: miedo al fuerte, enemigo en común, y quedarse sin rivales.
const FEAR: float = 60.0
## Lo que resta el que va primero, en vez del miedo, si quedan más de dos bandos.
const LEADER_GRUDGE: float = 50.0
const SHARED_FOE: float = 20.0
const LAST_FOE: float = 40.0
## Lo que resta tener una esfera de Dyson en marcha.
const SPHERE_FEAR: float = 120.0
const TRUCE_WISH: float = 30.0
const ALLY_WISH: float = 40.0
const ALLY_TRUST: float = 20.0
const WAR_WISH: float = -25.0
const OFFER_CHANCE: float = 0.1
## Colonos que se ofrecen por turno de planeta: la ventaja de afinidad entre esto.
const COLONIST_SHARE: float = 512.0
const PLANET_LAYER_HEAT: float = 20000.0
const PLANET_COOLING: float = 333.0
const DISTRESS_POPULATION: float = 4000.0
const REACT_MAX: float = 8.0
const REACT_MIN: float = 0.25
const REACT_RECOVER: float = 0.1

const ROUTE_COST: int = 10000
## Rutas de un capitán: estas, más una por cada planeta de su facción o afín, sin pasar del máximo.
const BASE_ROUTES: int = 1
const MAX_ROUTES: int = 12
## Lo que paga una ruta si alguno de sus planetas es solo afín.
const FRIENDLY_TRADE: float = 0.5
const TRADER_ENERGY: float = 1500.0
const TRADER_NOTCH: float = 4.0
const TRADER_HOLD: float = 500.0
const TRADER_STOP: float = 3.0
## Radianes por segundo que vira al atracar y al irse; y del centro del carguero a su proa.
const TRADER_TURN: float = 3.5
const TRADER_NOSE: float = 200.0
## Segundos que se aleja derecho al soltarse.
const TRADER_UNDOCK: float = 0.4
## Lugar que necesita cada carguero en la estación.
const BERTH_GAP: float = 250.0
## Hasta cuántos radianes a cada lado, contando desde el opuesto al planeta, se puede atracar.
const BERTH_ARC: float = 1.95
## Mineral que un planeta no exporta.
const TRADE_RESERVE: float = 2000.0
## Créditos por unidad de distancia entre dos planetas plenamente desarrollados.
const TRADE_GOODS: float = 0.25
## Puerto y fabricación que suma cada entrega.
const TRADE_GROWTH: float = 120.0
const TRADER_BOUNTY: int = 12000
## Premio por destruir a un capitán: una base, más parte de lo que cuesta su equipo. La del bando que va primero es mayor.
const BASE_BOUNTY: int = 20000
const LEADER_BOUNTY: float = 0.3
const CAPTAIN_BOUNTY: float = 0.1
const MAX_BOUNTY: int = 500000

## Flotas: requisitos para atacar, tamaño, coste y comportamiento.
const FLEET_MIN_LEVEL: int = 3
const FLEET_MIN_POPULATION: float = 2000.0
## Escoltas que acompañan al crucero, como máximo.
const FLEET_ESCORTS: int = 4
## Flotas de ataque que un bando puede tener fuera a la vez.
const FLEET_LIMIT: int = 2
const FLEET_SHIP_COST: int = 8000
## Habitantes que debe tener el blanco al salir la flota para contar en Almirante: una colonia recién nacida no vale.
const ADMIRAL_PEOPLE: float = 500.0
const CRUISER_COST: int = 20000
const CRUISER_BOUNTY: int = 25000
## Segundos de descanso del hangar desde que la flota vuelve, y los que suma cada nave perdida.
const FLEET_REST: float = 30.0
const CRUISER_REST: float = 30.0
const ESCORT_REST: float = 10.0
## Lo mismo tras mandar una constructora, desde que sale.
const BUILDER_REST: float = 60.0
const FLEET_FUEL: float = 120.0
## Vida, torpedos y recompensa de la flota según la Defensa del planeta: sin nivel cuenta como 1, y en 3 vale 1.
const FLEET_GRADE_BASE: float = 0.55
const FLEET_GRADE_STEP: float = 0.15
const FLEET_ENERGY: float = 1500.0
const CRUISER_ENERGY: float = 5000.0
## Torpedos y segundos entre disparos.
const FLEET_SALVO: int = 5
const CRUISER_SALVO: int = 12
const FLEET_RELOAD: float = 2.5
const CRUISER_RELOAD: float = 1.4
const FLEET_NOTCH: float = 5.0
## Las escoltas corren más para no perder al crucero.
const ESCORT_PACE: float = 1.25
const FLEET_STANDOFF: float = 2200.0
const FLEET_GUARD: float = 12000.0

## Asteroides: un campo cada tantos sectores, rocas por campo, distancia mínima a un planeta y mineral.
const SECTORS_PER_FIELD: int = 4
const FIELD_ROCKS: int = 5
const FIELD_CLEARANCE: float = 3000.0
const ASTEROID_MIN: float = 600.0
const ASTEROID_MAX: float = 2000.0
const ASTEROID_REACH: float = 500.0
## Mineral que recupera una roca en cada turno de planetas.
const ASTEROID_REGROWTH: float = 20.0
## Toneladas por segundo de una nave capitana y de una minera.
const ASTEROID_RATE: float = 250.0
const MINER_RATE: float = 50.0
## Nivel de minería, fábricas y puerto que necesita un planeta para tener nave minera.
const MINER_MIN_LEVEL: int = 2
const MINER_HOLD: float = 500.0
const MINER_ENERGY: float = 800.0
const MINER_RANGE: float = 16000.0
## Mineras que un bando puede tener fuera a la vez.
const MINER_LIMIT: int = 5

## Cada cuánto desarrollo, en %, sube un nivel la estación orbital, y su tope.
const STATION_STEP: float = 33.0
const STATION_TIERS: int = 3
## Radio de la estación de cada nivel.
const STATION_SIZE: PackedFloat32Array = [0.0, 180.0, 280.0, 420.0]
## Radianes por segundo que gira, con los cargueros que tenga atracados.
const STATION_SPIN: float = 0.25
## Hasta dónde llega el escudo de un planeta, en radios: la estación queda afuera.
const DOME: float = 1.62
## Cuántas veces más aguantan los escudos de una nave propia en órbita, por nivel de la estación.
const STATION_SHELTER: float = 1.5
## Con niebla de batalla, a qué distancia ve una nave: lo que entra en la pantalla al volar rápido.
const FOG_SIGHT: float = 10000.0
## Láser de la estación: alcance y potencia. Dispara cada 3, 2 o 1 segundos según el nivel.
const STATION_RANGE: float = 5000.0
const STATION_POWER: int = 250
## Radio que suma cada nivel del detector de sigilo.
const DETECTOR_RANGE: float = 2500.0
## Influencia: radio de un planeta recién ganado y lo que suma su desarrollo completo.
const INFLUENCE: float = 4200.0
const INFLUENCE_GROWTH: float = 3600.0
## Fuerza mínima para que un punto cuente como zona de un bando. Igual que en `influence.gdshader`.
const INFLUENCE_EDGE: float = 0.3

## Créditos por cada misión de `Missions.LIST`.
const MISSION_PAY: PackedInt32Array = [2000, 3000, 5000, 5000, 15000, 5000, 25000, 60000, 20000, 20000, 2000, 2000, 3000, 2000, 3000, 3000, 3000, 3000, 5000, 20000, 5000, 5000, 10000, 5000, 10000, 5000, 5000, 5000, 5000, 10000]
## Flota que ataca en la misión de defensa: menos escoltas que una de verdad, y un crucero que aguanta más para que haya pelea.
const PRACTICE_ESCORTS: int = 2
const PRACTICE_CRUISER: float = 15000.0
## Segundos entre la tarjeta y la salida de la flota.
const PRACTICE_WAIT: float = 12.0
## Práctica de armas: distancia de la base al dron, vida del dron, radio y ritmo de sus vueltas, y gente, escudos y plaga del planeta de prueba.
const DUMMY_RANGE: float = 3500.0
const DUMMY_ENERGY: float = 6000.0
const DUMMY_ORBIT: float = 1100.0
const DUMMY_TURN: float = 0.55
const DUMMY_PEOPLE: float = 6000.0
const DUMMY_SHIELDS: int = 2
const DUMMY_PLAGUE: float = 3000.0
## Plaga por debajo de la que el paso de curar se da por cumplido.
const DUMMY_CURED: float = 100.0
## Conquista: distancia de la base a la nodriza rival, sus escudos, módulos de vida y misiles; gente de las colonias rivales, la que queda al sitiarla y antes de la bomba, y los colonos que se regalan.
const DUEL_RANGE: float = 9000.0
const DUEL_SHIELDS: int = 2
const DUEL_PODS: int = 4
const DUEL_TORPEDOES: int = 20
const PREY_PEOPLE: float = 3000.0
const SIEGE_PEOPLE: float = 1500.0
const NUKE_PEOPLE: float = 1500.0
const SIEGE_CREW: int = 500
## Diplomacia: afinidad con la que empieza el planeta indeciso, a poco de unirse.
const WARD_LIKING: float = 4500.0

# Misiones secretas (RULEBOOK §7b).
## Mínimo, valor recomendado y máximo de cada `Quest` en partidas de 10, 20 y 40 minutos o sin límite.
## Dominio sale de `DOMINION_PLANETS`.
const QUEST_GOALS: Array[Array] = [
	[Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO],
	[Vector3i(2, 3, 6), Vector3i(2, 5, 10), Vector3i(3, 6, 15)],
	[Vector3i(200000, 600000, 1000000), Vector3i(400000, 1000000, 2500000), Vector3i(1000000, 2500000, 8000000)],
	[Vector3i(2, 3, 5), Vector3i(2, 4, 6), Vector3i(2, 5, 6)],
	[Vector3i(10000, 30000, 50000), Vector3i(20000, 50000, 100000), Vector3i(40000, 100000, 200000)],
	[Vector3i(1, 1, 2), Vector3i(1, 2, 4), Vector3i(1, 2, 5)],
	[Vector3i(40000, 75000, 150000), Vector3i(60000, 100000, 250000), Vector3i(100000, 150000, 400000)],
	[Vector3i(200000, 500000, 750000), Vector3i(500000, 1200000, 2000000), Vector3i(1000000, 2500000, 4000000)],
	[Vector3i(1000, 2000, 5000), Vector3i(1500, 3000, 10000), Vector3i(2000, 5000, 15000)],
]
## Pasos que hay del valor recomendado a cada extremo.
const QUEST_STEPS: int = 5
## Magnate, Imperio y Barón según el tamaño del mapa.
const QUEST_MAP: PackedFloat32Array = [0.6, 1.0, 1.25]
## Imperio nunca pide menos: con el doble de la población inicial o menos, no se reparte.
const EMPIRE_FLOOR: int = 6500
## Planetas que pide Dominio por tamaño de mapa, con 2, 3, 4, 5 y 6 bandos. Fijos toda la partida.
const DOMINION_PLANETS: Array[Array] = [[8, 7, 6, 5, 5], [16, 14, 12, 11, 10], [24, 20, 18, 17, 16]]
## En 10 minutos no da tiempo a colonizar tanto.
const DOMINION_SHORT: float = 0.75
## Mínimo y máximo que puede elegir quien arma la partida, sobre lo recomendado.
const DOMINION_LIMITS: Vector2 = Vector2(0.5, 1.5)
const DOMINION_HOLD: float = 180.0
const MAGNATE_HOLD: float = 120.0
## Parte de los créditos que pierde al morir quien tiene la misión Magnate.
const MAGNATE_LOSS: float = 0.25
## Mínimo de naves a cada marcado de Némesis, por duración.
const NEMESIS_EACH: PackedInt32Array = [1, 1, 2]
const QUEST_PICK_TIME: float = 30.0
## Parte cumplida que dispara el aviso anónimo.
const QUEST_WARNING: float = 0.75

# Esfera de Dyson (RULEBOOK §7c). Los pares son para 20 minutos, y para 40 o sin límite.
## Soles por tamaño de mapa, y distancia mínima a planetas y rocas.
const SUNS: PackedInt32Array = [1, 2, 4]
const SUN_CLEARANCE: float = 2600.0
const SPHERE_BUILD: PackedFloat32Array = [36.0, 144.0]
const SPHERE_HOLD: PackedFloat32Array = [120.0, 480.0]
const SPHERE_HULL: PackedFloat32Array = [160000.0, 240000.0]
## Precio de cada flota de construcción, por tamaño de mapa.
const SPHERE_PRICE: Array[Array] = [[600000, 800000, 800000], [600000, 1200000, 2000000]]
## Parte de su resistencia que repara un refuerzo.
const SPHERE_REPAIR: float = 0.5
## Parte del tiempo de construcción que ahorra cada flota que llega durante la obra: 0,5 % de la partida en 20 minutos, 1 % en 40.
const SPHERE_RUSH: float = 1.0 / 6.0
## Lo más que quita un golpe a la esfera.
const SPHERE_MAX_HIT: int = 8000
## Parte del daño que siente la constructora en viaje; ningún golpe le quita más que esta parte de `SPHERE_MAX_HIT`.
const BUILDER_ARMOR: float = 0.5
## Velocidad de la flota de construcción respecto de las otras flotas.
const BUILDER_PACE: float = 0.2
## Distancia a la que la acompañan sus escoltas.
const BUILDER_RING: float = 900.0

const PLANET_TURN: int = 10
const TAX_TURN: int = 60
const SCORE_PER_PLANET: float = 2000.0

## Lado del mundo de la partida en curso; lo fija `GameSim`.
# shortcut: compartido por todo el proceso. Pasarlo a `GameSim` si algún día conviven dos partidas de distinto tamaño.
static var world: float = 65536.0


static func wrap_pos(p: Vector2) -> Vector2:
	return Vector2(fposmod(p.x, world), fposmod(p.y, world))


## Vector más corto de `a` a `b` en el mundo toroidal.
static func delta(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(wrapf(b.x - a.x, -world / 2.0, world / 2.0), wrapf(b.y - a.y, -world / 2.0, world / 2.0))


static func in_box(a: Vector2, b: Vector2, half: float) -> bool:
	var d: Vector2 = delta(a, b).abs()
	return d.x < half and d.y < half


static func sector(p: Vector2) -> int:
	return int(p.x / SECTOR) % 8 + int(p.y / SECTOR) % 8 * 8


static func quadrant(p: Vector2) -> int:
	return int(p.x / (world / 2.0)) % 2 + int(p.y / (world / 2.0)) % 2 * 2


## Cuántos quedan de `people` tras un impacto; 0 o menos si no queda nadie. Muchos golpes chicos matan igual que uno grande.
static func survivors(people: float, damage: float) -> float:
	var dead: float = damage / DAMAGE_PER_PERSON
	if people > CROWD:
		var thinning: float = CROWD * log(people / CROWD)
		if dead < thinning:
			return people * exp(-dead / CROWD)
		dead -= thinning
		people = CROWD
	return people - dead


static func blast(power: int, from: Vector2, to: Vector2) -> int:
	if not in_box(from, to, BLAST_BOX):
		return 0
	return power / maxi(1, int(delta(from, to).length_squared()) >> 15)


static func pod_capacity(pods: int) -> int:
	return (maxi(pods, 0) + 1) * 1000 - 1


static func cruise_notch(energy_pods: int, shielded: bool) -> float:
	var notch: float = BASE_NOTCH + energy_pods
	return minf(notch, SHIELDED_NOTCH) if shielded else notch


## 0 en partidas de hasta 10 minutos, 1 hasta 20 y 2 en las más largas o sin límite.
static func length_tier(minutes: int) -> int:
	return 2 if minutes <= 0 or minutes > 20 else int(minutes > 10)


static func ore_price(resources: float) -> int:
	return maxi(1, int((MAX_RESOURCES - resources) / 10.0))
