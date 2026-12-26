class_name Galaxy
extends RefCounted
## Generador determinista: misma semilla, misma galaxia.

const HEADS: PackedStringArray = ["Al", "Bor", "Cai", "Dor", "Eri", "Fen", "Gal", "Hex", "Ila", "Jun", "Kel", "Lum", "Mor", "Nav", "Oph", "Pra", "Qua", "Rho", "Syl", "Tau", "Umb", "Vex", "Wyn", "Xan", "Yor", "Zed"]
const TAILS: PackedStringArray = ["ara", "eth", "ion", "ume", "ox", "essa", "ir", "ova", "und", "aris", "ek", "ilon"]


static func generate(rng: RandomNumberGenerator, captains: int) -> Array[PlanetState]:
	var planets: Array[PlanetState] = []
	var used: Dictionary[int, bool] = {}
	var titles: Dictionary[String, bool] = {}
	for i: int in Rules.PLANETS:
		var p := PlanetState.new()
		p.id = i
		# Un planeta por sector como máximo: 16 sectores y 16 planetas por cuadrante.
		var cell: int = rng.randi_range(0, 15)
		while used.has(i % 4 * 16 + cell):
			cell = (cell + 1) % 16
		used[i % 4 * 16 + cell] = true
		var corner := Vector2(cell % 4 + i % 2 * 4, cell / 4 + i % 4 / 2 * 4) * Rules.SECTOR
		p.pos = corner + Vector2(rng.randf_range(1000.0, 7000.0), rng.randf_range(1000.0, 7000.0))
		p.radius = rng.randi_range(7, 10)
		p.look_seed = rng.randi_range(0, 9999)
		p.resources = rng.randf_range(0.0, Rules.MAX_RESOURCES)
		p.title = _title(rng, titles)
		planets.append(p)
	# Más de cuatro capitanes comparten cuadrante: su base va lejos de las demás.
	for i: int in range(4, captains):
		var far: int = i
		for k: int in range(i, Rules.PLANETS, 4):
			if _room(planets, k, i) > _room(planets, far, i):
				far = k
		var swapped: Vector2 = planets[i].pos
		planets[i].pos = planets[far].pos
		planets[far].pos = swapped
	for i: int in range(captains, Rules.PLANETS):
		planets[i].kind = _kind(rng)
	for i: int in range(captains, 32):
		planets[i].empire = rng.randi_range(captains + 1, Rules.EMPIRES)
		planets[i].population = rng.randi_range(1000, 2999)
		for c: int in planets[i].levels.size():
			planets[i].levels[c] = minf(rng.randi_range(0, 7499), planets[i].world().cap(c))
	return planets


## Distancia del planeta `id` a la base más cercana de las `homes` primeras.
static func _room(planets: Array[PlanetState], id: int, homes: int) -> float:
	var room: float = Rules.WORLD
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
