class_name Hud
extends Control
## Estado de la nave, armas, marcador y avisos.

const FEED_TIME: float = 6.0
const DEVICES: Array[Array] = [[&"stealth", Rules.Item.STEALTH, "Sigilo"], [&"scream", Rules.Item.SCREAM, "Disruptor"], [&"antiplague", Rules.Item.ANTIPLAGUE, "Antiplaga"], [&"warp", Rules.Item.WARP, "Salto"]]

var sim: GameSim
var ship: ShipState
var weapon: int = 0
var warp_armed: bool = false
var minimap := Minimap.new()
var orbit := OrbitPanel.new()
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
	_feed.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_feed.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_feed.offset_left = 20.0
	_feed.offset_top = -16.0
	_feed.offset_bottom = -16.0
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	sim.notice.connect(func(captain: int, text: String, kind: StringName) -> void:
		if captain == Rules.NONE or captain == sim.me:
			notify(text, kind))


## Nombre de un capitán: el de la persona o su raza, con una letra si es un rival.
static func captain_name(game: GameSim, id: int) -> String:
	if game.ships[id].pilot != "":
		return game.ships[id].pilot
	return game.ships[id].race.title + ("" if id == 0 else " " + "ABCDE"[id - 1])


static func side_name(game: GameSim, p: PlanetState) -> String:
	if p.ruin_t > 0.0:
		return "Arrasado, inhabitable %s" % Ui.clock(p.ruin_t)
	if p.empire == 0:
		return "Deshabitado"
	var who: int = game.owner_of(p)
	if who >= 0:
		return "Colonia tuya" if who == game.me else "Colonia de %s" % captain_name(game, who)
	var side: int = game.side_of(p)
	var mood: String = "indeciso" if side == Rules.NONE else ("afín a ti" if side == game.ships[game.me].side else "afín a %s" % captain_name(game, game.head_of(side)))
	return "%s (%s), %s" % [Catalog.POWERS[p.empire], game.race_of(p).title, mood]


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
		queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	_draw_gauges(Vector2(92.0, 92.0))
	_draw_weapons()
	_draw_score()
	_draw_prompt()


func _text(at: Vector2, text: String, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, small: bool = false) -> void:
	var px: int = _small if small else _size
	var width: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var shift: float = [0.0, width / 2.0, width][align]
	draw_string(_font, at - Vector2(shift, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _arc(center: Vector2, radius: float, value: float, color: Color) -> void:
	var from: float = PI * 0.75
	draw_arc(center, radius, from, from + PI * 1.5, 48, Palette.color(&"border"), 7.0, true)
	if value > 0.0:
		draw_arc(center, radius, from, from + PI * 1.5 * minf(value, 1.0), 48, color, 7.0, true)


func _draw_gauges(center: Vector2) -> void:
	draw_rect(Rect2(center.x, 14.0, 262.0, 146.0), Palette.color(&"surface"))
	draw_circle(center, 78.0, Palette.color(&"surface"))
	var low: bool = ship.energy < Rules.LOW_ENERGY * 0.4
	var energy: Color = Palette.color(&"alert", 0.65 + 0.35 * sin(_clock * 8.0)) if low else Palette.color(&"energy")
	_arc(center, 70.0, ship.energy / ship.max_energy(), energy)
	_arc(center, 58.0, ship.charge / ship.max_charge(), Palette.color(&"mineral"))
	_arc(center, 46.0, ship.shield_pool / Rules.SHIELD_POOL if ship.inv[Rules.Item.SHIELD] > 0 else 0.0, Palette.color(&"shield", 1.0 if ship.layers() > 0 else 0.35))
	_text(center + Vector2(0.0, -8.0), Ui.number(ship.energy), energy, HORIZONTAL_ALIGNMENT_CENTER)
	_text(center + Vector2(0.0, 9.0), Ui.number(ship.charge), Palette.color(&"mineral"), HORIZONTAL_ALIGNMENT_CENTER, true)
	_text(center + Vector2(0.0, 26.0), ("%d esc" % ship.inv[Rules.Item.SHIELD]) + (" ×%s" % str(sim.shelter(ship)).replace(".", ",") if sim.shelter(ship) > 1.0 else "") if ship.shields_up else "abajo", Palette.color(&"shield"), HORIZONTAL_ALIGNMENT_CENTER, true)
	_text(center + Vector2(0.0, 70.0), "vel %.1f" % ship.notch(), Palette.color(&"text_dim"), HORIZONTAL_ALIGNMENT_CENTER, true)
	var x: float = center.x + 92.0
	_text(Vector2(x, 40.0), "%s créditos" % Ui.number(ship.credits), Palette.color(&"mineral"))
	_text(Vector2(x, 62.0), "%s / %s t de mineral" % [Ui.number(ship.cargo), Ui.number(ship.max_cargo())], Palette.color(&"text"))
	_text(Vector2(x, 84.0), "%s colonos" % Ui.number(ship.colonists), Palette.color(&"text"))
	_text(Vector2(x, 106.0), "%d naves de reserva" % ship.hulls, Palette.color(&"text"))
	var income: int = 0
	for trader: ShipState in sim.routes_of(sim.me):
		income += OrbitPanel.route_rate(sim, sim.planets[trader.route_from], sim.planets[trader.route_to], ship.race)
	if income > 0:
		_text(Vector2(x, 128.0), "Comercio: +%s/min" % Ui.number(income), Palette.color(&"city"))
	if ship.loan > 0:
		_text(Vector2(x, 150.0), "Deuda: %s" % Ui.number(ship.loan), Palette.color(&"alert"))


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
		_text(box.position + Vector2(box.size.x / 2.0, 37.0), ["Láser", "Torpedo", "Mina", "Plasma", "Neutrón", "Plaga"][i], tint, HORIZONTAL_ALIGNMENT_CENTER, true)
	var owned: PackedStringArray = []
	for device: Array in DEVICES:
		if ship.inv[device[1]] > 0:
			var on: bool = [ship.stealth, ship.scream, ship.beam_t > 0.0, warp_armed][DEVICES.find(device)]
			owned.append("%s %s%s" % [Controls.key_name(device[0]), device[2], " activo" if on else ""])
	if not owned.is_empty():
		_text(Vector2(size.x / 2.0, start.y - 10.0), "   ".join(owned), Palette.color(&"shield"), HORIZONTAL_ALIGNMENT_CENTER, true)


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
	var step: float = 72.0
	for i: int in sim.captains:
		var captain: ShipState = sim.ships[i]
		var at: Vector2 = center + Vector2(step * (i - (sim.captains - 1) / 2.0) - 14.0, 30.0)
		var gone: bool = sim.fallen[captain.side] or captain.eliminated
		var tint: Color = Palette.captain(i, 0.4 if gone else 1.0)
		WorldView.draw_emblem(self, at + Vector2(-12.0, 0.0), 5.0, i, i)
		_text(at + Vector2(0.0, 5.0), "fuera" if gone else "%d pl ×%d" % [sim.count_planets(captain.side), captain.hulls + 1], tint, HORIZONTAL_ALIGNMENT_LEFT, true)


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
	if text != "":
		_text(Vector2(size.x / 2.0, size.y - 112.0), text, color, HORIZONTAL_ALIGNMENT_CENTER)
