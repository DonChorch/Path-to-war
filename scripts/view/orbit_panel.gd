class_name OrbitPanel
extends PanelContainer
## Comercio y mejoras en órbita. Lateral y angosto: no tapa el combate. Lo explicado va al pasar el ratón.

signal wanted(name: StringName, args: Array, sound: StringName)
signal left

const REFRESH: float = 0.2
## Alto máximo de una pestaña; si no entra, se desplaza.
const MOST: float = 370.0
## Planetas que se ofrecen para mandar una flota de construcción.
const YARDS: int = 5
## Título e ícono de cada pestaña; solo la abierta muestra el título.
const TABS: Array[Array] = [["Planeta", &"planet"], ["Mejoras", &"upgrades"], ["Rutas", &"routes"], ["Tienda", &"shop"], ["Flotas", &"fleets"]]
## Estantes de la tienda: hasta seis artículos, para que cada uno sea una sola fila.
const SHELVES: Array[Array] = [
	["Armamento", [Rules.Item.TORPEDO, Rules.Item.MINE, Rules.Item.PLASMA, Rules.Item.NEUTRON, Rules.Item.PLAGUE, Rules.Item.SCREAM]],
	["Mejoras de nave", [Rules.Item.SHIELD, Rules.Item.ENERGY_POD, Rules.Item.CHARGE_POD, Rules.Item.CARGO_POD, Rules.Item.ENGINE, Rules.Item.BOOST_TANK]],
	["Utilitarios", [Rules.Item.STEALTH, Rules.Item.DETECTOR, Rules.Item.GUIDE, Rules.Item.ANTIPLAGUE, Rules.Item.HULL, Rules.Item.WARP]],
]

var sim: GameSim
var ship: ShipState
var _planet_id: int = Rules.NONE
var _due: float = 0.0
var _title: Label
## La misión manda a otro planeta.
var away: bool = false
## Botones que la misión pide usar ahora, y la pestaña que los tiene si no es la abierta.
var _lit: Array[Button] = []
var _lit_tab: int = Rules.NONE
var _leave: Button
var _facts: Label
var _values: Dictionary[StringName, Label] = {}
var _face: TextureRect
## Colonos que ofrece el planeta.
var _crew: HBoxContainer
var _crew_text: Label
var _mine: Button
var _sell: Button
var _settle: Button
var _borrow: Button
var _repay: Button
var _tabs: TabContainer
var _shop: Array[Dictionary] = []
var _tiles: Array[Button] = []
## Compra del artículo elegido, pegada a su fila.
var _drawer: PanelContainer
var _picked: int = 0
var _upgrades: Array[Dictionary] = []
## Relleno de las casillas de una mejora completa.
var _gold: StyleBoxFlat
var _offers: Array[Button] = []
var _routes: Array[Button] = []
var _trade_count: Label
var _trade_note: Label
var _fleet_note: Label
var _targets: Array[Button] = []
var _raids: Array[Button] = []
var _sphere_box: VBoxContainer
var _sphere_note: Label
var _sun: OptionButton
var _yards: Array[Button] = []
## Ayudas con datos fijos: control → frase y sus datos. Se arman de nuevo al cambiar de idioma.
var _helps: Dictionary[Control, Array] = {}


func setup(game: GameSim) -> void:
	sim = game
	ship = sim.ships[sim.me]
	custom_minimum_size = Vector2(324.0, 0.0)
	var column := VBoxContainer.new()
	add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_title = Ui.label("")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_leave = Ui.button("Partir (E)", func() -> void: left.emit())
	_slim(_leave, 10.0, 4.0)
	head.add_child(_leave)
	_tabs = TabContainer.new()
	_tabs.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	column.add_child(_tabs)
	_build_planet()
	_build_upgrades()
	_build_trade()
	_build_shop()
	_build_fleets()
	_tabs.add_theme_constant_override(&"icon_max_width", 20)
	for i: int in TABS.size():
		_tabs.set_tab_icon(i, Ui.icon(TABS[i][1]))
		_tabs.set_tab_tooltip(i, TABS[i][0])
	_tabs.tab_changed.connect(func(_i: int) -> void:
		_name_tabs()
		refresh_soon())
	for node: Button in find_children("*", "Button", true, false):
		node.draw.connect(func() -> void:
			if _lit.has(node):
				node.draw_style_box(Ui.neon(), Rect2(Vector2.ZERO, node.size)))
	var bar: TabBar = _tabs.get_tab_bar()
	bar.draw.connect(func() -> void:
		if _lit_tab != Rules.NONE:
			bar.draw_style_box(Ui.neon(), bar.get_tab_rect(_lit_tab).grow(-2.0)))
	_translate()
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and sim != null:
		_translate()
		refresh_soon()


func _translate() -> void:
	for node: Control in _helps:
		node.tooltip_text = tr(_helps[node][0]) % _helps[node].slice(1).map(_shown)
	for i: int in _tiles.size():
		_tiles[i].tooltip_text = "%s\n%s" % [tr(Catalog.ITEMS[i].title), tr(Catalog.ITEMS[i].help)]


func _shown(value: int) -> String:
	return Ui.number(value)


func _page(name_: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = name_
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override(&"margin_top", 10)
	scroll.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	return box


## Menos aire que en los menús: aquí manda el lugar.
func _slim(node: Button, side: float, high: float) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var look: StyleBox = ThemeDB.get_project_theme().get_stylebox(state, &"Button").duplicate()
		look.content_margin_left = side
		look.content_margin_right = side
		look.content_margin_top = high
		look.content_margin_bottom = high
		node.add_theme_stylebox_override(state, look)


## Botón de una lista: ocupa un renglón y corta el texto que no entra.
func _listed(node: Button) -> Button:
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.clip_text = true
	_slim(node, 8.0, 3.0)
	return node


func _name_tabs() -> void:
	for i: int in TABS.size():
		_tabs.set_tab_title(i, TABS[i][0] if i == _tabs.current_tab else "")


## Botones con los que se cumple la misión actual, de los que ya se pueden pulsar.
func _options() -> Array[Button]:
	var out: Array[Button] = []
	match sim.mission:
		1:
			if not ship.mining:
				out.append(_mine)
		2:
			out.append(_sell)
		3, Missions.ENVOY:
			for row: Dictionary in _upgrades:
				out.append(row["buy"])
		Missions.SETTLE, Missions.CONQUEST + 3:
			# En un planeta ya habitado solo suma gente: la colonia se funda en uno vacío.
			if sim.planets[_planet_id].empire == 0:
				out.append(_settle)
		5:
			out.assign(_offers)
		6, 7:
			var item: int = Rules.Item.TORPEDO if sim.mission == 6 else Rules.Item.GUIDE
			out.assign(_shop[item]["buttons"])
			# Primero se elige el artículo; después se compra.
			if _picked != item and not (out[0] as Button).disabled:
				out.assign([_tiles[item]])
		9:
			out.assign(_targets + _raids)
	return out.filter(func(node: Button) -> bool: return node.visible and not node.disabled)


## Marca el próximo paso: la pestaña, el botón o, si aquí no hay nada que hacer, partir.
func _light() -> void:
	var before: Array[Button] = _lit
	_lit = []
	_lit_tab = Rules.NONE
	if sim.mission >= 0:
		var tab: int = Missions.LIST[sim.mission]["tab"]
		var options: Array[Button] = _options()
		if options.is_empty() and away and not ship.mining:
			_lit = [_leave]
		elif tab != _tabs.current_tab:
			_lit_tab = tab
		else:
			_lit = options
	for node: Button in _lit:
		# El tinte del bando rival volvería naranja el neón.
		node.modulate = Palette.color(&"text")
	for node: Button in before:
		node.queue_redraw()
	_tabs.get_tab_bar().queue_redraw()


func _glow() -> void:
	for node: Button in _lit:
		node.queue_redraw()
	if _lit_tab != Rules.NONE:
		_tabs.get_tab_bar().queue_redraw()


func on_fleets() -> bool:
	return _fleet_note.is_visible_in_tree()


## Lo que señala el botón bajo el ratón o con el foco, para el radar: salida y destino de cada tramo.
func aims() -> Array[Vector2i]:
	var button: Button = null
	for one: Button in _targets + _raids + _offers + _routes:
		if one.is_visible_in_tree() and (one.is_hovered() or (button == null and one.has_focus(true))):
			button = one
	return _aims_of(button)


func _aims_of(button: Button) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if button in _targets:
		out.append(Vector2i(_planet_id, button.get_meta(&"id")))
	elif button in _offers:
		out.append(Vector2i(_planet_id, button.get_meta(&"planet")))
	elif button != null:
		var eyes: PackedVector2Array = Fog.lookouts(sim, ship.side)
		for trader: ShipState in sim.ships:
			if trader.alive and trader.trader_of >= 0 and (trader.id == button.get_meta(&"trader") if button in _routes else trader.side == _raids.find(button) and Fog.spots(sim, ship.side, trader, eyes)):
				out.append(Vector2i(trader.route_from, trader.route_to))
	return out


## Dato con ícono; `help` lo explica al pasar el ratón.
func _fact(box: Container, name_: StringName, help: String, color: StringName = &"text") -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = 136.0
	row.tooltip_text = help
	row.add_child(Ui.picture(name_, 18.0, color))
	_values[name_] = Ui.label("")
	row.add_child(_values[name_])
	box.add_child(row)


func _build_planet() -> void:
	var box: VBoxContainer = _page("Planeta")
	_facts = Ui.label("")
	_facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 12)
	box.add_child(top)
	_face = Ui.portrait(44.0)
	top.add_child(_face)
	_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_facts)
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	_fact(grid, &"ore", "Mineral del planeta, en toneladas.\nCuanto menos tiene, mejor paga.", &"mineral")
	_fact(grid, &"city", "Habitantes. Pagan impuestos y dan puntos.")
	_fact(grid, &"credits", "Lo que te paga este planeta por minuto.\nSube con los habitantes, el desarrollo y la Educación.", &"mineral")
	_fact(grid, &"affinity", "", &"alert")
	_helps[_values[&"affinity"].get_parent() as Control] = ["Ventaja de tu afinidad sobre la del rival más querido.\nCon %s de ventaja, el planeta se une a ti.", Rules.ALIGNED]
	_fact(grid, &"upgrades", "Desarrollo: la media de sus mejoras.\nHabilita artículos y hace crecer la estación.", &"energy")
	_fact(grid, &"shield", "Capas de escudo del planeta.", &"shield")
	_fact(grid, &"plague", "Plaga: mata población hasta que la curas.", &"energy")
	_fact(grid, &"station", "Nivel de la estación orbital, de 1 a 3. Dispara a los rivales\ny refuerza los escudos de tu bando y de sus aliados en órbita.", &"city")
	_fact(grid, &"mining", "", &"mineral")
	_crew = HBoxContainer.new()
	_crew.add_theme_constant_override(&"separation", 10)
	_helps[_crew] = ["Los colonos nacen en los planetas que te prefieren: cuanto más te quieren, más llegan.\nSuben solos mientras orbitas. Con %s fundas una colonia en un planeta vacío.", Rules.MIN_COLONY]
	_crew.add_child(Ui.picture(&"colonists", 22.0, &"energy"))
	_crew_text = Ui.label("")
	_crew.add_child(_crew_text)
	box.add_child(_crew)
	_mine = Ui.icon_button(&"mining", "", "Llena la bodega con mineral. Mientras tanto, los escudos bajan.", func() -> void: _act(&"mining", [], &"click"))
	_sell = Ui.icon_button(&"credits", "", "Vende todo tu mineral. El precio es por cada 100 toneladas.", func() -> void: _act(&"sell", [], &"coin"))
	_settle = Ui.icon_button(&"colonists", "", "", func() -> void: _act(&"colonize", [ship.colonists], &"colony"))
	_helps[_settle] = ["Funda una colonia o suma habitantes. Hacen falta %s colonos,\nque suben solos al orbitar planetas de tu bando.", Rules.MIN_COLONY]
	_borrow = Ui.icon_button(&"debt", "Préstamo +100.000", "", func() -> void: _act(&"borrow", [], &"coin"))
	_repay = Ui.icon_button(&"debt", "Devolver 100.000", "", func() -> void: _act(&"repay", [], &"coin"))
	_borrow.tooltip_text = "Créditos al instante y sin interés, hasta cubrir lo que ya invertiste.\nMientras debas no puedes mejorar planetas."
	_repay.tooltip_text = "Al saldar la deuda puedes volver a mejorar planetas."
	for node: Button in [_mine, _sell, _settle, _borrow, _repay]:
		_slim(node, 10.0, 4.0)
		box.add_child(node)


func _build_upgrades() -> void:
	var box: VBoxContainer = _page("Mejoras")
	_gold = get_theme_stylebox(&"fill", &"ProgressBar").duplicate()
	_gold.bg_color = Palette.color(&"mineral")
	for c: int in Catalog.CATEGORIES.size():
		var head := HBoxContainer.new()
		head.add_child(Ui.picture(StringName((Rules.Cat.keys()[c] as String).to_lower()), 22.0, &"player"))
		var name_: Label = Ui.label(Catalog.CATEGORIES[c])
		var words := VBoxContainer.new()
		words.add_theme_constant_override(&"separation", 3)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(name_)
		head.add_child(words)
		var buy: Button = Ui.button("", func() -> void: _act(&"invest", [c], &"coin"))
		buy.custom_minimum_size.x = 104.0
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_slim(buy, 6.0, 4.0)
		head.add_child(buy)
		box.add_child(head)
		# Una casilla por nivel; las dañadas quedan a medio llenar.
		var cells := HBoxContainer.new()
		cells.add_theme_constant_override(&"separation", 4)
		for _i: int in Rules.LEVEL_COST.size():
			var cell := ProgressBar.new()
			cell.max_value = 1.0
			cell.step = 0.01
			cell.show_percentage = false
			cell.custom_minimum_size.y = 6.0
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cells.add_child(cell)
		words.add_child(cells)
		_upgrades.append({"name": name_, "cells": cells, "buy": buy, "head": head})


func _build_trade() -> void:
	var box: VBoxContainer = _page("Rutas")
	_trade_note = Ui.label("")
	_trade_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_trade_note)
	for i: int in 6:
		var offer: Button = Ui.icon_button(&"routes", "", "", func() -> void: _act(&"open_route", [_offers[i].get_meta(&"planet")], &"coin"))
		_listed(offer)
		offer.tooltip_text = "Un carguero viaja solo entre los dos planetas y te paga en cada entrega.\nCuanto más lejos y desarrollados, más paga. Los rivales pueden destruirlo."
		box.add_child(offer)
		_offers.append(offer)
	_trade_count = Ui.label("", &"LabelHeading")
	_helps[_trade_count] = ["Puedes tener una ruta, más una por cada planeta de tu facción o afín. Hasta %s.\nCon un planeta que solo es afín, la ruta paga la mitad.", Rules.MAX_ROUTES]
	_trade_count.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(_trade_count)
	for i: int in Rules.MAX_ROUTES:
		var route: Button = Ui.button("", func() -> void: _act(&"close_route", [_routes[i].get_meta(&"trader")], &"click"))
		_listed(route)
		route.tooltip_text = "Pulsa para cerrar la ruta"
		box.add_child(route)
		_routes.append(route)


## Ingreso estimado por minuto, sin contar el mineral.
static func route_rate(game: GameSim, from: PlanetState, to: PlanetState, captain: ShipState) -> int:
	var trip: float = Rules.delta(from.pos, to.pos).length() / (Rules.TRADER_NOTCH * captain.race.speed * Rules.SPEED_UNIT) + Rules.TRADER_STOP
	return int(game.trade_income(captain, from, to, 0.0) * 60.0 / trip)


## Qué falta para abrir una ruta desde aquí, o cuánto cuesta.
func _trade_reason(p: PlanetState, open: int, alone: bool) -> String:
	if p.empire == 0:
		return tr("Nadie vive aquí: funda una colonia para abrir rutas.")
	if sim.side_of(p) not in [Rules.NONE, ship.side]:
		return tr("Este planeta es de otra facción: solo se abren rutas entre planetas tuyos o afines.")
	if sim.route_share(p, ship.side) == 0.0:
		return tr("Este planeta aún no es afín a ti, aunque esté desarrollado. Su afinidad está en la pestaña Planeta: necesitas {0} de ventaja para abrir rutas a mitad de pago, y {1} para que sea de tu facción.").format([Ui.number(Rules.FRIENDLY), Ui.number(Rules.ALIGNED)])
	if open >= sim.route_limit(ship.side):
		return tr("Ya tienes todas las rutas que puedes. Suma otro planeta a tu facción, o cierra una de abajo.") if open < Rules.MAX_ROUTES else tr("Ya tienes %d rutas, el máximo. Cierra una de abajo para abrir otra.") % open
	if alone:
		return tr("No queda otro planeta tuyo o afín sin ruta desde aquí.")
	return (tr("Nueva ruta: %s créditos") if ship.credits >= Rules.ROUTE_COST else tr("Nueva ruta: %s créditos. No te alcanza.")) % Ui.number(Rules.ROUTE_COST)


func _refresh_trade(p: PlanetState) -> void:
	var mine: Array[ShipState] = sim.routes_of(ship.id)
	var partners: Array[PlanetState] = []
	if sim.route_share(p, ship.side) > 0.0:
		for other: PlanetState in sim.planets:
			var linked: bool = mine.any(func(t: ShipState) -> bool: return (t.route_from == p.id and t.route_to == other.id) or (t.route_from == other.id and t.route_to == p.id))
			if other.id != p.id and not linked and sim.route_share(other, ship.side) > 0.0:
				partners.append(other)
	partners.sort_custom(func(a: PlanetState, b: PlanetState) -> bool: return route_rate(sim, p, a, ship) > route_rate(sim, p, b, ship))
	var limit: int = sim.route_limit(ship.side)
	_trade_count.text = tr("Tus rutas · {0} de {1}").format([mine.size(), limit])
	_trade_note.text = _trade_reason(p, mine.size(), partners.is_empty())
	for i: int in _offers.size():
		_offers[i].visible = i < partners.size()
		if i < partners.size():
			_offers[i].set_meta(&"planet", partners[i].id)
			_offers[i].text = (tr("%s   +%s/min") if minf(sim.route_share(p, ship.side), sim.route_share(partners[i], ship.side)) == 1.0 else tr("%s   +%s/min · paga la mitad")) % [partners[i].title, Ui.number(route_rate(sim, p, partners[i], ship))]
			_offers[i].disabled = mine.size() >= limit or ship.credits < Rules.ROUTE_COST
	for i: int in _routes.size():
		_routes[i].visible = i < mine.size()
		if i < mine.size():
			_routes[i].set_meta(&"trader", mine[i].id)
			_routes[i].text = tr("%s - %s   ganó %s   ✕") % [sim.planets[mini(mine[i].route_from, mine[i].route_to)].title, sim.planets[maxi(mine[i].route_from, mine[i].route_to)].title, Ui.number(mine[i].earned)]


## Una casilla por artículo, con los que llevas; bajo la fila del elegido, su compra.
func _build_shop() -> void:
	var box: VBoxContainer = _page("Tienda")
	var rows: Array[HBoxContainer] = []
	for shelf: Array in SHELVES:
		var group := VBoxContainer.new()
		group.add_child(Ui.label(shelf[0], &"LabelDim"))
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", 5)
		group.add_child(line)
		box.add_child(group)
		rows.append(line)
	_drawer = PanelContainer.new()
	var look: StyleBoxFlat = ThemeDB.get_project_theme().get_stylebox(&"pressed", &"Button").duplicate()
	look.set_content_margin_all(8.0)
	_drawer.add_theme_stylebox_override(&"panel", look)
	_drawer.draw.connect(_point.bind(look.border_color))
	box.add_child(_drawer)
	var details := VBoxContainer.new()
	_drawer.add_child(details)
	var pick := ButtonGroup.new()
	for i: int in Catalog.ITEMS.size():
		var def: ItemDef = Catalog.ITEMS[i]
		var tile: Button = Ui.icon_button(Ui.item_icon(i), "", "", _pick.bind(i))
		tile.toggle_mode = true
		tile.button_group = pick
		tile.custom_minimum_size = Vector2(44.0, 44.0)
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		_slim(tile, 4.0, 5.0)
		_tiles.append(tile)
		var count: Label = Ui.label("", &"LabelDim")
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(count)
		count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		count.offset_top = -18.0
		count.offset_bottom = -1.0
		var row := HBoxContainer.new()
		row.tooltip_text = def.help
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override(&"separation", 0)
		words.add_child(Ui.label(def.title))
		var info: Label = Ui.label("", &"LabelDim")
		words.add_child(info)
		row.add_child(words)
		var buttons: Array[Button] = []
		for amount: int in ([1, 10] if def.max_carry >= 25 and i != Rules.Item.HULL else [1]):
			var node: Button = Ui.button("+%d" % amount, func() -> void: _act(&"buy", [i, amount], &"coin"))
			node.tooltip_text = def.help
			_slim(node, 14.0, 7.0)
			row.add_child(node)
			buttons.append(node)
		_shop.append({"row": row, "count": count, "info": info, "buttons": buttons})
		details.add_child(row)
	for s: int in SHELVES.size():
		for i: int in SHELVES[s][1]:
			rows[s].add_child(_tiles[i])
	_pick(0)


func _pick(i: int) -> void:
	_picked = i
	refresh_soon()
	_tiles[i].set_pressed_no_signal(true)
	_drawer.reparent(_tiles[i].get_parent().get_parent(), false)
	_drawer.queue_redraw()
	for k: int in _shop.size():
		(_shop[k]["row"] as Control).visible = k == i


## Punta que une la compra con la casilla elegida.
func _point(color: Color) -> void:
	var tile: Button = _tiles[_picked]
	var x: float = tile.position.x + tile.size.x * 0.5
	_drawer.draw_colored_polygon(PackedVector2Array([Vector2(x - 6.0, 0.0), Vector2(x, -6.0), Vector2(x + 6.0, 0.0)]), color)


func _build_fleets() -> void:
	var box: VBoxContainer = _page("Flotas")
	_fleet_note = Ui.label("")
	_fleet_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_fleet_note)
	for i: int in 5:
		var target: Button = Ui.icon_button(&"target", "", "", func() -> void: _act(&"attack_planet", [_targets[i].get_meta(&"id")], &"fleet"))
		_listed(target)
		target.tooltip_text = "La flota bombardea ese planeta y vuelve. No lo conquista:\nbaja su población, su desarrollo y sus escudos.\nEl planeta te lo va a reprochar."
		box.add_child(target)
		_targets.append(target)
	for i: int in Rules.CAPTAINS:
		var raid: Button = Ui.icon_button(&"routes", "", "", func() -> void: _act(&"raid_routes", [i], &"fleet"))
		_listed(raid)
		_helps[raid] = ["La flota persigue los cargueros de ese rival.\nCada uno hundido corta la ruta y te da %s créditos.", Rules.TRADER_BOUNTY]
		box.add_child(raid)
		_raids.append(raid)
	_sphere_box = VBoxContainer.new()
	box.add_child(_sphere_box)
	_sphere_box.visible = not sim.suns.is_empty()
	_sphere_box.add_child(Ui.label("Esfera de Dyson", &"LabelHeading"))
	_sphere_note = Ui.label("")
	_sphere_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sphere_box.add_child(_sphere_note)
	_sun = Ui.choice(Dyson.NAMES.slice(0, sim.suns.size()), 0, func(_i: int) -> void: refresh_soon())
	_sphere_box.add_child(Ui.row("Sol", _sun))
	for i: int in YARDS:
		var yard: Button = Ui.icon_button(&"sphere", "", "", func() -> void: _act(&"build_sphere", [_yards[i].get_meta(&"id"), _sun.selected], &"fleet"))
		_helps[yard] = ["Constructora sin armas y %s escoltas. Va lento: protégela.\nSale de ese planeta aunque no lo orbites.", Rules.FLEET_ESCORTS]
		_listed(yard)
		_sphere_box.add_child(yard)
		_yards.append(yard)


## Lo que da una mejora en este nivel.
func _effect(category: int, level: int) -> String:
	match category:
		Rules.Cat.MINING:
			return tr("Repone {0} t cada {1} s").format([level, Rules.PLANET_TURN])
		Rules.Cat.EDUCATION:
			return tr("+%d %% de tributo") % roundi(Rules.EDUCATION_TAX * level * 100.0)
		Rules.Cat.PORT:
			return tr("Recarga %s de vida") % Ui.number(Rules.PORT_ENERGY * level)
		Rules.Cat.MANUFACTURING:
			return tr("La tienda repone al %d %%") % roundi(level * Rules.LEVEL * 100.0 / Rules.SCALE)
		Rules.Cat.FARMING:
			return tr("Hasta {0} habitantes, crecen +{1} %").format([Ui.number(level * Rules.LEVEL / Rules.SCALE * Rules.MAX_POPULATION), roundi(level * Rules.FARMING_GROWTH * 100.0)])
		Rules.Cat.DEFENSE:
			return tr_n("{0} escudo, flota al {1} %", "{0} escudos, flota al {1} %", level).format([level, roundi((Rules.FLEET_GRADE_BASE + Rules.FLEET_GRADE_STEP * level) * 100.0)])
	return ""


func _refresh_upgrade(p: PlanetState, c: int) -> void:
	var row: Dictionary = _upgrades[c]
	var level: int = p.level(c)
	var top: int = p.top_level(c)
	var next: int = p.next_level(c)
	var price: int = p.price(c)
	var gold: Color = Palette.color(&"mineral")
	(row["name"] as Label).text = Catalog.CATEGORIES[c]
	(row["name"] as Label).modulate = gold if level == top else Palette.color(&"text")
	for i: int in Rules.LEVEL_COST.size():
		var cell: ProgressBar = (row["cells"] as Control).get_child(i)
		cell.visible = i < top
		cell.value = p.levels[c] / Rules.LEVEL - i
		if level == top:
			cell.add_theme_stylebox_override(&"fill", _gold)
		else:
			cell.remove_theme_stylebox_override(&"fill")
	var help: String = tr("Nivel {0} de {1}: {2}.").format([level, top, _effect(c, level).to_lower()]) + "\n" + tr(Catalog.CATEGORY_HELP[c])
	if next > level:
		help += "\n" + tr("En nivel {0}: {1}.").format([next, _effect(c, next).to_lower()])
	help += "\n" + tr("Sube el desarrollo y gana afinidad con el planeta.")
	(row["head"] as Control).tooltip_text = help
	var buy: Button = row["buy"]
	buy.text = tr("Al máximo") if price == 0 else (tr("Subir %s") if next > level else tr("Reparar %s")) % Ui.number(price)
	buy.tooltip_text = help
	buy.disabled = not sim.can_invest(ship, p) or ship.loan > 0 or price == 0 or ship.credits < price


## Lo que le falta al planeta para poder atacar, o vacío.
func _attack_gaps(p: PlanetState) -> PackedStringArray:
	var gaps: PackedStringArray = []
	for c: int in p.levels.size():
		if p.level(c) < Rules.FLEET_MIN_LEVEL:
			gaps.append(tr("{0} (nivel {1})").format([tr(Catalog.CATEGORIES[c]), p.level(c)]))
	if p.population < Rules.FLEET_MIN_POPULATION:
		gaps.append(tr("%s habitantes") % Ui.number(p.population))
	return gaps


func _refresh_fleets(p: PlanetState) -> void:
	var mine: bool = p.empire > 0 and sim.side_of(p) == ship.side
	var ready: bool = sim.fleet_ready(ship)
	var escorts: String = tr_n("%d escolta", "%d escoltas", sim.fleet_size(p)) % sim.fleet_size(p)
	var blocked: PackedStringArray = []
	for c: int in Catalog.CATEGORIES.size():
		if p.top_level(c) < Rules.FLEET_MIN_LEVEL:
			blocked.append(tr(Catalog.CATEGORIES[c]))
	if p.empire == 0:
		_fleet_note.text = "Un planeta deshabitado no tiene flota."
	elif not mine:
		_fleet_note.text = "Solo mandas las flotas de los planetas de tu facción."
	elif not blocked.is_empty():
		_fleet_note.text = tr("Solo defiende (crucero y {0}). Un mundo {1} no llega al nivel {2} en {3}.").format([escorts, tr(p.world().title).to_lower(), Rules.FLEET_MIN_LEVEL, tr(" ni ").join(blocked)])
	elif not sim.can_attack(p):
		_fleet_note.text = tr("Solo defiende (crucero y {0}). Para atacar, todas las mejoras en nivel {1} y {2} habitantes. Falta: {3}.").format([escorts, Rules.FLEET_MIN_LEVEL, Ui.number(Rules.FLEET_MIN_POPULATION), ", ".join(_attack_gaps(p))])
	elif sim.fleet_out(p):
		_fleet_note.text = tr("Flota afuera. Cuando vuelva, otra en {0}. Cada nave perdida suma espera: crucero {1} s, escolta {2} s.").format([Ui.clock(p.fleet_t), int(Rules.CRUISER_REST), int(Rules.ESCORT_REST)])
	elif p.fleet_t > 0.0:
		_fleet_note.text = tr("Hangar vacío y sin defensa: otra flota en %s.") % Ui.clock(p.fleet_t)
	elif ready:
		_fleet_note.text = tr("Lista: crucero y {0} por {1} créditos. Al salir, el planeta queda sin defensa.").format([escorts, Ui.number(sim.fleet_cost(p))])
	else:
		_fleet_note.text = tr("La flota cuesta {0} créditos y puedes tener {1} fuera a la vez.").format([Ui.number(sim.fleet_cost(p)), Rules.FLEET_LIMIT])
	var able: bool = mine and sim.can_attack(p)
	var foes: Array[PlanetState] = []
	if able:
		foes = sim.planets.filter(func(q: PlanetState) -> bool:
			var owner: int = Fog.side_of(sim, ship.side, q)
			return owner != Rules.NONE and sim.at_war(owner, ship.side) and Fog.known(sim, ship, q))
		foes.sort_custom(func(a: PlanetState, b: PlanetState) -> bool: return Rules.delta(p.pos, a.pos).length_squared() < Rules.delta(p.pos, b.pos).length_squared())
	for i: int in _targets.size():
		_targets[i].visible = i < foes.size()
		if i < foes.size():
			_targets[i].set_meta(&"id", foes[i].id)
			_targets[i].text = tr("%s   %s hab. · %d esc.") % [foes[i].title, Ui.number(foes[i].population), foes[i].shields] if Fog.sees(sim, ship.side, foes[i]) else tr("%s   fuera de tu vista") % foes[i].title
			_targets[i].modulate = Palette.captain(sim.head_of(Fog.side_of(sim, ship.side, foes[i]))).lightened(0.35)
			_targets[i].disabled = not ready
	for side: int in _raids.size():
		_raids[side].visible = able and side < sim.sides and sim.at_war(side, ship.side) and sim.has_traders(side)
		if _raids[side].visible:
			_raids[side].text = tr("Cortar las rutas de %s") % Hud.faction_name(sim, side)
			_raids[side].disabled = not ready
	if able and foes.is_empty():
		_fleet_note.text += " " + tr("Visita planetas rivales o compra la carta de lealtades para elegir blancos.")


func _refresh_sphere() -> void:
	if sim.suns.is_empty():
		return
	var own: int = Dyson.sun_of(sim, ship.side)
	var busy: bool = own != Rules.NONE
	_sun.disabled = busy or sim.suns.size() == 1
	if busy:
		_sun.select(own)
	var price: int = Dyson.price(sim)
	var ready: Array[PlanetState] = Dyson.yards(sim, ship)
	_sphere_note.text = tr("Encierra un sol y retén la esfera %s para ganar.") % Ui.clock(Rules.SPHERE_HOLD[Dyson._tier(sim)]) + " "
	if busy:
		_sphere_note.text = tr("Tu esfera va en {0}. Otra flota la repara y, si llega durante la obra, la adelanta {1}.").format([Dyson.NAMES[own], Ui.clock(Dyson.build_time(sim) * Rules.SPHERE_RUSH)]) + " "
	if ready.is_empty():
		_sphere_note.text += tr("Ningún planeta tuyo está listo: pide todas las mejoras en nivel 3 y %s habitantes.") % Ui.number(Rules.FLEET_MIN_POPULATION)
	elif not Dyson.open_to(sim, ship.side, _sun.selected):
		_sphere_note.text += tr("Ese sol ya tiene dueño.")
	else:
		_sphere_note.text += tr("La flota cuesta %s créditos.") % Ui.number(price)
	for i: int in _yards.size():
		_yards[i].visible = i < ready.size()
		if i < ready.size():
			_yards[i].set_meta(&"id", ready[i].id)
			_yards[i].text = tr("Enviar desde %s") % ready[i].title
			_yards[i].disabled = ship.credits < price or not Dyson.open_to(sim, ship.side, _sun.selected)


func _act(name_: StringName, args: Array, sound: StringName) -> void:
	wanted.emit(name_, args, sound)


## Vuelve a leer el planeta en el próximo fotograma.
func refresh_soon() -> void:
	_due = 0.0


func _process(dt: float) -> void:
	if sim == null:
		return
	var p: PlanetState = sim.docked_planet(ship)
	visible = p != null
	if visible:
		_fit()
		_glow()
	_due -= dt
	if p == null or (_due > 0.0 and p.id == _planet_id):
		return
	_due = REFRESH
	if p.id != _planet_id:
		_planet_id = p.id
		_tabs.current_tab = 0
	_refresh(p)


## El panel mide lo que mide la pestaña abierta.
func _fit() -> void:
	var page: Control = _tabs.get_current_tab_control().get_child(0)
	_tabs.custom_minimum_size.y = _tabs.get_tab_bar().size.y + minf(page.get_combined_minimum_size().y, MOST)
	reset_size()


func _miner_state(p: PlanetState) -> String:
	if MinerAI.miner_of(sim, p) != null:
		return tr("activa")
	if not MinerAI.equipped(p):
		return tr("no")
	return tr("en espera")


func _refresh(p: PlanetState) -> void:
	_name_tabs()
	var trades: bool = sim.trades_with(ship, p)
	_title.text = p.title
	_facts.text = "%s\n%s" % [Hud.side_name(sim, p), tr("Mundo %s") % tr(p.world().title).to_lower()]
	var own: bool = p.empire > 0 and sim.side_of(p) == ship.side
	var shelter: float = sim.shelter(ship)
	for name_: StringName in _values:
		(_values[name_].get_parent() as Control).visible = p.empire > 0 or name_ == &"ore"
	_values[&"ore"].text = Ui.number(p.resources)
	if p.empire > 0:
		var top: float = -INF
		for side: int in sim.sides:
			if side != ship.side and not sim.fallen[side]:
				top = maxf(top, sim.standing(p, side))
		var lead: float = sim.standing(p, ship.side) - top
		_values[&"affinity"].text = Ui.number(lead) if own else "%s / %s" % [Ui.number(lead), Ui.number(Rules.ALIGNED)]
		_values[&"city"].text = Ui.number(p.population)
		(_values[&"credits"].get_parent() as Control).visible = own
		_values[&"credits"].text = tr("+%s / min") % Ui.number(sim.tribute(p))
		_values[&"upgrades"].text = tr("%d %%") % (p.development() * 100.0 / Rules.SCALE)
		_values[&"shield"].text = str(p.shields)
		_values[&"plague"].text = tr("%d %%") % (p.plague * 100.0 / Rules.SCALE)
		_values[&"station"].text = "%d%s" % [p.station(), " · ×%s" % Ui.decimal(str(shelter)) if shelter > 1.0 else ""]
		var miner: Control = _values[&"mining"].get_parent()
		miner.visible = own
		_values[&"mining"].text = _miner_state(p)
		miner.tooltip_text = tr("Nave minera: trae mineral de los asteroides.\nPide minería, puerto y fabricación en nivel %d. Con todo al máximo,\ntambién mina planetas vacíos de tu zona.") % Rules.MINER_MIN_LEVEL
	_facts.tooltip_text = "%s\n%s" % [tr(p.world().summary), tr("Cada mejora llega hasta donde el mundo lo permite.")]
	_face.visible = p.empire > 0
	if p.empire > 0:
		_face.texture = sim.race_of(p).portrait
	_crew.visible = p.empire > 0 and sim.trades_with(ship, p)
	if int(sim.favourite(p).x) == ship.side:
		var rate: float = minf(sim.colonist_rate(p), sim.colonist_room(p))
		_crew_text.text = tr("A bordo {0} · +{1} cada {2} s").format([Ui.number(ship.colonists), int(rate), Rules.PLANET_TURN])
	else:
		_crew_text.text = "Sin colonos: aún no te prefiere"
	_mine.visible = p.empire == 0
	_mine.text = "Detener" if ship.mining else "Minar"
	_mine.disabled = not ship.mining and (p.resources < 1.0 or ship.cargo >= ship.max_cargo())
	_sell.visible = p.empire > 0
	_sell.text = tr("Vender a %s") % Ui.number(Rules.ore_price(p.resources))
	_sell.disabled = not trades or ship.cargo < 1.0
	_settle.visible = p.empire == 0 or (p.empire == ship.empire and ship.colonists >= Rules.MIN_COLONY)
	_settle.text = tr("Dejar %s colonos") % Ui.number(ship.colonists) if ship.colonists >= Rules.MIN_COLONY else tr("Colonos %d/%d") % [ship.colonists, Rules.MIN_COLONY]
	if p.ruin_t > 0.0:
		_settle.text = tr("Inhabitable: faltan %s") % Ui.clock(p.ruin_t)
	_settle.disabled = ship.colonists < Rules.MIN_COLONY or p.ruin_t > 0.0
	_borrow.visible = sim.can_borrow(ship)
	_repay.visible = ship.loan > 0
	_repay.disabled = ship.credits < Rules.LOAN_STEP
	_refresh_trade(p)
	_refresh_fleets(p)
	_refresh_sphere()
	for c: int in _upgrades.size():
		_refresh_upgrade(p, c)
	for i: int in _shop.size():
		var def: ItemDef = Catalog.ITEMS[i]
		var owned: int = ship.hulls if i == Rules.Item.HULL else ship.inv[i]
		var out: bool = p.stock[i] < 1.0
		(_shop[i]["count"] as Label).text = str(owned)
		_tiles[i].modulate.a = 0.45 if out else 1.0
		(_shop[i]["info"] as Label).text = tr("%s cr · %d/%d") % [Ui.number(def.price), owned, def.max_carry] + (tr(" · agotado") if out else "")
		var amount: int = 1
		for node: Button in _shop[i]["buttons"]:
			node.disabled = not trades or p.stock[i] < amount or ship.credits < def.price * amount or owned + amount > def.max_carry
			amount = 10
	_light()
