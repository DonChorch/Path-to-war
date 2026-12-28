class_name Hud
extends Control
## Estado de la nave, armas, marcador y avisos. En peligro lleva la vida junto a la nave.

## La carga bajó a poca (1) o no alcanza para disparar (2).
signal drained(level: int)

const FEED_TIME: float = 6.0
const DEVICES: Array[Array] = [[&"stealth", Rules.Item.STEALTH], [&"scream", Rules.Item.SCREAM], [&"antiplague", Rules.Item.ANTIPLAGUE], [&"warp", Rules.Item.WARP]]
const GAUGE_HELP: String = "Vida (corazón): la resistencia de tu nave. En cero, la pierdes.\nSe recarga quieto o en órbita.\n\nCarga (batería): la gastan las armas, el velo y el Campo Banshee.\nSe recarga sola.\n\nImpulso (Mayús): tiene su propio tanque, la línea fina de adentro.\nSe ve mientras no está lleno.\n\nEscudo: cada capa reduce el daño a la mitad.\nSe compran más en la tienda. Tecla F: subir o bajar."
const CREDITS_HELP: String = "Créditos: para comprar, mejorar planetas, abrir rutas y mandar flotas.\nSe ganan vendiendo mineral, con rutas, tributos y recompensas."
const DEBT_HELP: String = "Deuda por préstamos. Mientras debas no puedes mejorar planetas.\nSe devuelve en cualquier planeta, en su primera pestaña."
## Un renglón por dato de la nave, en el orden en que se dibujan.
const SHIP_HELP: PackedStringArray = [
	"Mineral en la bodega.\nMínalo en planetas vacíos o asteroides (E) y véndelo en un planeta habitado.\nLas bodegas extra la agrandan.",
	"Colonos a bordo. Suben solos al orbitar planetas que te prefieren.\nCon 200 fundas una colonia en un planeta vacío.",
	"Naves de reserva. Si te destruyen, vuelves en una de ellas.\nSin reservas, la próxima derrota te deja fuera.",
	"Velocidad de tu nave.",
]
const KIND_ICON: Dictionary[StringName, StringName] = {&"alert": &"debt", &"mineral": &"credits", &"energy": &"check", &"shield": &"shield"}
## Vida, sobre el máximo, desde la que se avisa del peligro.
const LOW: float = 0.35
const NEAR: float = 6000.0
## Segundos sin peligro hasta que el HUD vuelve a la calma, y lo que dura a la vista un cobro.
const CALM_AFTER: float = 4.0
const POP_TIME: float = 3.5
## Media anchura de las seis armas; los aparatos alargan el panel a la derecha.
const HALF: float = 184.0
## Recursos de la nave, en la esquina de abajo a la izquierda: margen, alto del renglón del dinero, radio del fondo y de cada arco.
const CORNER: float = 24.0
const LIFT: float = 36.0
const PLATE: float = 174.0
const LIFE_R: float = 148.0
## Grosor del escudo, que envuelve la vida.
const SHEATH: float = 14.0
const CHARGE_R: float = 132.0
const BOOST_R: float = 125.0
## Altura de cada renglón de `SHIP_HELP`, desde el centro de los arcos.
const ROWS: PackedFloat32Array = [-47.0, -69.0, -91.0, -113.0]
const BREAK_TIME: float = 0.9
const FACE: float = 46.0
## Alto de la misión y de los consejos, bajo la fila de arriba.
const SIDE_TOP: float = 60.0
const RING: float = 74.0
## Parte de la carga desde la que se avisa, y a la que el aviso se va.
const CHARGE_LOW: float = 0.25
const CHARGE_CALM: float = 0.4
const QUEST_FLASH: float = 3.0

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
var _tally_t: float = 0.0
var _scores: PackedFloat32Array = []
var _worlds: PackedInt32Array = []
var _bounties: PackedInt32Array = []
var coach := Coach.new()
var _feed := VBoxContainer.new()
## Avisos urgentes, arriba al centro.
var _alerts := VBoxContainer.new()
var _credits_zone: Control
var _debt_zone: Control
var _face_zones: Array[Control] = []
var _weapon_zones: Array[Control] = []
var _card := StyleBoxFlat.new()
var _frame := StyleBoxFlat.new()
var _chip := StyleBoxFlat.new()
var _font: Font
var _size: int
var _small: int
var _big: int
var _clock: float = 0.0
## 0 en calma, 1 en peligro.
var _heat: float = 0.0
var _hot_t: float = 0.0
var _foes: Array[ShipState] = []
## Aviso de carga: 0 ninguno, 1 poca, 2 no alcanza para disparar.
var _drain: int = 0
## Avance de la misión ya anunciado, y lo que le queda de brillo a su botón.
var _quest_step: int = Rules.NONE
var _quest_t: float = 0.0
var _seen_credits: int = 0
var _seen_time: float = 0.0
var _pop: int = 0
var _pop_t: float = 0.0
var _seen_layers: int = 0
var _was_alive: bool = false
## Capas de escudo que se están rompiendo: `layer` y `age`, de 0 a 1.
var _breaks: Array[Dictionary] = []


## Zona del dinero: su cartel lista lo que entra por minuto, cada cosa con su ícono.
class MoneyZone extends Control:
	var income: Callable

	func _make_custom_tooltip(_text: String) -> Object:
		var box := VBoxContainer.new()
		box.add_child(Ui.label("Ingresos por minuto", &"LabelDim"))
		for entry: Array in income.call():
			var row := HBoxContainer.new()
			row.custom_minimum_size.x = 210.0
			row.add_child(Ui.picture(entry[0], 20.0, entry[3]))
			var name_: Label = Ui.label(entry[1])
			name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_)
			var value: Label = Ui.label("+" + Ui.number(entry[2]))
			value.modulate = Palette.color(entry[3])
			row.add_child(value)
			box.add_child(row)
		return box


func setup(game: GameSim) -> void:
	sim = game
	ship = sim.ships[sim.me]
	_tally()
	_seen_credits = ship.credits
	_seen_time = sim.time
	_seen_layers = ship.inv[Rules.Item.SHIELD]
	_font = get_theme_font(&"font", &"LabelHeading")
	_size = get_theme_font_size(&"font_size", &"Label")
	_small = get_theme_font_size(&"font_size", &"LabelDim")
	_big = get_theme_font_size(&"font_size", &"LabelHeading")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_build_boxes()
	_credits_zone = _add_help(Rect2(CORNER - 8.0, -CORNER - LIFT + 9.0, PLATE + 8.0, LIFT), Control.PRESET_BOTTOM_LEFT, CREDITS_HELP, MoneyZone.new())
	(_credits_zone as MoneyZone).income = income
	_debt_zone = _add_help(Rect2(CORNER + PLATE + 8.0, -CORNER - LIFT + 14.0, 130.0, 26.0), Control.PRESET_BOTTOM_LEFT, DEBT_HELP)
	_add_help(Rect2(CORNER - 8.0, -CORNER - LIFT - PLATE, PLATE + 8.0, PLATE + 8.0), Control.PRESET_BOTTOM_LEFT, GAUGE_HELP)
	for i: int in SHIP_HELP.size():
		_add_help(Rect2(CORNER, -CORNER - LIFT + ROWS[i], 112.0 - 10.0 * i, 21.0), Control.PRESET_BOTTOM_LEFT, SHIP_HELP[i])
	for i: int in Catalog.WEAPONS.size():
		_weapon_zones.append(_add_help(Rect2(-HALF + 62.0 * i, -70.0, 58.0, 54.0), Control.PRESET_CENTER_BOTTOM, ""))
	_translate()
	for i: int in sim.captains:
		_face_zones.append(_add_help(Rect2(0.0, 0.0, FACE, 90.0), Control.PRESET_TOP_LEFT, ""))
	coach.setup(sim)
	add_child(coach)
	coach.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	coach.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	coach.offset_left = -12.0
	coach.offset_right = -12.0
	coach.offset_top = SIDE_TOP
	minimap.setup(sim)
	add_child(minimap)
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap.offset_left = -16.0 - Minimap.SIDE
	minimap.offset_top = -16.0 - Minimap.SIDE
	minimap.offset_right = -16.0
	minimap.offset_bottom = -16.0
	orbit.setup(sim)
	add_child(orbit)
	orbit.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	diplomacy.setup(sim)
	add_child(diplomacy)
	diplomacy_button = Ui.icon_button(&"diplomacy", "Q", "Diplomacia: propón la paz, alíate, regala o declara la guerra.", diplomacy.toggle)
	add_child(diplomacy_button)
	diplomacy_button.draw.connect(func() -> void:
		if diplomacy.asked() != null and not diplomacy.visible:
			diplomacy_button.draw_style_box(Ui.neon(), Rect2(Vector2.ZERO, diplomacy_button.size)))
	comms.setup(sim)
	add_child(comms)
	comms_button = Ui.icon_button(&"comms", "T", "Misión secreta: tu avance, las esferas y los mensajes.", comms.toggle)
	add_child(comms_button)
	comms_button.draw.connect(_draw_quest_button)
	# Abrir uno cierra el otro.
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
	_feed.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_feed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_feed.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_feed.offset_left = -16.0
	_feed.offset_right = -16.0
	_feed.offset_bottom = -Minimap.SIDE - 28.0
	_feed.offset_top = _feed.offset_bottom
	for box: VBoxContainer in [_feed, _alerts]:
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override(&"separation", 4)
		add_child(box)
	sim.ship_hit.connect(func(id: int, _damage: int, _lost: bool) -> void:
		if id == ship.id:
			_hot_t = CALM_AFTER)
	sim.notice.connect(func(captain: int, key: StringName, args: Dictionary, kind: StringName) -> void:
		if captain == Rules.NONE or captain == sim.me:
			comms.receive(key, args, kind)
			notify(say(sim, Notices.TEXT[key], args), kind))


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and sim != null:
		_translate()


## Textos con datos que se arman una sola vez.
func _translate() -> void:
	for i: int in _weapon_zones.size():
		var ammo: int = Catalog.WEAPONS[i].ammo
		_weapon_zones[i].tooltip_text = tr("Láser. Tecla 1. No gasta munición, solo carga.") if ammo < 0 else "%s. %s" % [tr(Catalog.ITEMS[ammo].title), tr(Catalog.ITEMS[ammo].help)]


func _build_boxes() -> void:
	_card.bg_color = Palette.color(&"space", 0.8)
	_card.border_color = Palette.color(&"hull", 0.35)
	_card.set_border_width_all(1)
	_card.border_width_top = 2
	_card.set_corner_radius_all(10)
	_card.shadow_color = Palette.color(&"space", 0.6)
	_card.shadow_size = 8
	_frame.draw_center = false
	_frame.set_border_width_all(3)
	_frame.set_corner_radius_all(6)
	_chip.bg_color = Palette.color(&"space", 0.78)
	_chip.border_width_left = 3
	_chip.set_corner_radius_all(3)
	_chip.content_margin_left = 10.0
	_chip.content_margin_right = 12.0
	_chip.content_margin_top = 4.0
	_chip.content_margin_bottom = 4.0


## Zona del HUD que explica sus íconos al pasar el ratón.
func _add_help(area: Rect2, corner: Control.LayoutPreset, text: String, zone: Control = Control.new()) -> Control:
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


## Nombre de un capitán: el de la persona o su raza, con una letra si es un rival.
static func captain_name(game: GameSim, id: int) -> String:
	return race_name(game, id) + ("" if id == 0 or game.ships[id].pilot != "" else " " + "ABCDE"[id - 1])


static func race_name(game: GameSim, id: int) -> String:
	return game.ships[id].pilot if game.ships[id].pilot != "" else str(TranslationServer.translate(game.ships[id].race.title, &"captain"))


static func faction_name(game: GameSim, side: int) -> String:
	return captain_name(game, game.head_of(side))


## Aviso o motivo de `Notices` en el idioma de quien mira.
static func say(game: GameSim, text: String, args: Dictionary) -> String:
	var words: Dictionary = {}
	for name_: String in args:
		var id: int = args[name_]
		match name_:
			"who", "foe":
				words[name_] = captain_name(game, id)
			"race":
				words[name_] = race_name(game, id)
			"planet":
				words[name_] = game.planets[id].title
			"item":
				words[name_] = TranslationServer.translate(Catalog.ITEMS[id].title)
			"sun":
				words[name_] = Dyson.NAMES[id]
			"quest":
				words[name_] = TranslationServer.translate(Secrets.LIST[id]["title"])
			"time":
				words[name_] = Ui.clock(id)
			_:
				words[name_] = id
	return str(TranslationServer.translate(text)).format(words)


static func side_name(game: GameSim, p: PlanetState) -> String:
	if p.ruin_t > 0.0:
		return TranslationServer.translate("Arrasado, inhabitable %s") % Ui.clock(p.ruin_t)
	if p.empire == 0:
		return TranslationServer.translate("Deshabitado")
	var mine: int = game.ships[game.me].side
	var pact: String = "" if game.side_of(p) == mine else ", " + str(TranslationServer.translate(Diplomacy.NAMES[game.stance(p, mine)])).to_lower()
	var who: int = game.owner_of(p)
	if who >= 0:
		return TranslationServer.translate("Colonia tuya") if who == game.me else TranslationServer.translate("Colonia de %s") % captain_name(game, who) + pact
	var side: int = game.side_of(p)
	var mood: String = TranslationServer.translate("indeciso") if side == Rules.NONE else (TranslationServer.translate("afín a ti") if side == game.ships[game.me].side else TranslationServer.translate("afín a %s") % faction_name(game, side))
	return "%s (%s), %s%s" % [TranslationServer.translate(Catalog.POWERS[p.empire]), TranslationServer.translate(game.race_of(p).title), mood, pact]


static func planets_text(count: int) -> String:
	return TranslationServer.translate_plural("%d planeta", "%d planetas", count) % count


## Lo urgente va al centro; lo demás, sobre el radar. Los repetidos se juntan en uno con «×N».
func notify(text: String, kind: StringName) -> void:
	var urgent: bool = kind == &"alert"
	var box: VBoxContainer = _alerts if urgent else _feed
	for old: Node in box.get_children():
		if old.get_meta(&"text") == text:
			var count: int = old.get_meta(&"count") + 1
			old.set_meta(&"count", count)
			(old.get_meta(&"line") as Label).text = "%s  ×%d" % [text, count]
			_fade(old)
			return
	var card := PanelContainer.new()
	var look: StyleBoxFlat = _chip.duplicate()
	look.border_color = Palette.color(kind)
	card.add_theme_stylebox_override(&"panel", look)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if urgent else Control.SIZE_SHRINK_END
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	row.add_child(Ui.picture(KIND_ICON.get(kind, &"tip"), 16.0, kind))
	var line: Label = Ui.label(text)
	row.add_child(line)
	card.set_meta(&"text", text)
	card.set_meta(&"count", 1)
	card.set_meta(&"line", line)
	box.add_child(card)
	if box.get_child_count() > (2 if urgent else 5):
		box.get_child(0).free()
	_fade(card)


## Empieza a contar de nuevo si el aviso se repite.
func _fade(card: Control) -> void:
	if card.has_meta(&"fade"):
		(card.get_meta(&"fade") as Tween).kill()
	card.modulate.a = 1.0
	var fade: Tween = card.create_tween()
	card.set_meta(&"fade", fade)
	fade.tween_interval(FEED_TIME)
	fade.tween_property(card, "modulate:a", 0.0, 0.5)
	fade.tween_callback(card.queue_free)


func _process(dt: float) -> void:
	_clock += dt
	if sim == null:
		return
	_tally_t -= dt
	if _tally_t <= 0.0:
		_tally()
	_watch_danger(dt)
	_watch_credits(dt)
	_watch_layers(dt)
	_watch_charge()
	_watch_quest(dt)
	_place_panels()
	diplomacy_button.queue_redraw()
	comms_button.queue_redraw()
	comms_button.text = comms.brief() + "  T"
	_comms_dot.visible = comms.unread
	# La misión ocupa el lugar de los consejos y guarda los avisos.
	coach.visible = not comms.visible
	minimap.lit = warp_armed and sim.mission >= 0 and Missions.LIST[sim.mission].get("item", Rules.NONE) == Rules.Item.WARP
	_feed.visible = not comms.visible and not diplomacy.visible
	queue_redraw()


## Puntos, planetas y recompensas recorren los 64 planetas por cada bando: en cada cuadro costaban más que dibujar la partida.
func _tally() -> void:
	_tally_t = 0.25
	_scores.clear()
	for side: int in sim.sides:
		_scores.append(sim.score(side))
	_worlds.clear()
	_bounties.clear()
	var first: int = sim.leader()
	for i: int in sim.captains:
		var side: int = sim.ships[i].side
		_worlds.append(Fog.count_planets(sim, ship.side, side))
		_bounties.append(sim.captain_bounty(sim.ships[i]) if side == first else 0)


func _watch_danger(dt: float) -> void:
	_foes.clear()
	var eyes: PackedVector2Array = Fog.lookouts(sim, ship.side)
	for i: int in sim.captains:
		var other: ShipState = sim.ships[i]
		if other.alive and other.side != ship.side and sim.at_war(ship.side, other.side) and ship.sees(other) and Rules.delta(ship.pos, other.pos).length() < NEAR * 2.0 and Fog.spots(sim, ship.side, other, eyes):
			_foes.append(other)
	if low() or _foes.any(_near):
		_hot_t = CALM_AFTER
	_hot_t = 0.0 if ship.orbit >= 0 or not ship.alive else maxf(_hot_t - dt, 0.0)
	_heat = move_toward(_heat, 1.0 if _hot_t > 0.0 else 0.0, dt * 4.0)


func _watch_credits(dt: float) -> void:
	var change: int = ship.credits - _seen_credits
	_seen_credits = ship.credits
	_pop_t = maxf(_pop_t - dt, 0.0)
	# Al volver a una partida en red, el salto es la puesta al día y no un cobro.
	var synced: bool = sim.time - _seen_time > 2.0
	_seen_time = sim.time
	if change != 0 and not synced:
		_pop = _pop + change if _pop_t > 0.0 else change
		_pop_t = POP_TIME
	_debt_zone.visible = ship.loan > 0


## Lo que entra por minuto, los planetas juntos y las rutas juntas: ícono, nombre, créditos y color.
func income() -> Array[Array]:
	var worlds: int = 0
	var taxes: float = 0.0
	for p: PlanetState in sim.planets:
		if sim.side_of(p) == ship.side:
			worlds += 1
			taxes += sim.tribute(p)
	var routes: Array[ShipState] = sim.routes_of(sim.me)
	var trade: int = 0
	for trader: ShipState in routes:
		trade += OrbitPanel.route_rate(sim, sim.planets[trader.route_from], sim.planets[trader.route_to], ship)
	return [[&"planet", tr("Planetas (%d)") % worlds, taxes, &"text"], [&"routes", tr("Rutas (%d)") % routes.size(), trade, &"text"], [&"credits", "Total", taxes + trade, &"mineral"]]


## Un aviso no se va hasta que la carga se repone un poco: así no parpadea al disparar.
func _watch_charge() -> void:
	var before: int = _drain
	if not ship.alive or ship.orbit >= 0 or ship.charge > ship.max_charge() * CHARGE_CALM:
		_drain = 0
		return
	var now: int = 2 if ship.charge <= Rules.SHOT_COST else int(ship.charge <= ship.max_charge() * CHARGE_LOW)
	_drain = maxi(now, mini(before, 1) if ship.charge > Rules.SHOT_COST * 2.0 else before)
	if _drain > before:
		drained.emit(_drain)


## Anuncia cada paso de la misión: de a uno si son pocos, o cada cuarto.
func _watch_quest(dt: float) -> void:
	_quest_t = maxf(_quest_t - dt, 0.0)
	var quest: int = sim.quests[ship.side]
	if quest == Rules.NONE:
		return
	var goal: float = Secrets.goal(sim, ship.side, quest)
	var step: int = mini(int(sim.quest_now[ship.side] * (1.0 if goal < 100.0 else 4.0 / goal)), int(goal))
	if _quest_step != Rules.NONE and step > _quest_step:
		_quest_t = QUEST_FLASH
		notify(tr("Misión {0}: {1}").format([tr(Secrets.LIST[quest]["title"]), CommsPanel.progress_text(sim.quest_now[ship.side], goal)]), &"energy")
	_quest_step = maxi(step, _quest_step)


## El avance llena el botón por abajo. Brilla mientras falta elegir y con cada paso.
func _draw_quest_button() -> void:
	if comms.choosing() or _quest_t > 0.0:
		comms_button.draw_style_box(Ui.neon(), Rect2(Vector2.ZERO, comms_button.size))
	var part: float = comms.part()
	if part > 0.0:
		comms_button.draw_rect(Rect2(4.0, comms_button.size.y - 5.0, (comms_button.size.x - 8.0) * part, 3.0), Palette.color(&"energy"))


## Capas propias que se rompieron desde el último cuadro.
func _watch_layers(dt: float) -> void:
	for hit: Dictionary in _breaks:
		hit["age"] += dt / BREAK_TIME
	_breaks = _breaks.filter(func(hit: Dictionary) -> bool: return hit["age"] < 1.0)
	var layers: int = ship.inv[Rules.Item.SHIELD]
	# Al reaparecer cambia el equipo, pero nada se rompió.
	if ship.alive and _was_alive:
		for i: int in range(layers, _seen_layers):
			_breaks.append({"layer": i, "age": 0.0})
	_seen_layers = layers
	_was_alive = ship.alive


## Con el planeta a la izquierda, lo de arriba se corre a la derecha de él.
func _place_panels() -> void:
	diplomacy_button.position = Vector2(_middle() + _row_half() - 68.0, 18.0)
	comms_button.reset_size()
	comms_button.position = Vector2(size.x - comms_button.size.x - 12.0, 10.0)
	# El botón lleva el ícono de tu misión: así se entiende de qué es el «0/6».
	var quest: int = sim.quests[ship.side]
	comms_button.icon = Ui.icon(&"comms" if quest == Rules.NONE else Secrets.LIST[quest]["icon"])
	var taken: float = orbit.size.x + 20.0 if orbit.visible else 0.0
	diplomacy.position = Vector2(maxf((size.x - diplomacy.size.x) / 2.0, taken), (size.y - diplomacy.size.y) / 2.0 + 16.0)
	if diplomacy.position.x + diplomacy.size.x > minimap.position.x:
		diplomacy.position.y = minf(diplomacy.position.y, minimap.position.y - diplomacy.size.y - 8.0)
	# El tutorial se sigue leyendo con Diplomacia abierta: el panel sube y la tarjeta va debajo.
	coach.position = Vector2(size.x - coach.size.x - 12.0, SIDE_TOP)
	if diplomacy.visible and coach.talking():
		diplomacy.position.y = SIDE_TOP
		coach.position = diplomacy.position + Vector2(0.0, diplomacy.size.y + 8.0)
	comms.tall = minimap.position.y - SIDE_TOP - 8.0
	comms.reset_size()
	var picking: bool = comms.choosing()
	comms.position = Vector2(maxf(_middle() - comms.size.x / 2.0, taken), 112.0) if picking else Vector2(size.x - comms.size.x - 12.0, SIDE_TOP)
	_alerts.reset_size()
	_alerts.position = Vector2(_middle() - _alerts.size.x / 2.0, 112.0 + 34.0 * (int(_first_sphere() != Rules.NONE) + int(Secrets.rival_near(sim, ship.side))))
	if picking and comms.visible:
		_alerts.position.y = comms.position.y + comms.size.y + 8.0
	for i: int in sim.captains:
		_face_zones[i].position = _face(i).position
		_face_zones[i].tooltip_text = _face_help(i)


func _face_help(i: int) -> String:
	var who: String = tr("Tú") if i == sim.me else captain_name(sim, i)
	if _bounty(i) == 0:
		return who
	var why: String = "%s: va primero.\nSi destruyes su nave, cobras %s créditos."
	if i == sim.me:
		why = "%s: vas primero.\nQuien te destruya cobra %s créditos."
	elif sim.ships[i].side == ship.side:
		why = "%s: van primero.\nQuien destruya su nave cobra %s créditos."
	return tr(why) % [who, Ui.number(_bounty(i))]


func low() -> bool:
	return ship.energy < maxf(ship.max_energy() * LOW, Rules.LOW_ENERGY)


func _near(other: ShipState) -> bool:
	return Rules.delta(ship.pos, other.pos).length() < NEAR


func _gone(i: int) -> bool:
	return sim.fallen[sim.ships[i].side] or sim.ships[i].eliminated


## Recompensa por el que va primero, o 0.
func _bounty(i: int) -> int:
	var side: int = sim.ships[i].side
	if _gone(i) or (side != ship.side and not sim.at_war(ship.side, side)):
		return 0
	return _bounties[i]


## Con más de cuatro capitanes las caras se juntan para no pisar la misión.
func _step() -> float:
	return 66.0 if sim.captains <= 4 else 57.0


func _row_half() -> float:
	return (146.0 + _step() * sim.captains) / 2.0


func _middle() -> float:
	return maxf(size.x / 2.0, orbit.size.x + 28.0 + _row_half()) if orbit.visible else size.x / 2.0


func _face(i: int) -> Rect2:
	return Rect2(_middle() - _row_half() + 72.0 + _step() * i, 13.0, FACE, FACE)


func _draw() -> void:
	if sim == null:
		return
	if low() and ship.alive:
		_draw_red_edges()
	_draw_gauges()
	_draw_weapons()
	_draw_near_ship()
	_draw_score()
	_draw_sphere_alert()
	_draw_quest_alert()
	_draw_prompt()


func _text(at: Vector2, text: String, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, px: int = _size, outline: int = 0) -> float:
	var width: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	at.x -= [0.0, width / 2.0, width][align]
	if outline > 0:
		draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, Palette.color(&"space", 0.85 * color.a))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	return width


func _icon(name: StringName, center: Vector2, side: float, color: Color) -> void:
	draw_texture_rect(Ui.icon(name), Rect2(center - Vector2.ONE * side / 2.0, Vector2.ONE * side), false, color)


func _shade(box: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]), PackedColorArray([top, top, bottom, bottom]))


## Con poca vida, un latido rojo por segundo en los bordes.
func _draw_red_edges() -> void:
	var red: Color = Palette.color(&"alert", 0.2 + 0.08 * sin(_clock * TAU))
	var none := Color(red, 0.0)
	_shade(Rect2(0.0, 0.0, size.x, 90.0), red, none)
	_shade(Rect2(0.0, size.y - 90.0, size.x, 90.0), none, red)
	for edge: Array in [[0.0, 130.0], [size.x, size.x - 130.0]]:
		draw_polygon(PackedVector2Array([Vector2(edge[0], 0.0), Vector2(edge[1], 0.0), Vector2(edge[1], size.y), Vector2(edge[0], size.y)]), PackedColorArray([red, none, none, red]))


## Lo que lleva la nave, sus reservas y la velocidad, en el hueco de los arcos: abajo, donde hay más ancho, lo más largo.
func _draw_ship(at: Vector2) -> void:
	var white: Color = Palette.color(&"text")
	_row(at + Vector2(0.0, ROWS[3]), &"engine", "%.1f" % ship.notch(), "", white)
	var last: bool = ship.hulls == 0
	_row(at + Vector2(0.0, ROWS[2]), &"hull", str(ship.hulls), tr("última") if last else "", Palette.color(&"alert") if last else white)
	var ready: bool = ship.colonists >= Rules.MIN_COLONY
	_row(at + Vector2(0.0, ROWS[1]), &"colonists", Ui.number(ship.colonists), tr("colonos") if ready else "/ %d" % Rules.MIN_COLONY, Palette.color(&"energy") if ready else white)
	_row(at + Vector2(0.0, ROWS[0]), &"ore", Ui.number(ship.cargo), tr("llena") if ship.cargo >= ship.max_cargo() else "/ %s t" % Ui.number(ship.max_cargo()), white)


func _row(at: Vector2, icon: StringName, value: String, note: String, ink: Color) -> void:
	if sim.mission >= 0 and Missions.LIST[sim.mission].get("shows", &"") == icon:
		_light(Rect2(at + Vector2(-4.0, 2.0), Vector2(112.0, 22.0)))
	_icon(icon, at + Vector2(8.0, 13.0), 17.0, ink)
	var width: float = _text(at + Vector2(22.0, 19.0), value, ink)
	_text(at + Vector2(27.0 + width, 18.0), note, Palette.color(&"text", 0.7), HORIZONTAL_ALIGNMENT_LEFT, _small)


func _life_color() -> Color:
	return Palette.color(&"alert", 0.75 + 0.25 * sin(_clock * 8.0)) if low() else Palette.color(&"energy")


func _charge_color() -> Color:
	return Palette.color(&"alert", 0.75 + 0.25 * sin(_clock * 8.0)) if _drain > 0 else Palette.color(&"charge")


## Un cuarto de círculo por recurso: la vida, envuelta por el escudo, y la carga por dentro. Al pie, el dinero.
func _draw_gauges() -> void:
	var at := Vector2(CORNER, size.y - CORNER - LIFT)
	for hit: Dictionary in _breaks:
		at += Vector2.from_angle(_clock * 70.0) * 4.0 * Settings.shake * maxf(1.0 - float(hit["age"]) * 3.0, 0.0)
	var plate: PackedVector2Array = [at + Vector2(-8.0, LIFT + 9.0), at + Vector2(PLATE, LIFT + 9.0)]
	for i: int in 33:
		plate.append(at + Vector2.from_angle(-PI / 2.0 * i / 32.0) * PLATE)
	plate.append(at + Vector2(-8.0, -PLATE))
	draw_colored_polygon(plate, Palette.color(&"space", 0.6))
	_quarter(at, LIFE_R, 6.0, ship.energy / ship.max_energy(), _life_color(), &"energy_pod")
	_draw_layers(at)
	_quarter(at, CHARGE_R, 3.0, ship.charge / ship.max_charge(), _charge_color(), &"charge_pod")
	if ship.boost_t < ship.max_boost():
		draw_arc(at, BOOST_R, _foot(BOOST_R), lerpf(_foot(BOOST_R), -PI / 2.0, ship.boost_t / ship.max_boost()), 32, Palette.color(&"player"), 2.0, true)
	var state: String = tr("abajo") if not ship.shields_up else ("×%s" % Ui.decimal(str(sim.shelter(ship))) if sim.shelter(ship) > 1.0 else "")
	_draw_ship(at)
	_text(at + Vector2(0.0, -114.0), state, Palette.color(&"shield"), HORIZONTAL_ALIGNMENT_LEFT, _small)
	_draw_money(at)


## Ángulo donde arranca el arco: deja abajo el lugar del ícono.
func _foot(radius: float) -> float:
	return -20.0 / radius


## Arco de un recurso, que se vacía hacia su ícono.
func _quarter(at: Vector2, radius: float, thick: float, value: float, color: Color, icon: StringName) -> void:
	var from: float = _foot(radius)
	draw_arc(at, radius, from, -PI / 2.0, 48, Palette.color(&"dust"), thick, true)
	if value > 0.0:
		draw_arc(at, radius, from, lerpf(from, -PI / 2.0, minf(value, 1.0)), 48, color, thick, true)
	_icon(icon, at + Vector2(radius, -5.0), 14.0, color)


## El escudo de la esquina, que salta en pedazos al romperse.
func _draw_layers(at: Vector2) -> void:
	var from: float = _foot(LIFE_R)
	var part: float = (-PI / 2.0 - from) / Catalog.ITEMS[Rules.Item.SHIELD].max_carry
	var gap: float = part * 0.05
	_draw_sheath(at, LIFE_R, from, -PI / 2.0, 1.0)
	_icon(&"shield", at + Vector2(LIFE_R + 16.0, -5.0), 13.0, Palette.color(&"shield"))
	for hit: Dictionary in _breaks:
		var start: float = from + part * int(hit["layer"])
		Fx.shards(self, at, LIFE_R, start + gap, start + part - gap, SHEATH, 5, 46.0, hit["age"], Palette.color(&"shield"))


## El escudo envuelve el arco de vida de `from` a `to`: un tramo transparente por capa. El último se vacía al gastarse.
func _draw_sheath(at: Vector2, radius: float, from: float, to: float, alpha: float) -> void:
	var layers: int = ship.inv[Rules.Item.SHIELD]
	var part: float = (to - from) / Catalog.ITEMS[Rules.Item.SHIELD].max_carry
	var gap: float = part * 0.05
	var on: float = alpha if ship.shields_up else alpha * 0.35
	for i: int in Catalog.ITEMS[Rules.Item.SHIELD].max_carry:
		var start: float = from + part * i + gap
		var end: float = from + part * (i + 1) - gap
		var edge: PackedVector2Array = []
		for k: int in 13:
			edge.append(at + Vector2.from_angle(lerpf(start, end, k / 12.0)) * (radius + SHEATH / 2.0))
		for k: int in 13:
			edge.append(at + Vector2.from_angle(lerpf(end, start, k / 12.0)) * (radius - SHEATH / 2.0))
		edge.append(edge[0])
		if i >= layers:
			draw_polyline(edge, Palette.color(&"shield", 0.15 * alpha), 1.0, true)
			continue
		var full: float = clampf(ship.shield_pool / Rules.SHIELD_POOL, 0.0, 1.0) if i == layers - 1 else 1.0
		if full > 0.0:
			draw_arc(at, radius, start, lerpf(start, end, full), 12, Palette.color(&"shield", 0.38 * on), SHEATH, true)
		draw_polyline(edge, Palette.color(&"shield", 0.8 * on), 1.0, true)


## Arma o aparato que pide la guía y todavía no está elegido.
func _light(box: Rect2) -> void:
	draw_rect(box, Palette.color(&"neon", 0.16 * Ui.beat()))
	draw_rect(box, Palette.color(&"neon", Ui.beat()), false, 2.0)


func _draw_weapons() -> void:
	var step: Dictionary = Missions.LIST[sim.mission] if sim.mission >= 0 else {}
	var devices: int = 0
	for device: Array in DEVICES:
		devices += int(ship.inv[device[1]] > 0)
	draw_style_box(_card, Rect2(size.x / 2.0 - HALF - 6.0, size.y - 76.0, HALF * 2.0 + 12.0 + (7.0 + 38.0 * devices if devices > 0 else 0.0), 66.0))
	var at := Vector2(size.x / 2.0 - HALF, size.y - 70.0)
	for i: int in Catalog.WEAPONS.size():
		var def: WeaponDef = Catalog.WEAPONS[i]
		var box := Rect2(at + Vector2(62.0 * i, 0.0), Vector2(58.0, 54.0))
		var usable: bool = def.ammo < 0 or ship.inv[def.ammo] > 0
		var tint: Color = Palette.color(&"text", 1.0 if usable else 0.3)
		draw_rect(box, Palette.color(&"dust", 0.85 if usable else 0.35))
		if ship.cooldowns[i] > 0.0:
			var part: float = clampf(ship.cooldowns[i] / def.cooldown, 0.0, 1.0)
			draw_rect(Rect2(box.position + Vector2(0.0, box.size.y * (1.0 - part)), Vector2(box.size.x, box.size.y * part)), Palette.color(&"player", 0.28))
		if i == weapon:
			draw_rect(box, Palette.color(&"player"), false, 2.0)
			draw_rect(Rect2(box.position + Vector2(0.0, 50.0), Vector2(58.0, 4.0)), Palette.color(&"player"))
		elif i == step.get("weapon", Rules.NONE):
			_light(box)
		_icon(StringName((Rules.Weapon.keys()[i] as String).to_lower()), box.position + Vector2(29.0, 24.0), 28.0, Palette.color(&"player") if i == weapon else tint)
		_text(box.position + Vector2(5.0, 14.0), str(i + 1), Palette.color(&"text", 0.7), HORIZONTAL_ALIGNMENT_LEFT, _small)
		_text(box.position + Vector2(53.0, 47.0), "∞" if def.ammo < 0 else str(ship.inv[def.ammo]), tint, HORIZONTAL_ALIGNMENT_RIGHT, _size, 5)
	at.x += 378.0
	for i: int in DEVICES.size():
		if ship.inv[DEVICES[i][1]] == 0:
			continue
		var box := Rect2(at, Vector2(35.0, 54.0))
		var on: bool = [ship.stealth, ship.scream, ship.beam_t > 0.0, warp_armed][i]
		draw_rect(box, Palette.color(&"shield", 0.4 if on else 0.1))
		if on:
			draw_rect(box, Palette.color(&"shield"), false, 2.0)
		elif DEVICES[i][1] == step.get("item", Rules.NONE):
			_light(box)
		_icon(Ui.item_icon(DEVICES[i][1]), at + Vector2(17.5, 20.0), 22.0, Palette.color(&"shield"))
		_text(at + Vector2(17.5, 48.0), Controls.key_name(DEVICES[i][0]), Palette.color(&"text", 0.85), HORIZONTAL_ALIGNMENT_CENTER, _small)
		at.x += 38.0


## Solo el dinero. Cada cobro o gasto se anuncia al lado cuando ocurre.
func _draw_money(at: Vector2) -> void:
	var gold: Color = Palette.color(&"mineral")
	draw_line(at + Vector2(-8.0, 9.0), at + Vector2(PLATE, 9.0), Palette.color(&"hull", 0.35), 1.0)
	_icon(&"credits", at + Vector2(8.0, 27.0), 20.0, gold)
	_text(at + Vector2(24.0, 34.0), Ui.number(ship.credits), gold, HORIZONTAL_ALIGNMENT_LEFT, _big)
	var beside: Vector2 = at + Vector2(PLATE + 12.0, 33.0)
	if ship.loan > 0:
		_text(beside, tr("debes %s") % Ui.number(ship.loan), Palette.color(&"text", 0.85), HORIZONTAL_ALIGNMENT_LEFT, _small, 5)
	if _pop_t > 0.0 and _pop != 0:
		_text(beside - Vector2(0.0, 20.0 if ship.loan > 0 else 0.0), ("+" if _pop > 0 else "−") + Ui.number(absi(_pop)), Palette.color(&"energy" if _pop > 0 else &"text", minf(_pop_t, 1.0)), HORIZONTAL_ALIGNMENT_LEFT, _size, 5)


## Vida, escudo e impulso bajo la nave, si no se ocultan en Ajustes, y una flecha con emblema hacia cada enemigo fuera de la vista.
func _draw_near_ship() -> void:
	var center: Vector2 = size / 2.0
	var from: float = PI * 0.86
	var to: float = PI * 0.14
	if Settings.ship_gauge and ship.alive and ship.boost_t < ship.max_boost():
		draw_arc(center, RING - 13.0, from, to, 48, Palette.color(&"space", 0.5), 5.0, true)
		if ship.boost_t > 0.0:
			draw_arc(center, RING - 13.0, from, lerpf(from, to, ship.boost_t / ship.max_boost()), 48, Palette.color(&"player"), 2.5, true)
	if _heat <= 0.0:
		return
	if Settings.ship_gauge:
		draw_arc(center, RING, from, to, 48, Palette.color(&"space", 0.7 * _heat), SHEATH + 4.0, true)
		draw_arc(center, RING, from, to, 48, Palette.color(&"dust", _heat), 6.0, true)
		if ship.energy > 0.0:
			draw_arc(center, RING, from, lerpf(from, to, minf(ship.energy / ship.max_energy(), 1.0)), 48, Color(_life_color(), _heat), 6.0, true)
		_draw_sheath(center, RING, from, to, _heat)
	for other: ShipState in _foes:
		var off: Vector2 = Rules.delta(ship.pos, other.pos) / WorldView.UNITS * get_viewport().canvas_transform.get_scale()
		if get_rect().has_point(center + off):
			continue
		var way: Vector2 = off.normalized()
		var side: Vector2 = way.orthogonal() * 13.0
		var at: Vector2 = center + way * (RING + 50.0)
		var ink: Color = Palette.captain(other.id, _heat)
		draw_colored_polygon(PackedVector2Array([at + way * 32.0, at + way * 12.0 + side, at + way * 12.0 - side]), ink)
		draw_circle(at, 16.0, ink)
		draw_circle(at, 13.0, Palette.color(&"space", _heat))
		WorldView.draw_emblem(self, at, 7.0, other.id, other.id)


func _draw_score() -> void:
	var from: float = _middle() - _row_half()
	draw_style_box(_card, Rect2(from - 6.0, 6.0, _row_half() * 2.0 + 12.0, 76.0))
	var left: float = maxf(sim.config.minutes * 60.0 - sim.time if sim.config.minutes > 0 else sim.time, 0.0)
	_text(Vector2(from + 32.0, 51.0), "%02d:%02d" % [int(left) / 60, int(left) % 60], Palette.color(&"alert" if sim.config.minutes > 0 and left < 300.0 else &"text"), HORIZONTAL_ALIGNMENT_CENTER, _big)
	var total: float = 0.0
	for side: int in sim.sides:
		total += _scores[side]
	var share := Rect2(from + 4.0, 79.0, 0.0, 3.0)
	for side: int in sim.sides:
		share.size.x = (_row_half() * 2.0 - 8.0) * _scores[side] / maxf(total, 1.0)
		draw_rect(share, Palette.captain(sim.head_of(side)))
		share.position.x += share.size.x
	for i: int in sim.captains:
		_draw_captain(i, _face(i))


func _draw_captain(i: int, box: Rect2) -> void:
	var captain: ShipState = sim.ships[i]
	var gone: bool = _gone(i)
	var tint: Color = Palette.captain(i, 0.4 if gone else 1.0)
	draw_texture_rect(captain.race.portrait, box, false, Palette.color(&"text", 0.3 if gone else 1.0))
	_frame.border_color = tint
	draw_style_box(_frame, box.grow(2.0))
	draw_circle(box.position + Vector2.ONE, 9.0, Palette.color(&"space"))
	WorldView.draw_emblem(self, box.position + Vector2.ONE, 6.0, i, i)
	if gone:
		_text(box.position + Vector2(23.0, 62.0), tr("fuera"), tint, HORIZONTAL_ALIGNMENT_CENTER, _small)
		return
	if captain.side != ship.side:
		var pact: int = sim.relation(ship.side, captain.side)
		# El rojo queda para lo que te amenaza: la guerra, que es lo normal, va en gris.
		var ink: StringName = &"text_dim" if sim.at_war(ship.side, captain.side) else DiplomacyPanel.COLORS[pact]
		draw_circle(box.end - Vector2(2.0, 2.0), 10.0, Palette.color(&"space"))
		_icon(DiplomacyPanel.ICONS[pact], box.end - Vector2(2.0, 2.0), 15.0, Palette.color(ink))
	_icon(&"planet", box.position + Vector2(4.0, 58.0), 13.0, tint)
	_text(box.position + Vector2(12.0, 63.0), str(_worlds[i]), tint, HORIZONTAL_ALIGNMENT_LEFT, _small)
	_icon(&"hull", box.position + Vector2(31.0, 58.0), 13.0, tint)
	_text(box.position + Vector2(39.0, 63.0), str(captain.hulls + 1), tint, HORIZONTAL_ALIGNMENT_LEFT, _small)
	if _heat > 0.0 and _foes.has(captain) and _near(captain):
		draw_rect(Rect2(box.position + Vector2(0.0, 31.0), Vector2(FACE, 15.0)), Palette.color(&"space", 0.85 * _heat))
		_text(box.position + Vector2(23.0, 43.0), tr("cerca"), Palette.color(&"text", _heat), HORIZONTAL_ALIGNMENT_CENTER, _small)
	if _bounty(i) == 0:
		return
	# La recompensa enmarca a su capitán: así se ve por quién se paga.
	var gold: Color = Palette.color(&"mineral")
	var worth: String = Ui.number(_bounty(i))
	var text: float = _font.get_string_size(worth, HORIZONTAL_ALIGNMENT_LEFT, -1, _small).x
	var wide: float = maxf(text + 28.0, _step() - 4.0)
	var mid: float = box.get_center().x
	draw_rect(Rect2(mid - _step() / 2.0 + 2.0, 8.0, _step() - 4.0, 76.0), gold, false, 2.0)
	draw_rect(Rect2(mid - wide / 2.0, 82.0, wide, 19.0), gold)
	_icon(&"target", Vector2(mid - text / 2.0 - 2.0, 91.5), 15.0, Palette.color(&"space"))
	_text(Vector2(mid - text / 2.0 + 9.0, 96.5), worth, Palette.color(&"space"), HORIZONTAL_ALIGNMENT_LEFT, _small)


## Sol de la esfera más avanzada, o NONE.
func _first_sphere() -> int:
	var first: int = Rules.NONE
	for sun: int in sim.suns.size():
		if sim.spheres[sun] != Rules.NONE and (first == Rules.NONE or sim.sphere_t[sun] > sim.sphere_t[first]):
			first = sun
	return first


## La esfera más avanzada, arriba y en rojo, aunque el panel esté cerrado.
func _draw_sphere_alert() -> void:
	var first: int = _first_sphere()
	if first == Rules.NONE:
		return
	var mine: bool = sim.spheres[first] == ship.side
	var text: String = tr("{0} en {1}: gana en {2}").format([tr("Tu esfera") if mine else tr("Esfera de %s") % faction_name(sim, sim.spheres[first]), Dyson.NAMES[first], Ui.clock(maxf(Dyson.left(sim, first), 0.0))])
	var color: Color = Palette.color(&"energy" if mine else &"alert")
	var half: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x / 2.0 + 24.0
	var box := Rect2(_middle() - half, 108.0, half * 2.0, 28.0)
	draw_rect(box, Palette.color(&"space", 0.88))
	draw_rect(Rect2(box.position + Vector2(0.0, 25.0), Vector2(box.size.x * clampf(sim.sphere_hp[first] / Dyson.toughness(sim), 0.0, 1.0), 3.0)), color)
	_icon(&"sphere", box.position + Vector2(17.0, 13.0), 18.0, color)
	_text(Vector2(_middle() + 10.0, 126.0), text, color, HORIZONTAL_ALIGNMENT_CENTER)


## Fijo mientras un rival pase el 75 % de su misión. No dice quién: es secreta.
func _draw_quest_alert() -> void:
	if not Secrets.rival_near(sim, ship.side):
		return
	var text: String = tr("Un rival está por cumplir su misión")
	var color: Color = Palette.color(&"alert")
	var half: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x / 2.0 + 24.0
	var box := Rect2(_middle() - half, 108.0 if _first_sphere() == Rules.NONE else 142.0, half * 2.0, 28.0)
	draw_rect(box, Palette.color(&"space", 0.88))
	draw_rect(box, Color(color, Ui.beat()), false, 1.0)
	_icon(&"debt", box.position + Vector2(17.0, 14.0), 18.0, color)
	_text(Vector2(_middle() + 10.0, box.position.y + 19.0), text, color, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_prompt() -> void:
	var text: String = ""
	var color: Color = Palette.color(&"text")
	if not ship.alive:
		text = tr("Quedaste fuera: observas la partida") if ship.eliminated else tr("Nave destruida. Reapareces en tu base.")
		color = Palette.color(&"alert")
	elif warp_armed:
		text = tr("Elige el destino del salto en el radar")
	elif ship.orbit < 0 and sim.planet_at(ship.pos) != null:
		text = tr("E: orbitar %s") % sim.planet_at(ship.pos).title
		if sim.planet_at(ship.pos).id == Missions.target(sim):
			color = Palette.color(&"neon")
			_light(Rect2(size.x / 2.0 - 130.0, size.y - 112.0, 260.0, 30.0))
	elif ship.orbit < 0 and ship.mining:
		text = tr("Minando, escudos abajo. Moverte lo interrumpe")
		color = Palette.color(&"mineral")
	elif ship.orbit < 0 and sim.asteroid_at(ship.pos) != null:
		text = tr("E: minar asteroide (%s t)") % Ui.number(sim.asteroid_at(ship.pos).ore) if ship.cargo < ship.max_cargo() else tr("Bodega llena: vende el mineral en un planeta")
	elif ship.orbit < 0 and sim.barrier_kills(ship):
		text = tr("No cruces la barrera: te destruiría")
		color = Palette.color(&"mineral")
	elif ship.orbit < 0 and ship.slow_t > 0.0:
		text = tr("Una mina frenó tus motores")
		color = Palette.color(&"alert")
	if text != "":
		_text(Vector2(size.x / 2.0, size.y - 92.0), text, color, HORIZONTAL_ALIGNMENT_CENTER)
	if _drain > 0:
		_text(Vector2(size.x / 2.0, size.y - (92.0 if text == "" else 118.0)), tr("Queda poca carga") if _drain == 1 else tr("Sin carga: espera un momento para disparar"), _charge_color(), HORIZONTAL_ALIGNMENT_CENTER, _size, 5)
