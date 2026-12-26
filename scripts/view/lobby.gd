class_name Lobby
extends Control
## Crear una partida en red, unirse a una y esperar en la sala.

signal back

const OPEN_TEXT: String = "Abrir el puerto en mi router (UPnP)"

## Motivo del último corte, para mostrarlo al volver.
static var last_error: String = ""

var _entry: Control
var _room: Control
var _status: Label
var _title: LineEdit
var _address: LineEdit
var _key: LineEdit
var _join: Button
var _host: Button
var _people: VBoxContainer
var _race: OptionButton
var _controls: Array[OptionButton] = []
var _start: Button
var _note: Label
var _where: Label
var _open_port: Button
## Dirección de internet, si el router abrió el puerto.
var _public: String = ""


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
	column.add_child(Ui.row("Tu nombre", _title))
	_key = _field("", "opcional", 32)
	column.add_child(Ui.row("Clave de la partida", _key))
	column.add_child(Ui.label("Ser anfitrión", &"LabelHeading"))
	_host = Ui.button("Crear partida en este equipo", _on_host)
	column.add_child(_host)
	column.add_child(Ui.label("Unirse a un amigo", &"LabelHeading"))
	_address = _field(Settings.last_address, "por ejemplo 192.168.1.20", 64)
	_address.text_submitted.connect(func(_text: String) -> void: _on_join())
	column.add_child(Ui.row("Dirección del anfitrión", _address))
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
	_people.custom_minimum_size.y = 170.0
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
	]
	for i: int in 4:
		right.add_child(Ui.row(["Modo", "Rivales de la IA", "Dificultad", "Duración"][i], _controls[i]))
	_where = Ui.label("")
	_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_where)
	_open_port = Ui.button(OPEN_TEXT, _on_port_pressed)
	right.add_child(_open_port)
	_start = Ui.button("Despegar", func() -> void: Net.link.start())
	outer.add_child(_start)
	outer.add_child(Ui.button("Salir de la sala", func() -> void: Net.link.leave()))


func _race_note(index: int) -> String:
	return "%s %s" % [Catalog.RACES[index].summary, ", ".join(MainMenu.perks(Catalog.RACES[index]))]


func _remember() -> void:
	Settings.player_name = Net.clean_name(_title.text)
	Settings.last_address = _address.text.strip_edges()
	Settings.save_file()


func _on_host() -> void:
	_remember()
	var error: Error = Net.host(get_tree(), _key.text)
	if error != OK:
		_show_entry("No se pudo crear: el puerto %d está ocupado." % Net.PORT)
		return
	_listen()
	_public = ""
	_open_port.text = OPEN_TEXT
	_open_port.disabled = false
	_where.text = _addresses("")
	_show_room()


func _on_join() -> void:
	_remember()
	if Settings.last_address == "":
		_show_entry("Escribe la dirección que te pasó el anfitrión.")
		return
	if Net.join(get_tree(), Settings.last_address, _key.text) != OK:
		_show_entry("Esa dirección no es válida.")
		return
	_listen()
	_join.disabled = true
	_host.disabled = true
	_status.text = "Conectando con %s…" % Settings.last_address


func _listen() -> void:
	Net.link.lobby_changed.connect(_show_room)
	Net.link.closed.connect(_on_closed)
	Net.link.port_opened.connect(_on_port_opened)


func _on_closed(reason: String) -> void:
	if is_inside_tree():
		_show_entry(reason)


func _on_port_pressed() -> void:
	if _public != "":
		DisplayServer.clipboard_set(_public)
		return
	_open_port.disabled = true
	_open_port.text = "Consultando al router…"
	Net.open_port()


func _on_port_opened(address: String, error: String) -> void:
	_open_port.disabled = false
	_public = address if error == "" else ""
	_open_port.text = OPEN_TEXT if error != "" else "Copiar dirección para internet"
	_where.text = _addresses(error if error != "" else "Internet: %s" % address)


func _addresses(extra: String) -> String:
	return "Tus amigos escriben una de estas direcciones:\n%s%s" % ["\n".join(Net.own_addresses()), "" if extra == "" else "\n" + extra]


func _show_entry(text: String) -> void:
	_entry.show()
	_room.hide()
	_status.text = text
	_join.disabled = false
	_host.disabled = false
	_host.grab_focus()


func _show_room() -> void:
	var net: Net = Net.link
	if net.players.is_empty():
		# Volvió a una partida empezada: la lista llega cuando el anfitrión abra la sala.
		_show_entry("Esperando a que el anfitrión vuelva a la sala…")
		_join.disabled = true
		_host.disabled = true
		return
	if _entry.visible or not _room.visible:
		_entry.hide()
		_room.show()
		_race.grab_focus()
	for node: Node in _people.get_children():
		node.queue_free()
	for i: int in net.players.size():
		var line: Label = Ui.label("%s, %s%s" % [net.players[i]["name"], Catalog.RACES[net.players[i]["race"]].title, " (anfitrión)" if i == 0 else ""])
		line.modulate = Palette.captain(i)
		_people.add_child(line)
	for i: int in 6:
		_controls[1].set_item_disabled(i, i + net.players.size() > Rules.CAPTAINS)
	_race.select(net.players[net.seat]["race"])
	_note.text = _race_note(_race.selected)
	_controls[0].select(int(net.options["alliance"]))
	_controls[1].select(clampi(net.options["bots"], 0, 5))
	_controls[2].select(clampi(net.options["difficulty"], 0, 2))
	_controls[3].select(maxi([10, 20, 40, 0].find(net.options["minutes"]), 0))
	for control: OptionButton in _controls:
		control.disabled = not net.hosting
	_open_port.visible = net.hosting
	if net.hosting and _where.text == "":
		_where.text = _addresses("")
	elif not net.hosting:
		_where.text = ""
	_start.disabled = not net.can_start()
	_start.text = "Despegar" if net.hosting else "Esperando a que el anfitrión empiece…"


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
