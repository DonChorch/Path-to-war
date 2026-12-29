class_name Net
extends Node
## Partida en red: el anfitrión simula y manda; los demás envían órdenes y dibujan lo recibido.
## Vive en la raíz mientras dura la conexión, así sobrevive al cambio de escena.

signal lobby_changed
## La conexión terminó; `reason` es para mostrar.
signal closed(reason: String)
signal answered(done: bool, sound: StringName)
signal port_opened(address: String, error: String)
## Alguien pide entrar a la sala pública.
signal asked

const PORT: int = 24680
## Sube cuando cambian reglas o mensajes: versiones distintas no se mezclan.
const VERSION: int = 27
## Nombre del certificado; no es una dirección.
const HOST_NAME: String = "sala"
const INVITE: String = "PLANETBREAKERS:"
const INVITE_MAX: int = 4096
## Marca de una invitación por Epic: en vez de dirección lleva el identificador del anfitrión.
const EPIC: String = "eos:"
const UNREACHABLE: String = "No se pudo conectar. Pide una invitación nueva y revisa que la dirección del anfitrión se alcance desde tu red."
const OTHER_VERSION: String = "Tu versión del juego no coincide con la del anfitrión."
## Signos del código de sala, sin los que se confunden: 0 y O, 1, I y L, U y V.
const CODE_SIGNS: String = "23456789ABCDEFGHJKMNPQRSTVWXYZ"
const CODE_SIZE: int = 8
## El nombre de una sala viaja como número y se arma con estas palabras: nadie puede escribir otra cosa.
const NOUNS: PackedStringArray = ["Cometa", "Cúmulo", "Eclipse", "Meteoro", "Pulsar", "Cuásar", "Satélite", "Planeta", "Asteroide", "Horizonte", "Faro", "Portal", "Rayo", "Umbral", "Vórtice", "Núcleo"]
const TRAITS: PackedStringArray = ["Rojo", "Azul", "Dorado", "Negro", "Blanco", "Perdido", "Errante", "Eterno", "Helado", "Ardiente", "Lejano", "Oculto", "Veloz", "Antiguo", "Solitario", "Salvaje"]
const MINUTES: PackedInt32Array = [10, 20, 40, 0]
## Pedidos de entrada a la vez, y cuánto espera cada uno.
const WAITING_MAX: int = 3
const WAITING_TIME: float = 60.0
const NOT_LET_IN: String = "El anfitrión no aceptó la entrada."
const STARTED: String = "La partida ya empezó."
const OLD_INVITE: String = "Esa invitación ya no sirve. Pide una nueva."
const FULL: String = "La sala está llena."
const KICKED: String = "El anfitrión te sacó de la sala."
const ONLY_PC: String = "La sala solo admite jugadores de PC."
const ONLY_MOBILE: String = "La sala solo admite jugadores de móvil."
## Los únicos motivos que un cliente muestra: cada uno se lee en su idioma.
const REFUSALS: PackedStringArray = [OTHER_VERSION, NOT_LET_IN, STARTED, OLD_INVITE, FULL, KICKED, ONLY_PC, ONLY_MOBILE]
const FAST: float = 0.05
const SLOW: float = 0.25
const LOAD_TIME: float = 12.0
const HELLO_TIME: float = 6.0
const ORDERS_PER_SECOND: int = 40

## Conexión en curso, o `null`.
static var link: Net
static var join_time: float = 15.0
## Este equipo es un teléfono o una tableta.
static var mobile: bool = OS.has_feature("mobile")

var hosting: bool = false
var in_match: bool = false
## Una entrada por persona; la primera es el anfitrión: peer, name, race, token, mobile, online, loaded, ready.
var players: Array[Dictionary] = []
var options: Dictionary = {"bots": 1, "alliance": false, "difficulty": 1, "minutes": 40, "map": 8, "goals": PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0]), "fog": false}
## Puesto propio en `players`, que es también el capitán que se pilota.
var seat: int = 0
## Código para entrar a una sala por Epic. Vacío mientras se prepara o si Epic no lo pudo abrir.
var code: String = ""
## Código que se está abriendo.
var coding: String = ""
## Sala pública: aparece en la lista y el anfitrión acepta a cada persona.
var is_public: bool = false
## Juego cruzado: con él apagado solo entran equipos como el del anfitrión, PC o móvil.
var cross: bool = true
## Número del nombre de la sala.
var title: int = 0
## Anfitrión: quienes piden entrar, con los mismos datos que en `players`.
var asking: Array[Dictionary] = []
## Cliente: el anfitrión recibió el pedido y todavía no contestó.
var is_waiting: bool = false

## Lo conocen solo los invitados.
var _secret: String = ""
var _certificate: String = ""
## Sala por Epic: identificador propio y nombre del canal, que hace de tercera clave.
var _epic: String = ""
var _socket: String = ""
## Buzón de Epic donde el código lleva a la invitación.
var _room: HLobby
## Lo último publicado en la lista, y si se está publicando.
var _card: Dictionary = {}
var _publishing: bool = false
## Identificadores de Epic expulsados o rechazados de esta sala.
var _banned: PackedStringArray = []
var _sim: GameSim
var _events: Array[Array] = []
var _inputs: Dictionary[int, Dictionary] = {}
var _orders: Dictionary[int, int] = {}
var _fast: float = 0.0
var _slow: float = 0.0
var _turn: int = 0
## Número del último mensaje rápido enviado y del último aplicado: los atrasados se descartan.
var _count: int = 0
var _seen: int = 0
var _second: float = 0.0
var _waited: float = 0.0
var _router: UPNP


# --- Conexión ------------------------------------------------------------------

## Abre una sala cifrada, con certificado y secreto nuevos. `bind`: dirección donde escuchar; "*" es cualquiera.
static func host(tree: SceneTree, port: int = PORT, bind: String = "*") -> Error:
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind)
	var error: Error = peer.create_server(port, Rules.CAPTAINS + 2)
	if error != OK:
		return error
	var crypto := Crypto.new()
	var key: CryptoKey = crypto.generate_rsa(2048)
	var certificate: X509Certificate = crypto.generate_self_signed_certificate(key, "CN=%s,O=Sala,C=AR" % HOST_NAME)
	error = peer.host.dtls_server_setup(TLSOptions.server(key, certificate))
	if error != OK:
		peer.close()
		return error
	_open(tree, peer)
	link.hosting = true
	# Godot 4.7 deja un byte nulo tras el texto del certificado.
	link._certificate = certificate.save_to_string().get_slice("-----END", 0) + "-----END CERTIFICATE-----\n"
	link._renew_secret()
	link.players.append(link._person(1, Settings.player_name, Settings.race, Settings.token))
	return OK


## Se une con una invitación. Solo acepta al anfitrión dueño del certificado que viene en ella.
static func join(tree: SceneTree, text: String) -> Error:
	var invite_: Array = read_invite(text)
	if invite_.is_empty():
		return ERR_INVALID_DATA
	var certificate := X509Certificate.new()
	if certificate.load_from_string(invite_[2]) != OK:
		return ERR_INVALID_DATA
	var target: Array = split_address(invite_[0])
	var peer := ENetMultiplayerPeer.new()
	var error: Error = peer.create_client(target[0], target[1])
	if error == OK:
		error = peer.host.dtls_client_setup(HOST_NAME, TLSOptions.client(certificate, HOST_NAME))
	if error != OK:
		peer.close()
		return error
	_open(tree, peer)
	link._secret = invite_[1]
	link._give_up()
	return OK


## Abre una sala por Epic: sin puertos ni direcciones. Devuelve el problema, o vacío.
static func host_epic(tree: SceneTree) -> String:
	var problem: String = await Epic.login(tree, Settings.player_name)
	if problem != "":
		return problem
	Epic.hide_address(false)
	var peer := EOSGMultiplayerPeer.new()
	var socket: String = Crypto.new().generate_random_bytes(16).hex_encode()
	if peer.create_server(socket) != OK:
		return "Epic no pudo abrir la sala."
	_open(tree, peer)
	link.hosting = true
	link._epic = Epic.user(tree)
	link._socket = socket
	link._renew_secret()
	link.players.append(link._person(1, Settings.player_name, Settings.race, Settings.token))
	_renew_code(link)
	return ""


## Entra con el código de la sala. Devuelve el problema, o vacío.
static func join_code(tree: SceneTree, text: String) -> String:
	var problem: String = await Epic.login(tree, Settings.player_name)
	if problem != "":
		return problem
	var found: PackedStringArray = await Epic.read_room(tree, read_code(text))
	if found[1] != "":
		return found[1]
	# Con la invitación guardada se vuelve a la partida aunque el código ya no exista.
	Settings.last_invite = found[0]
	return await join_epic(tree, found[0])


## Código al azar. 240 es múltiplo de 30: así todos los signos salen igual de seguido.
static func new_code() -> String:
	var out: String = ""
	while out.length() < CODE_SIZE:
		for byte: int in Crypto.new().generate_random_bytes(CODE_SIZE - out.length()):
			if byte < 240:
				out += CODE_SIGNS[byte % CODE_SIGNS.length()]
	return out


## Código sin guion ni espacios, o vacío si no lo es.
static func read_code(text: String) -> String:
	var clean: String = text.to_upper().replace("-", "").replace(" ", "").strip_edges()
	if clean.length() != CODE_SIZE:
		return ""
	for sign_: String in clean:
		if not sign_ in CODE_SIGNS:
			return ""
	return clean


static func show_code(text: String) -> String:
	return text.left(4) + "-" + text.substr(4)


## La invitación por Epic tiene que ser del dueño de la sala donde se leyó.
static func is_invite_of(text: String, owner_: String) -> bool:
	var invite_: Array = read_invite(text)
	return is_epic(invite_) and owner_ != "" and invite_[0] == EPIC + owner_


## Cierra el buzón anterior y abre otro con código nuevo. Estática: la sala puede cerrarse mientras Epic responde.
static func _renew_code(net: Net) -> void:
	if not net.by_epic():
		return
	var wanted: String = new_code()
	var old: HLobby = net._room
	net._room = null
	net.code = ""
	net.coding = wanted
	Epic.close_room(old)
	var card: Dictionary = net.card()
	var room: HLobby = await Epic.open_room(net.get_tree(), wanted, net.invite(""), card)
	if not is_instance_valid(net) or link != net or net.coding != wanted:
		Epic.close_room(room)
		return
	net.coding = ""
	if room != null:
		net._room = room
		net._card = card
		net.code = wanted
		room.left.connect(net._on_room_left.bind(wanted))
		# Por si la partida cambió mientras tanto.
		_publish(net)
	net.lobby_changed.emit()


static func room_name(number: int) -> String:
	var safe: int = clampi(number, 0, NOUNS.size() * TRAITS.size() - 1)
	return TranslationServer.translate("{noun} {trait}").format({"noun": TranslationServer.translate(NOUNS[safe / TRAITS.size()]), "trait": TranslationServer.translate(TRAITS[safe % TRAITS.size()])})


## Lo que se ve en la lista. Vacía si la sala no debe aparecer. Nunca lleva nombres de piloto ni direcciones.
func card() -> Dictionary:
	if not is_public or in_match:
		return {}
	return {"NAME": title, "RACE": int(players[0]["race"]), "MAP": int(options["map"]), "MINUTES": int(options["minutes"]), "MODE": int(options["alliance"]), "HUMANS": players.size(), "PLATFORM": int(mobile), "CROSS": int(cross)}


## Revisa una ficha llegada de Epic. Vacía si falta algo o está fuera de rango.
static func read_card(data: Dictionary) -> Dictionary:
	for key: String in ["NAME", "RACE", "MAP", "MINUTES", "MODE", "HUMANS", "PLATFORM", "CROSS"]:
		if not data.get(key) is int:
			return {}
	var good: bool = data.get("code") is String and read_code(data["code"]) == data["code"]
	good = good and data["NAME"] >= 0 and data["NAME"] < NOUNS.size() * TRAITS.size()
	good = good and data["RACE"] >= 0 and data["RACE"] < Catalog.RACES.size()
	good = good and data["MAP"] in Rules.MAP_SIZES and data["MINUTES"] in MINUTES
	good = good and data["MODE"] in [0, 1] and data["HUMANS"] >= 1 and data["HUMANS"] <= Rules.CAPTAINS
	good = good and data["PLATFORM"] in [0, 1] and data["CROSS"] in [0, 1]
	return data if good else {}


## ¿Puede entrar este equipo, según el juego cruzado de la sala?
static func fits(entry: Dictionary) -> bool:
	return entry["CROSS"] == 1 or entry["PLATFORM"] == int(mobile)


## ¿Pasa el filtro? `platform`: 0 PC, 1 móvil, -1 cualquiera. El nombre se busca en el idioma en que se lee.
static func matches(entry: Dictionary, text: String, platform: int) -> bool:
	var wanted: String = _plain(text)
	# `contains` da falso con un texto vacío.
	return (platform < 0 or entry["PLATFORM"] == platform) and (wanted == "" or _plain(room_name(entry["NAME"])).contains(wanted))


## Para buscar sin fijarse en mayúsculas ni tildes.
static func _plain(text: String) -> String:
	var out: String = text.strip_edges().to_lower()
	for i: int in 5:
		out = out.replace("áéíóú"[i], "aeiou"[i])
	return out


## Salas públicas ya revisadas, primero las que tienen lugar. Devuelve `[fichas, problema]`.
static func find_rooms(tree: SceneTree) -> Array:
	var problem: String = await Epic.login(tree, Settings.player_name)
	if problem != "":
		return [[], problem]
	var found: Array = await Epic.find_rooms(tree)
	var cards: Array = found[0].map(read_card).filter(func(entry: Dictionary) -> bool: return not entry.is_empty())
	cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["HUMANS"] % Rules.CAPTAINS > b["HUMANS"] % Rules.CAPTAINS)
	return [cards, found[1]]


## Manda la ficha si cambió, como mucho una vez por segundo: Epic limita los cambios por minuto.
static func _publish(net: Net) -> void:
	if net._publishing:
		return
	net._publishing = true
	while is_instance_valid(net) and link == net and net._room != null and net.card() != net._card:
		net._card = net.card()
		await Epic.update_room(net._room, net._card)
		await Engine.get_main_loop().create_timer(1.0).timeout
	if is_instance_valid(net):
		net._publishing = false


## Pasar de privada a pública, o al revés, cambia código y secreto: el código privado nunca queda a la vista.
func set_public(on: bool) -> void:
	if not hosting or not by_epic() or in_match or on == is_public:
		return
	is_public = on
	Epic.hide_address(on)
	for person: Dictionary in asking.duplicate():
		answer(person["peer"], false)
	_renew_secret()
	_renew_code(self)
	_share_lobby()


## Apagarlo no saca a quien ya entró; a quien espera desde otro tipo de equipo, sí.
func set_cross(on: bool) -> void:
	if not hosting or in_match or on == cross:
		return
	cross = on
	for person: Dictionary in asking.duplicate():
		if not _admits(person["mobile"]):
			asking.erase(person)
			_reject(person["peer"], ONLY_MOBILE if mobile else ONLY_PC)
	_share_lobby()


func _admits(phone: bool) -> bool:
	return cross or phone == mobile


## El anfitrión contesta un pedido de entrada.
func answer(peer: int, yes: bool) -> void:
	for i: int in asking.size():
		if asking[i]["peer"] == peer:
			var person: Dictionary = asking.pop_at(i)
			if yes and not in_match and players.size() < Rules.CAPTAINS:
				players.append(person)
				_share_lobby()
			else:
				_reject(peer, NOT_LET_IN)
				lobby_changed.emit()
			return


func _is_waiting(peer: int) -> bool:
	return asking.any(func(person: Dictionary) -> bool: return person["peer"] == peer)


func _epic_id(peer: int) -> String:
	return (multiplayer.multiplayer_peer as EOSGMultiplayerPeer).get_peer_user_id(peer) if by_epic() else ""


## Epic cerró el buzón: la sala sigue abierta, con la invitación larga.
func _on_room_left(_why: HLobby.LeaveReason, lost: String) -> void:
	if link == self and code == lost:
		code = ""
		_room = null
		lobby_changed.emit()


static func join_epic(tree: SceneTree, text: String) -> String:
	var invite_: Array = read_invite(text)
	if not is_epic(invite_):
		return "Eso no es una invitación por internet."
	var problem: String = await Epic.login(tree, Settings.player_name)
	if problem != "":
		return problem
	var peer := EOSGMultiplayerPeer.new()
	if peer.create_client(invite_[2], str(invite_[0]).trim_prefix(EPIC)) != OK:
		return "Epic no pudo iniciar la conexión."
	_open(tree, peer)
	link._secret = invite_[1]
	# Más margen: si no hay camino directo, Epic prueba con su relé.
	link._give_up(2.0)
	return ""


static func is_epic(invite_: Array) -> bool:
	return not invite_.is_empty() and str(invite_[0]).begins_with(EPIC)


func by_epic() -> bool:
	return _epic != ""


## Texto que el anfitrión pasa a sus amigos: dirección, secreto de la sala y certificado.
## Por Epic: identificador, secreto y canal.
func invite(address: String) -> String:
	if by_epic():
		return INVITE + Marshalls.utf8_to_base64(JSON.stringify([EPIC + _epic, _secret, _socket]))
	return INVITE + Marshalls.utf8_to_base64(JSON.stringify([address.strip_edges(), _secret, _certificate]))


## `[dirección, secreto, certificado]`, o vacío si el texto no es una invitación.
static func read_invite(text: String) -> Array:
	var clean: String = "".join(text.split(" ", false)).replace("\n", "").replace("\r", "").replace("\t", "")
	if not clean.begins_with(INVITE) or clean.length() > INVITE_MAX:
		return []
	var code: String = clean.trim_prefix(INVITE)
	if code.length() % 4 != 0 or RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$").search(code) == null:
		return []
	var bytes: PackedByteArray = Marshalls.base64_to_raw(code)
	for byte: int in bytes:
		if byte < 32 or byte > 126:
			return []
	var json := JSON.new()
	if json.parse(bytes.get_string_from_ascii()) != OK or not json.data is Array:
		return []
	var data: Array = json.data
	if data.size() != 3 or not data.all(func(part: Variant) -> bool: return part is String):
		return []
	if is_epic(data):
		var plain: RegEx = RegEx.create_from_string("^[0-9a-f]{32}$")
		return data if plain.search(str(data[0]).trim_prefix(EPIC)) != null and plain.search(data[2]) != null else []
	return data if split_address(data[0])[1] > 0 and split_address(data[0])[0] != "" else []


## Las invitaciones anteriores dejan de servir.
func _renew_secret() -> void:
	_secret = Crypto.new().generate_random_bytes(16).hex_encode()


## Saca a alguien de la sala y anula la invitación con la que entró.
func kick(who: int) -> void:
	if not hosting or in_match or who < 1 or who >= players.size():
		return
	var peer: int = players[who]["peer"]
	players.remove_at(who)
	if by_epic():
		_banned.append(_epic_id(peer))
	_renew_secret()
	_renew_code(self)
	_reject(peer, KICKED)
	_share_lobby()


## El cliente no espera para siempre a un anfitrión que no contesta o no es quien dice.
func _give_up(margin: float = 1.0) -> void:
	await get_tree().create_timer(join_time * margin).timeout
	if link == self and players.is_empty() and not in_match and not is_waiting:
		_end(UNREACHABLE)


## Separa «dirección:puerto»; sin puerto usa el del juego. Puerto 0 si no es válido.
static func split_address(text: String) -> Array:
	var clean: String = text.strip_edges()
	if clean.count(":") != 1:
		return [clean, PORT]
	var port: String = clean.get_slice(":", 1)
	var good: bool = port.is_valid_int() and port.to_int() > 0 and port.to_int() < 65536 and not clean.begins_with(":")
	return [clean.get_slice(":", 0), port.to_int() if good else 0]


static func _open(tree: SceneTree, peer: MultiplayerPeer) -> void:
	if link != null:
		link.leave()
	Settings.ensure_token()
	link = Net.new()
	link.title = randi() % (NOUNS.size() * TRAITS.size())
	# El nombre fijo hace que los mensajes encuentren el mismo nodo en cada equipo.
	link.name = "Net"
	tree.root.add_child(link)
	# Los clientes solo hablan con el anfitrión, no entre sí.
	(link.multiplayer as SceneMultiplayer).server_relay = false
	link.multiplayer.multiplayer_peer = peer
	link.multiplayer.peer_connected.connect(link._on_peer_connected)
	link.multiplayer.peer_disconnected.connect(link._on_peer_disconnected)
	link.multiplayer.connected_to_server.connect(link._on_connected)
	link.multiplayer.connection_failed.connect(link._end.bind(UNREACHABLE))
	link.multiplayer.server_disconnected.connect(link._end.bind("Se cortó la conexión con el anfitrión."))


static func is_client() -> bool:
	return link != null and not link.hosting


## Al salir de la partida o del juego, cierra lo que se abrió en el router.
func _exit_tree() -> void:
	if _router != null:
		_router.delete_port_mapping(PORT, "UDP")


func leave() -> void:
	_end("")


func _end(reason: String) -> void:
	if link != self:
		return
	link = null
	Epic.close_room(_room)
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	name = "NetClosed"
	queue_free()
	closed.emit(reason)


func _person(peer: int, pilot: String, race: int, token: String, phone: bool = mobile) -> Dictionary:
	return {"peer": peer, "name": clean_name(pilot), "race": clampi(race, 0, Catalog.RACES.size() - 1), "token": token.left(64), "mobile": phone, "online": true, "loaded": false, "ready": false}


static func clean_name(text: String) -> String:
	var out: String = ""
	for letter: String in text.strip_edges().left(16):
		out += letter if letter.unicode_at(0) >= 32 and letter.unicode_at(0) != 127 else ""
	return out if out != "" else String(TranslationServer.translate("Piloto"))


func _seat_of(peer: int) -> int:
	for i: int in players.size():
		if players[i]["peer"] == peer and players[i]["online"]:
			return i
	return -1


func _on_connected() -> void:
	_hello.rpc_id(1, VERSION, _secret, Settings.token, Settings.player_name, Settings.race, mobile)


func _on_peer_connected(peer: int) -> void:
	if not hosting:
		return
	# ENet ya limita las conexiones; Epic no.
	if multiplayer.get_peers().size() > Rules.CAPTAINS + 2:
		_drop(peer)
		return
	await get_tree().create_timer(HELLO_TIME).timeout
	if link == self and _seat_of(peer) < 0 and not _is_waiting(peer):
		_drop(peer)


func _on_peer_disconnected(peer: int) -> void:
	var who: int = _seat_of(peer)
	if hosting and _is_waiting(peer):
		asking = asking.filter(func(person: Dictionary) -> bool: return person["peer"] != peer)
		lobby_changed.emit()
	if not hosting or who < 0:
		return
	players[who]["online"] = false
	players[who]["loaded"] = false
	_inputs.erase(who)
	if in_match:
		if _sim != null and not _sim.over:
			_hand_to_ai(who)
	else:
		players.remove_at(who)
		_share_lobby()


func _hand_to_ai(who: int) -> void:
	_sim.ships[who].thrust = Vector2.ZERO
	_sim.brains.append(CaptainAI.new(_sim.ships[who]))
	_sim.notice.emit(Rules.NONE, &"offline", {"who": who}, &"alert")


func _drop(peer: int) -> void:
	if peer in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(peer)


func _reject(peer: int, reason: String) -> void:
	_refuse.rpc_id(peer, reason)
	# Un instante para que el motivo llegue antes que el corte.
	await get_tree().create_timer(0.5).timeout
	if link == self:
		_drop(peer)


## `phone` falta en las versiones anteriores a la 27: así también reciben el motivo.
@rpc("any_peer", "reliable")
func _hello(version: int, secret: String, token: String, pilot: String, race: int, phone: bool = false) -> void:
	var peer: int = multiplayer.get_remote_sender_id()
	if not hosting or _seat_of(peer) >= 0 or _is_waiting(peer):
		return
	if version != VERSION:
		_reject(peer, OTHER_VERSION)
		return
	if in_match:
		for i: int in range(1, players.size()):
			if players[i]["token"] == token and token.length() >= 16:
				if players[i]["online"]:
					var old: int = players[i]["peer"]
					_on_peer_disconnected(old)
					_drop(old)
				players[i]["peer"] = peer
				players[i]["online"] = true
				_begin.rpc_id(peer, GameScreen.next_config.pack(), i)
				return
		_reject(peer, STARTED)
		return
	if secret != _secret:
		_reject(peer, OLD_INVITE)
		return
	if not _admits(phone):
		_reject(peer, ONLY_MOBILE if mobile else ONLY_PC)
		return
	if players.size() >= Rules.CAPTAINS:
		_reject(peer, FULL)
		return
	if not is_public:
		players.append(_person(peer, pilot, race, token, phone))
		_share_lobby()
		return
	if asking.size() >= WAITING_MAX or _epic_id(peer) in _banned:
		_reject(peer, NOT_LET_IN)
		return
	asking.append(_person(peer, pilot, race, token, phone))
	_wait.rpc_id(peer)
	asked.emit()
	lobby_changed.emit()
	await get_tree().create_timer(WAITING_TIME).timeout
	if link == self:
		answer(peer, false)


## El pedido llegó: el cliente deja de contar el tiempo para rendirse.
@rpc("authority", "reliable")
func _wait() -> void:
	is_waiting = true
	lobby_changed.emit()


@rpc("authority", "reliable")
func _refuse(reason: String) -> void:
	Settings.remember_match("")
	_end(reason if reason in REFUSALS else NOT_LET_IN)


# --- Sala ----------------------------------------------------------------------

func set_option(key: String, value: Variant) -> void:
	options[key] = value
	_unready()
	_share_lobby()


## Cada persona marca que está lista. Cambiar la partida desmarca a todas.
func set_ready(on: bool) -> void:
	if hosting:
		players[0]["ready"] = on
		_share_lobby()
	else:
		_mark.rpc_id(1, on, options)


## `seen`: la partida que veía al marcar. Si el anfitrión la cambió entretanto, no cuenta.
@rpc("any_peer", "reliable")
func _mark(on: bool, seen: Dictionary) -> void:
	var who: int = _seat_of(multiplayer.get_remote_sender_id())
	if hosting and not in_match and who >= 0:
		players[who]["ready"] = on and seen == options
		_share_lobby()


func _unready() -> void:
	for person: Dictionary in players:
		person["ready"] = false


func all_ready() -> bool:
	return players.all(func(p: Dictionary) -> bool: return p["ready"])


func pick_race(race: int) -> void:
	Settings.race = race
	if hosting:
		players[0]["race"] = race
		_share_lobby()
	else:
		_pick.rpc_id(1, race)


@rpc("any_peer", "reliable")
func _pick(race: int) -> void:
	var who: int = _seat_of(multiplayer.get_remote_sender_id())
	if hosting and not in_match and who >= 0 and race >= 0 and race < Catalog.RACES.size():
		players[who]["race"] = race
		_share_lobby()


func _share_lobby() -> void:
	options["bots"] = clampi(options["bots"], 1 if options["alliance"] or players.size() == 1 else 0, Rules.CAPTAINS - players.size())
	# Los demás solo reciben nombre, raza, si están listos y el tipo de equipo; el token es secreto.
	var list: Array = players.map(func(p: Dictionary) -> Array: return [p["name"], p["race"], p["ready"], p["mobile"]])
	for i: int in range(1, players.size()):
		if players[i]["online"]:
			_lobby.rpc_id(players[i]["peer"], list, options, i, title, is_public, cross)
	_publish(self)
	lobby_changed.emit()


@rpc("authority", "reliable")
func _lobby(list: Array, shared: Dictionary, my_seat: int, number: int, open_to_all: bool, crossed: bool) -> void:
	in_match = false
	is_waiting = false
	title = number
	is_public = open_to_all
	cross = crossed
	players.clear()
	for entry: Array in list:
		players.append(_person(0, str(entry[0]), int(entry[1]), "", entry[3] == true))
		players[-1]["ready"] = entry[2] == true
	options = shared
	seat = my_seat
	lobby_changed.emit()


## Todos marcaron listo y hay al menos dos bandos. En cooperativo hace falta un rival.
func can_start() -> bool:
	return hosting and all_ready() and players.size() + int(options["bots"]) >= 2 and players.size() + int(options["bots"]) <= Rules.CAPTAINS and (int(options["bots"]) > 0 or not options["alliance"])


## La partida que describen las opciones de la sala, sin semilla ni capitanes.
func plan() -> MatchConfig:
	var config := MatchConfig.new()
	config.humans = players.size()
	config.rivals = players.size() + int(options["bots"]) - 1
	config.alliance = options["alliance"]
	config.difficulty = options["difficulty"]
	config.minutes = options["minutes"]
	config.map_size = options["map"]
	config.goals = MatchConfig.clean_goals(options.get("goals"))
	config.fog = options.get("fog") == true
	return config


func start() -> void:
	if not can_start():
		return
	var config: MatchConfig = plan()
	config.seed_value = randi()
	var spare: Array = range(Catalog.RACES.size())
	for i: int in players.size():
		config.names.append(players[i]["name"])
		config.races[i] = players[i]["race"]
		spare.erase(players[i]["race"])
	spare.shuffle()
	for i: int in range(players.size(), Rules.CAPTAINS):
		config.races[i] = spare.pop_back() if not spare.is_empty() else randi() % Catalog.RACES.size()
	in_match = true
	for person: Dictionary in asking.duplicate():
		answer(person["peer"], false)
	_publish(self)
	for i: int in range(1, players.size()):
		players[i]["loaded"] = false
		_begin.rpc_id(players[i]["peer"], config.pack(), i)
	_enter(config, 0)


@rpc("authority", "reliable")
func _begin(data: Array, my_seat: int) -> void:
	var config: MatchConfig = MatchConfig.unpack(data)
	if config == null or my_seat < 0 or my_seat >= config.humans:
		_end("El anfitrión envió datos que no se entienden.")
		return
	in_match = true
	Settings.remember_match(Settings.last_invite)
	_enter(config, my_seat)


func _enter(config: MatchConfig, my_seat: int) -> void:
	seat = my_seat
	_sim = null
	_events.clear()
	_inputs.clear()
	_seen = 0
	_waited = 0.0
	GameScreen.next_config = config
	get_tree().change_scene_to_file("res://scenes/game.tscn")


## De vuelta en la sala tras una partida.
func reopen() -> void:
	_sim = null
	if not hosting:
		return
	in_match = false
	for i: int in range(players.size() - 1, 0, -1):
		if not players[i]["online"]:
			players.remove_at(i)
	_unready()
	_share_lobby()


## Pide al router que abra el puerto (UPnP). Puede tardar unos segundos.
static func open_port() -> void:
	WorkerThreadPool.add_task(func() -> void:
		var router := UPNP.new()
		if router.discover() != UPNP.UPNP_RESULT_SUCCESS or router.get_gateway() == null or not router.get_gateway().is_valid_gateway():
			_port_result.call_deferred(null, "", "El router no puede abrir el puerto. Pasa si UPnP está apagado o si hay dos routers en cadena. Usen una red virtual o abre el UDP {port} a mano.")
			return
		if router.add_port_mapping(PORT, PORT, "Planetbreakers", "UDP") != UPNP.UPNP_RESULT_SUCCESS:
			_port_result.call_deferred(null, "", "El router rechazó abrir el puerto UDP {port}.")
			return
		_port_result.call_deferred(router, router.query_external_address(), ""))


static func _port_result(router: UPNP, address: String, error: String) -> void:
	if link == null or not link.hosting:
		if router != null:
			router.delete_port_mapping(PORT, "UDP")
		return
	link._router = router
	# Se traduce aquí, ya fuera del hilo que habla con el router.
	error = TranslationServer.translate(error).replace("{port}", str(PORT)) if error != "" else ""
	if error == "" and (address == "" or is_private(address)):
		error = TranslationServer.translate("El puerto quedó abierto, pero la dirección del router (%s) no es pública: hay otro router detrás o tu proveedor la comparte. Usen una red virtual.") % address
	link.port_opened.emit(address, error)


## Dirección IPv4 alcanzable desde internet; vacío si la respuesta no lo es.
static func read_public(text: String) -> String:
	var clean: String = text.strip_edges()
	return clean if clean.is_valid_ip_address() and not is_private(clean) else ""


## Direcciones que no se alcanzan desde internet, incluida la de operador (100.64/10).
static func is_private(address: String) -> bool:
	var parts: PackedStringArray = address.split(".")
	if parts.size() != 4:
		return true
	var a: int = parts[0].to_int()
	var b: int = parts[1].to_int()
	return a in [0, 10, 127] or (a == 192 and b == 168) or (a == 172 and b >= 16 and b < 32) or (a == 169 and b == 254) or (a == 100 and b >= 64 and b < 128)


## Direcciones IPv4 de este equipo con el nombre de su red. Omite las internas de Hyper-V y WSL.
static func own_addresses() -> PackedStringArray:
	var found: PackedStringArray = []
	for card: Dictionary in IP.get_local_interfaces():
		var title: String = card["friendly"]
		if title.begins_with("vEthernet"):
			continue
		for address: String in card["addresses"]:
			if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254."):
				found.append("%s (%s)" % [address, title])
	return found


# --- Partida -------------------------------------------------------------------

## La pantalla de partida ya está lista.
func attach(sim: GameSim) -> void:
	_sim = sim
	if not hosting:
		# La suya la manda el anfitrión; las ajenas no llegan hasta el final.
		Secrets.clear(sim)
		_loaded.rpc_id(1)
		return
	for name_: StringName in NetSync.SIGNALS:
		sim.connect(name_, _record.bind(name_))
	sim.launched.connect(func(shot: ShotState) -> void: _events.append(NetSync.pack_shot(shot)))
	sim.shot_ended.connect(_record.bind(&"shot_ended"))
	sim.helper_added.connect(_on_helper_added)
	# Quien se cayó mientras se cargaba.
	for i: int in range(1, players.size()):
		if not players[i]["online"]:
			_hand_to_ai(i)


func _on_helper_added(id: int) -> void:
	_events.append(NetSync.pack_helper(_sim.ships[id]))


## Las señales llegan con sus datos y, al final, el nombre enlazado.
func _record(...args: Array) -> void:
	var name_: StringName = args.pop_back()
	if name_ == &"planet_changed":
		_events.append([&"planet", NetSync.pack_planet(_sim.planets[args[0]])])
	_events.append([name_] + args)


@rpc("any_peer", "reliable")
func _loaded() -> void:
	var peer: int = multiplayer.get_remote_sender_id()
	var who: int = _seat_of(peer)
	if not hosting or not in_match or who < 1 or _sim == null:
		# Quien carga más rápido que el anfitrión vuelve a avisar.
		if hosting and in_match and who >= 1:
			await get_tree().create_timer(0.2).timeout
			if link == self and _seat_of(peer) == who:
				_retry.rpc_id(peer)
		return
	if players[who]["loaded"]:
		return
	for i: int in range(_sim.brains.size() - 1, -1, -1):
		if _sim.brains[i].ship.id == who:
			_sim.brains.remove_at(i)
			_sim.notice.emit(Rules.NONE, &"online", {"who": who}, &"text")
	var start_: Array[Array] = []
	for p: PlanetState in _sim.planets:
		start_.append([&"planet", NetSync.pack_planet(p)])
	for i: int in range(_sim.captains, _sim.ships.size()):
		if _sim.ships[i].alive:
			start_.append(NetSync.pack_helper(_sim.ships[i]))
	for shot: ShotState in _sim.shots:
		start_.append(NetSync.pack_shot(shot))
	# Lo pendiente ya está incluido en este estado.
	_flush()
	players[who]["loaded"] = true
	_receive.rpc_id(peer, start_)
	_books.rpc_id(peer, NetSync.pack_books(_sim, who), [])


@rpc("authority", "reliable")
func _retry() -> void:
	if _sim != null:
		_loaded.rpc_id(1)


## El anfitrión espera a que carguen todos, hasta un límite.
func waiting(dt: float) -> bool:
	if not hosting or _waited >= LOAD_TIME:
		return false
	_waited += dt
	for i: int in range(1, players.size()):
		if players[i]["online"] and not players[i]["loaded"]:
			return true
	_waited = LOAD_TIME
	return false


## Anfitrión, antes de avanzar: aplica lo que pide cada persona.
func drive(dt: float) -> void:
	_second += dt
	if _second >= 1.0:
		_second = 0.0
		_orders.clear()
	for who: int in _inputs:
		var ship: ShipState = _sim.ships[who]
		var held: Dictionary = _inputs[who]
		held["age"] += dt
		# Sin noticias durante un segundo: suelta los mandos.
		var fresh: bool = held["age"] < 1.0 and ship.alive
		ship.thrust = held["thrust"] if fresh else Vector2.ZERO
		ship.boost = held["boost"] and fresh
		if fresh and ship.orbit < 0:
			ship.heading = held["heading"]
		if fresh and held["trigger"]:
			_sim.fire(ship, held["weapon"], held["aim"])


## Anfitrión, después de avanzar: reparte sucesos y estado.
func broadcast(dt: float) -> void:
	_flush()
	_fast += dt
	_slow += dt
	if _fast >= FAST:
		_fast = 0.0
		var fleet: PackedByteArray = NetSync.pack_fleet(_sim)
		_count += 1
		for who: int in _present():
			_move.rpc_id(players[who]["peer"], _count, fleet)
	if _slow >= SLOW:
		_slow = 0.0
		_turn = (_turn + 1) % 4
		for who: int in _present():
			var planets: Array[PackedFloat32Array] = []
			for p: PlanetState in _sim.planets:
				if p.id % 4 == _turn or p.id == _sim.ships[who].orbit:
					planets.append(NetSync.pack_planet(p))
			_books.rpc_id(players[who]["peer"], NetSync.pack_books(_sim, who), planets)


func _present() -> PackedInt32Array:
	var found: PackedInt32Array = []
	for i: int in range(1, players.size()):
		if players[i]["online"] and players[i]["loaded"]:
			found.append(i)
	return found


func _flush() -> void:
	if _events.is_empty():
		return
	for who: int in _present():
		# Los avisos personales solo van a su destinatario.
		var own: Array = _events.filter(func(e: Array) -> bool: return e[0] != &"notice" or e[1] == Rules.NONE or e[1] == who)
		if not own.is_empty():
			_receive.rpc_id(players[who]["peer"], own)
	_events.clear()


@rpc("authority", "reliable")
func _receive(events: Array) -> void:
	if _sim != null:
		for event: Variant in events:
			if event is Array:
				NetSync.apply_event(_sim, event)


@rpc("authority", "unreliable", "call_remote", 1)
func _move(count: int, fleet: PackedByteArray) -> void:
	if _sim != null and count > _seen:
		_seen = count
		NetSync.apply_fleet(_sim, fleet)


@rpc("authority", "reliable")
func _books(books: Array, planets: Array) -> void:
	if _sim == null:
		return
	NetSync.apply_books(_sim, books)
	for data: Variant in planets:
		if data is PackedFloat32Array:
			NetSync.apply_planet(_sim, data)


## Cliente: manda los mandos unas 30 veces por segundo.
func send_input(ship: ShipState, trigger: bool, weapon: int, aim: Vector2, dt: float) -> void:
	_fast += dt
	if _fast >= 0.033:
		_fast = 0.0
		_count += 1
		_steer.rpc_id(1, _count, ship.thrust, ship.heading, ship.boost, trigger, weapon, aim)


@rpc("any_peer", "unreliable", "call_remote", 1)
func _steer(count: int, thrust: Vector2, heading: float, boost: bool, trigger: bool, weapon: int, aim: Vector2) -> void:
	var who: int = _seat_of(multiplayer.get_remote_sender_id())
	if hosting and in_match and _sim != null and who >= 1 and players[who]["loaded"] and thrust.is_finite() and is_finite(heading) and aim.is_finite() and count > _inputs.get(who, {}).get("count", 0):
		_inputs[who] = {"thrust": thrust.limit_length(1.0), "heading": heading, "boost": boost, "trigger": trigger, "weapon": weapon, "aim": aim, "age": 0.0, "count": count}


func send_order(name_: StringName, args: Array, sound: StringName) -> void:
	_order.rpc_id(1, name_, args, sound)


@rpc("any_peer", "reliable")
func _order(name_: StringName, args: Array, sound: StringName) -> void:
	var peer: int = multiplayer.get_remote_sender_id()
	var who: int = _seat_of(peer)
	if not hosting or not in_match or _sim == null or who < 1 or not players[who]["loaded"]:
		return
	_orders[who] = _orders.get(who, 0) + 1
	if _orders[who] <= ORDERS_PER_SECOND:
		_answer.rpc_id(peer, _sim.order(who, name_, args), sound)


@rpc("authority", "reliable")
func _answer(done: bool, sound: StringName) -> void:
	answered.emit(done, sound)
