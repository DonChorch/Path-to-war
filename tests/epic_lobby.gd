extends SceneTree
## Comprueba lo que el plan de salas espera de Epic (docs/LOBBYS.md, etapa 0). Necesita internet y `eos_claves.cfg`.
## Este proceso es el invitado y lanza al anfitrión, que abre una sala privada y otra pública de control.
## Renueva la identidad anónima del equipo, como `epic_play.gd`.

const READY: String = "user://epic_lobby_ready"
const SECRET: String = "dato-solo-para-quien-entra"
## Epic tarda hasta 3 s en listar una sala nueva.
const INDEX_TIME: float = 6.0
const CLOSE_LIMIT: float = 180.0

var _time: float = 0.0
var _pid: int = -1
var _errors: int = 0
var _left_at: float = -1.0
var _done: bool = false


func _process(dt: float) -> bool:
	if _time == 0.0:
		var args: PackedStringArray = OS.get_cmdline_user_args()
		if args.is_empty():
			_guest()
		else:
			_host(args[1])
	_time += dt
	if _time > CLOSE_LIMIT + 90.0 and not _done:
		_check(false, "tiempo agotado")
		_finish()
	return false


func _check(good: bool, text: String) -> void:
	print("%s %s" % ["EPIC bien:" if good else "FALLO", text])
	if not good:
		_errors += 1


func _finish() -> void:
	_done = true
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(READY))
	quit(mini(_errors, 1))


func _lobbies() -> Node:
	return root.get_node(^"HLobbies")


func _open(rooms: Node, id: String, bucket: String, level: EOS.Lobby.LobbyPermissionLevel) -> HLobby:
	var options := EOS.Lobby.CreateLobbyOptions.new()
	options.lobby_id = id
	options.bucket_id = bucket
	options.max_lobby_members = 16
	options.permission_level = level
	options.enable_join_by_id = true
	options.disable_host_migration = true
	return await rooms.create_lobby_async(options)


func _host(id: String) -> void:
	var problem: String = await Epic.login(self, "anfitrion")
	if problem != "":
		print("FALLO anfitrión: " + problem)
		quit(1)
		return
	var rooms: Node = _lobbies()
	var hidden: HLobby = await _open(rooms, id, id + "-grupo", EOS.Lobby.LobbyPermissionLevel.InviteOnly)
	var note: String = "privada: " + EOS.result_str(rooms.last_result)
	if hidden != null:
		hidden.set_current_member_attribute("INVITE", SECRET)
		# Sin un dato de sala en el mismo envío, Epic responde bien pero el invitado no recibe el del miembro.
		hidden.set_attribute("VERSION", Net.VERSION)
		await hidden.update_async()
		note += ", dato: " + EOS.result_str(hidden.last_result)
		await _open(rooms, id + "PUB", id + "-grupo", EOS.Lobby.LobbyPermissionLevel.PublicAdvertised)
		note += ", pública: " + EOS.result_str(rooms.last_result)
	var file: FileAccess = FileAccess.open(READY, FileAccess.WRITE)
	file.store_string(note)
	file.close()


func _guest() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(READY))
	# Mismo tamaño que el código del juego, con su alfabeto.
	var id: String = ""
	for byte: int in Crypto.new().generate_random_bytes(8):
		id += "23456789ABCDEFGHJKMNPQRSTVWXYZ"[byte % 30]
	_pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", ProjectSettings.globalize_path("user://net_epic_lobby.log"), "-s", "tests/epic_lobby.gd", "--", "host", id])
	while not FileAccess.file_exists(READY):
		if not OS.is_process_running(_pid) or _time > 60.0:
			_check(false, "el anfitrión no abrió la sala")
			_finish()
			return
		await create_timer(0.5).timeout
	await create_timer(0.5).timeout
	print("EPIC anfitrión: " + FileAccess.get_file_as_string(READY))
	var problem: String = await Epic.login(self, "invitado")
	if problem == "":
		var auth: Node = root.get_node(^"HAuth")
		await auth.logout_async()
		await auth.delete_device_id_async()
		problem = await Epic.login(self, "invitado")
	_check(problem == "", "segunda identidad " + problem)
	if problem != "":
		_finish()
		return
	var rooms: Node = _lobbies()
	await create_timer(INDEX_TIME).timeout

	var found: Array[HLobby] = await rooms.search_by_bucket_id_async(id + "-grupo")
	_check(_ids(found) == [id + "PUB"], "buscar por grupo muestra solo la pública: %d, %s" % [found.size(), EOS.result_str(rooms.last_result)])
	if not found.is_empty():
		_check(not found[0].owner_product_user_id.is_empty(), "la búsqueda da el identificador del anfitrión; miembros a la vista: %d" % found[0].members.size())
		var by_user: Array[HLobby] = await rooms.search_by_product_user_id_async(found[0].owner_product_user_id)
		_check(not id in _ids(by_user), "buscar por anfitrión no muestra la privada: %d, %s" % [by_user.size(), EOS.result_str(rooms.last_result)])
	var by_id: Array[HLobby] = await rooms.search_by_lobby_id_async(id)
	print("EPIC dato: buscar la privada por identificador da %d, %s" % [by_id.size(), EOS.result_str(rooms.last_result)])
	_check(await rooms.join_by_id_async(id + "X") == null, "un código falso no entra: " + EOS.result_str(rooms.last_result))

	var room: HLobby = await rooms.join_by_id_async(id)
	_check(room != null, "entrar con el código: " + EOS.result_str(rooms.last_result))
	if room == null:
		_finish()
		return
	# Los datos de los miembros pueden llegar un poco después de entrar.
	var joined: float = _time
	var secret: String = ""
	while secret == "" and _time - joined < 10.0:
		await create_timer(0.1).timeout
		var owner: HLobbyMember = room.get_owner()
		secret = str(owner.get_attribute_value("INVITE", "")) if owner != null else ""
	_check(secret == SECRET, "leer el dato de miembro: %.1f s, miembros %d, dueño a la vista %s" % [_time - joined, room.members.size(), room.get_owner() != null])
	_check(await room.leave_async(), "salir")
	room = await rooms.join_by_id_async(id)
	_check(room != null, "volver a entrar: " + EOS.result_str(rooms.last_result))
	if room == null:
		_finish()
		return
	room.left.connect(func(reason: HLobby.LeaveReason) -> void:
		_left_at = _time
		print("EPIC dato: motivo del cierre %s" % HLobby.LeaveReason.find_key(reason)))
	var killed: float = _time
	OS.kill(_pid)
	while _left_at < 0.0 and _time - killed < CLOSE_LIMIT:
		await create_timer(0.5).timeout
	_check(_left_at >= 0.0, "la sala se cierra al caer el anfitrión: %.0f s" % ((_left_at if _left_at >= 0.0 else _time) - killed))
	_finish()


func _ids(list: Array[HLobby]) -> Array:
	return list.map(func(lobby: HLobby) -> String: return lobby.lobby_id)
