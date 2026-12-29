extends SceneTree
## Partida real por Epic entre dos procesos de este equipo. Necesita internet y `eos_claves.cfg`.
## El invitado entra con el código, es expulsado y vuelve con el código nuevo. Después la sala se hace pública:
## la encuentra en la lista, no entra por estar expulsado y, perdonado, pide entrar y lo aceptan. Renueva la identidad anónima del equipo: Epic no conecta a un usuario consigo mismo.

## Donde el anfitrión de la prueba deja el código nuevo.
const NOTE: String = "user://epic_code"

var _role: String = "host"
var _old: String = ""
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
		while Net.link != null and Net.link.coding != "":
			await process_frame
		_old = Net.link.code
		if _old == "":
			_finish("Epic no dio un código")
			return
		print("EPIC código listo a los %.1f s" % _time)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(NOTE))
		_step = -3
		_pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", ProjectSettings.globalize_path("user://net_epic.log"), "-s", "tests/epic_play.gd", "--", "guest", Net.show_code(_old)])
	else:
		var problem: String = await Epic.login(self, _role)
		if problem == "":
			var auth: Node = root.get_node(^"HAuth")
			await auth.logout_async()
			await auth.delete_device_id_async()
			problem = await _enter_twice(args[1])
		if problem == "":
			problem = await _enter_public()
		if problem != "":
			_finish(problem)
			return
		root.multiplayer.peer_packet.connect(func(_from_id: int, packet: PackedByteArray) -> void: _big = _big or packet == _biggest())
		Net.link.closed.connect(func(reason: String) -> void: _reason = reason)
	_busy = false


## Entra, espera la expulsión, comprueba que el código viejo murió y vuelve con el nuevo.
func _enter_twice(code: String) -> String:
	var problem: String = await Net.join_code(self, code)
	if problem != "":
		return problem
	while Net.link != null:
		await process_frame
	while not FileAccess.file_exists(NOTE):
		await process_frame
	await create_timer(1.0).timeout
	problem = await Net.join_code(self, code)
	if not problem.contains("ninguna sala"):
		return "el código viejo no fue rechazado: " + problem
	problem = await Net.join_code(self, FileAccess.get_file_as_string(NOTE))
	if problem != "":
		return problem
	while Net.link != null and Net.link.players.size() < 2:
		await process_frame
	if Net.link == null:
		return "no pudo volver con el código nuevo"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(NOTE))
	Net.link.leave()
	return ""


func _enter_public() -> String:
	while not FileAccess.file_exists(NOTE):
		await process_frame
	await create_timer(0.5).timeout
	var code: String = FileAccess.get_file_as_string(NOTE)
	var seen: bool = false
	for _i: int in 8:
		var found: Array = await Net.find_rooms(self)
		if found[1] != "":
			return found[1]
		seen = found[0].any(func(card: Dictionary) -> bool: return card["code"] == code and card["HUMANS"] == 1 and card["PLATFORM"] == 0 and card["CROSS"] == 1)
		if seen:
			break
		await create_timer(1.0).timeout
	if not seen:
		return "la sala pública no salió en la lista"
	print("EPIC sala vista en la lista a los %.1f s" % _time)
	var why: Array[String] = [""]
	var problem: String = await Net.join_code(self, code)
	if problem != "":
		return problem
	Net.link.closed.connect(func(reason: String) -> void: why[0] = reason)
	while Net.link != null:
		await process_frame
	if why[0] != Net.NOT_LET_IN:
		return "un expulsado no fue rechazado: " + why[0]
	await create_timer(1.0).timeout
	problem = await Net.join_code(self, code)
	if problem != "":
		return problem
	while Net.link != null and not Net.link.is_waiting:
		await process_frame
	return "" if Net.link != null else "el pedido de entrada no llegó"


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
	if _step == -3 and Net.link.players.size() == 2:
		Net.link.kick(1)
		_step = -2
	elif _step == -2 and Net.link.code != "":
		if Net.link.code == _old:
			_finish("expulsar no cambió el código")
			return
		_old = Net.link.code
		_note()
		_step = -4
	elif _step == -4 and Net.link.players.size() == 2:
		_step = -5
	elif _step == -5 and Net.link.players.size() == 1:
		Net.link.set_public(true)
		_step = -6
	elif _step == -6 and Net.link.code != "":
		if Net.link.code == _old:
			_finish("hacerla pública no cambió el código")
			return
		_note()
		root.multiplayer.peer_disconnected.connect(func(_id: int) -> void: Net.link._banned.clear(), CONNECT_ONE_SHOT)
		_step = -7
	elif _step == -7 and Net.link.asking.size() == 1:
		if Net.link.players.size() != 1:
			_finish("entró sin permiso")
			return
		print("EPIC pedido de entrada a los %.1f s" % _time)
		Net.link.answer(Net.link.asking[0]["peer"], true)
		_step = 0
	elif _step == 0 and Net.link.players.size() == 2:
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


func _note() -> void:
	var file: FileAccess = FileAccess.open(NOTE, FileAccess.WRITE)
	file.store_string(Net.link.code)
	file.close()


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
	if _role == "host":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(NOTE))
	print("EPIC bien: sala, partida y despedida en %.1f s" % _time if problem == "" else "FALLO EPIC (%s): %s" % [_role, problem])
	quit(int(problem != ""))
