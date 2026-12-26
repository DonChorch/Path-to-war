extends TestCase
## Vuelo, límites y energía.


func _ship() -> ShipState:
	var ship := ShipState.new()
	ship.shields_up = false
	return ship


func _run(ship: ShipState, seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		ship.fly(1.0 / 60.0)


func test_cruise_speed_matches_original() -> void:
	var ship: ShipState = _ship()
	ship.thrust = Vector2.RIGHT * 5.0
	_run(ship, 2.0)
	near(ship.vel.length(), 768.0, "crucero sin módulos = 3 puntos de 256", 1.0)
	near(ship.energy, 999.0, "crucero no gasta")
	ship.inv[Rules.Item.ENERGY_POD] = 5
	_run(ship, 2.0)
	near(ship.vel.length(), 2048.0, "crucero con 5 módulos = 8 puntos", 1.0)
	ship.shields_up = true
	_run(ship, 2.0)
	near(ship.vel.length(), 1280.0, "con escudos, tope 5 puntos", 1.0)


func test_boost_costs_energy_and_stops() -> void:
	var ship: ShipState = _ship()
	ship.inv[Rules.Item.ENERGY_POD] = 1
	ship.energy = 1999.0
	ship.thrust = Vector2.RIGHT
	ship.boost = true
	_run(ship, 2.0)
	near(ship.vel.length(), 2560.0, "impulso = 10 puntos", 1.0)
	var before: float = ship.energy
	_run(ship, 1.0)
	near(before - ship.energy, 78.0, "6 puntos de exceso x 13 por segundo", 1.0)
	_run(ship, 30.0)
	ok(ship.energy > 900.0 and ship.energy < 1000.0, "el impulso se corta por debajo de 1000")
	near(ship.vel.length(), 1024.0, "vuelve a crucero", 1.0)


func test_drag_stops_ship() -> void:
	var ship: ShipState = _ship()
	ship.thrust = Vector2.DOWN
	_run(ship, 1.0)
	ship.thrust = Vector2.ZERO
	_run(ship, 5.0)
	eq(ship.vel, Vector2.ZERO, "sin empuje se detiene del todo")


func test_world_is_toroidal() -> void:
	eq(Rules.wrap_pos(Vector2(-10.0, 65546.0)), Vector2(65526.0, 10.0), "envoltura")
	eq(Rules.delta(Vector2(65530.0, 5.0), Vector2(10.0, 65530.0)), Vector2(16.0, -11.0), "camino corto")
	var ship: ShipState = _ship()
	ship.pos = Vector2(65500.0, 100.0)
	ship.thrust = Vector2.RIGHT
	_run(ship, 1.0)
	ok(ship.pos.x < 1000.0, "cruza el borde")
	eq(Rules.quadrant(Vector2(40000.0, 100.0)), 1, "cuadrante")
	eq(Rules.sector(Vector2(65535.0, 65535.0)), 63, "último sector")


func test_regeneration_and_devices() -> void:
	var ship: ShipState = _ship()
	ship.energy = 100.0
	ship.charge = 0.0
	ship.regenerate(1.0)
	near(ship.energy, 105.0, "energía +5/s detenido")
	near(ship.charge, 41.0, "carga +41/s")
	ship.vel = Vector2.RIGHT
	ship.regenerate(1.0)
	near(ship.energy, 105.0, "en marcha no recarga energía")
	ship.charge = 999.0
	ship.set_stealth(true)
	ok(not ship.hidden(), "transición visible")
	ship.regenerate(2.0)
	ok(ship.hidden(), "oculto a los 2 s")
	near(ship.charge, 867.0, "sigilo -66/s")
	ship.scream = true
	ship.regenerate(1.0)
	ok(not ship.stealth and not ship.scream, "por debajo de 660 se apagan")
	ship.charge = 5000.0
	ship.regenerate(0.1)
	ok(ship.charge <= 999.0, "la carga nunca supera el máximo")
