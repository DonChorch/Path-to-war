extends TestCase
## Red sin conexión: empaquetado, copia remota y datos hostiles.


func _config(humans: int = 2, rivals: int = 3) -> MatchConfig:
	var config := MatchConfig.new()
	config.seed_value = 7
	config.humans = humans
	config.rivals = rivals
	config.alliance = false
	config.names = PackedStringArray(["Ana", "Beto"]).slice(0, humans)
	return config


## Anfitrión y copia del capitán 1.
func _pair() -> Array[GameSim]:
	var copy := GameSim.new(MatchConfig.unpack(_config().pack()))
	copy.me = 1
	return [GameSim.new(_config()), copy]


func test_config_travels_and_rejects_junk() -> void:
	var back: MatchConfig = MatchConfig.unpack(bytes_to_var(var_to_bytes(_config().pack())))
	eq(back.pack(), _config().pack(), "la configuración llega igual")
	ok(MatchConfig.unpack([]) == null, "vacía")
	var bad: Array = _config().pack()
	bad[5] = PackedInt32Array([1])
	ok(MatchConfig.unpack(bad) == null, "razas incompletas")
	bad = _config().pack()
	bad[0] = "x"
	ok(MatchConfig.unpack(bad) == null, "tipo equivocado")


func test_humans_have_no_brain_and_teams_split() -> void:
	var sim := GameSim.new(_config(2, 3))
	eq(sim.brains.size(), 2, "la IA solo lleva a los que no son personas")
	eq(sim.sides, 4, "todos contra todos")
	var coop: MatchConfig = _config(2, 3)
	coop.alliance = true
	sim = GameSim.new(coop)
	eq(sim.sides, 2, "cooperativo: dos bandos")
	eq([sim.ships[1].side, sim.ships[2].side, sim.head_of(1)], [0, 1, 2], "personas contra IA")


func test_match_goes_on_while_a_human_stands() -> void:
	var sim := GameSim.new(_config(2, 3))
	sim.ships[0].hulls = 1
	sim.ships[0].eliminated = true
	sim.ships[0].alive = false
	for _i: int in (Rules.PLANET_TURN + 1) * 10:
		sim.tick(0.1)
	ok(sim.fallen[0] == 1, "el primero cayó")
	ok(not sim.over, "la partida sigue para el otro")


func test_orders_reject_junk() -> void:
	var sim := GameSim.new(_config())
	var before: int = sim.ships[1].credits
	for bad: Array in [[&"buy", []], [&"buy", ["1", 2]], [&"buy", [1, 1.5]], [&"warp", [Vector2(NAN, INF)]], [&"tick", [1.0]], [&"free", []],
			[&"open_route", [9999]], [&"close_route", [-5]], [&"invest", [99]], [&"invest", [0, 1000]], [&"colonize", [-10]], [&"buy", [999, 1]], [&"buy", [0, -99999]]]:
		ok(not sim.order(1, bad[0], bad[1]), "rechaza %s %s" % bad)
	ok(not sim.order(-1, &"shields"), "capitán negativo")
	ok(not sim.order(99, &"shields"), "capitán inexistente")
	eq(sim.ships[1].credits, before, "sin efectos")
	var shields: bool = sim.ships[1].shields_up
	ok(sim.order(1, &"shields"), "orden válida")
	eq(sim.ships[1].shields_up, not shields, "y se cumple")


func test_fleet_and_planets_travel() -> void:
	var pair: Array[GameSim] = _pair()
	var host: GameSim = pair[0]
	var copy: GameSim = pair[1]
	for _i: int in 100:
		host.tick(0.1)
	host.ships[1].credits = 4321
	host.ships[1].slow_t = 3.0
	host.ships[1].boost_t = 1.5
	host.ships[0].plague = 12000.0
	host.ships[1].plague = 777.0
	NetSync.apply_fleet(copy, NetSync.pack_fleet(host))
	NetSync.apply_books(copy, bytes_to_var(var_to_bytes(NetSync.pack_books(host, 1))))
	for p: PlanetState in host.planets:
		NetSync.apply_planet(copy, NetSync.pack_planet(p))
	NetSync.apply_fleet(copy, NetSync.pack_fleet(host))
	for i: int in host.captains:
		eq(copy.ships[i].orbit, host.ships[i].orbit, "órbita %d" % i)
		eq(copy.ships[i].alive, host.ships[i].alive, "vida %d" % i)
	eq(copy.ships[1].credits, 4321, "créditos propios")
	near(copy.ships[1].boost_t, 1.5, "el tanque de impulso viaja", 0.05)
	near(copy.ships[0].plague, 12000.0, "la infección ajena viaja", Rules.SCALE / 255.0)
	eq(copy.ships[1].plague, 777.0, "la propia, exacta")
	eq(copy.ships[1].pace(), Rules.MINE_PACE, "el freno viaja")
	eq(copy.ships[0].pace(), 1.0, "y solo a quien lo tiene")
	eq(copy.ships[1].inv, host.ships[1].inv, "inventario propio")
	near(copy.time, host.time, "reloj")
	for p: PlanetState in host.planets:
		eq(copy.side_of(copy.planets[p.id]), host.side_of(p), "bando del planeta %d" % p.id)
		eq(copy.planets[p.id].levels, p.levels, "mejoras del planeta %d" % p.id)


func test_books_hide_other_captains() -> void:
	var host := GameSim.new(_config())
	host.ships[0].credits = 987654
	ok(not str(NetSync.pack_books(host, 1)).contains("987654"), "los créditos ajenos no viajan")


func test_copy_moves_like_host() -> void:
	var pair: Array[GameSim] = _pair()
	NetSync.apply_fleet(pair[1], NetSync.pack_fleet(pair[0]))
	for sim: GameSim in pair:
		sim.ships[1].thrust = Vector2.RIGHT
	for _i: int in 60:
		pair[0].tick(1.0 / 60.0)
		pair[1].coast(1.0 / 60.0)
	ok(Rules.delta(pair[0].ships[1].pos, pair[1].ships[1].pos).length() < 60.0, "misma física: %s y %s" % [pair[0].ships[1].pos, pair[1].ships[1].pos])


func test_shots_and_helpers_follow_events() -> void:
	var pair: Array[GameSim] = _pair()
	var copy: GameSim = pair[1]
	NetSync.apply_event(copy, [&"launched", 5, Rules.Weapon.TORPEDO, 0, 0, Vector2(100, 100), Vector2(500, 0), 2.0, false])
	eq(copy.shots.size(), 1, "aparece")
	copy.coast(1.0)
	near(copy.shots[0].pos.x, 600.0, "avanza", 1.0)
	NetSync.apply_event(copy, [&"shot_ended", 5])
	eq(copy.shots.size(), 0, "desaparece")
	NetSync.apply_event(copy, [&"helper", 9, 1, 1, 1, 1, 2, Vector2(50, 50), 0, -1, -1])
	eq(copy.ships.size(), 10, "completa los huecos")
	eq(copy.ships[9].route_to, 2, "carguero con ruta")
	ok(copy.ships[9].race != null, "y con raza")


func test_copy_survives_hostile_data() -> void:
	var copy: GameSim = _pair()[1]
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for size: int in 200:
		var noise: PackedByteArray = []
		for _i: int in size:
			noise.append(random.randi() % 256)
		NetSync.apply_fleet(copy, noise)
	for bad: Array in [[], [5], [&"queue_free"], [&"ship_hit", 999, 1, true], [&"exploded", Vector2.ZERO, 77, 1], [&"planet_changed", -4], [&"planet", PackedFloat32Array([1.0])],
			[&"helper", 0, 0, 0, 0, 0, 0, Vector2.ZERO, 0, -1, -1], [&"helper", 9, 0, 0, -1, 0, 0, Vector2.ZERO, 99, -1, -1], [&"helper", 9, 0, 0, -1, 0, 0, Vector2.ZERO, 1, -1, 999], [&"helper", 5000, 0, 0, 0, 0, 0, Vector2.ZERO, 0, -1, -1], [&"launched", 1, 99, 0, 0, Vector2.ZERO, Vector2.ZERO, 1.0, false], [&"trade_done", 1, 900, 5]]:
		NetSync.apply_event(copy, bad)
	NetSync.apply_books(copy, [1, 2, 3])
	NetSync.apply_books(copy, [])
	eq(copy.ships.size(), copy.captains, "no crea naves")
	eq(copy.shots.size(), 0, "ni disparos")
	copy.coast(0.1)


func test_names_and_addresses() -> void:
	eq(Net.clean_name("  Ana\n "), "Ana", "limpia")
	eq(Net.clean_name("\t"), "Piloto", "vacío")
	eq(Net.clean_name("x".repeat(50)).length(), 16, "recorta")
	for address: String in ["192.168.1.5", "10.0.0.1", "172.20.1.1", "100.80.1.1", "127.0.0.1", "", "::1"]:
		ok(Net.is_private(address), address + " es privada")
	for address: String in ["8.8.8.8", "172.40.1.1", "100.200.1.1"]:
		ok(not Net.is_private(address), address + " es pública")


func test_address_with_port() -> void:
	eq(Net.split_address(" 26.1.2.3 "), ["26.1.2.3", Net.PORT], "sin puerto")
	eq(Net.split_address("juego.ejemplo:5000"), ["juego.ejemplo", 5000], "con puerto")
	eq(Net.split_address("::1"), ["::1", Net.PORT], "IPv6")
	for bad: String in ["a:0", "a:x", "a:70000", "a:", ":5000", "a:-4"]:
		eq(Net.split_address(bad)[1], 0, "rechaza " + bad)


func test_invites_reject_junk() -> void:
	var good: String = Net.INVITE + Marshalls.utf8_to_base64(JSON.stringify(["1.2.3.4:5", "secreto", "certificado"]))
	eq(Net.read_invite(good), ["1.2.3.4:5", "secreto", "certificado"], "llega igual")
	eq(Net.read_invite("  " + good.insert(20, "\n").insert(30, " ") + " \n"), ["1.2.3.4:5", "secreto", "certificado"], "aunque el chat la parta")
	for bad: Variant in [[], ["a", "b"], ["a", 1, "c"], ["a:0", "b", "c"], ["", "b", "c"], "texto", 7]:
		eq(Net.read_invite(Net.INVITE + Marshalls.utf8_to_base64(JSON.stringify(bad))), [], "rechaza %s" % [bad])
	for bad: String in ["", "hola", "192.168.1.5", Net.INVITE, Net.INVITE + "%%%%", good.left(40), good.left(41), Net.INVITE + "A".repeat(9000)]:
		eq(Net.read_invite(bad), [], "rechaza texto " + bad.left(20))


func test_public_address_answer() -> void:
	eq(Net.read_public("8.8.4.4\n"), "8.8.4.4", "pública")
	for bad: String in ["", "<html>", "192.168.1.1", "100.64.0.1", "999.1.1.1", "8.8.4.4 x", "2001:db8::1"]:
		eq(Net.read_public(bad), "", "rechaza " + bad)


func test_ruin_travels() -> void:
	var pair: Array[GameSim] = _pair()
	pair[0].planets[40].ruin_t = 77.0
	NetSync.apply_planet(pair[1], NetSync.pack_planet(pair[0].planets[40]))
	eq(pair[1].planets[40].ruin_t, 77.0, "la ruina llega a la copia")


func test_epic_invites() -> void:
	var good: Array = ["eos:" + "0a".repeat(16), "b".repeat(32), "c1".repeat(16)]
	var text: String = Net.INVITE + Marshalls.utf8_to_base64(JSON.stringify(good))
	eq(Net.read_invite(text), good, "se lee entera")
	ok(Net.is_epic(Net.read_invite(text)), "es por internet")
	for bad: Array in [["eos:", good[1], good[2]], ["eos:../x", good[1], good[2]], [good[0], good[1], "corto"], [good[0], good[1]], [good[0] + "0", good[1], good[2]]]:
		eq(Net.read_invite(Net.INVITE + Marshalls.utf8_to_base64(JSON.stringify(bad))), [], "rechaza %s" % [bad])
	ok(not Net.is_epic([]) and not Net.is_epic(["10.0.0.1:24680", "", ""]), "las de red local no lo son")


func test_room_codes() -> void:
	for _i: int in 50:
		var code: String = Net.new_code()
		eq(Net.read_code(code), code, "bien formado")
		eq(Net.read_code(" " + Net.show_code(code).to_lower() + "\n"), code, "con guion, espacios y minúsculas")
	ok(Net.new_code() != Net.new_code(), "no se repite")
	for bad: String in ["", "K7QM", "K7QM-4XW", "K7QM-4XWPP", "K7QM-4XW0", "K7QM-4XWO", "K7QM_4XWP", "K7QM-4XÑP", Net.INVITE + "AAAA"]:
		eq(Net.read_code(bad), "", "rechaza " + bad)


func test_invite_must_be_of_the_room_owner() -> void:
	var owner_: String = "0a".repeat(16)
	var text: String = Net.INVITE + Marshalls.utf8_to_base64(JSON.stringify([Net.EPIC + owner_, "b".repeat(32), "c1".repeat(16)]))
	ok(Net.is_invite_of(text, owner_), "la del dueño")
	ok(not Net.is_invite_of(text, "0b".repeat(16)), "la de otro")
	ok(not Net.is_invite_of(text, ""), "sin dueño")
	ok(not Net.is_invite_of("", owner_), "vacía")
	ok(not Net.is_invite_of(Net.INVITE + Marshalls.utf8_to_base64(JSON.stringify(["1.2.3.4:5", "b", "c"])), owner_), "la de red local")


func test_public_card_rejects_junk() -> void:
	var good: Dictionary = {"code": "K7QM4XWP", "NAME": 74, "RACE": 0, "MAP": 8, "MINUTES": 40, "MODE": 0, "HUMANS": 2, "PLATFORM": 1, "CROSS": 0}
	eq(Net.read_card(good), good, "bien formada")
	for bad: Array in [["code", "k7qm-4xwp"], ["code", 5], ["NAME", 256], ["NAME", -1], ["NAME", "texto"], ["RACE", 99], ["MAP", 5], ["MAP", 8.0], ["MINUTES", 7], ["MODE", 2], ["HUMANS", 0], ["HUMANS", 7], ["HUMANS", null], ["PLATFORM", 2], ["PLATFORM", "movil"], ["CROSS", null]]:
		var card: Dictionary = good.duplicate()
		card[bad[0]] = bad[1]
		ok(Net.read_card(card).is_empty(), "rechaza %s = %s" % bad)
	ok(Net.read_card({}).is_empty(), "vacía")
	eq(Net.room_name(74), "Pulsar Lejano", "nombre")
	ok(Net.room_name(9999) != "" and Net.room_name(-3) != "", "número fuera de rango")


func test_rooms_are_filtered_by_name_and_device() -> void:
	var card: Dictionary = {"NAME": 16, "PLATFORM": 1, "CROSS": 0}
	eq(Net.room_name(16), "Cúmulo Rojo", "nombre")
	for text: String in ["", "cumulo", " CÚMULO ", "rojo", "lo ro"]:
		ok(Net.matches(card, text, -1), "encuentra «%s»" % text)
	ok(not Net.matches(card, "azul", -1), "otro nombre no")
	ok(Net.matches(card, "", 1) and not Net.matches(card, "", 0), "tipo de equipo")
	var before: bool = Net.mobile
	Net.mobile = false
	ok(not Net.fits(card), "cerrada a PC")
	Net.mobile = true
	ok(Net.fits(card), "del mismo tipo entra")
	Net.mobile = false
	card["CROSS"] = 1
	ok(Net.fits(card), "con juego cruzado entra cualquiera")
	Net.mobile = before


func test_only_open_public_rooms_are_listed() -> void:
	var net := Net.new()
	net.players.append(net._person(1, "Ana", 2, "ficha-secreta"))
	ok(net.card().is_empty(), "privada")
	net.is_public = true
	var card: Dictionary = net.card()
	ok(not str(card).contains("Ana") and not str(card).contains("ficha"), "sin datos de la persona")
	card["code"] = "K7QM4XWP"
	ok(not Net.read_card(card).is_empty(), "lo que publica se puede leer")
	net.in_match = true
	ok(net.card().is_empty(), "con la partida empezada desaparece")
	net.free()


func test_everyone_must_be_ready() -> void:
	var net := Net.new()
	net.hosting = true
	for title: String in ["Ana", "Beto"]:
		net.players.append(net._person(1, title, 0, ""))
	ok(not net.can_start(), "nadie listo")
	net.players[0]["ready"] = true
	ok(not net.can_start(), "falta uno")
	net.players[1]["ready"] = true
	ok(net.can_start(), "todos listos")
	net._unready()
	ok(not net.can_start(), "al desmarcar no arranca")
	net.free()
