class_name CommsPanel
extends PanelContainer
## Panel de la misión secreta: elegirla, seguir su avance, las esferas en curso y los mensajes. Solo muestra y pide.

signal wanted(name: StringName, args: Array, sound: StringName)

const REFRESH: float = 0.25
const MESSAGES: int = 5
const WIDE: float = 340.0
const CARD := Vector2(300.0, 122.0)
## Hasta esta meta se dibuja una casilla por unidad.
const MOST_PIPS: int = 15

var sim: GameSim
var ship: ShipState
## Hay avisos sin leer.
var unread: bool = false
## Alto disponible: los mensajes más viejos que no entran se esconden.
var tall: float = INF
var _due: float = 0.0
var _head: Label
var _choice := VBoxContainer.new()
var _options: Array[Button] = []
## Medalla y textos de cada carta.
var _cards: Array[Dictionary] = []
var _countdown: ProgressBar
var _late: Label
var _quest := VBoxContainer.new()
var _medal := Medal.new(76.0)
var _title: Label
var _progress: Label
var _pips := HBoxContainer.new()
var _text: Label
var _tip: Label
## Un renglón por rival marcado.
var _marks: Array[Dictionary] = []
var _secret: Label
var _sphere_head: Label
var _spheres: Array[Label] = []
var _log_head: Label
var _log := VBoxContainer.new()


## Ícono de la misión dentro de un anillo que se llena con el avance.
class Medal extends Control:
	var icon: StringName = &"target"
	var value: float = 0.0
	var color: Color = Palette.color(&"player")

	func _init(side: float) -> void:
		custom_minimum_size = Vector2(side, side)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_quest(quest: int, part: float, tint: StringName) -> void:
		icon = Secrets.LIST[quest]["icon"]
		value = clampf(part, 0.0, 1.0)
		color = Palette.color(tint)
		queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size / 2.0
		var radius: float = custom_minimum_size.x / 2.0
		draw_circle(center, radius, Palette.color(&"space", 0.9))
		draw_circle(center, radius - 7.0, Color(color, 0.14))
		draw_arc(center, radius - 3.0, 0.0, TAU, 64, Color(color, 0.28), 4.0, true)
		if value > 0.0:
			draw_arc(center, radius - 3.0, -PI / 2.0, -PI / 2.0 + TAU * value, 64, color, 5.0, true)
		var side := Vector2.ONE * radius * 0.95
		draw_texture_rect(Ui.icon(icon), Rect2(center - side / 2.0, side), false, color)


func setup(game: GameSim) -> void:
	sim = game
	ship = sim.ships[sim.me]
	var column := VBoxContainer.new()
	add_child(column)
	_head = Ui.label("", &"LabelHeading")
	column.add_child(_head)
	column.add_child(_choice)
	column.add_child(_quest)
	_build_choice()
	_build_quest()
	_secret = _words(column, &"LabelDim")
	_secret.text = _prize()
	_sphere_head = Ui.label("Esferas de Dyson", &"LabelDim")
	column.add_child(_sphere_head)
	# Una esfera o un viaje por facción, como mucho.
	for i: int in sim.sides:
		_spheres.append(_words(column))
	_log_head = Ui.label("Mensajes", &"LabelDim")
	column.add_child(_log_head)
	column.add_child(_log)
	hide()


## ¿Comparto la misión con otros capitanes?
func _teamed() -> bool:
	return range(sim.captains).any(func(i: int) -> bool: return i != ship.id and sim.ships[i].side == ship.side)


func _prize() -> String:
	return "Cúmplanla y gana tu equipo. Los rivales no la ven." if _teamed() else "Cúmplela y ganas la partida. Tus rivales no la ven."


func _build_choice() -> void:
	var intro: Label = Ui.label(_prize())
	intro.modulate = Palette.color(&"mineral")
	_choice.add_child(intro)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	_choice.add_child(row)
	for i: int in 2:
		var option: Button = Ui.button("", func() -> void:
			get_viewport().gui_release_focus()
			wanted.emit(&"choose_quest", [i], &"click"))
		option.custom_minimum_size = CARD
		row.add_child(option)
		_options.append(option)
		var inside := HBoxContainer.new()
		inside.add_theme_constant_override(&"separation", 14)
		inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
		option.add_child(inside)
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
		var medal := Medal.new(72.0)
		inside.add_child(medal)
		var words := VBoxContainer.new()
		words.add_theme_constant_override(&"separation", 3)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_child(words)
		var title: Label = Ui.label("", &"LabelHeading")
		words.add_child(title)
		_cards.append({"medal": medal, "title": title, "text": _bright(words), "tip": _words(words, &"LabelDim")})
	_countdown = ProgressBar.new()
	_countdown.show_percentage = false
	_countdown.step = 0.01
	_countdown.max_value = Rules.QUEST_PICK_TIME
	_countdown.custom_minimum_size.y = 6.0
	_choice.add_child(_countdown)
	_late = Ui.label("", &"LabelDim")
	_choice.add_child(_late)


func _build_quest() -> void:
	_quest.add_theme_constant_override(&"separation", 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	_quest.add_child(row)
	row.add_child(_medal)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	_title = Ui.label("")
	_title.modulate = Palette.color(&"player")
	words.add_child(_title)
	_progress = Ui.label("", &"LabelHeading")
	words.add_child(_progress)
	_pips.add_theme_constant_override(&"separation", 3)
	words.add_child(_pips)
	_text = _bright(_quest)
	_tip = _words(_quest, &"LabelDim")
	for i: int in 2:
		var line := HBoxContainer.new()
		_quest.add_child(line)
		var face: TextureRect = Ui.portrait(34.0)
		line.add_child(face)
		var name_: Label = Ui.label("")
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_)
		var count: Label = Ui.label("")
		line.add_child(count)
		_marks.append({"line": line, "face": face, "name": name_, "count": count})


func _words(box: Container, variation: StringName = &"") -> Label:
	var node: Label = Ui.label("", variation)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(node)
	return node


## Texto chico que se lee tan bien como el normal.
func _bright(box: Container) -> Label:
	var node: Label = _words(box, &"LabelDim")
	node.add_theme_color_override(&"font_color", Palette.color(&"text", 0.88))
	return node


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and sim != null:
		for line: Label in _log.get_children():
			_write(line)


func _write(line: Label) -> void:
	var told: Array = line.get_meta(&"notice")
	line.text = "%s  %s" % [told[0], Hud.say(sim, Notices.TEXT[told[1]], told[2])]


## Guarda un aviso con su hora. Los de alerta encienden el punto si el panel está cerrado.
func receive(key: StringName, args: Dictionary, kind: StringName) -> void:
	var line: Label = _words(_log)
	line.set_meta(&"notice", [Ui.clock(floorf(sim.time)), key, args])
	_write(line)
	line.modulate = Palette.color(kind)
	if _log.get_child_count() > MESSAGES:
		_log.get_child(0).free()
	unread = unread or (kind == &"alert" and not visible)


func _process(dt: float) -> void:
	_due -= dt
	if visible and _due <= 0.0:
		refresh()


## Misión y avance, para el botón del HUD.
func brief() -> String:
	var quest: int = sim.quests[ship.side]
	if quest == Rules.NONE:
		return tr("Elige tu misión") if choosing() else tr("Mensajes")
	var goal: float = Secrets.goal(sim, ship.side, quest)
	var hold: float = Secrets.hold_time(quest)
	var state: String = progress_text(sim.quest_now[ship.side], goal)
	if hold > 0.0 and sim.quest_now[ship.side] >= goal:
		state = tr("aguanta %s") % Ui.clock(maxf(hold - sim.quest_hold[ship.side], 0.0))
	return "%s  %s" % [tr(Secrets.LIST[quest]["title"]), state]


## Avance de la misión, de 0 a 1. Reteniendo, el tiempo que ya aguantaste.
func part() -> float:
	var quest: int = sim.quests[ship.side]
	if quest == Rules.NONE:
		return 0.0
	var done: float = sim.quest_now[ship.side] / Secrets.goal(sim, ship.side, quest)
	var hold: float = Secrets.hold_time(quest)
	return clampf(sim.quest_hold[ship.side] / hold if hold > 0.0 and done >= 1.0 else done, 0.0, 1.0)


## «5/8» si son pocos; si no, en porcentaje.
static func progress_text(value: float, goal: float) -> String:
	return "%d/%d" % [value, goal] if goal < 100.0 else TranslationServer.translate("%d %%") % mini(int(value * 100.0 / goal), 100)


## ¿Falta elegir la misión?
func choosing() -> bool:
	return sim.deals[ship.side * 2] != Rules.NONE and sim.quests[ship.side] == Rules.NONE


func refresh() -> void:
	_due = REFRESH
	unread = false
	var quest: int = sim.quests[ship.side]
	var pick: bool = choosing()
	custom_minimum_size.x = CARD.x * 2.0 + 44.0 if pick else WIDE
	_choice.visible = pick
	_quest.visible = quest != Rules.NONE
	_secret.visible = _quest.visible
	_log.visible = not pick and _log.get_child_count() > 0
	_log_head.visible = _log.visible
	_head.text = "Elige tu misión secreta" if pick else ("Misión secreta (T)" if _quest.visible else "Comunicaciones (T)")
	if pick:
		_show_choice()
	elif _quest.visible:
		_show_quest(quest, sim.quest_now[ship.side], Secrets.goal(sim, ship.side, quest))
	_show_spheres(pick)
	if _log.visible:
		_fit_log()


func _fit_log() -> void:
	for line: Label in _log.get_children():
		line.show()
	for line: Label in _log.get_children():
		if get_combined_minimum_size().y <= tall:
			return
		line.hide()
	_log_head.hide()
	_log.hide()


func _show_choice() -> void:
	var leads: bool = ship.id == sim.head_of(ship.side)
	var left: float = maxf(Rules.QUEST_PICK_TIME - sim.time, 0.0)
	_countdown.value = left
	_late.text = (tr("Si no eliges en {time}, te toca la primera.") if leads else tr("Elige {who}. Si no lo hace en {time}, les toca la primera.")).format({"who": Hud.faction_name(sim, ship.side), "time": Ui.clock(left)})
	for i: int in 2:
		var quest: int = sim.deals[ship.side * 2 + i]
		var card: Dictionary = _cards[i]
		_options[i].disabled = not leads
		(card["medal"] as Medal).show_quest(quest, 0.0, &"player")
		(card["title"] as Label).text = Secrets.LIST[quest]["title"]
		(card["text"] as Label).text = _describe(quest)
		(card["tip"] as Label).text = _advice(quest)


func _describe(quest: int) -> String:
	var goal: int = int(Secrets.goal(sim, ship.side, quest))
	if quest == Rules.Quest.NEMESIS:
		return tr("Destruye {0} naves entre {1} y {2}.").format([goal, _marked(0), _marked(1)])
	if goal == 1 and Secrets.LIST[quest].has("one"):
		return tr(Secrets.LIST[quest]["one"])
	return tr(Secrets.LIST[quest]["text"]) % Ui.number(goal)


func _advice(quest: int) -> String:
	if quest == Rules.Quest.NEMESIS:
		return tr("Al menos %d de cada uno.") % Secrets.mark_minimum(sim)
	if quest == Rules.Quest.MAGNATE and _teamed():
		return tr("Debe tenerlos un solo capitán. Si destruyen su nave, pierde un cuarto.")
	return tr(Secrets.LIST[quest]["tip"])


func _marked(i: int) -> String:
	var id: int = sim.marks[ship.side * 2 + i]
	return Hud.captain_name(sim, id) if id != Rules.NONE else tr("nadie")


func _show_quest(quest: int, value: float, goal: float) -> void:
	var hold: float = Secrets.hold_time(quest)
	var held: float = sim.quest_hold[ship.side]
	var holding: bool = hold > 0.0 and value >= goal
	var tint: StringName = &"energy" if holding else &"player"
	# Reteniendo, el anillo cuenta el tiempo que ya aguantaste.
	_medal.show_quest(quest, held / hold if holding else value / goal, tint)
	_title.text = Secrets.LIST[quest]["title"]
	_progress.text = tr("Aguanta %s") % Ui.clock(maxf(hold - held, 0.0)) if holding else "%s / %s" % [Ui.number(value), Ui.number(goal)]
	_progress.modulate = Palette.color(&"energy" if holding else &"text")
	_text.text = _describe(quest)
	_tip.text = _advice(quest)
	_pips.visible = goal <= MOST_PIPS and not holding
	if _pips.visible:
		_show_pips(int(value), int(goal))
	for i: int in 2:
		_show_mark(i, quest == Rules.Quest.NEMESIS)
	if quest == Rules.Quest.NEMESIS:
		# Las caras de abajo ya dicen quiénes son.
		_text.text = tr("Destruye %d naves entre estos dos rivales.") % int(goal)


func _show_pips(done: int, goal: int) -> void:
	while _pips.get_child_count() < goal:
		var pip := ColorRect.new()
		pip.custom_minimum_size.y = 7.0
		pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pips.add_child(pip)
	for i: int in _pips.get_child_count():
		var pip: ColorRect = _pips.get_child(i)
		pip.visible = i < goal
		pip.color = Palette.color(&"player" if i < done else &"border")


func _show_mark(i: int, hunted: bool) -> void:
	var id: int = sim.marks[ship.side * 2 + i]
	var row: Dictionary = _marks[i]
	(row["line"] as Control).visible = hunted and id != Rules.NONE
	if not hunted or id == Rules.NONE:
		return
	var gone: bool = sim.ships[id].eliminated
	var missing: int = Secrets.mark_minimum(sim) - sim.mark_kills[ship.side * 2 + i]
	(row["face"] as TextureRect).texture = sim.ships[id].race.portrait
	(row["name"] as Label).text = Hud.captain_name(sim, id)
	(row["name"] as Label).modulate = Palette.captain(id)
	var count: Label = row["count"]
	count.text = tr("fuera") if gone else (tr("listo", &"mark") if missing <= 0 else tr_n("falta %d", "faltan %d", missing) % missing)
	count.modulate = Palette.color(&"energy" if gone or missing <= 0 else &"text")


func _show_spheres(picking: bool) -> void:
	var lines: Array[Array] = []
	for sun: int in sim.suns.size():
		if sim.spheres[sun] != Rules.NONE:
			var stage: String = tr("{0} en {1}: gana en {2} · {3} %") if Dyson.built(sim, sun) >= 1.0 else tr("{0} en {1}: en obra, gana en {2} · {3} %")
			lines.append([sim.spheres[sun], stage.format([_builder(sim.spheres[sun]), Dyson.NAMES[sun], Ui.clock(maxf(Dyson.left(sim, sun), 0.0)), ceili(sim.sphere_hp[sun] * 100.0 / Dyson.toughness(sim))])])
	for boat: ShipState in Dyson.voyages(sim):
		if lines.size() < _spheres.size():
			lines.append([boat.side, tr("{0} viaja a {1}: llega en {2}").format([_builder(boat.side), Dyson.NAMES[boat.goal], Ui.clock(Dyson.arrival(sim, boat))])])
	_sphere_head.visible = not picking and not lines.is_empty()
	for i: int in _spheres.size():
		_spheres[i].visible = not picking and i < lines.size()
		if _spheres[i].visible:
			_spheres[i].modulate = Palette.captain(sim.head_of(lines[i][0]))
			_spheres[i].text = lines[i][1]


func _builder(side: int) -> String:
	return tr("Tu esfera") if side == ship.side else Hud.faction_name(sim, side)


## Abre con el foco en el primer botón, o cierra.
func toggle() -> void:
	visible = not visible
	if visible:
		refresh()
		if _choice.visible and not _options[0].disabled:
			_options[0].grab_focus()
	else:
		get_viewport().gui_release_focus()
