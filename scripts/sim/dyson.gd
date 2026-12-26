class_name Dyson
extends RefCounted
## Esfera de Dyson: una flota de construcción llega a un sol, lo encierra y, si la esfera aguanta, su facción gana.
## El estado vive en `GameSim`, por sol: `suns`, `spheres` (bando o NONE), `sphere_hp` y `sphere_t`.

const NAMES: PackedStringArray = ["Inti", "Ra", "Helios", "Surya"]
const TRIES: int = 300


## Soles a distancias parejas de las bases y lejos de los planetas. Ninguno en partidas de 10 minutos.
static func place(sim: GameSim) -> void:
	var count: int = Rules.SUNS[Rules.MAP_SIZES.find(sim.config.map_size)] if Rules.length_tier(sim.config.minutes) > 0 else 0
	var rng := RandomNumberGenerator.new()
	rng.seed = sim.config.seed_value ^ 0x50A1
	var best: float = INF
	for _try: int in TRIES * int(count > 0):
		var spots: PackedVector2Array = []
		for _i: int in count:
			spots.append(Vector2(rng.randf(), rng.randf()) * Rules.world)
		var cost: float = _unfairness(sim, spots)
		if cost < best:
			cost += _crowding(sim, spots)
		if cost < best:
			best = cost
			sim.suns = spots
	sim.spheres.resize(count)
	sim.spheres.fill(Rules.NONE)
	sim.sphere_hp.resize(count)
	sim.sphere_t.resize(count)


## Diferencia entre la base más cercana a un sol y la más lejana.
static func _unfairness(sim: GameSim, spots: PackedVector2Array) -> float:
	var low: float = INF
	var high: float = 0.0
	for i: int in sim.captains:
		var near: float = INF
		for spot: Vector2 in spots:
			near = minf(near, Rules.delta(sim.planets[sim.ships[i].home].pos, spot).length())
		low = minf(low, near)
		high = maxf(high, near)
	return high - low


## Castigo por quedar pegado a un planeta, a rocas o a otro sol.
static func _crowding(sim: GameSim, spots: PackedVector2Array) -> float:
	var cost: float = 0.0
	for i: int in spots.size():
		var gap: float = INF
		for p: PlanetState in sim.planets:
			gap = minf(gap, Rules.delta(spots[i], p.pos).length())
		for rock: AsteroidState in sim.asteroids:
			gap = minf(gap, Rules.delta(spots[i], rock.pos).length())
		cost += maxf(Rules.SUN_CLEARANCE - gap, 0.0) * 10.0
		for k: int in i:
			cost += maxf(Rules.world / 4.0 - Rules.delta(spots[i], spots[k]).length(), 0.0) * 10.0
	return cost


# --- Consultas ---------------------------------------------------------------

## 0 en partidas de 20 minutos, 1 en las de 40 o sin límite.
static func _tier(sim: GameSim) -> int:
	return maxi(Rules.length_tier(sim.config.minutes) - 1, 0)


static func price(sim: GameSim) -> int:
	return Rules.SPHERE_PRICE[_tier(sim)][Rules.MAP_SIZES.find(sim.config.map_size)]


static func toughness(sim: GameSim) -> float:
	return Rules.SPHERE_HULL[_tier(sim)]


static func build_time(sim: GameSim) -> float:
	return Rules.SPHERE_BUILD[_tier(sim)]


## Segundos que le faltan para ganar.
static func left(sim: GameSim, sun: int) -> float:
	return build_time(sim) + Rules.SPHERE_HOLD[_tier(sim)] - sim.sphere_t[sun]


## Parte de los paneles ya cerrados, de 0 a 1.
static func built(sim: GameSim, sun: int) -> float:
	return clampf(sim.sphere_t[sun] / build_time(sim), 0.0, 1.0)


## Naves constructoras en viaje.
static func voyages(sim: GameSim) -> Array[ShipState]:
	return sim.ships.filter(func(s: ShipState) -> bool: return s.alive and s.mission == Rules.Mission.BUILD and s.flagship == s.id)


## Segundos de viaje que le quedan a una constructora.
static func arrival(sim: GameSim, ship: ShipState) -> float:
	return Rules.delta(ship.pos, sim.suns[ship.goal]).length() / (Rules.FLEET_NOTCH * Rules.BUILDER_PACE * ship.race.speed * Rules.SPEED_UNIT)


## Sol donde el bando construye o hacia donde ya viaja, o NONE.
static func sun_of(sim: GameSim, side: int) -> int:
	var found: int = sim.spheres.find(side)
	if found == Rules.NONE:
		for ship: ShipState in voyages(sim):
			if ship.side == side:
				return ship.goal
	return found


## Planetas desde los que `ship` puede mandar ahora una flota de construcción, sin mirar los créditos.
static func yards(sim: GameSim, ship: ShipState) -> Array[PlanetState]:
	return sim.planets.filter(func(p: PlanetState) -> bool: return p.fleet_t <= 0.0 and sim.side_of(p) == ship.side and sim.can_attack(p))


## ¿Se puede mandar una flota a ese sol? Una esfera por facción y una por sol.
static func open_to(sim: GameSim, side: int, sun: int) -> bool:
	if sun < 0 or sun >= sim.suns.size() or sim.spheres[sun] not in [Rules.NONE, side]:
		return false
	return sun_of(sim, side) in [Rules.NONE, sun]


# --- Órdenes y avance --------------------------------------------------------

static func launch(sim: GameSim, ship: ShipState, planet: int, sun: int) -> bool:
	if planet < 0 or planet >= sim.planets.size() or ship.eliminated or ship.credits < price(sim) or not open_to(sim, ship.side, sun):
		return false
	var p: PlanetState = sim.planets[planet]
	if not yards(sim, ship).has(p) or not sim._launch_fleet(p, ship.side, Rules.Mission.BUILD, sun, ship.id):
		return false
	ship.credits -= price(sim)
	sim.notice.emit(Rules.NONE, "%s envía una flota de construcción al sol %s" % [sim.captain_title(ship.id), NAMES[sun]], &"alert")
	return true


## La constructora llegó. Si otra facción ocupa el sol, espera a que quede libre.
static func arrive(sim: GameSim, ship: ShipState) -> void:
	var sun: int = ship.goal
	if sim.spheres[sun] == Rules.NONE:
		sim.spheres[sun] = ship.side
		sim.sphere_hp[sun] = ship.energy
		sim.sphere_t[sun] = 0.0
		sim.notice.emit(Rules.NONE, "%s construye una Esfera de Dyson en %s" % [sim.side_title(ship.side), NAMES[sun]], &"alert")
	elif sim.spheres[sun] == ship.side:
		sim.sphere_hp[sun] = minf(sim.sphere_hp[sun] + ship.energy * Rules.SPHERE_REPAIR, toughness(sim))
		var working: bool = built(sim, sun) < 1.0
		if working:
			# Un segundo antes del cierre, como mucho: así `tick` lo anuncia.
			sim.sphere_t[sun] = minf(sim.sphere_t[sun] + build_time(sim) * Rules.SPHERE_RUSH, maxf(build_time(sim) - 1.0, sim.sphere_t[sun]))
		sim.tell_side(ship.side, "Llegó otra flota a %s: la esfera %s" % [NAMES[sun], "avanza más rápido" if working else "quedó reparada en parte"], &"energy")
	else:
		return
	sim.retire(ship)


## Cada segundo: el reloj no retrocede. En cero, gana.
static func tick(sim: GameSim) -> void:
	for sun: int in sim.suns.size():
		var side: int = sim.spheres[sun]
		if side == Rules.NONE or sim.over:
			continue
		var was: float = built(sim, sun)
		sim.sphere_t[sun] += 1.0
		if was < 1.0 and built(sim, sun) >= 1.0:
			sim.notice.emit(Rules.NONE, "%s cerró su esfera en %s: gana en %s si nadie la destruye" % [sim.side_title(side), NAMES[sun], _clock(left(sim, sun))], &"alert")
		elif is_equal_approx(left(sim, sun), 60.0):
			sim.notice.emit(Rules.NONE, "Falta 1 minuto para que gane la esfera de %s" % sim.side_title(side), &"alert")
		if left(sim, sun) <= 0.0:
			sim._finish(side, "completó la Esfera de Dyson en %s" % NAMES[sun])


static func strike(sim: GameSim, sun: int, raw: int, shot: ShotState) -> void:
	var side: int = sim.spheres[sun]
	if side == Rules.NONE or shot.side == side or raw < Rules.MIN_DAMAGE:
		return
	sim.sphere_hp[sun] -= minf(raw, Rules.SPHERE_MAX_HIT)
	if sim.chief_of(shot.owner) != Rules.NONE:
		Diplomacy.hurt(sim, side, shot.side, mini(raw, Rules.SPHERE_MAX_HIT))
	if sim.sphere_hp[sun] <= 0.0:
		fall(sim, sun)
		sim.exploded.emit(sim.suns[sun], Rules.Weapon.NEUTRON, 0)
		sim.notice.emit(Rules.NONE, "¡Destruyeron la esfera de %s en %s!" % [sim.side_title(side), NAMES[sun]], &"mineral")


static func fall(sim: GameSim, sun: int) -> void:
	sim.spheres[sun] = Rules.NONE
	sim.sphere_hp[sun] = 0.0
	sim.sphere_t[sun] = 0.0


static func _clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


# --- Red ---------------------------------------------------------------------

## Tres números por sol y, detrás, dos por constructora: su id y su sol.
static func pack(sim: GameSim) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	for sun: int in sim.suns.size():
		out.append_array([sim.spheres[sun], sim.sphere_hp[sun], sim.sphere_t[sun]])
	for ship: ShipState in voyages(sim):
		out.append_array([ship.id, ship.goal])
	return out


static func unpack(sim: GameSim, data: PackedFloat32Array) -> void:
	var count: int = sim.suns.size()
	if data.size() < count * 3:
		return
	for sun: int in count:
		var side: int = int(data[sun * 3])
		sim.spheres[sun] = side if side >= 0 and side < sim.sides else Rules.NONE
		sim.sphere_hp[sun] = data[sun * 3 + 1]
		sim.sphere_t[sun] = data[sun * 3 + 2]
	for i: int in range(count * 3, data.size() - 1, 2):
		var id: int = int(data[i])
		if id >= sim.captains and id < sim.ships.size() and data[i + 1] >= 0.0 and int(data[i + 1]) < count:
			sim.ships[id].goal = int(data[i + 1])
