class_name DiplomacyPanel
extends PanelContainer
## Trato con cada bando y con las potencias neutrales. Solo muestra y pide: las reglas están en `Diplomacy`.

signal wanted(name: StringName, args: Array, sound: StringName)

const REFRESH: float = 0.25
const ICONS: Array[StringName] = [&"enemy", &"neutral", &"ally"]
const COLORS: Array[StringName] = [&"alert", &"text_dim", &"energy"]
const STANCE_HELP: PackedStringArray = [
	"Enemigo: sus naves, estaciones y planetas te atacan, y no comercia contigo.",
	"Neutral: no se atacan y puedes comerciar en sus planetas.\nSi lo golpeas, pierde la confianza y vuelve la guerra.",
	"Aliado: sus planetas te recargan y sus estaciones te refugian.\nQuien le declare la guerra a uno, la tiene con los dos. Si quedan solo ustedes, ganan juntos.",
]

var sim: GameSim
var ship: ShipState
var _due: float = 0.0
var _lit: Button = null
var _rows: Array[Dictionary] = []
var _factions: Array[Dictionary] = []


func setup(game: GameSim) -> void:
	sim = game
	ship = sim.ships[sim.me]
	custom_minimum_size = Vector2(780.0, 0.0)
	var column := VBoxContainer.new()
	add_child(column)
	column.add_child(Ui.label("Diplomacia (Q)", &"LabelHeading"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = 328.0
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for side: int in sim.sides:
		_rows.append(_row(list, sim.ships[sim.head_of(side)].race, Palette.captain(sim.head_of(side)), &"gift", side))
		var up: Button = Ui.button("", func() -> void: wanted.emit(&"propose", [side], &"click"))
		var down: Button = Ui.button("", func() -> void: wanted.emit(&"break_pact", [side], &"click"))
		for node: Button in [up, down]:
			node.custom_minimum_size.x = 134.0
			(_rows[side]["actions"] as HBoxContainer).add_child(node)
		_rows[side].merge({"up": up, "down": down})
	list.add_child(Ui.label("Potencias neutrales", &"LabelHeading"))
	for empire: int in range(sim.captains + 1, Rules.EMPIRES + 1):
		_factions.append(_row(list, Catalog.RACES[(empire - 1) % Catalog.RACES.size()], Palette.color(&"text"), &"gift_faction", empire))
	for node: Button in list.find_children("*", "Button", true, false):
		node.draw.connect(func() -> void:
			if node == asked() and not node.disabled:
				node.draw_style_box(Ui.neon(), Rect2(Vector2.ZERO, node.size)))
	_translate()
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and sim != null:
		_translate()
		_due = 0.0


## Nombres y ayudas con datos, que se arman una sola vez.
func _translate() -> void:
	for row: Dictionary in _rows + _factions:
		var power: bool = row["order"] == &"gift_faction"
		(row["name"] as Label).text = tr(Catalog.POWERS[row["id"]]) if power else Hud.faction_name(sim, row["id"])
		(row["gift"] as Button).text = Ui.number(Rules.GIFT)
		(row["gift"] as Button).tooltip_text = tr("Regalar %s créditos: te gana su confianza.") % Ui.number(Rules.GIFT)
		(row["liking"] as Control).tooltip_text = tr("Afinidad de la potencia contigo. Con {0} es aliada: sus planetas te recargan y te refugian.\nCon -{0} es enemiga: te disparan y no comercian. Sube si mejoras sus planetas y baja si los atacas.").format([Ui.number(Rules.FACTION_EDGE)]) if power else tr("Confianza: de {0} a {1}. Sube con la paz y los regalos; baja con cada golpe.\nPor debajo de {2}, se rompe cualquier trato.").format([int(Rules.MIN_TRUST), int(Rules.MAX_TRUST), int(Rules.TRUST_BREAK)])


## Botón que pide el tutorial, o `null`.
func asked() -> Button:
	var order: StringName = Missions.LIST[sim.mission].get("ask", &"") if sim.mission >= 0 else &""
	match order:
		&"gift_faction":
			return _factions[Envoy.whom(sim) - sim.captains - 1]["gift"]
		&"gift":
			return _rows[Envoy.whom(sim)]["gift"]
		&"propose":
			return _rows[Envoy.whom(sim)]["up"]
	return null


## Retrato, nombre, trato, confianza y regalo.
func _row(list: Container, race: RaceDef, color: Color, order: StringName, id: int) -> Dictionary:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	list.add_child(box)
	var face: TextureRect = Ui.portrait(40.0)
	face.texture = race.portrait
	box.add_child(face)
	var name_: Label = Ui.label("")
	name_.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	name_.modulate = color
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(name_)
	var mood := HBoxContainer.new()
	mood.custom_minimum_size.x = 92.0
	var icon: TextureRect = Ui.picture(&"neutral", 20.0)
	mood.add_child(icon)
	var word: Label = Ui.label("")
	mood.add_child(word)
	box.add_child(mood)
	var liking := HBoxContainer.new()
	liking.custom_minimum_size.x = 72.0
	liking.add_child(Ui.picture(&"affinity", 18.0, &"alert"))
	var value: Label = Ui.label("")
	liking.add_child(value)
	box.add_child(liking)
	# Ancho fijo: las columnas no se mueven según haya uno o dos botones.
	var actions := HBoxContainer.new()
	actions.custom_minimum_size.x = 280.0
	actions.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(actions)
	var gift: Button = Ui.icon_button(&"gift", "", "", func() -> void: wanted.emit(order, [id], &"coin"))
	box.add_child(gift)
	return {"order": order, "name": name_, "liking": liking, "box": box, "actions": actions, "icon": icon, "word": word, "mood": mood, "value": value, "gift": gift, "id": id}


func _process(dt: float) -> void:
	_due -= dt
	if visible and _due <= 0.0:
		refresh()
	# También el que se apaga al cambiar de paso.
	if visible and (asked() != null or _lit != null):
		for node: Button in [_lit, asked()]:
			if node != null:
				node.queue_redraw()
		_lit = asked()


func refresh() -> void:
	_due = REFRESH
	for side: int in _rows.size():
		var row: Dictionary = _rows[side]
		(row["box"] as Control).visible = Diplomacy.rival(sim, ship.side, side)
		var pact: int = sim.relation(ship.side, side)
		_show(row, pact, sim.trust[Diplomacy.at(side, ship.side)])
		var next: int = Diplomacy.next_pact(sim, ship.side, side)
		var truce: bool = pact == Rules.Pact.ENEMY
		var up: Button = row["up"]
		up.visible = pact != Rules.Pact.ALLY
		up.disabled = next == Rules.NONE or sim.offers[Diplomacy.at(ship.side, side)] > 0
		up.tooltip_text = "Contesta cuando lo haya pensado: mira la confianza, quién es más fuerte y si comparten enemigos."
		if sim.offers[Diplomacy.at(side, ship.side)] > 0:
			up.text = "✓ Aceptar paz" if truce else "✓ Aceptar alianza"
		elif sim.offers[Diplomacy.at(ship.side, side)] > 0:
			up.text = "Esperando…"
		else:
			up.text = "Proponer paz" if truce else "Proponer alianza"
			if next == Rules.NONE:
				up.tooltip_text = "Cada bando puede tener un solo aliado, y solo si queda un tercero en pie."
		var down: Button = row["down"]
		down.visible = pact != Rules.Pact.ENEMY
		down.text = "Romper alianza" if pact == Rules.Pact.ALLY else "Declarar guerra"
		down.tooltip_text = "Vuelven a ser neutrales, y pierde confianza en ti." if pact == Rules.Pact.ALLY else "La guerra empieza ya, también con su aliado."
	for row: Dictionary in _factions:
		(row["box"] as Control).visible = sim.faction_planets(row["id"]) > 0
		_show(row, sim.faction_stance(row["id"], ship.side), sim.empire_standing[row["id"] * Rules.CAPTAINS + ship.side])


func _show(row: Dictionary, pact: int, liking: float) -> void:
	(row["icon"] as TextureRect).texture = Ui.icon(ICONS[pact])
	(row["mood"] as Control).modulate = Palette.color(COLORS[pact])
	(row["mood"] as Control).tooltip_text = STANCE_HELP[pact]
	(row["word"] as Label).text = Diplomacy.NAMES[pact]
	(row["value"] as Label).text = Ui.number(liking)
	(row["gift"] as Button).disabled = ship.credits < Rules.GIFT


## Abre con el foco en el primer botón, o cierra.
func toggle() -> void:
	visible = not visible
	if visible:
		refresh()
		var first: Control = find_next_valid_focus()
		if first != null:
			first.grab_focus()
