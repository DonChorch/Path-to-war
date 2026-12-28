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


func test_boost_empties_its_own_tank_and_refills() -> void:
	var ship: ShipState = _ship()
	ship.thrust = Vector2.RIGHT
	ship.boost = true
	_burn(ship, 1.0)
	near(ship.vel.length(), 3584.0, "la nave inicial llega a 14 puntos", 1.0)
	near(ship.boost_t, 3.0, "gasta su tanque", 0.05)
	near(ship.charge, ship.max_charge(), "y nada de la carga de las armas")
	var lit: int = 0
	var changes: int = 0
	for i: int in 60 * 5:
		var before: bool = ship.burning
		_burn(ship, 1.0 / 60.0)
		changes += int(before != ship.burning)
		lit += int(ship.burning)
	near(lit / 60.0, 3.0, "un tanque dura 4 s", 0.1)
	eq(changes, 1, "se apaga una vez, sin parpadear")
	near(ship.vel.length(), 768.0, "vuelve a crucero", 1.0)
	ok(ship.boost_t < Rules.BOOST_MIN, "todavía sin tanque para volver a encender")
	ship.boost = false
	_burn(ship, 10.0)
	near(ship.boost_t, 4.0, "se llena en 10 s y no pasa del tope")
	ship.inv[Rules.Item.BOOST_TANK] = 3
	near(ship.max_boost(), 5.5, "medio segundo más por mejora")


func test_boost_needs_thrust_and_open_space() -> void:
	var ship: ShipState = _ship()
	ship.boost = true
	_burn(ship, 0.5)
	eq(ship.boost_t, 4.0, "quieto no gasta")
	ship.thrust = Vector2.RIGHT
	ship.orbit = 3
	ship.regenerate(0.1)
	ok(not ship.burning, "en órbita no se enciende")
	ship.orbit = Rules.NONE
	ship.boost_t = 0.5
	ship.regenerate(0.01)
	ok(not ship.burning, "con poco tanque no se enciende")


func test_boosted_autopilot_does_not_overshoot() -> void:
	var ship: ShipState = _ship()
	ship.boost = true
	var goal: Vector2 = ship.pos + Vector2(12000.0, 0.0)
	var past: float = 0.0
	for i: int in 60 * 12:
		ship.steer_to(goal, 0.0)
		_burn(ship, 1.0 / 60.0)
		past = maxf(past, -Rules.delta(ship.pos, goal).x)
	ok(past < 300.0, "se pasa %d" % past)
	ok(Rules.delta(ship.pos, goal).length() < 100.0, "y llega")


func _burn(ship: ShipState, seconds: float) -> void:
	for i: int in int(roundf(seconds * 60.0)):
		ship.regenerate(1.0 / 60.0)
		ship.fly(1.0 / 60.0)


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
	ok(ship.charge <= ship.max_charge(), "la carga nunca supera el máximo")
