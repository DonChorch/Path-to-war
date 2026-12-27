class_name Galaxy
extends RefCounted
## Generador determinista: misma semilla, misma galaxia.

const HEADS: PackedStringArray = ["Al", "Bor", "Cai", "Dor", "Eri", "Fen", "Gal", "Hex", "Ila", "Jun", "Kel", "Lum", "Mor", "Nav", "Oph", "Pra", "Qua", "Rho", "Syl", "Tau", "Umb", "Vex", "Wyn", "Xan", "Yor", "Zed"]
const TAILS: PackedStringArray = ["ara", "eth", "ion", "ume", "ox", "essa", "ir", "ova", "und", "aris", "ek", "ilon"]


static func generate(rng: RandomNumberGenerator, captains: int, map_size: int) -> Array[PlanetState]:
	var half: int = map_size / 2
	var cells: int = half * half
	var count: int = cells * 4
	var planets: Array[PlanetState] = []
	var used: Dictionary[int, bool] = {}
	var titles: Dictionary[String, bool] = {}
	for i: int in count:
		var p := PlanetState.new()
		p.id = i
		# Un planeta por sector como máximo: tantos sectores como planetas en cada cuadrante.
		var cell: int = rng.randi_range(0, cells - 1)
		while used.has(i % 4 * cells + cell):
			cell = (cell + 1) % cells
		used[i % 4 * cells + cell] = true
		var corner := Vector2(cell % half + i % 2 * half, cell / half + i % 4 / 2 * half) * Rules.SECTOR
		p.pos = corner + Vector2(rng.randf_range(1000.0, 7000.0), rng.randf_range(1000.0, 7000.0))
		p.radius = rng.randi_range(7, 10)
		p.look_seed = rng.randi_range(0, 9999)
		p.resources = rng.randf_range(0.0, Rules.MAX_RESOURCES)
		p.title = _title(rng, titles)
		planets.append(p)
	# Más de cuatro capitanes comparten cuadrante: su base va lejos de las demás.
	# En mapas reducidos se separan todas: el azar solo las dejaría pegadas.
	for i: int in range(4 if map_size == 8 else 1, captains):
		var far: int = i
		for k: int in range(i, count, 4):
			if _room(planets, k, i) > _room(planets, far, i):
				far = k
		var swapped: Vector2 = planets[i].pos
		planets[i].pos = planets[far].pos
		planets[far].pos = swapped
	for i: int in range(captains, count):
		planets[i].kind = _kind(rng)
	for i: int in range(captains, captains + (count - captains) / Rules.PLANETS_PER_POWER):
		planets[i].empire = rng.randi_range(captains + 1, Rules.EMPIRES)
		planets[i].population = rng.randi_range(1000, 2999)
		for c: int in planets[i].levels.size():
			planets[i].levels[c] = Rules.LEVEL if rng.randi_range(0, 7499) >= 3000 else 0.0
		planets[i].levels[Rules.Cat.FARMING] = mini(Rules.POWER_FARMING, planets[i].top_level(Rules.Cat.FARMING)) * Rules.LEVEL
	return planets


## Campos de rocas lejos de los planetas. Usa su propio azar: no altera la galaxia de una semilla.
static func asteroids(seed_value: int, planets: Array[PlanetState]) -> Array[AsteroidState]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x57A2
	var found: Array[AsteroidState] = []
	for _field: int in planets.size() / Rules.SECTORS_PER_FIELD:
		var center: Vector2
		var clearance: float = -1.0
		for _try: int in 30:
			var spot := Vector2(rng.randf(), rng.randf()) * Rules.world
			var gap: float = INF
			for p: PlanetState in planets:
				gap = minf(gap, Rules.delta(spot, p.pos).length())
			if gap > clearance:
				clearance = gap
				center = spot
			if gap >= Rules.FIELD_CLEARANCE:
				break
		for _rock: int in Rules.FIELD_ROCKS:
			var rock := AsteroidState.new()
			rock.pos = Rules.wrap_pos(center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(200.0, 1400.0))
			rock.size = rng.randf_range(Rules.ASTEROID_MIN, Rules.ASTEROID_MAX)
			rock.ore = rock.size
			found.append(rock)
	return found


## Distancia del planeta `id` a la base más cercana de las `homes` primeras.
static func _room(planets: Array[PlanetState], id: int, homes: int) -> float:
	var room: float = Rules.world
	for h: int in homes:
		room = minf(room, Rules.delta(planets[id].pos, planets[h].pos).length())
	return room


static func settle_home(p: PlanetState, empire: int, side: int) -> void:
	p.empire = empire
	p.kind = 0
	p.resources = 10000.0
	p.population = 3000.0
	p.standing[side] = Rules.MAX_AFFINITY
	p.levels.fill(Rules.SCALE)


static func _kind(rng: RandomNumberGenerator) -> int:
	var total: int = 0
	for def: WorldDef in Catalog.WORLDS:
		total += def.weight
	var roll: int = rng.randi_range(0, total - 1)
	var kind: int = 0
	while roll >= Catalog.WORLDS[kind].weight:
		roll -= Catalog.WORLDS[kind].weight
		kind += 1
	return kind


static func _title(rng: RandomNumberGenerator, titles: Dictionary[String, bool]) -> String:
	var title: String = ""
	while title.is_empty() or titles.has(title):
		title = HEADS[rng.randi_range(0, HEADS.size() - 1)] + TAILS[rng.randi_range(0, TAILS.size() - 1)]
	titles[title] = true
	return title
