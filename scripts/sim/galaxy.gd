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
	for i: int in range(Rules.CAPTAINS, 32):
		planets[i].empire = rng.randi_range(captains + 1, Rules.EMPIRES)
		planets[i].population = rng.randi_range(1000, 2999)
		for c: int in planets[i].levels.size():
			planets[i].levels[c] = rng.randi_range(0, 7499)
	return planets


static func settle_home(p: PlanetState, empire: int, side: int) -> void:
	p.empire = empire
	p.resources = 10000.0
	p.population = 3000.0
	p.affinity = Rules.MAX_AFFINITY * Rules.side_sign(side)
	p.levels.fill(Rules.SCALE)


static func _title(rng: RandomNumberGenerator, titles: Dictionary[String, bool]) -> String:
	var title: String = ""
	while title.is_empty() or titles.has(title):
		title = HEADS[rng.randi_range(0, HEADS.size() - 1)] + TAILS[rng.randi_range(0, TAILS.size() - 1)]
	titles[title] = true
	return title
