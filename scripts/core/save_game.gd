class_name SaveGame
extends RefCounted
## Partidas de un jugador en disco. Guarda la simulación entera: al cargar sigue exactamente igual.
## Archivo: SHA-256 del contenido (32 bytes) y el contenido, sin objetos.

const SLOTS: int = 3
## Subirla si cambia el significado de algún dato. Si cambian los campos, se nota solo.
const VERSION: int = 1
const MAX_BYTES: int = 4000000


static func path_of(slot: int) -> String:
	return "user://partida_%d.save" % (slot + 1)


## Escribe aparte y luego reemplaza: un corte a mitad no arruina la partida anterior.
static func save(sim: GameSim, path: String) -> Error:
	var body: PackedByteArray = var_to_bytes(freeze(sim))
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(_digest(body))
	file.store_buffer(body)
	var error: Error = file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(path + ".tmp", path)


## `null` si no existe, está dañada o es de otra versión.
static func read(path: String) -> GameSim:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() <= 32 or file.get_length() > MAX_BYTES:
		return null
	var digest: PackedByteArray = file.get_buffer(32)
	var body: PackedByteArray = file.get_buffer(file.get_length() - 32)
	if _digest(body) != digest:
		return null
	var data: Variant = bytes_to_var(body)
	return thaw(data) if data is Dictionary else null


static func freeze(sim: GameSim) -> Dictionary:
	var ships: Array = []
	for ship: ShipState in sim.ships:
		ships.append([Catalog.RACES.find(ship.race), _fields(ship)])
	var brains: Array = []
	for brain: CaptainAI in sim.brains:
		brains.append([brain.ship.id, _fields(brain)])
	return {
		"version": VERSION, "config": sim.config.pack(), "rng": sim.rng.state, "sim": _fields(sim),
		"ships": ships, "brains": brains,
		"planets": sim.planets.map(_fields), "shots": sim.shots.map(_fields), "asteroids": sim.asteroids.map(_fields),
	}


static func thaw(data: Dictionary) -> GameSim:
	if data.get("version") != VERSION:
		return null
	var config: MatchConfig = MatchConfig.unpack(data["config"])
	if config == null:
		return null
	var sim := GameSim.new(config)
	# Las partidas de antes de las misiones no traen ninguna.
	(data["sim"] as Dictionary).get_or_add("mission", Rules.NONE)
	# Ni las de antes de la diplomacia: todos siguen en guerra.
	for name: String in ["pacts", "trust", "offers"]:
		(data["sim"] as Dictionary).get_or_add(name, sim.get(name))
	# Ni las de antes de las misiones secretas, que siguen sin ellas; los soles salen de la semilla.
	if not (data["sim"] as Dictionary).has("quests"):
		Secrets.clear(sim)
	for name: String in ["deals", "quests", "quest_sum", "quest_now", "quest_hold", "quest_warned", "marks", "mark_kills", "suns", "spheres", "sphere_hp", "sphere_t"]:
		(data["sim"] as Dictionary).get_or_add(name, sim.get(name))
	# Ni las de antes de la niebla de batalla.
	(data["sim"] as Dictionary).get_or_add("memory", sim.memory)
	var good: bool = _fill(sim, data["sim"]) and data["planets"].size() == sim.planets.size()
	good = good and sim.memory.size() == (sim.sides * sim.planets.size() if config.fog else 0)
	good = good and sim.pacts.size() == sim.trust.size() and sim.offers.size() == sim.trust.size() and sim.trust.size() == Rules.CAPTAINS * Rules.CAPTAINS
	sim.rng.state = data["rng"]
	sim.ships.clear()
	for pair: Array in data["ships"]:
		var ship := ShipState.new()
		(pair[1] as Dictionary).get_or_add("burning", false)
		(pair[1] as Dictionary).get_or_add("boost_t", Rules.BOOST_TIME)
		(pair[1] as Dictionary).get_or_add("slow_t", 0.0)
		(pair[1] as Dictionary).get_or_add("worth", 0)
		(pair[1] as Dictionary).get_or_add("goal_people", 0.0)
		(pair[1] as Dictionary).get_or_add("dummy", false)
		good = good and _fill(ship, pair[1]) and pair[0] >= 0 and pair[0] < Catalog.RACES.size()
		if not good:
			return null
		ship.race = Catalog.RACES[pair[0]]
		# Las partidas de antes traen menos artículos: los nuevos empiezan en 0.
		ship.inv.resize(Rules.Item.size())
		sim.ships.append(ship)
	for i: int in sim.planets.size():
		good = good and _fill(sim.planets[i], data["planets"][i])
		sim.planets[i].stock.resize(Rules.Item.size())
	# Las partidas de antes no los traen: empiezan llenos.
	var rocks: Array = data.get("asteroids", sim.asteroids.map(_fields))
	good = good and rocks.size() == sim.asteroids.size()
	for i: int in sim.asteroids.size():
		good = good and _fill(sim.asteroids[i], rocks[i])
	for fields: Dictionary in data["shots"]:
		var shot := ShotState.new()
		good = good and _fill(shot, fields)
		sim.shots.append(shot)
	sim.brains.clear()
	for pair: Array in data["brains"]:
		if not good or pair[0] < 0 or pair[0] >= sim.ships.size():
			return null
		var brain := CaptainAI.new(sim.ships[pair[0]])
		# Las partidas de antes de la 1.19.0 traen la personalidad.
		(pair[1] as Dictionary).erase("style")
		good = _fill(brain, pair[1])
		sim.brains.append(brain)
	return sim if good and sim.ships.size() >= sim.captains else null


static func _digest(body: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(body)
	return context.finish()


## Variables propias del objeto. Las que apuntan a otros objetos se guardan aparte.
static func _fields(from: Object) -> Dictionary:
	var out: Dictionary = {}
	for property: Dictionary in from.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["type"] not in [TYPE_OBJECT, TYPE_ARRAY]:
			out[property["name"]] = from.get(property["name"])
	return out


## Falso si faltan o sobran campos, o alguno es de otro tipo.
static func _fill(into: Object, fields: Dictionary) -> bool:
	var expected: Dictionary = _fields(into)
	if not fields.has_all(expected.keys()) or fields.size() != expected.size():
		return false
	for key: String in expected:
		if typeof(fields[key]) != typeof(expected[key]):
			return false
		into.set(key, fields[key])
	return true
