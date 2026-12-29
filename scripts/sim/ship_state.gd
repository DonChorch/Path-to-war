class_name ShipState
extends RefCounted
## Una nave capitana, un dron o un carguero. Los capitanes ocupan los primeros id.

var id: int
var side: int
var empire: int
var home: int = Rules.NONE
## Nombre de la persona que la pilota, si juega en red.
var pilot: String = ""
var race: RaceDef = Catalog.RACES[0]
## Dron o carguero: sin equipo, sin escudos y sin reaparición.
var is_drone: bool = false
## Blanco de la práctica de armas (`Drill`): el único dron que puede llevar escudo.
var dummy: bool = false
## Capitán al que persigue un dron.
var prey: int = Rules.NONE
var think_t: float = 0.0
## Carguero: capitán que cobra, extremos de la ruta y lo ganado. Va siempre hacia `route_to`.
var trader_of: int = Rules.NONE
var route_from: int = Rules.NONE
var route_to: int = Rules.NONE
var earned: int = 0
## Flota: encargo, capitán que la mandó (NONE si salió sola), blanco (planeta, o bando si corta rutas),
## torpedos y segundos de autonomía. Usa también `prey`.
var mission: int = Rules.Mission.NONE
var chief: int = Rules.NONE
var goal: int = Rules.NONE
## Habitantes que tenía el planeta blanco cuando salió la flota.
var goal_people: float = 0.0
var salvo: int = 0
## Crucero que guía la flota (él mismo se guía) y puesto en la formación: 0 el crucero.
var flagship: int = Rules.NONE
var wing: int = 0
var fuel_t: float = 0.0

var pos: Vector2
var vel: Vector2
var heading: float = 0.0
## Empuje pedido, de longitud 0 a 1, en ejes del mundo.
var thrust: Vector2
## Impulso pedido, si de verdad está encendido, y los segundos que le quedan al tanque.
var boost: bool = false
var burning: bool = false
var boost_t: float = Rules.BOOST_TIME

var energy: float = 999.0
var charge: float
var shield_pool: float = Rules.SHIELD_POOL
var shields_up: bool = true
var stealth: bool = false
var stealth_t: float = 0.0
var scream: bool = false
var beam_t: float = 0.0
## Segundos que le quedan frenada por una mina.
var slow_t: float = 0.0
var cooldowns: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

var inv: PackedInt32Array = []
var credits: int = Rules.START_CREDITS
var cargo: float = 0.0
var colonists: int = 0
var plague: float = 0.0
var hulls: int = Rules.START_HULLS
## Lo que cuesta su equipo, sin munición: fija su recompensa.
var worth: int = 0
var loan: int = 0
var invested: int = 0

var orbit: int = Rules.NONE
var mining: bool = false
var alive: bool = true
var respawn_t: float = 0.0
var eliminated: bool = false
## Daño reciente y quién lo causó, para la IA.
var grudge: int = 0
var grudge_id: int = Rules.NONE


func _init() -> void:
	inv.resize(Rules.Item.size())
	inv[Rules.Item.SHIELD] = 1
	charge = max_charge()


## Precio de lo que lleva instalado: escudos, módulos y aparatos.
func gear() -> int:
	var sum: int = 0
	for i: int in inv.size():
		if Catalog.ITEMS[i].max_carry <= 5:
			sum += inv[i] * Catalog.ITEMS[i].price
	return sum


func max_energy() -> int:
	return Rules.pod_capacity(inv[Rules.Item.ENERGY_POD])


func max_charge() -> int:
	return int(Rules.pod_capacity(inv[Rules.Item.CHARGE_POD]) * Rules.CHARGE_BONUS)


func max_boost() -> float:
	return Rules.BOOST_TIME + inv[Rules.Item.BOOST_TANK] * Rules.BOOST_TANK_TIME


func max_cargo() -> int:
	return int(Rules.pod_capacity(inv[Rules.Item.CARGO_POD]) * race.cargo)


## ¿Es de una flota de ataque o defensa? Las de construcción no vuelven al hangar.
func in_fleet() -> bool:
	return flagship != Rules.NONE and mission != Rules.Mission.BUILD


func hidden() -> bool:
	return stealth and stealth_t <= 0.0


## Alcance de su detector de sigilo; 0 si no tiene.
func detector() -> float:
	return inv[Rules.Item.DETECTOR] * Rules.DETECTOR_RANGE


## ¿Ve a `other`, aunque esté en sigilo?
func sees(other: ShipState) -> bool:
	return not other.hidden() or other == self or spots(other.pos)


## ¿Su detector llega hasta `at`?
func spots(at: Vector2) -> bool:
	return Rules.delta(pos, at).length() < detector()


## Capas propias activas, sin contar disruptores del sector.
func layers() -> int:
	if (is_drone and not dummy) or not shields_up or mining or stealth or stealth_t > 0.0:
		return 0
	return inv[Rules.Item.SHIELD]


func notch() -> float:
	return vel.length() / Rules.SPEED_UNIT


func cruise() -> float:
	return minf(Rules.cruise_notch(inv[Rules.Item.ENERGY_POD], layers() > 0) * race.speed + inv[Rules.Item.ENGINE], Rules.MAX_NOTCH + inv[Rules.Item.ENGINE])


## Fracción de su velocidad a la que puede volar.
func pace() -> float:
	return Rules.MINE_PACE if slow_t > 0.0 else 1.0


## Tope de velocidad pedido ahora mismo, en puntos.
func speed_limit() -> float:
	return (Rules.BOOST_NOTCH + inv[Rules.Item.ENGINE] if burning else cruise()) * pace()


## Integra el vuelo y su gasto. No sabe nada del mundo salvo que es toroidal.
func fly(dt: float) -> void:
	var push: Vector2 = thrust.limit_length(1.0)
	var power: float = Rules.BOOST_ACCEL if burning else Rules.ACCEL
	if push != Vector2.ZERO:
		vel += push * power * dt
	else:
		vel *= exp(-Rules.DRAG * dt)
		if vel.length_squared() < 16.0:
			vel = Vector2.ZERO
	var limit: float = speed_limit() * Rules.SPEED_UNIT
	if vel.length() > limit:
		vel = vel.normalized() * maxf(limit, vel.length() - power * 1.5 * dt)
	pos = Rules.wrap_pos(pos + vel * dt)


## Piloto automático: empuja hacia `goal` y frena para quedar a `stand` unidades.
func steer_to(goal: Vector2, stand: float) -> void:
	var way: Vector2 = Rules.delta(pos, goal)
	var gap: float = way.length() - stand
	var wanted: Vector2 = way.normalized() * clampf(gap * 2.0, -600.0, speed_limit() * Rules.SPEED_UNIT)
	if stand > 0.0 and absf(gap) < 600.0:
		# Rodea al blanco en vez de quedarse quieto.
		wanted = way.normalized().orthogonal() * cruise() * pace() * Rules.SPEED_UNIT * 0.8
	thrust = ((wanted - vel) / 400.0).limit_length(1.0)
	heading = way.angle() if stand > 0.0 else vel.angle()


func regenerate(dt: float) -> void:
	if (vel == Vector2.ZERO or orbit >= 0) and not mining and not is_drone:
		energy = minf(energy + (inv[Rules.Item.ENERGY_POD] + 1) * Rules.ENERGY_REGEN * race.regen * dt, max_energy())
	# Encendido aguanta hasta vaciar el tanque; apagado pide un mínimo, así no parpadea.
	burning = boost and orbit < 0 and not mining and thrust != Vector2.ZERO and boost_t > (0.0 if burning else Rules.BOOST_MIN)
	boost_t = clampf(boost_t + (-dt if burning else Rules.BOOST_REFILL * dt), 0.0, max_boost())
	var drain: float = (Rules.STEALTH_DRAIN if stealth else 0.0) + (Rules.SCREAM_DRAIN if scream else 0.0)
	if drain == 0.0:
		charge = minf(charge + Rules.CHARGE_REGEN * Balance.of(Balance.Part.RECHARGE) * race.regen * dt, max_charge())
	else:
		charge = maxf(charge - drain * dt, 0.0)
		if charge < Rules.DEVICE_MIN_CHARGE:
			set_stealth(false)
			scream = false
	stealth_t = maxf(stealth_t - dt, 0.0)
	beam_t = maxf(beam_t - dt, 0.0)
	shield_pool = minf(shield_pool + Rules.SHIELD_REGEN * Balance.of(Balance.Part.SHIELD_REGEN) * dt, Rules.SHIELD_POOL)
	for i: int in cooldowns.size():
		cooldowns[i] = maxf(cooldowns[i] - dt, 0.0)


func set_stealth(on: bool) -> void:
	if on != stealth:
		stealth = on
		stealth_t = Rules.STEALTH_SHIFT
