extends SceneTree
## Partida en red de verdad: este proceso es el anfitrión y lanza sus clientes por 127.0.0.1.
## Uno pasa por un relé con retraso y pérdida, otro se corta y vuelve,
## uno es expulsado, uno trae un secreto viejo y otro cree que el anfitrión es quien no es.

const PORT: int = 24791
const RELAY: int = 24792
const DELAY: int = 80
const LOSS: float = 0.03

var _role: String = "host"
var _step: int = 0
var _since: float = 0.0
var _time: float = 0.0
var _pids: Array[int] = []
var _errors: PackedStringArray = []
var _reason: String = ""
var _pos: Vector2
var _from: Vector2
var _jump: float = 0.0
var _shields: bool
var _front := PacketPeerUDP.new()
var _back := PacketPeerUDP.new()
var _mail: Array[Array] = []
var _relayed: int = 0
var _kicked: bool = false


## En `_initialize` la raíz todavía no está en el árbol.
func _begin() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		_role = args[0]
	# Sin tocar los ajustes guardados de quien prueba.
	Settings.token = "ficha-de-prueba-" + _role.left(4)
	Settings.player_name = _role
	# Uno lee en inglés: con el mismo anfitrión, cada persona en su idioma.
	Settings.language = "en" if _role == "lag" else "es"
	Settings.apply()
	Settings.volume = 0.0
	if _role == "fake":
		Net.join_time = 5.0
	Net.mobile = _role == "phone"
	if _role == "host":
		_check(Net.host(self, PORT, "127.0.0.1") == OK, "crear")
		_front.bind(RELAY, "127.0.0.1")
		_back.connect_to_host("127.0.0.1", PORT)
		Net.link.set_cross(false)
		for role: String in ["lag", "back1", "wrong", "fake", "out", "phone"]:
			_launch(role)
	else:
		_check(Net.join(self, OS.get_cmdline_user_args()[1]) == OK, "unirse")
		Net.link.closed.connect(func(reason: String) -> void: _reason = reason)


func _launch(role: String) -> void:
	var log_file: String = ProjectSettings.globalize_path("user://net_%s.log" % role)
	_pids.append(OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", log_file, "-s", "tests/net_play.gd", "--", role, _invite_for(role)]))


func _invite_for(role: String) -> String:
	var parts: Array = Net.read_invite(Net.link.invite("127.0.0.1:%d" % (RELAY if role == "lag" else PORT)))
	if role == "wrong":
		parts[1] = "0".repeat(32)
	elif role == "fake":
		var crypto := Crypto.new()
		parts[2] = crypto.generate_self_signed_certificate(crypto.generate_rsa(2048), "CN=%s,O=Sala,C=AR" % Net.HOST_NAME).save_to_string().get_slice("-----END", 0) + "-----END CERTIFICATE-----\n"
	return Net.INVITE + Marshalls.utf8_to_base64(JSON.stringify(parts))


func _check(good: bool, text: String) -> void:
	if not good:
		_errors.append(text)
		print("FALLO %s: %s" % [_role, text])


func _next() -> void:
	_step += 1
	_since = 0.0


func _process(dt: float) -> bool:
	if _time == 0.0:
		_begin()
	_time += dt
	_since += dt
	if _time > 90.0:
		_check(false, "se agotó el tiempo en el paso %d" % _step)
		return _finish()
	match _role:
		"host":
			_relay()
			return _host()
		"wrong":
			if _reason != "":
				_check(_reason.contains("ya no sirve"), "motivo: " + _reason)
				return _finish()
			return false
		"fake":
			if _reason != "":
				_check(_reason == Net.UNREACHABLE and Net.link == null, "motivo: " + _reason)
				return _finish()
			_check(Net.link.players.is_empty(), "entró con un anfitrión falso")
			return false
		"phone":
			if _reason != "":
				_check(_reason == Net.ONLY_PC, "motivo: " + _reason)
				return _finish()
			_check(Net.link.players.is_empty(), "un móvil entró sin juego cruzado")
			return false
		"out":
			if _reason != "":
				_check(_reason.contains("te sacó"), "motivo: " + _reason)
				return _finish()
			return false
	return _client()


func _finish() -> bool:
	for pid: int in _pids:
		if OS.is_process_running(pid):
			OS.kill(pid)
	if _role == "host" and not _errors.is_empty():
		for role: String in ["lag", "back1", "wrong", "fake", "out", "phone", "back2"].slice(0, _pids.size()):
			print("-- %s: %s" % [role, FileAccess.get_file_as_string("user://net_%s.log" % role).get_slice("godotengine.org", 1).strip_edges()])
	if _role == "host" and _errors.is_empty():
		print("RED bien: 8 procesos, intrusos fuera, corte, regreso y segunda partida en %.0f s" % _time)
	quit(0 if _errors.is_empty() else 1)
	return false


## Relé UDP con retraso fijo y pérdida.
func _relay() -> void:
	while _front.get_available_packet_count() > 0:
		var data: PackedByteArray = _front.get_packet()
		_front.set_dest_address(_front.get_packet_ip(), _front.get_packet_port())
		_mail.append([Time.get_ticks_msec() + DELAY, _back, data])
		_relayed += 1
		if "ficha-de".to_ascii_buffer().hex_encode() in data.hex_encode():
			_check(false, "la ficha viajó sin cifrar")
	while _back.get_available_packet_count() > 0:
		var reply: PackedByteArray = _back.get_packet()
		_mail.append([Time.get_ticks_msec() + DELAY, _front, reply])
	while not _mail.is_empty() and _mail[0][0] <= Time.get_ticks_msec():
		var letter: Array = _mail.pop_front()
		if randf() > LOSS:
			(letter[1] as PacketPeerUDP).put_packet(letter[2])


func _host() -> bool:
	var net: Net = Net.link
	if net == null:
		return _last()
	var game := current_scene as GameScreen
	var lag: int = -1
	var back: int = -1
	for i: int in net.players.size():
		if net.players[i]["name"] == "lag":
			lag = i
		elif net.players[i]["name"].begins_with("back"):
			back = i
	match _step:
		0:
			# Expulsar cambia la invitación: antes, el móvil tiene que haber recibido su rechazo.
			if net.players.size() == 4 and not _kicked and not OS.is_process_running(_pids[5]):
				_kicked = true
				var before: String = net.invite("x")
				for i: int in range(1, 4):
					if net.players[i]["name"] == "out":
						net.kick(i)
						break
				_check(net.invite("x") != before, "expulsar anula la invitación")
			if net.players.size() == 3 and _kicked and range(2, 6).all(func(i: int) -> bool: return not OS.is_process_running(_pids[i])):
				net.set_option("bots", 2)
				net.set_option("map", 4)
				net.set_option("goals", PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 5, 0]))
				net.set_option("fog", true)
				net.set_ready(true)
				net.start()
				_check(not net.in_match, "no arranca si falta alguien")
				_next()
		1:
			if game == null and not net.in_match and net.can_start():
				net.start()
			if game != null and game.sim.time > 0.5 and net._present().size() == 2:
				_check(game.sim.captains == 5 and game.sim.brains.size() == 2, "cinco capitanes, dos de IA")
				_check(game.sim.ships[lag].pilot == "lag", "nombre en la nave")
				_pos = game.sim.ships[lag].pos
				# La tienda empieza vacía; el cliente compra cuando ve llegar esto.
				game.sim.planets[game.sim.ships[lag].orbit].stock[Rules.Item.TORPEDO] = 50.0
				_next()
		2:
			if Rules.delta(_pos, game.sim.ships[lag].pos).length() > 1500.0:
				_next()
		3:
			if not net.players[back]["online"]:
				_check(game.sim.brains.size() == 3, "la IA toma la nave")
				_launch("back2")
				_next()
		4:
			if net.players[back]["online"] and net.players[back]["loaded"]:
				_check(game.sim.brains.size() == 2, "recupera la nave")
				_check(net.players.size() == 3, "en su mismo puesto")
				_next()
		5:
			if _since > 3.0:
				_check(_relayed > 100, "el relé vio tráfico")
				game.sim.config.minutes = 1
				game.sim.time = 60.0
				_next()
		6:
			if game.sim.over and _since > 1.0:
				game._to_menu()
				_next()
		7:
			if game == null and _since > 2.0:
				_check(net.players.size() == 3 and not net.in_match, "sala abierta de nuevo")
				_check(not net.players[0]["ready"], "al volver hay que marcar otra vez")
				net.set_ready(true)
				_next()
		8:
			if game == null and not net.in_match and net.can_start():
				net.start()
			# Margen para que el cliente vea arrancar la partida antes del cierre.
			if game != null and game.sim.time > 3.0 and net._present().size() == 2:
				_check(not game.sim.over, "segunda partida en marcha")
				net.leave()
				_next()
	return false


func _last() -> bool:
	_check(_step == 9, "el anfitrión perdió la sala")
	if _pids.any(func(pid: int) -> bool: return OS.is_process_running(pid)):
		return false
	for i: int in _pids.size():
		_check(OS.get_process_exit_code(_pids[i]) == 0, "cliente %d salió bien" % i)
	return _finish()


func _client() -> bool:
	var game := current_scene as GameScreen
	# Marca listo cuando ve la partida definitiva, como haría una persona.
	if game == null and Net.link != null and not Net.link.players.is_empty() and Net.link.options["map"] == 4 and not Net.link.in_match and not Net.link.players[Net.link.seat]["ready"]:
		Net.link.set_ready(true)
	if _reason != "" and _step < 6:
		_check(false, "corte en el paso %d: %s" % [_step, _reason])
		return _finish()
	match _step:
		0:
			if game != null and game.sim.time > 0.5 and game.player.alive and (_role == "back2" or _host_saw_all(game.sim)):
				_check(game.sim.me == Net.link.seat and game.player.id > 0, "pilota su puesto")
				_check(game.sim.config.goals[Rules.Quest.ROUTES] == 5, "le llegan las metas del anfitrión")
				_check(_role == "back2" or not Net.link.cross and not Net.link.players[0]["mobile"], "sabe que la sala es solo de PC")
				_check(game.sim.config.fog and game.sim.memory.size() == game.sim.sides * game.sim.planets.size(), "le llega la niebla")
				if _role == "back1":
					# Corte sin despedida.
					quit(0)
					return false
				if _role == "back2":
					_step = 4
					return false
				_shields = game.player.shields_up
				game.command(&"buy", [Rules.Item.TORPEDO, 5], &"coin")
				game.command(&"shields", [], &"click")
				_next()
		1:
			# Con pérdida, un mensaje repetido puede tardar más de un segundo.
			if _since > 10.0 or (game.player.shields_up != _shields and game.player.inv[Rules.Item.TORPEDO] == 5):
				_check(game.player.shields_up != _shields, "la orden volvió cumplida")
				_check(game.player.inv[Rules.Item.TORPEDO] == 5, "la compra llegó")
				print("compra vista en %.1f s" % _since)
				Input.action_press(&"right")
				_pos = game.player.pos
				_from = _pos
				_next()
		2:
			# Salto visible: lo que se movió de más respecto a su velocidad.
			var moved: float = Rules.delta(_pos, game.player.pos).length()
			_jump = maxf(_jump, moved - game.player.vel.length() * minf(_dt(), 0.1))
			_pos = game.player.pos
			# Hasta alejarse de verdad: el anfitrión espera 1500 y un equipo lento avanza menos en el mismo tiempo.
			if _since > 3.0 and Rules.delta(_from, _pos).length() > 2000.0:
				Input.action_release(&"right")
				Input.action_press(&"fire")
				_next()
		3:
			var fired: bool = game.sim.shots.any(func(shot: ShotState) -> bool: return shot.owner == game.player.id)
			if fired or _since > 10.0:
				_check(fired, "su disparo no aparece")
				Input.action_release(&"fire")
				print("salto máximo %.0f unidades" % _jump)
				_check(_jump < 250.0, "movimiento a saltos: %.0f" % _jump)
				_next()
		4:
			if game != null and game.sim.over:
				_check(game.paused, "ve el final")
				game._to_menu()
				_next()
		5:
			if game != null and game.sim.time > 0.5 and not game.sim.over and game.sim.time < 30.0:
				_next()
		6:
			if _reason != "":
				_check(_reason.contains("anfitrión"), "aviso de cierre: " + _reason)
				_check(LobbyScreen.last_error == _reason or LobbyScreen.last_error == "", "vuelve al menú con el motivo")
				return _finish()
	return false


## El anfitrión llena una tienda (50, y se venden 5) al contar a todos: antes, nadie se va ni compra.
func _host_saw_all(sim: GameSim) -> bool:
	return sim.planets.any(func(p: PlanetState) -> bool: return p.stock[Rules.Item.TORPEDO] > 40.0)


func _dt() -> float:
	return root.get_process_delta_time()
