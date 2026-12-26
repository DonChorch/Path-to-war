class_name LobbyScreen
extends Control
## Crear una partida en red, unirse a una y esperar en la sala.

signal back

## Servicio que responde solo con la dirección desde la que se lo consulta.
const ASK_IP: String = "https://api.ipify.org"
const OPEN_TEXT: String = "Abrir el puerto en mi router (UPnP)"

## Motivo del último corte, para mostrarlo al volver.
static var last_error: String = ""

var _entry: Control
var _room: Control
var _status: Label
var _title: LineEdit
var _invite: LineEdit
## Dirección que va en la invitación.
var _address: LineEdit
var _copy: Button
var _ask: Button
var _web: HTTPRequest
var _sharing: Array[Control] = []
var _join: Button
var _host: Button
var _host_lan: Button
var _people: VBoxContainer
var _race: OptionButton
var _controls: Array[OptionButton] = []
var _start: Button
var _ready_button: Button
var _note: Label
var _where: Label
var _open_port: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	_build_entry()
	_build_room()


func open() -> void:
	show()
	if Net.link != null:
		_listen()
		Net.link.reopen()
		_show_room()
	else:
		_show_entry(last_error)
	last_error = ""


func _page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(page)
	return page


func _field(text: String, hint: String, length: int) -> LineEdit:
	var field := LineEdit.new()
	field.text = text
	field.placeholder_text = hint
	field.max_length = length
	return field


func _build_entry() -> void:
	_entry = _page()
	var column: VBoxContainer = Ui.dialog(_entry, "Multijugador", 520.0)
	_title = _field(Settings.player_name, "Piloto", 16)
	column.add_child(Ui.row("Nombre de tu piloto", _title))
	column.add_child(Ui.label("Ser anfitrión", &"LabelHeading"))
	_host = Ui.button("Crear partida por internet", _on_host_epic)
	_host.tooltip_text = "Conecta por los servicios de Epic, sin abrir puertos ni instalar nada.\nEpic recibe tu nombre de piloto y un identificador anónimo de este equipo."
	column.add_child(_host)
	_host_lan = Ui.button("Crear partida en red local o virtual", _on_host)
	column.add_child(_host_lan)
	column.add_child(Ui.label("Unirse a un amigo", &"LabelHeading"))
	_invite = _field(Settings.last_invite, "pega aquí el texto", Net.INVITE_MAX)
	# Oculta: quien vea la pantalla no puede copiarla.
	_invite.secret = true
	_invite.text_submitted.connect(func(_text: String) -> void: _on_join())
	column.add_child(Ui.row("Invitación", _invite))
	column.add_child(Ui.button("Pegar invitación", func() -> void: _invite.text = DisplayServer.clipboard_get().strip_edges().left(Net.INVITE_MAX)))
	_join = Ui.button("Unirse", _on_join)
	column.add_child(_join)
	_status = Ui.label("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	column.add_child(Ui.button("Volver", close))


func _build_room() -> void:
	_room = _page()
	var outer: VBoxContainer = Ui.dialog(_room, "Sala", 860.0)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override(&"separation", 28)
	outer.add_child(halves)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 380.0
	halves.add_child(left)
	left.add_child(Ui.label("Pilotos", &"LabelHeading"))
	_people = VBoxContainer.new()
	_people.custom_minimum_size.y = 212.0
	left.add_child(_people)
	var races: PackedStringArray = []
	for race: RaceDef in Catalog.RACES:
		races.append(race.title)
	_race = Ui.choice(races, Settings.race, func(i: int) -> void:
		_note.text = _race_note(i)
		Net.link.pick_race(i))
	left.add_child(Ui.row("Tu raza", _race))
	_note = Ui.label(_race_note(Settings.race), &"LabelDim")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = 56.0
	left.add_child(_note)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(right)
	right.add_child(Ui.label("Partida", &"LabelHeading"))
	_controls = [
		Ui.choice(["Todos contra todos", "Cooperativo"], 0, func(i: int) -> void: Net.link.set_option("alliance", i == 1)),
		Ui.choice(["0", "1", "2", "3", "4", "5"], 1, func(i: int) -> void: Net.link.set_option("bots", i)),
		Ui.choice(["Fácil", "Normal", "Difícil"], 1, func(i: int) -> void: Net.link.set_option("difficulty", i)),
		Ui.choice(["10 minutos", "20 minutos", "40 minutos", "Sin límite"], 2, func(i: int) -> void: Net.link.set_option("minutes", [10, 20, 40, 0][i])),
		Ui.choice(["Chico: 16 mundos", "Medio: 36 mundos", "Grande: 64 mundos"], 2, func(i: int) -> void: Net.link.set_option("map", Rules.MAP_SIZES[i])),
	]
	for i: int in _controls.size():
		right.add_child(Ui.row(["Modo", "Rivales de la IA", "Dificultad", "Duración", "Mapa"][i], _controls[i]))
	_address = _field("", "dirección o dirección:puerto", 80)
	var row: Control = Ui.row("Dirección para tus amigos", _address)
	right.add_child(row)
	_where = Ui.label("", &"LabelDim")
	_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_where)
	_ask = Ui.button("Mostrar mi IP pública y usarla", _on_ask)
	right.add_child(_ask)
	_web = HTTPRequest.new()
	_web.timeout = 8.0
	_web.max_redirects = 0
	_web.body_size_limit = 256
	_web.request_completed.connect(_on_ip)
	add_child(_web)
	_open_port = Ui.button(OPEN_TEXT, _on_port_pressed)
	right.add_child(_open_port)
	_copy = Ui.button("Copiar invitación", _on_copy)
	right.add_child(_copy)
	_sharing = [row, _where, _ask, _open_port, _copy]
	_ready_button = Ui.button("", func() -> void: Net.link.set_ready(not Net.link.players[Net.link.seat]["ready"]))
	outer.add_child(_ready_button)
	_start = Ui.button("Despegar", func() -> void: Net.link.start())
	outer.add_child(_start)
	outer.add_child(Ui.button("Salir de la sala", func() -> void: Net.link.leave()))


func _race_note(index: int) -> String:
	return "%s %s" % [Catalog.RACES[index].summary, ", ".join(MainMenu.perks(Catalog.RACES[index]))]


func _remember() -> void:
	Settings.player_name = Net.clean_name(_title.text)
	Settings.last_invite = _invite.text.strip_edges()
	Settings.save_file()


func _on_host() -> void:
	_remember()
	var error: Error = Net.host(get_tree())
	if error != OK:
		_show_entry("No se pudo crear: el puerto %d está ocupado." % Net.PORT)
		return
	_listen()
	_open_port.text = OPEN_TEXT
	_open_port.disabled = false
	_address.text = ""
	_where.text = ""
	_show_room()


func _on_host_epic() -> void:
	_remember()
	_busy("Conectando con Epic…")
	var problem: String = await Net.host_epic(get_tree())
	if not is_inside_tree():
		return
	if problem != "":
		_show_entry(problem)
		return
	_listen()
	_where.text = "Copia la invitación y pásala solo a quienes quieras en la partida."
	_show_room()


func _busy(text: String) -> void:
	_status.text = text
	for button: Button in [_join, _host, _host_lan]:
		button.disabled = true


func _on_join() -> void:
	_remember()
	if Net.is_epic(Net.read_invite(Settings.last_invite)):
		_busy("Conectando con el anfitrión por Epic…")
		var problem: String = await Net.join_epic(get_tree(), Settings.last_invite)
		if not is_inside_tree():
			return
		if problem != "":
			_show_entry(problem)
		else:
			_listen()
		return
	if Net.join(get_tree(), Settings.last_invite) != OK:
		_show_entry("Eso no es una invitación completa. Copia de nuevo todo el texto que te pasó el anfitrión.")
		return
	_listen()
	_busy("Conectando con el anfitrión…")


func _listen() -> void:
	Net.link.lobby_changed.connect(_show_room)
	Net.link.closed.connect(_on_closed)
	Net.link.port_opened.connect(_on_port_opened)


func _on_closed(reason: String) -> void:
	if is_inside_tree():
		_show_entry(reason)


func _on_port_pressed() -> void:
	_open_port.disabled = true
	_open_port.text = "Consultando al router…"
	Net.open_port()


func _on_port_opened(address: String, error: String) -> void:
	_open_port.disabled = false
	_open_port.text = OPEN_TEXT
	if error == "":
		_address.text = address
	_where.text = error if error != "" else "Puerto abierto. Ya puedes copiar la invitación para internet."


## Solo consulta cuando se pide: el servicio ve la dirección de quien pregunta.
func _on_ask() -> void:
	_ask.disabled = true
	_where.text = "Consultando…"
	if _web.request(ASK_IP) != OK:
		_on_ip(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _on_ip(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_ask.disabled = false
	var address: String = Net.read_public(body.get_string_from_ascii()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else ""
	if address == "":
		_where.text = "No se pudo averiguar tu IP pública. Prueba de nuevo o escríbela a mano."
		return
	_address.text = address
	_where.text = "Tu IP pública es %s. Para que entren, el UDP %d debe llegar a este equipo." % [address, Net.PORT]


func _on_copy() -> void:
	var text: String = Net.link.invite(_address.text)
	if Net.read_invite(text).is_empty():
		_where.text = "Escribe una dirección válida para tus amigos."
		return
	DisplayServer.clipboard_set(text)
	_where.text = "Invitación copiada. Envíala solo a quien quieras en la partida."


## Prefiere una red virtual: es la que sirve por internet.
func _suggest_address() -> void:
	var own: PackedStringArray = Net.own_addresses()
	_where.text = "Este equipo: " + ", ".join(own)
	for entry: String in own:
		var lower: String = entry.to_lower()
		if _address.text == "" or "radmin" in lower or "tailscale" in lower or "zerotier" in lower:
			_address.text = entry.get_slice(" ", 0)


func _show_entry(text: String) -> void:
	_entry.show()
	_room.hide()
	_status.text = text
	for button: Button in [_join, _host, _host_lan]:
		button.disabled = false
	_host.grab_focus()


func _show_room() -> void:
	var net: Net = Net.link
	if net.players.is_empty():
		# Volvió a una partida empezada: la lista llega cuando el anfitrión abra la sala.
		_show_entry("")
		_busy("Esperando a que el anfitrión vuelva a la sala…")
		return
	if _entry.visible or not _room.visible:
		_entry.hide()
		_room.show()
		_race.grab_focus()
	for node: Node in _people.get_children():
		node.queue_free()
	for i: int in net.players.size():
		var line: Label = Ui.label("%s, %s%s" % [net.players[i]["name"], Catalog.RACES[net.players[i]["race"]].title, " (anfitrión)" if i == 0 else ""])
		line.clip_text = true
		line.modulate = Palette.captain(i)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var person := HBoxContainer.new()
		var face: TextureRect = Ui.portrait(32.0)
		face.texture = Catalog.RACES[net.players[i]["race"]].portrait
		person.add_child(face)
		person.add_child(line)
		person.add_child(Ui.label("✓ listo" if net.players[i]["ready"] else "esperando", &"Label" if net.players[i]["ready"] else &"LabelDim"))
		if i > 0 and net.hosting:
			person.add_child(Ui.button("Expulsar", _on_kick.bind(i)))
		_people.add_child(person)
	for i: int in 6:
		_controls[1].set_item_disabled(i, i + net.players.size() > Rules.CAPTAINS)
	_race.select(net.players[net.seat]["race"])
	_note.text = _race_note(_race.selected)
	_controls[0].select(int(net.options["alliance"]))
	_controls[1].select(clampi(net.options["bots"], 0, 5))
	_controls[2].select(clampi(net.options["difficulty"], 0, 2))
	_controls[3].select(maxi([10, 20, 40, 0].find(net.options["minutes"]), 0))
	_controls[4].select(maxi(Rules.MAP_SIZES.find(net.options["map"]), 0))
	for control: OptionButton in _controls:
		control.disabled = not net.hosting
	for control: Control in _sharing:
		control.visible = net.hosting and (not net.by_epic() or control in [_where, _copy])
	if net.hosting and not net.by_epic() and _address.text == "":
		_suggest_address()
	_start.disabled = not net.can_start()
	_ready_button.text = "Ya no estoy listo" if net.players[net.seat]["ready"] else "Estoy listo"
	if not net.all_ready():
		_start.text = "Faltan marcar listo: %d de %d" % [net.players.filter(func(p: Dictionary) -> bool: return not p["ready"]).size(), net.players.size()]
	else:
		_start.text = "Despegar" if net.hosting else "Esperando a que el anfitrión empiece…"


func _on_kick(who: int) -> void:
	Net.link.kick(who)
	_where.text = "Expulsado. La invitación anterior ya no sirve: copia una nueva si falta alguien."


func close() -> void:
	hide()
	back.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if Net.link != null:
			Net.link.leave()
		else:
			close()
