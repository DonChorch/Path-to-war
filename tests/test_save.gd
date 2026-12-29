extends TestCase
## Guardar y cargar partidas.

const PATH: String = "user://prueba.save"


func _bots(minutes: int) -> GameSim:
	var config := MatchConfig.new()
	config.seed_value = 31
	config.rivals = 3
	config.races = PackedInt32Array([1, 2, 3, 4, 5, 0])
	config.player_is_bot = true
	var sim := GameSim.new(config)
	_run(sim, minutes * 60)
	return sim


func _run(sim: GameSim, seconds: int) -> void:
	for _i: int in seconds * 20:
		sim.tick(0.05)


func test_loaded_match_continues_identically() -> void:
	var sim: GameSim = _bots(6)
	sim.planets[40].ruin_t = 500.0
	sim.leave_orbit(sim.ships[0])
	sim.ships[0].inv[Rules.Item.MINE] = 5
	sim.ships[0].mining = false
	sim.fire(sim.ships[0], Rules.Weapon.LASER, sim.ships[0].pos + Vector2(3000.0, 0.0))
	ok(sim.ships.size() > sim.captains, "hay cargueros o drones")
	eq(SaveGame.save(sim, PATH), OK, "guarda")
	var copy: GameSim = SaveGame.read(PATH)
	ok(copy != null, "carga")
	if copy == null:
		return
	ok(SaveGame.freeze(copy) == SaveGame.freeze(sim), "idéntica al cargar")
	_run(sim, 120)
	_run(copy, 120)
	ok(SaveGame.freeze(copy) == SaveGame.freeze(sim), "idéntica dos minutos después")
	DirAccess.remove_absolute(PATH)


func test_broken_files_are_rejected() -> void:
	ok(SaveGame.read("user://no_existe.save") == null, "no existe")
	SaveGame.save(_bots(0), PATH)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(PATH)
	bytes[bytes.size() / 2] ^= 255
	for broken: PackedByteArray in [bytes, bytes.slice(0, 500), PackedByteArray([1, 2, 3])]:
		var file := FileAccess.open(PATH, FileAccess.WRITE)
		file.store_buffer(broken)
		file.close()
		ok(SaveGame.read(PATH) == null, "archivo dañado")
	DirAccess.remove_absolute(PATH)


func test_other_versions_are_rejected() -> void:
	var data: Dictionary = SaveGame.freeze(_bots(0))
	data["version"] = SaveGame.VERSION + 1
	ok(SaveGame.thaw(data) == null, "otra versión")
	data["version"] = SaveGame.VERSION
	ok(SaveGame.thaw(data) != null, "esta versión")
	# De antes del detector: un artículo menos.
	for entry: Dictionary in data["planets"]:
		entry["stock"] = (entry["stock"] as PackedFloat32Array).slice(0, 15)
	for pair: Array in data["ships"]:
		(pair[1] as Dictionary).erase("boost_t")
		pair[1]["inv"] = (pair[1]["inv"] as PackedInt32Array).slice(0, 15)
	var old: GameSim = SaveGame.thaw(data)
	ok(old != null and old.ships[0].inv.size() == Rules.Item.size() and old.planets[0].stock.size() == Rules.Item.size(), "carga las de antes")
	(data["planets"][0] as Dictionary).erase("ruin_t")
	ok(SaveGame.thaw(data) == null, "falta un campo")


func test_opens_games_from_before_losing_personalities() -> void:
	var config := MatchConfig.new()
	config.rivals = 2
	var data: Dictionary = SaveGame.freeze(GameSim.new(config))
	data["config"][4] = PackedInt32Array([2, 0, 1, 2, 0, 1])
	for pair: Array in data["brains"]:
		pair[1]["style"] = 1
	var back: GameSim = SaveGame.thaw(data)
	ok(back != null and back.brains.size() == 2, "se abre con sus dos rivales")
