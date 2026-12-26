class_name CommsPanel
extends PanelContainer
## Pad de comunicaciones: misión secreta, esferas en curso y mensajes. Solo muestra y pide.

signal wanted(name: StringName, args: Array, sound: StringName)

const REFRESH: float = 0.25
const MESSAGES: int = 5

var sim: GameSim
var ship: ShipState
## Hay avisos sin leer.
var unread: bool = false
var _due: float = 0.0
var _head: Label
var _choice := VBoxContainer.new()
var _options: Array[Button] = []
var _option_texts: Array[Label] = []
var _quest := VBoxContainer.new()
var _icon: TextureRect
var _title: Label
var _text: Label
var _bar: ProgressBar
var _progress: Label
var _marks: Array[Label] = []
var _secret: Label
var _sphere_head: Label
var _spheres: Array[Label] = []
var _log := VBoxContainer.new()


func setup(game: GameSim) -> void:
	sim = game
	ship = sim.ships[sim.me]
	custom_minimum_size = Vector2(340.0, 0.0)
	var column := VBoxContainer.new()
	add_child(column)
	_head = Ui.label("Comunicaciones (T)", &"LabelHeading")
	column.add_child(_head)
	column.add_child(_choice)
	for i: int in 2:
		var option: Button = Ui.icon_button(&"target", "", "", func() -> void:
			get_viewport().gui_release_focus()
			wanted.emit(&"choose_quest", [i], &"click"))
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_choice.add_child(option)
		_options.append(option)
		_option_texts.append(_words(_choice, &"LabelDim"))
	column.add_child(_quest)
	var row := HBoxContainer.new()
	_icon = Ui.picture(&"target", 26.0, &"mineral")
	row.add_child(_icon)
	_title = Ui.label("")
	row.add_child(_title)
	_quest.add_child(row)
	_text = _words(_quest, &"LabelDim")
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 8.0
	_quest.add_child(_bar)
	_progress = _words(_quest)
	for i: int in 2:
		_marks.append(_words(_quest))
	_secret = Ui.label("Solo tú ves esta misión." if sim.sides == sim.captains else "Solo tu equipo ve esta misión.", &"LabelDim")
	column.add_child(_secret)
	_sphere_head = Ui.label("Esferas de Dyson", &"LabelHeading")
	column.add_child(_sphere_head)
	# Una esfera o un viaje por facción, como mucho.
	for i: int in sim.sides:
		_spheres.append(_words(column))
	column.add_child(Ui.label("Mensajes", &"LabelHeading"))
	column.add_child(_log)
	_log.add_child(Ui.label("Sin mensajes.", &"LabelDim"))
	hide()


func _words(box: Container, variation: StringName = &"") -> Label:
	var node: Label = Ui.label("", variation)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(node)
	return node


## Guarda un aviso con su hora. Los de alerta encienden el punto si el pad está cerrado.
func receive(text: String, kind: StringName) -> void:
	if _log.get_child_count() == 1 and _log.get_child(0).theme_type_variation == &"LabelDim":
		_log.get_child(0).free()
	var line: Label = _words(_log)
	line.text = "%s  %s" % [Ui.clock(floorf(sim.time)), text]
	line.modulate = Palette.color(kind)
	if _log.get_child_count() > MESSAGES:
		_log.get_child(0).free()
	unread = unread or (kind == &"alert" and not visible)


func _process(dt: float) -> void:
	_due -= dt
	if visible and _due <= 0.0:
		refresh()


## Progreso corto para el botón del HUD.
func brief() -> String:
	var quest: int = sim.quests[ship.side]
	if quest == Rules.NONE:
		return "" if sim.deals[ship.side * 2] == Rules.NONE else "elige"
	var goal: float = Secrets.goal(sim, ship.side, quest)
	return progress_text(sim.quest_now[ship.side], goal)


## «5/8» si son pocos; si no, en porcentaje.
static func progress_text(value: float, goal: float) -> String:
	return "%d/%d" % [value, goal] if goal < 100.0 else "%d %%" % mini(int(value * 100.0 / goal), 100)


func refresh() -> void:
	_due = REFRESH
	unread = false
	var side: int = ship.side
	var quest: int = sim.quests[side]
	var dealt: bool = sim.deals[side * 2] != Rules.NONE
	var leads: bool = ship.id == sim.head_of(side)
	_choice.visible = dealt and quest == Rules.NONE
	_quest.visible = quest != Rules.NONE
	_secret.visible = dealt
	if _choice.visible:
		_head.text = "Elige tu misión secreta: %s" % Ui.clock(maxf(Rules.QUEST_PICK_TIME - sim.time, 0.0))
		for i: int in 2:
			var option: int = sim.deals[side * 2 + i]
			_options[i].icon = Ui.icon(Secrets.LIST[option]["icon"])
			_options[i].text = Secrets.LIST[option]["title"]
			_options[i].disabled = not leads
			_options[i].tooltip_text = "" if leads else "Elige %s." % sim.side_title(side)
			_option_texts[i].text = _describe(option)
	else:
		_head.text = "Comunicaciones (T)"
	if _quest.visible:
		_show_quest(quest, sim.quest_now[side], Secrets.goal(sim, ship.side, quest))
	_show_spheres()


func _describe(quest: int) -> String:
	var text: String = (Secrets.LIST[quest]["text"] as String) % Ui.number(Secrets.goal(sim, ship.side, quest))
	if quest == Rules.Quest.NEMESIS:
		var each: int = Secrets.mark_minimum(sim)
		text = "Destruye %d naves entre %s y %s, y al menos %d de cada uno." % [int(Secrets.goal(sim, ship.side, quest)), _marked(0), _marked(1), each]
	return text


func _marked(i: int) -> String:
	var id: int = sim.marks[ship.side * 2 + i]
	return sim.captain_title(id) if id != Rules.NONE else "nadie"


func _show_quest(quest: int, value: float, goal: float) -> void:
	_icon.texture = Ui.icon(Secrets.LIST[quest]["icon"])
	_title.text = Secrets.LIST[quest]["title"]
	_text.text = _describe(quest)
	_bar.value = value / goal
	_progress.text = "%s / %s" % [Ui.number(value), Ui.number(goal)]
	var hold: float = Secrets.hold_time(quest)
	if hold > 0.0 and value >= goal:
		_progress.text += " · faltan %s" % Ui.clock(maxf(hold - sim.quest_hold[ship.side], 0.0))
	for i: int in 2:
		var id: int = sim.marks[ship.side * 2 + i]
		_marks[i].visible = quest == Rules.Quest.NEMESIS and id != Rules.NONE
		if _marks[i].visible:
			var gone: bool = sim.ships[id].eliminated
			_marks[i].text = "%s: %s" % [sim.captain_title(id), "fuera de la partida" if gone else "%d (mínimo %d)" % [sim.mark_kills[ship.side * 2 + i], Secrets.mark_minimum(sim)]]
			_marks[i].modulate = Palette.captain(id)


func _show_spheres() -> void:
	_sphere_head.visible = not sim.suns.is_empty()
	var lines: Array[Array] = []
	for sun: int in sim.suns.size():
		if sim.spheres[sun] != Rules.NONE:
			var stage: String = "gana en" if Dyson.built(sim, sun) >= 1.0 else "en obra, gana en"
			lines.append([sim.spheres[sun], "%s en %s: %s %s · %d %%" % [_builder(sim.spheres[sun]), Dyson.NAMES[sun], stage, Ui.clock(maxf(Dyson.left(sim, sun), 0.0)), ceili(sim.sphere_hp[sun] * 100.0 / Dyson.toughness(sim))]])
	for boat: ShipState in Dyson.voyages(sim):
		if lines.size() < _spheres.size():
			lines.append([boat.side, "%s viaja a %s: llega en %s" % [_builder(boat.side), Dyson.NAMES[boat.goal], Ui.clock(Dyson.arrival(sim, boat))]])
	for i: int in _spheres.size():
		_spheres[i].visible = i < lines.size() or (i == 0 and _sphere_head.visible)
		_spheres[i].modulate = Palette.captain(sim.head_of(lines[i][0])) if i < lines.size() else Palette.color(&"text_dim")
		_spheres[i].text = lines[i][1] if i < lines.size() else "Ninguna en curso. Se manda desde Flotas."


func _builder(side: int) -> String:
	return "Tu esfera" if side == ship.side else sim.side_title(side)


## Abre con el foco en el primer botón, o cierra.
func toggle() -> void:
	visible = not visible
	if visible:
		refresh()
		if _choice.visible and not _options[0].disabled:
			_options[0].grab_focus()
	else:
		get_viewport().gui_release_focus()
