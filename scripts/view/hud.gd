class_name Hud
extends Control
## Estado de la nave, armas, marcador y avisos.

const FEED_TIME: float = 6.0
const DEVICES: Array[Array] = [[&"stealth", Rules.Item.STEALTH], [&"scream", Rules.Item.SCREAM], [&"antiplague", Rules.Item.ANTIPLAGUE], [&"warp", Rules.Item.WARP]]
const GAUGE_HELP: String = "Energía (verde): la vida de tu nave. En cero, la pierdes.\nSe recarga quieto o en órbita.\n\nCarga (dorado): la gastan las armas, el impulso (Mayús), el sigilo\ny el disruptor. Se recarga sola.\n\nEscudo (celeste): cada capa reduce el daño a la mitad.\nSe compran más en la tienda. Tecla F: subir o bajar."
## Un renglón por recurso, en el orden en que se dibujan.
const RESOURCE_HELP: PackedStringArray = [
	"Créditos: para comprar, mejorar planetas, abrir rutas y mandar flotas.\nSe ganan vendiendo mineral, con rutas, tributos y recompensas.",
	"Mineral en la bodega, y cuánto entra.\nMínalo en planetas vacíos o asteroides (E) y véndelo en un planeta habitado.\nLos módulos de bodega la agrandan.",
	"Colonos a bordo. Suben solos al orbitar planetas que te prefieren.\nCon 200 fundas una colonia en un planeta vacío.",
	"Naves de reserva. Si te destruyen, vuelves en una de ellas.\nSin reservas, la próxima derrota te deja fuera.",
	"Lo que ganan tus rutas comerciales por minuto, sin contar el mineral.",
	"Deuda por préstamos. Mientras debas no puedes mejorar planetas.\nSe devuelve en cualquier planeta, en su primera pestaña.",
]

var sim: GameSim
var ship: ShipState
var weapon: int = 0
var warp_armed: bool = false
var minimap := Minimap.new()
var orbit := OrbitPanel.new()
var diplomacy := DiplomacyPanel.new()
var diplomacy_button: Button
var comms := CommsPanel.new()
var comms_button: Button
var _comms_dot := Label.new()
var coach := Coach.new()
var _resource_zones: Array[Control] = []
var _feed := VBoxContainer.new()
var _font: Font
var _size: int
var _small: int
var _clock: float = 0.0


func setup(game: GameSim) -> void:
	sim = game
	ship = sim.ships[sim.me]
	_font = get_theme_font(&"font", &"LabelHeading")
	_size = get_theme_font_size(&"font_size", &"Label")
	_small = get_theme_font_size(&"font_size", &"LabelDim")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_add_help(Rect2(14.0, 14.0, 160.0, 156.0), Control.PRESET_TOP_LEFT, GAUGE_HELP)
	for i: int in RESOURCE_HELP.size():
		_resource_zones.append(_add_help(Rect2(180.0, 23.0 + 22.0 * i, 174.0, 22.0), Control.PRESET_TOP_LEFT, RESOURCE_HELP[i]))
	for i: int in Catalog.WEAPONS.size():
		var ammo: int = Catalog.WEAPONS[i].ammo
		_add_help(Rect2(86.0 * i - 258.0, -62.0, 80.0, 46.0), Control.PRESET_CENTER_BOTTOM, "Láser. Tecla 1. No gasta munición, solo carga." if ammo < 0 else "%s. %s" % [Catalog.ITEMS[ammo].title, Catalog.ITEMS[ammo].help])
	coach.setup(sim)
	coach.position = Vector2(14.0, 184.0)
	add_child(coach)
	minimap.setup(sim)
	add_child(minimap)
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap.offset_left = -16.0 - Minimap.SIDE
	minimap.offset_top = -16.0 - Minimap.SIDE
	minimap.offset_right = -16.0
	minimap.offset_bottom = -16.0
	orbit.setup(sim)
	add_child(orbit)
	orbit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	orbit.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	diplomacy.setup(sim)
	add_child(diplomacy)
	diplomacy.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	diplomacy.grow_horizontal = Control.GROW_DIRECTION_BOTH
	diplomacy.grow_vertical = Control.GROW_DIRECTION_BOTH
	# A la izquierda del panel de órbita y debajo de los medidores.
	diplomacy.position += Vector2(-168.0, 16.0)
	diplomacy_button = Ui.icon_button(&"diplomacy", "Q", "Diplomacia: propón la paz, alíate, regala o declara la guerra.", diplomacy.toggle)
	add_child(diplomacy_button)
	diplomacy_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	diplomacy_button.position += Vector2(52.0, 6.0)
	comms.setup(sim)
	comms.position = Vector2(14.0, 184.0)
	add_child(comms)
	comms_button = Ui.icon_button(&"comms", "T", "Comunicaciones: tu misión secreta, las esferas y los mensajes.", comms.toggle)
	add_child(comms_button)
	comms_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	comms_button.position += Vector2(118.0, 6.0)
	# Ocupan el mismo lugar: abrir uno cierra el otro.
	comms.visibility_changed.connect(func() -> void:
		if comms.visible:
			diplomacy.hide())
	diplomacy.visibility_changed.connect(func() -> void:
		if diplomacy.visible:
			comms.hide())
	_comms_dot.text = "●"
	_comms_dot.modulate = Palette.color(&"alert")
	comms_button.add_child(_comms_dot)
	_comms_dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_comms_dot.position += Vector2(4.0, -8.0)
	_feed.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_feed.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_feed.offset_left = 20.0
	_feed.offset_top = -16.0
	_feed.offset_bottom = -16.0
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	sim.notice.connect(func(captain: int, text: String, kind: StringName) -> void:
		if captain == Rules.NONE or captain == sim.me:
			comms.receive(text, kind)
			notify(text, kind))


## Zona del HUD que explica sus íconos al pasar el ratón.
func _add_help(area: Rect2, corner: Control.LayoutPreset, text: String) -> Control:
	var zone := Control.new()
	add_child(zone)
	zone.set_anchors_preset(corner)
	zone.offset_left = area.position.x
	zone.offset_top = area.position.y
	zone.offset_right = area.end.x
	zone.offset_bottom = area.end.y
	zone.tooltip_text = text
	# Explica pero no tapa: el clic encima también dispara.
	zone.mouse_filter = Control.MOUSE_FILTER_PASS
	zone.add_to_group(&"help")
	return zone


static func captain_name(game: GameSim, id: int) -> String:
	return game.captain_title(id)


static func side_name(game: GameSim, p: PlanetState) -> String:
	if p.ruin_t > 0.0:
		return "Arrasado, inhabitable %s" % Ui.clock(p.ruin_t)
	if p.empire == 0:
		return "Deshabitado"
	var mine: int = game.ships[game.me].side
	var pact: String = "" if game.side_of(p) == mine else ", " + Diplomacy.NAMES[game.stance(p, mine)].to_lower()
	var who: int = game.owner_of(p)
	if who >= 0:
		return "Colonia tuya" if who == game.me else "Colonia de %s%s" % [captain_name(game, who), pact]
	var side: int = game.side_of(p)
	var mood: String = "indeciso" if side == Rules.NONE else ("afín a ti" if side == game.ships[game.me].side else "afín a %s" % captain_name(game, game.head_of(side)))
	return "%s (%s), %s%s" % [Catalog.POWERS[p.empire], game.race_of(p).title, mood, pact]


static func planets_text(count: int) -> String:
	return "1 planeta" if count == 1 else "%d planetas" % count


func notify(text: String, kind: StringName) -> void:
	var line: Label = Ui.label(text)
	line.modulate = Palette.color(kind)
	_feed.add_child(line)
	if _feed.get_child_count() > 5:
		_feed.get_child(0).free()
	var fade: Tween = line.create_tween()
	fade.tween_interval(FEED_TIME)
	fade.tween_property(line, "modulate:a", 0.0, 0.5)
	fade.tween_callback(line.queue_free)


func _process(dt: float) -> void:
	_clock += dt
	if sim != null:
		comms_button.text = ("T  " + comms.brief()).strip_edges()
		_comms_dot.visible = comms.unread
		# El pad ocupa el lugar de los consejos y ya muestra los avisos.
		coach.visible = not comms.visible
		_feed.visible = not comms.visible
		queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	_draw_gauges(Vector2(92.0, 92.0))
	_draw_weapons()
	_draw_score()
	_draw_sphere_alert()
	_draw_prompt()


func _text(at: Vector2, text: String, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, small: bool = false) -> void:
	var px: int = _small if small else _size
	var width: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var shift: float = [0.0, width / 2.0, width][align]
	draw_string(_font, at - Vector2(shift, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _icon(name: StringName, center: Vector2, side: float, color: Color) -> void:
	draw_texture_rect(Ui.icon(name), Rect2(center - Vector2.ONE * side / 2.0, Vector2.ONE * side), false, color)


## Ícono y texto; `at` es el inicio del renglón.
func _tag(at: Vector2, name: StringName, text: String, color: Color) -> void:
	_icon(name, at + Vector2(9.0, -5.0), 18.0, color)
	_text(at + Vector2(25.0, 0.0), text, color)


func _arc(center: Vector2, radius: float, value: float, color: Color) -> void:
	var from: float = PI * 0.75
	draw_arc(center, radius, from, from + PI * 1.5, 48, Palette.color(&"border"), 7.0, true)
	if value > 0.0:
		draw_arc(center, radius, from, from + PI * 1.5 * minf(value, 1.0), 48, color, 7.0, true)


func _draw_gauges(center: Vector2) -> void:
	draw_rect(Rect2(center.x, 14.0, 262.0, 146.0), Palette.color(&"surface"))
	draw_circle(center, 78.0, Palette.color(&"surface"))
	var low: bool = ship.energy < Rules.LOW_ENERGY
	var energy: Color = Palette.color(&"alert", 0.65 + 0.35 * sin(_clock * 8.0)) if low else Palette.color(&"energy")
	_arc(center, 70.0, ship.energy / ship.max_energy(), energy)
	_arc(center, 58.0, ship.charge / ship.max_charge(), Palette.color(&"mineral"))
	_arc(center, 46.0, ship.shield_pool / Rules.SHIELD_POOL if ship.inv[Rules.Item.SHIELD] > 0 else 0.0, Palette.color(&"shield", 1.0 if ship.layers() > 0 else 0.35))
	_text(center + Vector2(0.0, -8.0), Ui.number(ship.energy), energy, HORIZONTAL_ALIGNMENT_CENTER)
	_text(center + Vector2(0.0, 9.0), Ui.number(ship.charge), Palette.color(&"mineral"), HORIZONTAL_ALIGNMENT_CENTER, true)
	_icon(&"shield", center + Vector2(0.0, 37.0), 13.0, Palette.color(&"shield"))
	_text(center + Vector2(0.0, 26.0), str(ship.inv[Rules.Item.SHIELD]) + (" ×%s" % str(sim.shelter(ship)).replace(".", ",") if sim.shelter(ship) > 1.0 else "") if ship.shields_up else "abajo", Palette.color(&"shield"), HORIZONTAL_ALIGNMENT_CENTER, true)
	_text(center + Vector2(0.0, 70.0), "vel %.1f" % ship.notch(), Palette.color(&"text_dim"), HORIZONTAL_ALIGNMENT_CENTER, true)
	var x: float = center.x + 92.0
	_tag(Vector2(x, 40.0), &"credits", Ui.number(ship.credits), Palette.color(&"mineral"))
	_tag(Vector2(x, 62.0), &"ore", "%s / %s t" % [Ui.number(ship.cargo), Ui.number(ship.max_cargo())], Palette.color(&"text"))
	_tag(Vector2(x, 84.0), &"colonists", Ui.number(ship.colonists), Palette.color(&"text"))
	_tag(Vector2(x, 106.0), &"hull", str(ship.hulls), Palette.color(&"text"))
	var income: int = 0
	for trader: ShipState in sim.routes_of(sim.me):
		income += OrbitPanel.route_rate(sim, sim.planets[trader.route_from], sim.planets[trader.route_to], ship.race)
	# Las dos últimas filas solo existen si hay algo que mostrar.
	_resource_zones[4].visible = income > 0
	_resource_zones[5].visible = ship.loan > 0
	if income > 0:
		_tag(Vector2(x, 128.0), &"routes", "+%s/min" % Ui.number(income), Palette.color(&"city"))
	if ship.loan > 0:
		_tag(Vector2(x, 150.0), &"debt", Ui.number(ship.loan), Palette.color(&"alert"))


func _draw_weapons() -> void:
	var cell := Vector2(86.0, 46.0)
	var start := Vector2(size.x / 2.0 - cell.x * 3.0, size.y - cell.y - 16.0)
	for i: int in Catalog.WEAPONS.size():
		var def: WeaponDef = Catalog.WEAPONS[i]
		var box := Rect2(start + Vector2(cell.x * i, 0.0), cell - Vector2(6.0, 0.0))
		var usable: bool = def.ammo < 0 or ship.inv[def.ammo] > 0
		draw_rect(box, Palette.color(&"surface"))
		if ship.cooldowns[i] > 0.0:
			draw_rect(Rect2(box.position, Vector2(box.size.x * ship.cooldowns[i] / def.cooldown, box.size.y)), Palette.color(&"player", 0.18))
		draw_rect(box, Palette.color(&"player" if i == weapon else &"border"), false, 2.0 if i == weapon else 1.0)
		var tint: Color = Palette.color(&"text" if usable else &"text_dim", 1.0 if usable else 0.6)
		_text(box.position + Vector2(8.0, 18.0), "%d" % (i + 1), Palette.color(&"player" if i == weapon else &"text_dim"))
		_text(box.position + Vector2(box.size.x - 8.0, 18.0), "∞" if def.ammo < 0 else str(ship.inv[def.ammo]), tint, HORIZONTAL_ALIGNMENT_RIGHT)
		_icon(StringName((Rules.Weapon.keys()[i] as String).to_lower()), box.position + Vector2(box.size.x / 2.0, 28.0), 24.0, tint)
	var owned: Array[Array] = []
	for device: Array in DEVICES:
		if ship.inv[device[1]] > 0:
			var on: bool = [ship.stealth, ship.scream, ship.beam_t > 0.0, warp_armed][DEVICES.find(device)]
			owned.append([Controls.key_name(device[0]), Ui.item_icon(device[1]), on])
	for i: int in owned.size():
		var at := Vector2(size.x / 2.0 + 58.0 * (i - (owned.size() - 1) / 2.0), start.y - 16.0)
		if owned[i][2]:
			draw_rect(Rect2(at - Vector2(26.0, 12.0), Vector2(52.0, 24.0)), Palette.color(&"shield", 0.25))
		_text(at + Vector2(-20.0, 5.0), owned[i][0], Palette.color(&"text_dim"))
		_icon(owned[i][1], at + Vector2(10.0, 0.0), 20.0, Palette.color(&"shield"))


func _draw_score() -> void:
	var center := Vector2(size.x / 2.0, 34.0)
	if orbit.visible and size.x < 1500.0:
		center.x = size.x / 2.0 - 40.0
	var left: float = sim.config.minutes * 60.0 - sim.time if sim.config.minutes > 0 else sim.time
	var clock: String = "%02d:%02d" % [int(maxf(left, 0.0)) / 60, int(maxf(left, 0.0)) % 60]
	_text(center, clock, Palette.color(&"alert" if sim.config.minutes > 0 and left < 300.0 else &"text"), HORIZONTAL_ALIGNMENT_CENTER)
	var total: float = 0.0
	for side: int in sim.sides:
		total += sim.score(side)
	var bar := Rect2(center + Vector2(-140.0, 9.0), Vector2(280.0, 5.0))
	for side: int in sim.sides:
		bar.size.x = 280.0 * sim.score(side) / maxf(total, 1.0)
		draw_rect(bar, Palette.captain(sim.head_of(side)))
		bar.position.x += bar.size.x
	var step: float = 88.0
	var first: int = sim.leader()
	for i: int in sim.captains:
		var captain: ShipState = sim.ships[i]
		var at: Vector2 = center + Vector2(step * (i - (sim.captains - 1) / 2.0) - 14.0, 30.0)
		var gone: bool = sim.fallen[captain.side] or captain.eliminated
		var tint: Color = Palette.captain(i, 0.4 if gone else 1.0)
		WorldView.draw_emblem(self, at + Vector2(-12.0, 0.0), 5.0, i, i)
		if gone:
			_text(at + Vector2(0.0, 5.0), "fuera", tint, HORIZONTAL_ALIGNMENT_LEFT, true)
			continue
		_icon(&"planet", at + Vector2(5.0, 0.0), 14.0, tint)
		_text(at + Vector2(14.0, 5.0), str(sim.count_planets(captain.side)), tint, HORIZONTAL_ALIGNMENT_LEFT, true)
		_icon(&"hull", at + Vector2(37.0, 0.0), 14.0, tint)
		if captain.side != ship.side:
			var pact: int = sim.relation(ship.side, captain.side)
			_icon(DiplomacyPanel.ICONS[pact], at + Vector2(-12.0, 17.0), 13.0, Palette.color(DiplomacyPanel.COLORS[pact]))
		_text(at + Vector2(46.0, 5.0), str(captain.hulls + 1), tint, HORIZONTAL_ALIGNMENT_LEFT, true)
		if captain.side == first and (captain.side == ship.side or sim.at_war(ship.side, first)):
			_text(at + Vector2(-2.0, 23.0), "vale %s" % Ui.number(sim.captain_bounty(first)), Palette.color(&"mineral"), HORIZONTAL_ALIGNMENT_LEFT, true)


## La esfera más avanzada, arriba y en rojo, aunque el pad esté cerrado.
func _draw_sphere_alert() -> void:
	var first: int = Rules.NONE
	for sun: int in sim.suns.size():
		if sim.spheres[sun] != Rules.NONE and (first == Rules.NONE or sim.sphere_t[sun] > sim.sphere_t[first]):
			first = sun
	if first == Rules.NONE:
		return
	var mine: bool = sim.spheres[first] == ship.side
	var text: String = "%s en %s: gana en %s" % ["Tu esfera" if mine else "Esfera de %s" % sim.side_title(sim.spheres[first]), Dyson.NAMES[first], Ui.clock(maxf(Dyson.left(sim, first), 0.0))]
	var at := Vector2(size.x / 2.0 - (40.0 if orbit.visible and size.x < 1500.0 else 0.0), 114.0)
	var half: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x / 2.0 + 26.0
	var color: Color = Palette.color(&"energy" if mine else &"alert")
	draw_rect(Rect2(at - Vector2(half, 17.0), Vector2(half * 2.0, 32.0)), Palette.color(&"surface", 0.9))
	draw_rect(Rect2(at - Vector2(half, 17.0), Vector2(half * 2.0, 32.0)), color, false, 1.0)
	_icon(&"sphere", at + Vector2(-half + 14.0, -4.0), 18.0, color)
	_text(at + Vector2(8.0, 1.0), text, color, HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(at + Vector2(-half, 12.0), Vector2(half * 2.0 * clampf(sim.sphere_hp[first] / Dyson.toughness(sim), 0.0, 1.0), 3.0)), color)


func _draw_prompt() -> void:
	var text: String = ""
	var color: Color = Palette.color(&"text")
	if not ship.alive:
		text = "Quedaste fuera: observas la partida" if ship.eliminated else "Nave destruida. Reapareces en tu base."
		color = Palette.color(&"alert")
	elif warp_armed:
		text = "Elige el destino del salto en el radar"
	elif ship.orbit < 0 and sim.planet_at(ship.pos) != null:
		text = "E: orbitar %s" % sim.planet_at(ship.pos).title
	elif ship.orbit < 0 and ship.mining:
		text = "Minando, escudos abajo. Moverte lo interrumpe"
		color = Palette.color(&"mineral")
	elif ship.orbit < 0 and sim.asteroid_at(ship.pos) != null:
		text = "E: minar asteroide (%s t)" % Ui.number(sim.asteroid_at(ship.pos).ore) if ship.cargo < ship.max_cargo() else "Bodega llena: vende el mineral en un planeta"
	elif ship.orbit < 0 and sim.barrier_kills(ship):
		text = "No cruces la barrera: te destruiría"
		color = Palette.color(&"mineral")
	elif ship.orbit < 0 and ship.slow_t > 0.0:
		text = "Una mina frenó tus motores"
		color = Palette.color(&"alert")
	if text != "":
		_text(Vector2(size.x / 2.0, size.y - 112.0), text, color, HORIZONTAL_ALIGNMENT_CENTER)
