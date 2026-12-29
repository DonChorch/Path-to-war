class_name LobbyScreen
extends Control
## Crear una partida en red, unirse a una y esperar en la sala.

signal back

## Servicio que responde solo con la dirección desde la que se lo consulta.
const ASK_IP: String = "https://api.ipify.org"
const OPEN_TEXT: String = "Abrir el puerto en mi router (UPnP)"
const MODES: PackedStringArray = ["Todos contra todos", "Cooperativo"]
const PRIVATE_NOTE: String = "Pásalo solo a quienes quieras en la partida."
const PUBLIC_NOTE: String = "Está en la lista. Nadie entra sin que lo aceptes."
## Segundos entre dos búsquedas de salas.
const REST: float = 5.0
const DEVICES: PackedStringArray = ["PC", "Móvil"]
const DEVICE_ICONS: Array[StringName] = [&"pc", &"mobile"]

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
var _code: Label
var _rooms: VBoxContainer
var _refresh: Button
## Lo último que dio Epic: el filtro trabaja sobre esto, sin volver a preguntar.
var _cards: Array = []
var _search: LineEdit
var _device: OptionButton
var _back: Button
var _room_name: Label
var _privacy: OptionButton
var _cross: CheckButton
var _requests: VBoxContainer
var _ping: AudioStreamPlayer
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
var _goals: Button
var _goals_panel: GoalsPanel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	_build_entry()
	_build_room()
	_goals_panel = GoalsPanel.new()
	add_child(_goals_panel)


func open() -> void:
	show()
	if Net.link != null:
		_listen()
		Net.link.reopen()
		_show_room()
	else:
		_show_entry(last_error)
		# Las pruebas sin pantalla no contactan a Epic.
		if DisplayServer.get_name() != "headless" and not _refresh.disabled:
			_load_rooms()
	last_error = ""


## Vuelve a la partida en red que se cortó.
func rejoin() -> void:
	_invite.text = Settings.rejoin
	_on_join()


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
	var outer: VBoxContainer = Ui.dialog(_entry, "Multijugador", 980.0)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override(&"separation", 28)
	outer.add_child(halves)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 340.0
	halves.add_child(left)
	_title = _field(Settings.player_name, "Piloto", 16)
	_title.tooltip_text = "Los demás lo ven en la sala y sobre tu nave. No uses tu nombre real."
	left.add_child(Ui.row("Tu piloto", _title))
	_host = Ui.icon_button(&"globe", "Crear sala", "Por internet, con los servicios de Epic: sin abrir puertos ni instalar nada.\nNace privada. Epic recibe tu nombre de piloto y un identificador anónimo de este equipo.", _on_host_epic)
	left.add_child(_host)
	left.add_child(HSeparator.new())
	left.add_child(Ui.label("Tengo un código", &"LabelHeading"))
	var line := HBoxContainer.new()
	left.add_child(line)
	_invite = _field(Settings.last_invite, "K7QM-4XWP", Net.INVITE_MAX)
	_invite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_invite.tooltip_text = "El código de 8 signos que te pasó el anfitrión.\nEn red local o virtual, la invitación completa."
	# El código se lee mientras se escribe; una invitación larga queda oculta.
	_invite.secret = _invite.text.length() > 12
	_invite.text_changed.connect(func(text: String) -> void: _invite.secret = text.length() > 12)
	_invite.text_submitted.connect(func(_text: String) -> void: _on_join())
	line.add_child(_invite)
	line.add_child(Ui.button("Pegar", _on_paste))
	_join = Ui.icon_button(&"port", "Unirse", "", _on_join)
	left.add_child(_join)
	left.add_child(HSeparator.new())
	_host_lan = Ui.button("Sala en red local o virtual", _on_host)
	_host_lan.tooltip_text = "Sin Epic: para la misma casa o una red virtual como Radmin VPN."
	left.add_child(_host_lan)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(right)
	var head := HBoxContainer.new()
	right.add_child(head)
	var name_: Label = Ui.label("Salas abiertas", &"LabelHeading")
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_)
	_refresh = Ui.icon_button(&"refresh", "", "Buscar de nuevo", _load_rooms)
	head.add_child(_refresh)
	var filter := HBoxContainer.new()
	right.add_child(filter)
	filter.add_child(Ui.picture(&"search", 20.0, &"text_dim"))
	_search = _field("", "Nombre de la sala", 32)
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_text: String) -> void: _filter_rooms())
	filter.add_child(_search)
	_device = Ui.choice(["PC y móvil", "Solo PC", "Solo móvil"], 0, func(_i: int) -> void: _filter_rooms())
	_device.tooltip_text = "Desde qué equipo se creó la sala."
	_device.custom_minimum_size.x = 150.0
	filter.add_child(_device)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 286.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	right.add_child(scroll)
	_rooms = VBoxContainer.new()
	_rooms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rooms)
	_status = Ui.label("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 24.0
	outer.add_child(_status)
	_back = Ui.button("Volver", _on_back)
	outer.add_child(_back)


## Pide la lista a Epic. El botón descansa unos segundos entre usos.
func _load_rooms() -> void:
	_remember()
	_refresh.disabled = true
	_cards = []
	_say_rooms("Buscando salas…")
	var found: Array = await Net.find_rooms(get_tree())
	if not is_inside_tree():
		return
	_list_rooms(found[0], found[1])
	await get_tree().create_timer(REST).timeout
	if is_inside_tree():
		_refresh.disabled = false


func _list_rooms(cards: Array, problem: String) -> void:
	_cards = cards
	if cards.is_empty():
		_say_rooms(problem if problem != "" else "No hay salas abiertas.\nCrea una y hazla pública.")
	else:
		_filter_rooms()


func _filter_rooms() -> void:
	# Sin salas queda el aviso que ya está: buscando, vacía o con error.
	if _cards.is_empty():
		return
	var shown: Array = _cards.filter(func(card: Dictionary) -> bool: return Net.matches(card, _search.text, _device.selected - 1))
	if shown.is_empty():
		_say_rooms("Ninguna sala coincide con el filtro.")
		return
	_clear(_rooms)
	for card: Dictionary in shown:
		_rooms.add_child(_room_row(card))


func _say_rooms(text: String) -> void:
	_clear(_rooms)
	var line: Label = Ui.label(text, &"LabelDim")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.y = 120.0
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rooms.add_child(line)


func _clear(box: Container) -> void:
	for node: Node in box.get_children():
		box.remove_child(node)
		node.queue_free()


## La fila entera es un botón: se elige con ratón o teclado.
func _room_row(card: Dictionary) -> Button:
	var full: bool = card["HUMANS"] >= Rules.CAPTAINS
	var fits: bool = Net.fits(card)
	var device: String = DEVICES[card["PLATFORM"]]
	var entry: String = "Está llena." if full else "El anfitrión tiene que aceptarte."
	if not fits:
		entry = Net.ONLY_MOBILE if card["PLATFORM"] == 1 else Net.ONLY_PC
	var worlds: int = card["MAP"] * card["MAP"]
	var minutes: String = tr("%d min") % card["MINUTES"] if card["MINUTES"] > 0 else tr("Sin límite")
	var mode: String = tr(MODES[card["MODE"]])
	var row: Button = Ui.button("", func() -> void: _enter_by_code(card["code"]))
	row.custom_minimum_size.y = 58.0
	row.disabled = full or not fits
	row.tooltip_text = "%s\n%s\n%s\n%s" % [Net.room_name(card["NAME"]), tr("Creada desde: %s") % tr(device), tr("{0} · {1} mundos · {2} · {3} de {4} personas").format([mode, worlds, minutes, card["HUMANS"], Rules.CAPTAINS]), tr(entry)]
	var box := HBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	box.add_theme_constant_override(&"separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var face: TextureRect = Ui.portrait(42.0)
	face.texture = Catalog.RACES[card["RACE"]].portrait
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(face)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(Ui.label(Net.room_name(card["NAME"])))
	words.add_child(Ui.label("%s · %s" % [tr(device), mode], &"LabelDim"))
	box.add_child(words)
	box.add_child(Ui.picture(DEVICE_ICONS[card["PLATFORM"]], 18.0, &"text_dim"))
	for fact: Array in [[&"planet", str(worlds), 34.0], [&"clock", minutes, 72.0], [&"colonists", "%d/%d" % [card["HUMANS"], Rules.CAPTAINS], 30.0]]:
		box.add_child(Ui.picture(fact[0], 18.0, &"text_dim"))
		var value: Label = Ui.label(fact[1])
		value.custom_minimum_size.x = fact[2]
		box.add_child(value)
	var word: String = "Pedir entrar" if fits else ("Solo móvil" if card["PLATFORM"] == 1 else "Solo PC")
	var action: Label = Ui.label("Llena" if full else word, &"LabelDim" if row.disabled else &"Label")
	action.custom_minimum_size.x = 86.0
	action.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if not row.disabled:
		action.modulate = Palette.color(&"player")
	box.add_child(action)
	return row


func _build_room() -> void:
	_room = _page()
	var outer: VBoxContainer = Ui.dialog(_room, "", 980.0)
	var head := HBoxContainer.new()
	outer.add_child(head)
	_room_name = Ui.label("", &"LabelHeading")
	_room_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_room_name)
	_privacy = Ui.choice(["Privada", "Pública"], 0, func(i: int) -> void:
		Net.link.set_public(i == 1)
		_where.text = PUBLIC_NOTE if i == 1 else PRIVATE_NOTE)
	_privacy.set_item_icon(0, Ui.icon(&"lock"))
	_privacy.set_item_icon(1, Ui.icon(&"globe"))
	_privacy.add_theme_constant_override(&"icon_max_width", 18)
	_privacy.get_popup().add_theme_constant_override(&"icon_max_width", 18)
	_privacy.custom_minimum_size.x = 150.0
	_privacy.tooltip_text = "Privada: solo entra quien tiene el código.\nPública: cualquiera la ve en la lista y tú aceptas a cada persona."
	_cross = Ui.toggle("Juego cruzado", true, func(on: bool) -> void: Net.link.set_cross(on))
	_cross.tooltip_text = "Encendido: entran jugadores de PC y de móvil.\nApagado: solo quienes jueguen en el mismo tipo de equipo que el anfitrión. Quien ya entró se queda."
	head.add_child(_cross)
	head.add_child(_privacy)
	outer.add_child(HSeparator.new())
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override(&"separation", 28)
	outer.add_child(halves)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 460.0
	halves.add_child(left)
	_people = VBoxContainer.new()
	_people.custom_minimum_size.y = 6 * 44.0 + 5 * 8.0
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
	_note.custom_minimum_size.y = 40.0
	left.add_child(_note)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(right)
	_controls = [
		Ui.choice(MODES, 0, func(i: int) -> void: Net.link.set_option("alliance", i == 1)),
		Ui.choice(["0", "1", "2", "3", "4", "5"], 1, func(i: int) -> void: Net.link.set_option("bots", i)),
		Ui.choice(["Fácil", "Normal", "Difícil"], 1, func(i: int) -> void: Net.link.set_option("difficulty", i)),
		Ui.choice(["10 minutos", "20 minutos", "40 minutos", "Sin límite"], 2, func(i: int) -> void: Net.link.set_option("minutes", Net.MINUTES[i])),
		Ui.choice(["Chico: 16 mundos", "Medio: 36 mundos", "Grande: 64 mundos"], 2, func(i: int) -> void: Net.link.set_option("map", Rules.MAP_SIZES[i])),
		Ui.choice(MainMenu.FOG, 0, func(i: int) -> void: Net.link.set_option("fog", i == 1)),
	]
	for i: int in _controls.size():
		var option: HBoxContainer = Ui.row(["Modo", "Rivales de la IA", "Dificultad", "Duración", "Mapa", "Niebla de batalla"][i], _controls[i])
		option.add_child(Ui.picture([&"ally", &"enemy", &"target", &"clock", &"planet", &"guide"][i], 20.0, &"text_dim"))
		option.move_child(option.get_child(-1), 0)
		right.add_child(option)
	_controls[5].tooltip_text = MainMenu.FOG_HELP
	_goals = Ui.button("", func() -> void: _goals_panel.open(Net.link.plan(), _set_goals if Net.link.hosting else Callable(), _goals))
	right.add_child(_goals)
	right.add_child(HSeparator.new())
	_requests = VBoxContainer.new()
	right.add_child(_requests)
	_address = _field("", "dirección o dirección:puerto", 80)
	var row: Control = Ui.row("Dirección para tus amigos", _address)
	right.add_child(row)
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
	_code = Ui.label("", &"LabelTitle")
	_code.add_theme_font_size_override(&"font_size", 44)
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code.mouse_filter = Control.MOUSE_FILTER_PASS
	_code.tooltip_text = "Código para entrar a esta sala. Cambia si expulsas a alguien."
	right.add_child(_code)
	_copy = Ui.icon_button(&"copy", "", "", _on_copy)
	right.add_child(_copy)
	_where = Ui.label("", &"LabelDim")
	_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_where.custom_minimum_size.y = 36.0
	right.add_child(_where)
	_sharing = [row, _where, _ask, _open_port, _copy]
	var foot := HBoxContainer.new()
	outer.add_child(foot)
	foot.add_child(Ui.button("Salir de la sala", func() -> void: Net.link.leave()))
	_ready_button = Ui.icon_button(&"check", "", "", func() -> void: Net.link.set_ready(not Net.link.players[Net.link.seat]["ready"]))
	foot.add_child(_ready_button)
	_start = Ui.button("Despegar", func() -> void: Net.link.start())
	foot.add_child(_start)
	for button: Button in [_ready_button, _start]:
		button.custom_minimum_size.y = 44.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ping = AudioStreamPlayer.new()
	_ping.stream = Sfx.stream(&"alert")
	add_child(_ping)


## Un puesto de la sala: persona, IA o libre.
func _seat(picture: TextureRect, title: String, detail: String, color: Color) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 44.0
	line.add_theme_constant_override(&"separation", 12)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(picture)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	var name_: Label = Ui.label(title)
	name_.modulate = color
	name_.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	name_.clip_text = true
	words.add_child(name_)
	if detail != "":
		words.add_child(Ui.label(detail, &"LabelDim"))
	return line


func _show_people(net: Net) -> void:
	_clear(_people)
	for i: int in Rules.CAPTAINS:
		if i >= net.players.size():
			var bot: bool = i < net.players.size() + int(net.options["bots"])
			var empty: HBoxContainer = _seat(Ui.picture(&"upgrades" if bot else &"neutral", 40.0, &"text_dim"), tr("IA") if bot else tr("Libre"), "", Palette.color(&"text_dim"))
			empty.modulate.a = 0.8 if bot else 0.5
			_people.add_child(empty)
			continue
		var person: Dictionary = net.players[i]
		var face: TextureRect = Ui.portrait(42.0)
		face.texture = Catalog.RACES[person["race"]].portrait
		var line: HBoxContainer = _seat(face, person["name"] + (tr(" (tú)") if i == net.seat else ""), tr(Catalog.RACES[person["race"]].title) + (tr(" · anfitrión") if i == 0 else ""), Palette.captain(i))
		line.add_child(_device_picture(person))
		line.add_child(Ui.picture(&"check" if person["ready"] else &"clock", 18.0, &"energy" if person["ready"] else &"text_dim"))
		line.add_child(Ui.label("listo" if person["ready"] else "esperando", &"Label" if person["ready"] else &"LabelDim"))
		if i > 0 and net.hosting:
			line.add_child(Ui.icon_button(&"close", "", tr("Expulsar a %s") % person["name"], _on_kick.bind(i)))
		_people.add_child(line)


## Desde qué equipo juega.
func _device_picture(person: Dictionary) -> TextureRect:
	var picture: TextureRect = Ui.picture(DEVICE_ICONS[int(person["mobile"])], 18.0, &"text_dim")
	picture.tooltip_text = DEVICES[int(person["mobile"])]
	picture.mouse_filter = Control.MOUSE_FILTER_PASS
	return picture


func _show_requests(net: Net) -> void:
	_clear(_requests)
	for person: Dictionary in net.asking:
		var face: TextureRect = Ui.portrait(42.0)
		face.texture = Catalog.RACES[person["race"]].portrait
		var line: HBoxContainer = _seat(face, person["name"], "quiere entrar", Palette.color(&"mineral"))
		line.add_child(_device_picture(person))
		var yes: Button = Ui.icon_button(&"check", "Aceptar", "", net.answer.bind(person["peer"], true))
		yes.disabled = net.players.size() >= Rules.CAPTAINS
		line.add_child(yes)
		line.add_child(Ui.icon_button(&"close", "", tr("Rechazar a %s") % person["name"], net.answer.bind(person["peer"], false)))
		_requests.add_child(line)


## Al rehacer las filas se pierde el botón enfocado: el teclado sigue en «listo».
func _keep_focus() -> void:
	if is_visible_in_tree() and _room.visible and get_viewport().gui_get_focus_owner() == null:
		_ready_button.grab_focus()


func _race_note(index: int) -> String:
	return "%s %s" % [tr(Catalog.RACES[index].summary), ", ".join(MainMenu.perks(Catalog.RACES[index]))]


func _remember() -> void:
	Settings.player_name = Net.clean_name(_title.text) if _title.text.strip_edges() != "" else ""
	# Un código no reemplaza la última invitación: con ella se vuelve a una partida empezada.
	if Net.read_code(_invite.text) == "":
		Settings.last_invite = _invite.text.strip_edges()
	Settings.save_file()


func _on_paste() -> void:
	_invite.text = DisplayServer.clipboard_get().strip_edges().left(Net.INVITE_MAX)
	_invite.secret = _invite.text.length() > 12


func _on_host() -> void:
	_remember()
	var error: Error = Net.host(get_tree())
	if error != OK:
		_show_entry(tr("No se pudo crear: el puerto %d está ocupado.") % Net.PORT)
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
	_where.text = PRIVATE_NOTE
	_show_room()


func _busy(text: String) -> void:
	_status.text = text
	_lock_entry(true)


func _lock_entry(on: bool) -> void:
	for button: Button in [_join, _host, _host_lan]:
		button.disabled = on
	_rooms.visible = not on
	_back.text = "Cancelar" if on and Net.link != null else "Volver"


func _on_back() -> void:
	if Net.link != null:
		Net.link.leave()
	else:
		close()


func _enter_by_code(text: String) -> void:
	_invite.text = Net.show_code(text)
	_invite.secret = false
	_on_join()


func _on_join() -> void:
	_remember()
	var by_code: bool = Net.read_code(_invite.text) != ""
	if not by_code and not _invite.text.strip_edges().begins_with(Net.INVITE):
		_show_entry(tr("Revisa el código: son %d letras o números.") % Net.CODE_SIZE)
		return
	if by_code or Net.is_epic(Net.read_invite(Settings.last_invite)):
		_busy("Conectando con el anfitrión por Epic…")
		var problem: String = (await Net.join_code(get_tree(), _invite.text)) if by_code else (await Net.join_epic(get_tree(), Settings.last_invite))
		# El código deja en los ajustes la invitación que encontró.
		Settings.save_file()
		if not is_inside_tree():
			return
		if problem != "":
			_show_entry(problem)
		else:
			_listen()
			_busy("Conectando con el anfitrión por Epic…")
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
	Net.link.asked.connect(_ping.play)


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
	_where.text = tr("Tu IP pública es {0}. Para que entren, el UDP {1} debe llegar a este equipo.").format([address, Net.PORT])


func _on_copy() -> void:
	if Net.link.code != "":
		DisplayServer.clipboard_set(Net.show_code(Net.link.code))
		_where.text = "Código copiado. Pásalo solo a quienes quieras en la partida."
		return
	var text: String = Net.link.invite(_address.text)
	if Net.read_invite(text).is_empty():
		_where.text = "Escribe una dirección válida para tus amigos."
		return
	DisplayServer.clipboard_set(text)
	_where.text = "Invitación copiada. Envíala solo a quien quieras en la partida."


## Prefiere una red virtual: es la que sirve por internet.
func _suggest_address() -> void:
	var own: PackedStringArray = Net.own_addresses()
	_where.text = tr("Este equipo: %s") % ", ".join(own)
	for entry: String in own:
		var lower: String = entry.to_lower()
		if _address.text == "" or "radmin" in lower or "tailscale" in lower or "zerotier" in lower:
			_address.text = entry.get_slice(" ", 0)


func _show_entry(text: String) -> void:
	_entry.show()
	_room.hide()
	_goals_panel.hide()
	_status.text = text
	_lock_entry(false)
	_host.grab_focus()


func _show_room() -> void:
	var net: Net = Net.link
	if net.is_waiting:
		_busy("Esperando a que el anfitrión te acepte…")
		return
	if net.players.is_empty():
		# Volvió a una partida empezada: la lista llega cuando el anfitrión abra la sala.
		_show_entry("")
		_busy("Esperando a que el anfitrión vuelva a la sala…")
		return
	if _entry.visible or not _room.visible:
		_entry.hide()
		_room.show()
		_race.grab_focus()
	_show_people(net)
	_show_requests(net)
	_keep_focus.call_deferred()
	_room_name.text = Net.room_name(net.title)
	_privacy.visible = net.hosting and net.by_epic()
	_privacy.select(int(net.is_public))
	_cross.set_pressed_no_signal(net.cross)
	_cross.disabled = not net.hosting
	for i: int in 6:
		_controls[1].set_item_disabled(i, i + net.players.size() > Rules.CAPTAINS)
	_race.select(net.players[net.seat]["race"])
	_note.text = _race_note(_race.selected)
	_controls[0].select(int(net.options["alliance"]))
	_controls[1].select(clampi(net.options["bots"], 0, 5))
	_controls[2].select(clampi(net.options["difficulty"], 0, 2))
	_controls[3].select(maxi(Net.MINUTES.find(net.options["minutes"]), 0))
	_controls[4].select(maxi(Rules.MAP_SIZES.find(net.options["map"]), 0))
	_controls[5].select(int(net.options.get("fog") == true))
	for control: OptionButton in _controls:
		control.disabled = not net.hosting
	var plan: MatchConfig = net.plan()
	_goals.text = GoalsPanel.title(plan.goals)
	_goals_panel.show_config(plan)
	for control: Control in _sharing:
		control.visible = net.hosting and (not net.by_epic() or control in [_where, _copy])
	# Con la sala pública el código no alcanza para entrar: se ve la lista.
	_code.visible = net.hosting and net.code != "" and not net.is_public
	_code.text = Net.show_code(net.code)
	_copy.visible = net.hosting and (not net.is_public or net.code == "")
	_copy.disabled = net.coding != ""
	_copy.text = "Preparando la sala…" if net.coding != "" else ("Copiar código" if net.code != "" else "Copiar invitación")
	_copy.tooltip_text = "Epic no dio un código ni pudo publicar la sala: pasa la invitación completa." if net.by_epic() and net.code == "" and net.coding == "" else ""
	if net.hosting and not net.by_epic() and _address.text == "":
		_suggest_address()
	_start.disabled = not net.can_start()
	_ready_button.text = "Ya no estoy listo" if net.players[net.seat]["ready"] else "Estoy listo"
	if not net.all_ready():
		_start.text = tr("Faltan marcar listo: {0} de {1}").format([net.players.filter(func(p: Dictionary) -> bool: return not p["ready"]).size(), net.players.size()])
	else:
		_start.text = "Despegar" if net.hosting else "Esperando a que el anfitrión empiece…"


func _set_goals(goals: PackedInt32Array) -> void:
	Net.link.set_option("goals", goals)


func _on_kick(who: int) -> void:
	Net.link.kick(who)
	_where.text = "Expulsado. No puede volver con el código anterior." if Net.link.by_epic() else "Expulsado. La invitación anterior ya no sirve: copia una nueva si falta alguien."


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
