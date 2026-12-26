extends SceneTree
## Partida real por Epic entre dos procesos de este equipo. Necesita internet y `eos_claves.cfg`.
## El invitado renueva la identidad anónima del equipo: Epic no conecta a un usuario consigo mismo.

var _role: String = "host"
var _time: float = 0.0
var _step: int = 0
var _pid: int = -1
var _from: Vector2
var _reason: String = ""
var _busy: bool = true
var _big: bool = false


func _begin() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		_role = args[0]
	Settings.token = "ficha-de-prueba-" + _role
	Settings.player_name = _role
	Settings.volume = 0.0
	if _role == "host":
		var problem: String = await Net.host_epic(self)
		if problem != "":
			_finish(problem)
			return
		print("EPIC anfitrión dentro en %.1f s" % _time)
		_pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", ProjectSettings.globalize_path("user://net_epic.log"), "-s", "tests/epic_play.gd", "--", "guest", Net.link.invite("")])
	else:
		var problem: String = await Epic.login(self, _role)
		if problem == "":
			var auth: Node = root.get_node(^"HAuth")
			await auth.logout_async()
			await auth.delete_device_id_async()
			problem = await Net.join_epic(self, args[1])
		if problem != "":
			_finish(problem)
			return
		root.multiplayer.peer_packet.connect(func(_from_id: int, packet: PackedByteArray) -> void: _big = _big or packet == _biggest())
		Net.link.closed.connect(func(reason: String) -> void: _reason = reason)
	_busy = false


func _process(dt: float) -> bool:
	if _time == 0.0:
		_begin()
	_time += dt
	if _time > 75.0:
		_finish("tiempo agotado en el paso %d, mensaje grande: %s. %s" % [_step, _big, _reason])
	if _busy:
		return false
	if _role == "host":
		_host_turn()
	else:
		_guest_turn()
	return false


func _host_turn() -> void:
	var game := current_scene as GameScreen
	if _step == 0 and Net.link.players.size() == 2:
		print("EPIC invitado en la sala a los %.1f s" % _time)
		Net.link.set_option("map", 4)
		Net.link.set_ready(true)
		_step = -1
	elif _step == -1 and Net.link.can_start():
		Net.link.start()
		_step = 1
	elif _step == 1 and game != null and game.sim != null and Net.link.players[1]["loaded"] and game.sim.time > 1.0:
		_from = game.sim.ships[1].pos
		# El mayor estado de flota posible, en un solo mensaje no confiable.
		for _i: int in 10:
			root.multiplayer.send_bytes(_biggest(), Net.link.players[1]["peer"], MultiplayerPeer.TRANSFER_MODE_UNRELIABLE)
		_step = 2
	elif _step == 2 and Rules.delta(_from, game.sim.ships[1].pos).length() > 1500.0:
		print("EPIC el invitado vuela y el anfitrión lo ve a los %.1f s" % _time)
		_step = 3
	elif _step == 3 and not Net.link.players[1]["online"]:
		_finish("")


func _guest_turn() -> void:
	var game := current_scene as GameScreen
	if Net.link == null:
		_finish("cortado: " + _reason)
	elif game == null and _step == 0:
		if Net.link.players.size() == 2 and Net.link.options["map"] == 4 and not Net.link.players[Net.link.seat]["ready"]:
			Net.link.set_ready(true)
	elif _step == 0 and game != null and game.sim != null and game.sim.time > 0.5:
		Input.action_press(&"right")
		_from = game.sim.ships[1].pos
		_step = 1
	elif _step == 1:
		if Rules.delta(_from, game.sim.ships[1].pos).length() > 4000.0 and _big:
			Net.link.leave()
			_finish("")


func _biggest() -> PackedByteArray:
	var bytes: PackedByteArray = []
	bytes.resize(22 * Rules.CAPTAINS + 12 * (Rules.MAX_SHIPS - Rules.CAPTAINS))
	return bytes


func _finish(problem: String) -> void:
	_busy = true
	if problem != "" and _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	if Net.link != null:
		Net.link.leave()
	print("EPIC bien: sala, partida y despedida en %.1f s" % _time if problem == "" else "FALLO EPIC (%s): %s" % [_role, problem])
	quit(int(problem != ""))
