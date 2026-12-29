class_name Epic
extends RefCounted
## Sesión anónima en Epic Online Services. Solo sirve para conectar equipos sin abrir puertos.
## Los nodos del complemento se crean al usarlos: quien juega solo o en red local no contacta a Epic.

## No va a git, pero sí dentro del juego exportado: el SDK necesita estos datos en cada equipo.
const KEYS: String = "res://eos_claves.cfg"
const FIELDS: PackedStringArray = ["product_id", "sandbox_id", "deployment_id", "client_id", "client_secret"]
const HOME: String = "res://addons/epic-online-services-godot/"
const NODES: Dictionary[String, String] = {"EOSGRuntime": "runtime.gd", "HPlatform": "heos/hplatform.gd", "HAuth": "heos/hauth.gd", "HLobbies": "heos/hlobbies.gd"}
## Cuánto se espera la invitación después de entrar al buzón.
const READ_TIME: float = 5.0
## Quien no sale del buzón en este tiempo es expulsado: así nadie lo llena.
const SWEEP_TIME: float = 10.0
## Salas que se piden para la lista: el tope de Epic, porque el filtro busca solo entre las recibidas.
const LIST_MAX: int = 200


## Identificador anónimo de este equipo, o vacío sin sesión.
static func user(tree: SceneTree) -> String:
	var auth: Node = tree.root.get_node_or_null(^"HAuth")
	return auth.product_user_id if auth != null else ""


## Inicia sesión si hace falta. Devuelve el problema para mostrar, o vacío si salió bien.
static func login(tree: SceneTree, title: String) -> String:
	if user(tree) != "":
		return ""
	var creds: HCredentials = _keys()
	if creds == null:
		return "Esta copia del juego no trae los datos de conexión con Epic."
	for name_: String in NODES:
		if not tree.root.has_node(name_):
			var node: Node = (load(HOME + NODES[name_]) as GDScript).new()
			node.name = name_
			tree.root.add_child(node)
	var platform: Node = tree.root.get_node(^"HPlatform")
	if not platform.is_ready():
		platform.flags = EOS.Platform.PlatformFlags.DisableOverlay
		if not await platform.setup_eos_async(creds):
			return TranslationServer.translate("Epic no aceptó los datos del juego (%s).") % EOS.result_str(platform.last_result)
	var auth: Node = tree.root.get_node(^"HAuth")
	# Epic rechaza un nombre vacío, y el piloto puede no tener uno.
	if not await auth.login_anonymous_async(Net.clean_name(title)):
		if auth.last_result == EOS.Result.InvalidCredentials:
			return "Epic rechazó las claves de esta copia del juego."
		return TranslationServer.translate("No se pudo entrar a Epic (%s). Revisa tu conexión a internet.") % EOS.result_str(auth.last_result)
	return ""


## Con desconocidos, todo pasa por los servidores de Epic: nadie ve la dirección del otro. Suma demora.
static func hide_address(on: bool) -> void:
	var options := EOS.P2P.SetRelayControlOptions.new()
	options.relay_control = EOS.P2P.RelayControl.ForceRelays if on else EOS.P2P.RelayControl.AllowRelays
	EOS.P2P.P2PInterface.set_relay_control(options)


## Abre un buzón: quien entra lee la invitación. Sin `card` no aparece en búsquedas y hace falta el código.
## `card`: lo que muestra una sala pública. Devuelve `null` si falla.
static func open_room(tree: SceneTree, code: String, invite: String, card: Dictionary) -> HLobby:
	var options := EOS.Lobby.CreateLobbyOptions.new()
	options.lobby_id = code
	options.bucket_id = _bucket()
	options.max_lobby_members = 16
	options.permission_level = EOS.Lobby.LobbyPermissionLevel.InviteOnly
	options.enable_join_by_id = true
	options.disable_host_migration = true
	var room: HLobby = await tree.root.get_node(^"HLobbies").create_lobby_async(options)
	if room == null:
		return null
	# Como dato de miembro, solo se ve desde adentro.
	room.set_current_member_attribute("INVITE", invite)
	# Va en el mismo envío: sin un dato de sala, Epic pierde el del miembro.
	room.set_attribute("VERSION", Net.VERSION)
	if not await update_room(room, card):
		await room.destroy_async()
		return null
	_sweep(tree, room)
	return room


static func _bucket() -> String:
	return "ptw-%d" % Net.VERSION


## Cambia lo que se ve en la lista. Con `card` vacía la sala deja de aparecer.
static func update_room(room: HLobby, card: Dictionary) -> bool:
	for key: String in card:
		room.set_attribute(key, card[key])
	room.permission_level = EOS.Lobby.LobbyPermissionLevel.InviteOnly if card.is_empty() else EOS.Lobby.LobbyPermissionLevel.PublicAdvertised
	return await room.update_async()


static func _sweep(tree: SceneTree, room: HLobby) -> void:
	var before: Array = []
	while room.is_active():
		var now: Array = []
		for member: HLobbyMember in room.members.duplicate():
			if not member.is_self():
				now.append(member.product_user_id)
				if member.product_user_id in before:
					await member.kick_async()
		before = now
		await tree.create_timer(SWEEP_TIME).timeout


## Salas públicas de esta versión. Devuelve `[fichas, problema]`; cada ficha trae `code` y sus datos sin revisar.
static func find_rooms(tree: SceneTree) -> Array:
	var rooms: Node = tree.root.get_node(^"HLobbies")
	rooms.max_search_results = LIST_MAX
	var found: Array[HLobby] = await rooms.search_by_bucket_id_async(_bucket())
	if rooms.last_result != EOS.Result.Success:
		return [[], TranslationServer.translate("Epic no pudo dar la lista (%s).") % EOS.result_str(rooms.last_result)]
	var cards: Array[Dictionary] = []
	for room: HLobby in found:
		var card: Dictionary = {"code": room.lobby_id}
		for entry: Dictionary in room.attributes:
			card[str(entry["key"]).to_upper()] = entry["value"]
		cards.append(card)
	return [cards, ""]


static func close_room(room: HLobby) -> void:
	if room != null:
		await room.destroy_async()


## Entra al buzón, lee la invitación y sale. Devuelve `[invitación, problema]`.
static func read_room(tree: SceneTree, code: String) -> PackedStringArray:
	var rooms: Node = tree.root.get_node(^"HLobbies")
	var room: HLobby = await rooms.join_by_id_async(code)
	if room == null:
		if rooms.last_result == EOS.Result.NotFound:
			return ["", "No hay ninguna sala con ese código."]
		return ["", TranslationServer.translate("Epic no pudo abrir esa sala (%s).") % EOS.result_str(rooms.last_result)]
	hide_address(room.permission_level == EOS.Lobby.LobbyPermissionLevel.PublicAdvertised)
	var owner: String = room.owner_product_user_id
	var version: String = str(room.get_attribute_value("VERSION", ""))
	var invite: String = ""
	var limit: int = Time.get_ticks_msec() + int(READ_TIME * 1000.0)
	while invite == "" and room.is_active() and Time.get_ticks_msec() < limit:
		var host: HLobbyMember = room.get_owner()
		invite = str(host.get_attribute_value("INVITE", "")) if host != null else ""
		if invite == "":
			await tree.create_timer(0.1).timeout
	if room.is_active():
		await room.leave_async()
	if version != "" and version != str(Net.VERSION):
		return ["", Net.OTHER_VERSION]
	if not Net.is_invite_of(invite, owner):
		return ["", "La sala no respondió. Pide un código nuevo."]
	return [invite, ""]


static func _keys() -> HCredentials:
	var file := ConfigFile.new()
	if file.load(KEYS) != OK:
		return null
	var creds := HCredentials.new()
	creds.product_name = "Planetbreakers"
	creds.product_version = str(Net.VERSION)
	for field: String in FIELDS:
		var value: String = str(file.get_value("eos", field, "")).strip_edges()
		if value == "":
			return null
		creds.set(field, value)
	return creds
