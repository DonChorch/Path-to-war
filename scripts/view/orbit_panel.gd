class_name OrbitPanel
extends PanelContainer
## Comercio y mejoras en órbita. Lateral: no tapa el combate.

signal wanted(name: StringName, args: Array, sound: StringName)
signal left

const REFRESH: float = 0.2

var sim: GameSim
var ship: ShipState
var _planet_id: int = Rules.NONE
var _due: float = 0.0
var _title: Label
var _facts: Label
var _face: TextureRect
var _mine: Button
var _sell: Button
var _settle: Button
var _borrow: Button
var _repay: Button
var _tabs: TabContainer
var _shop: Array[Dictionary] = []
var _upgrades: Array[Dictionary] = []
var _offers: Array[Button] = []
var _routes: Array[Button] = []
var _trade_note: Label
var _fleet_art: TextureRect
var _fleet_note: Label
var _targets: Array[Button] = []
var _raids: Array[Button] = []


func setup(game: GameSim) -> void:
	sim = game
	ship = sim.ships[sim.me]
	custom_minimum_size = Vector2(392.0, 0.0)
	var column := VBoxContainer.new()
	add_child(column)
	_title = Ui.label("", &"LabelHeading")
	column.add_child(_title)
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size.y = 330.0
	column.add_child(_tabs)
	_build_planet()
	_build_upgrades()
	_build_trade()
	_build_shop()
	_build_fleets()
	column.add_child(Ui.button("Partir (E)", func() -> void: left.emit()))
	hide()


func _page(name_: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = name_
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 10)
	scroll.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	return box


func _build_planet() -> void:
	var box: VBoxContainer = _page("Planeta")
	_facts = Ui.label("")
	_facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 12)
	box.add_child(top)
	_face = Ui.portrait(96.0)
	top.add_child(_face)
	top.add_child(_facts)
	_mine = Ui.button("", func() -> void: _act(&"mining", [], &"click"))
	_sell = Ui.button("", func() -> void: _act(&"sell", [], &"coin"))
	_settle = Ui.button("", func() -> void: _act(&"colonize", [ship.colonists], &"colony"))
	_borrow = Ui.button("Pedir préstamo de 100.000", func() -> void: _act(&"borrow", [], &"coin"))
	_repay = Ui.button("Devolver 100.000", func() -> void: _act(&"repay", [], &"coin"))
	_borrow.tooltip_text = "Créditos al instante y sin interés, hasta cubrir lo que ya invertiste.\nMientras debas no puedes mejorar planetas."
	_repay.tooltip_text = "Al saldar la deuda puedes volver a mejorar planetas."
	for node: Button in [_mine, _sell, _settle, _borrow, _repay]:
		box.add_child(node)


func _build_upgrades() -> void:
	var box: VBoxContainer = _page("Mejoras")
	for c: int in Catalog.CATEGORIES.size():
		var head := HBoxContainer.new()
		head.tooltip_text = Catalog.CATEGORY_HELP[c] + "\nInvertir sube el desarrollo, que habilita artículos,\ny gana afinidad con el planeta."
		var name_: Label = Ui.label(Catalog.CATEGORIES[c])
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name_)
		var buttons: Array[Button] = []
		for amount: int in [1000, 10000]:
			var node: Button = Ui.button("+%s" % Ui.number(amount), func() -> void: _act(&"invest", [c, amount], &"coin"))
			node.tooltip_text = head.tooltip_text
			head.add_child(node)
			buttons.append(node)
		box.add_child(head)
		var bar := ProgressBar.new()
		bar.max_value = Rules.SCALE
		bar.show_percentage = false
		bar.custom_minimum_size.y = 6.0
		box.add_child(bar)
		_upgrades.append({"name": name_, "bar": bar, "buttons": buttons})


func _build_trade() -> void:
	var box: VBoxContainer = _page("Rutas")
	_trade_note = Ui.label("")
	_trade_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_trade_note)
	for i: int in 6:
		var offer: Button = Ui.button("", func() -> void: _act(&"open_route", [_offers[i].get_meta(&"planet")], &"coin"))
		offer.alignment = HORIZONTAL_ALIGNMENT_LEFT
		offer.tooltip_text = "Un carguero viaja solo entre los dos planetas y te paga en cada entrega.\nCuanto más lejos y desarrollados, más paga. Los rivales pueden destruirlo."
		box.add_child(offer)
		_offers.append(offer)
	box.add_child(Ui.label("Tus rutas", &"LabelHeading"))
	for i: int in Rules.MAX_ROUTES:
		var route: Button = Ui.button("", func() -> void: _act(&"close_route", [_routes[i].get_meta(&"trader")], &"click"))
		route.alignment = HORIZONTAL_ALIGNMENT_LEFT
		route.tooltip_text = "Pulsa para cerrar la ruta"
		box.add_child(route)
		_routes.append(route)


## Ingreso estimado por minuto, sin contar el mineral.
static func route_rate(game: GameSim, from: PlanetState, to: PlanetState, race: RaceDef) -> int:
	var trip: float = Rules.delta(from.pos, to.pos).length() / (Rules.TRADER_NOTCH * race.speed * Rules.SPEED_UNIT) + Rules.TRADER_STOP
	return int(game.trade_income(from, to, 0.0, race) * 60.0 / trip)


func _refresh_trade(p: PlanetState) -> void:
	var mine: Array[ShipState] = sim.routes_of(ship.id)
	var partners: Array[PlanetState] = []
	if sim.side_of(p) == ship.side:
		for other: PlanetState in sim.planets:
			var linked: bool = mine.any(func(t: ShipState) -> bool: return (t.route_from == p.id and t.route_to == other.id) or (t.route_from == other.id and t.route_to == p.id))
			if other.id != p.id and not linked and sim.side_of(other) == ship.side:
				partners.append(other)
	partners.sort_custom(func(a: PlanetState, b: PlanetState) -> bool: return route_rate(sim, p, a, ship.race) > route_rate(sim, p, b, ship.race))
	if sim.side_of(p) != ship.side:
		_trade_note.text = "Solo se comercia entre planetas de tu facción."
	elif partners.is_empty():
		_trade_note.text = "Gana otro planeta para abrir una ruta desde aquí."
	else:
		_trade_note.text = "Un carguero cuesta %s. Paga en cada entrega y desarrolla el destino." % Ui.number(Rules.ROUTE_COST)
	for i: int in _offers.size():
		_offers[i].visible = i < partners.size()
		if i < partners.size():
			_offers[i].set_meta(&"planet", partners[i].id)
			_offers[i].text = "Abrir a %s   +%s/min" % [partners[i].title, Ui.number(route_rate(sim, p, partners[i], ship.race))]
			_offers[i].disabled = mine.size() >= Rules.MAX_ROUTES or ship.credits < Rules.ROUTE_COST
	for i: int in _routes.size():
		_routes[i].visible = i < mine.size()
		if i < mine.size():
			_routes[i].set_meta(&"trader", mine[i].id)
			_routes[i].text = "%s - %s   ganó %s   ✕" % [sim.planets[mini(mine[i].route_from, mine[i].route_to)].title, sim.planets[maxi(mine[i].route_from, mine[i].route_to)].title, Ui.number(mine[i].earned)]


func _build_shop() -> void:
	var box: VBoxContainer = _page("Tienda")
	for i: int in Catalog.ITEMS.size():
		var def: ItemDef = Catalog.ITEMS[i]
		var row := HBoxContainer.new()
		row.tooltip_text = def.help
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override(&"separation", 0)
		var name_: Label = Ui.label(def.title)
		var info: Label = Ui.label("", &"LabelDim")
		column.add_child(name_)
		column.add_child(info)
		row.add_child(column)
		var buttons: Array[Button] = []
		for amount: int in ([1, 10] if def.max_carry >= 25 and i != Rules.Item.HULL else [1]):
			var node: Button = Ui.button("+%d" % amount, func() -> void: _act(&"buy", [i, amount], &"coin"))
			node.tooltip_text = def.help
			row.add_child(node)
			buttons.append(node)
		box.add_child(row)
		_shop.append({"info": info, "buttons": buttons})


func _build_fleets() -> void:
	var box: VBoxContainer = _page("Flotas")
	_fleet_art = Ui.portrait(112.0)
	box.add_child(_fleet_art)
	_fleet_note = Ui.label("")
	_fleet_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_fleet_note)
	for i: int in 5:
		var target: Button = Ui.button("", func() -> void: _act(&"attack_planet", [_targets[i].get_meta(&"id")], &"fleet"))
		target.alignment = HORIZONTAL_ALIGNMENT_LEFT
		target.tooltip_text = "La flota bombardea ese planeta y vuelve. No lo conquista:\nbaja su población, su desarrollo y sus escudos.\nEl planeta te lo va a reprochar."
		box.add_child(target)
		_targets.append(target)
	for i: int in Rules.CAPTAINS:
		var raid: Button = Ui.button("", func() -> void: _act(&"raid_routes", [i], &"fleet"))
		raid.alignment = HORIZONTAL_ALIGNMENT_LEFT
		raid.tooltip_text = "La flota persigue los cargueros de ese rival.\nCada uno hundido corta la ruta y te da %s créditos." % Ui.number(Rules.TRADER_BOUNTY)
		box.add_child(raid)
		_raids.append(raid)


## Lo que le falta al planeta para poder atacar, o vacío.
func _attack_gaps(p: PlanetState) -> PackedStringArray:
	var gaps: PackedStringArray = []
	for c: int in p.levels.size():
		if p.levels[c] <= Rules.FLEET_MIN_LEVEL:
			gaps.append("%s %d %%" % [Catalog.CATEGORIES[c], p.percent(c)])
	if p.population < Rules.FLEET_MIN_POPULATION:
		gaps.append("%s habitantes" % Ui.number(p.population))
	return gaps


func _refresh_fleets(p: PlanetState) -> void:
	var mine: bool = p.empire > 0 and sim.side_of(p) == ship.side
	var ready: bool = sim.fleet_ready(ship)
	var escorts: String = "1 escolta" if sim.fleet_size(p) == 1 else "%d escoltas" % sim.fleet_size(p)
	var blocked: PackedStringArray = []
	for c: int in Catalog.CATEGORIES.size():
		if p.world().cap(c) <= Rules.FLEET_MIN_LEVEL:
			blocked.append(Catalog.CATEGORIES[c])
	_fleet_art.visible = p.empire > 0
	if p.empire > 0:
		_fleet_art.texture = sim.race_of(p).fleet_art
	if p.empire == 0:
		_fleet_note.text = "Un planeta deshabitado no tiene flota."
	elif not mine:
		_fleet_note.text = "Solo mandas las flotas de los planetas de tu facción."
	elif not blocked.is_empty():
		_fleet_note.text = "Solo se defiende: si lo atacan salen un crucero y %s. Un mundo %s nunca pasa del 50 %% en %s, así que no puede atacar." % [escorts, p.world().title.to_lower(), " ni ".join(blocked)]
	elif not sim.can_attack(p):
		_fleet_note.text = "Solo se defiende: si lo atacan salen un crucero y %s. Para atacar necesita todas las mejoras sobre 50 %% y %s habitantes. Le falta: %s." % [escorts, Ui.number(Rules.FLEET_MIN_POPULATION), ", ".join(_attack_gaps(p))]
	elif p.fleet_t > 0.0:
		_fleet_note.text = "Hangar vacío: otra flota en %s. Hasta entonces el planeta tampoco se defiende." % Ui.clock(p.fleet_t)
	elif ready:
		_fleet_note.text = "Lista: un crucero de batalla y %s por %s créditos. Mientras está fuera, el planeta queda sin defensa." % [escorts, Ui.number(sim.fleet_cost(p))]
	else:
		_fleet_note.text = "No puede salir: la flota cuesta %s créditos y puedes tener %d fuera a la vez." % [Ui.number(sim.fleet_cost(p)), Rules.FLEET_LIMIT]
	var able: bool = mine and sim.can_attack(p)
	var foes: Array[PlanetState] = []
	if able:
		foes = sim.planets.filter(func(q: PlanetState) -> bool:
			return sim.side_of(q) != Rules.NONE and sim.side_of(q) != ship.side and (q.visited & 1 << ship.id or ship.inv[Rules.Item.GUIDE] > 0))
		foes.sort_custom(func(a: PlanetState, b: PlanetState) -> bool: return Rules.delta(p.pos, a.pos).length_squared() < Rules.delta(p.pos, b.pos).length_squared())
	for i: int in _targets.size():
		_targets[i].visible = i < foes.size()
		if i < foes.size():
			_targets[i].set_meta(&"id", foes[i].id)
			_targets[i].text = "Atacar %s   %s hab., %d escudos" % [foes[i].title, Ui.number(foes[i].population), foes[i].shields]
			_targets[i].modulate = Palette.captain(sim.head_of(sim.side_of(foes[i]))).lightened(0.35)
			_targets[i].disabled = not ready
	for side: int in _raids.size():
		_raids[side].visible = able and side < sim.sides and side != ship.side and sim.has_traders(side)
		if _raids[side].visible:
			_raids[side].text = "Cortar las rutas de %s" % Hud.captain_name(sim, sim.head_of(side))
			_raids[side].disabled = not ready
	if able and foes.is_empty():
		_fleet_note.text += " Visita planetas rivales o compra la guía para elegir blancos."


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
	_due -= dt
	if p == null or (_due > 0.0 and p.id == _planet_id):
		return
	_due = REFRESH
	if p.id != _planet_id:
		_planet_id = p.id
		_tabs.current_tab = 0
	_refresh(p)


func _miner_state(p: PlanetState) -> String:
	if MinerAI.miner_of(sim, p) != null:
		return "trabajando"
	if not MinerAI.equipped(p):
		return "pide minería, puerto y fabricación al %d %%" % (Rules.MINER_MIN_LEVEL * 100.0 / Rules.SCALE)
	return "en espera%s" % ("" if MinerAI.maxed(p) else ". Al máximo desarrollo también mina planetas vacíos de tu zona")


func _refresh(p: PlanetState) -> void:
	var trades: bool = sim.trades_with(ship, p)
	_title.text = p.title
	var lines: PackedStringArray = [Hud.side_name(sim, p), "Mundo %s" % p.world().title.to_lower(), "Recursos: %s t" % Ui.number(p.resources)]
	if p.empire > 0:
		var top: float = -INF
		for side: int in sim.sides:
			if side != ship.side and not sim.fallen[side]:
				top = maxf(top, sim.standing(p, side))
		var lead: float = sim.standing(p, ship.side) - top
		lines.append("Afinidad: %s de ventaja%s" % [Ui.number(lead), "" if sim.side_of(p) == ship.side else ". Se une a ti en %s" % Ui.number(Rules.ALIGNED)])
		lines.append("Población: %s de %s" % [Ui.number(p.population), Ui.number(maxf(p.max_population(), p.population))])
		lines.append("Desarrollo: %d %%   Escudos: %d   Plaga: %d %%" % [p.development() * 100.0 / Rules.SCALE, p.shields, p.plague * 100.0 / Rules.SCALE])
		if p.station() > 0:
			lines.append("Estación nivel %d%s" % [p.station(), ": escudos ×%s" % str(sim.shelter(ship)).replace(".", ",") if sim.shelter(ship) > 1.0 else ""])
		if sim.side_of(p) == ship.side:
			lines.append("Nave minera: %s" % _miner_state(p))
	_facts.text = "\n".join(lines)
	_facts.tooltip_text = "%s\nCada mejora llega hasta donde el mundo lo permite." % p.world().summary
	_face.visible = p.empire > 0
	if p.empire > 0:
		_face.texture = sim.race_of(p).portrait
	_mine.visible = p.empire == 0
	_mine.text = "Detener minería" if ship.mining else "Minar (escudos abajo)"
	_mine.disabled = not ship.mining and (p.resources < 1.0 or ship.cargo >= ship.max_cargo())
	_sell.visible = p.empire > 0
	_sell.text = "Vender mineral a %s por 100 t" % Ui.number(Rules.ore_price(p.resources))
	_sell.disabled = not trades or ship.cargo < 1.0
	_settle.visible = p.empire == 0 or p.empire == ship.empire
	_settle.text = "Dejar %s colonos (mínimo %d)" % [Ui.number(ship.colonists), Rules.MIN_COLONY]
	if p.ruin_t > 0.0:
		_settle.text = "Inhabitable: faltan %s" % Ui.clock(p.ruin_t)
	_settle.disabled = ship.colonists < Rules.MIN_COLONY or p.ruin_t > 0.0
	_borrow.disabled = ship.loan + Rules.LOAN_STEP > ship.invested
	_repay.visible = ship.loan > 0
	_repay.disabled = ship.credits < Rules.LOAN_STEP
	_refresh_trade(p)
	_refresh_fleets(p)
	for c: int in _upgrades.size():
		var limit: float = p.world().limits[c]
		(_upgrades[c]["name"] as Label).text = Catalog.CATEGORIES[c] + ("" if limit >= 100.0 else "  máx. %d %%" % limit)
		(_upgrades[c]["bar"] as ProgressBar).value = p.levels[c]
		for node: Button in _upgrades[c]["buttons"]:
			node.disabled = not trades or ship.loan > 0 or ship.credits <= 0 or p.levels[c] >= p.world().cap(c)
	for i: int in _shop.size():
		var def: ItemDef = Catalog.ITEMS[i]
		var owned: int = ship.hulls if i == Rules.Item.HULL else ship.inv[i]
		(_shop[i]["info"] as Label).text = "%s cr · hay %d · llevas %d/%d" % [Ui.number(def.price), int(p.stock[i]), owned, def.max_carry]
		var amount: int = 1
		for node: Button in _shop[i]["buttons"]:
			node.disabled = not trades or p.stock[i] < amount or ship.credits < def.price * amount or owned + amount > def.max_carry
			amount = 10
