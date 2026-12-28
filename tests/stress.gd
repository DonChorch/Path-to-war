extends SceneTree
## Partidas completas entre bots, sin pantalla. Argumento tras `--`: número de partidas.

const STEP: float = 1.0 / 20.0


func _initialize() -> void:
	var games: int = maxi(1, OS.get_cmdline_user_args()[0].to_int()) if OS.get_cmdline_user_args().size() > 0 else 6
	var bad: int = 0
	for i: int in games:
		var stats: Dictionary = play(100 + i, 1 + i % 5, i % 3, 20, Rules.MAP_SIZES[2 - i % 3])
		print("ESTRES semilla %d: %s" % [100 + i, stats])
		bad += int(not stats["ended"] or stats["broken"] != "")
	if bad > 0:
		print("FALLO estres: %d partidas" % bad)
	quit(1 if bad > 0 else 0)


static func play(seed_value: int, rivals: int, difficulty: int, minutes: int, map_size: int = 8) -> Dictionary:
	var config := MatchConfig.new()
	config.seed_value = seed_value
	config.rivals = rivals
	config.difficulty = difficulty
	config.minutes = minutes
	config.map_size = map_size
	config.player_is_bot = true
	config.alliance = seed_value % 4 == 0
	for i: int in config.races.size():
		config.races[i] = (seed_value + i) % Catalog.RACES.size()
	var sim := GameSim.new(config)
	var stats: Dictionary = {"map": map_size, "ended": false, "winner": -1, "reason": "", "captures": 0, "invested": 0, "kills": 0, "shots": 0, "trades": 0, "broken": ""}
	var owned: Dictionary[int, int] = {}
	for p: PlanetState in sim.planets:
		owned[p.id] = sim.owner_of(p)
	sim.fired.connect(func(_id: int, _w: int) -> void: stats["shots"] += 1)
	sim.ship_destroyed.connect(func(_id: int, _k: int) -> void: stats["kills"] += 1)
	sim.trade_done.connect(func(_id: int, _p: int, _income: int) -> void: stats["trades"] += 1)
	var on_change: Callable = func(id: int) -> void:
		var who: int = sim.owner_of(sim.planets[id])
		stats["captures"] += int(who >= 0 and who != owned[id])
		owned[id] = who
	sim.planet_changed.connect(on_change)
	sim.game_over.connect(func(winner: int, reason: StringName, _args: Dictionary) -> void:
		stats["ended"] = true
		stats["winner"] = winner
		stats["reason"] = String(reason))
	var ticks: int = 0
	while not sim.over and ticks < (minutes + 1) * 60 * 20:
		sim.tick(STEP)
		ticks += 1
		if ticks % 200 == 0 and stats["broken"] == "":
			stats["broken"] = broken_rule(sim)
	# La función captura `sim`: sin esto queda un ciclo y la partida no se libera.
	sim.planet_changed.disconnect(on_change)
	for i: int in sim.captains:
		stats["invested"] += sim.ships[i].invested
	stats["minutes"] = snappedf(sim.time / 60.0, 0.1)
	return stats


## Primer invariante roto del reglamento, o cadena vacía.
static func broken_rule(sim: GameSim) -> String:
	for ship: ShipState in sim.ships:
		if not ship.pos.is_finite() or ship.pos.x < 0.0 or ship.pos.x > Rules.world or ship.pos.y < 0.0 or ship.pos.y > Rules.world:
			return "posición de nave %d" % ship.id
		if ship.energy < 0.0 or ship.charge < 0.0 or ship.cargo < 0.0 or ship.credits < 0 or ship.colonists < 0 or ship.hulls < 0:
			return "valor negativo en nave %d" % ship.id
		if not ship.is_drone and (ship.energy > ship.max_energy() + 0.5 or ship.charge > ship.max_charge() + 0.5 or ship.cargo > ship.max_cargo() + 0.5):
			return "exceso en nave %d" % ship.id
		for i: int in ship.inv.size():
			if ship.inv[i] < 0 or ship.inv[i] > Catalog.ITEMS[i].max_carry:
				return "inventario %d de nave %d" % [i, ship.id]
	for p: PlanetState in sim.planets:
		if p.population < 0.0 or p.population > Rules.MAX_POPULATION or p.resources < 0.0 or p.resources > Rules.MAX_RESOURCES:
			return "población o recursos de %s" % p.title
		for value: float in p.standing:
			if absf(value) > Rules.MAX_AFFINITY:
				return "afinidad de %s" % p.title
		if p.plague > Rules.SCALE or (p.empire == 0) != (p.population == 0.0):
			return "sociedad de %s" % p.title
		for c: int in p.levels.size():
			if p.levels[c] < 0.0 or p.levels[c] > p.world().cap(c):
				return "inversión de %s" % p.title
	for rock: AsteroidState in sim.asteroids:
		if rock.ore < 0.0 or rock.ore > rock.size:
			return "mineral de asteroide"
	for value: float in sim.treasury:
		if value < 0.0:
			return "tesoro negativo"
	return "demasiadas naves" if sim.ships.size() > Rules.MAX_SHIPS else ""
