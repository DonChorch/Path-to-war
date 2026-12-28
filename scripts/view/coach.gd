class_name Coach
extends VBoxContainer
## Tarjetas para aprender: la misión actual y consejos que salen una sola vez, cuando hacen falta.

signal skipped
## Seguir con el curso que empieza en esa misión.
signal course_wanted(mission: int)

const TIP_TIME: float = 10.0
const POLL: float = 0.5
## Segundos que dura el festejo de Vega, los que espera antes de dar una pista, y letras por segundo.
const CHEER: float = 3.0
const STUCK: float = 25.0
const TYPING: float = 55.0
## Letras por segundo que se suman al festejo, para que dé tiempo a leerlo.
const READING: float = 35.0
## Clave (la que se guarda como vista), ícono y texto.
const TIPS: Array[Array] = [
	[&"cloak", &"mine", "Ese remolino es una mina camuflada: rodéala o dispárale de lejos."],
	[&"energy", &"energy_pod", "Poca vida: orbita un planeta tuyo o quédate quieto."],
	[&"guns", &"station", "Las estaciones rivales disparan. Acércate con varios escudos."],
	[&"lost", &"hull", "Al perder la nave pierdes la carga y parte del equipo."],
	[&"hold", &"ore", "Bodega llena: vende donde escasee el mineral, pagan más."],
	[&"rock", &"mining", "Los asteroides también se minan: acércate y pulsa E."],
	[&"help", &"affinity", "Un planeta tuyo pide auxilio: orbítalo y te querrá más."],
	[&"sick", &"plague", "Un planeta tuyo tiene plaga: compra una luz de clemencia y úsala allí."],
	[&"crew", &"colonists", "Ya tienes 200 colonos: déjalos en un planeta vacío y será tuyo."],
	[&"slow", &"engine", "¿Viaje largo? Mantén Mayús: vuelas mucho más rápido. El tanque dura unos segundos y se recarga solo."],
	[&"shelter", &"shield", "Junto a tu estación, tus escudos aguantan mucho más."],
	[&"offer", &"diplomacy", "Un rival te propone un trato: pulsa Q para contestar."],
]

var world: WorldView
var _sim: GameSim
var _ship: ShipState
var _mission: Control
var _mission_icon: TextureRect
var _mission_title: Label
var _mission_say: Label
var _mission_hint: Label
## Paso que muestra la tarjeta, lo que falta del festejo y lo que lleva el paso.
var _shown: int = Rules.NONE
var _cheer_t: float = 0.0
var _step_t: float = 0.0
var _skipping: bool = false
## Corte de `Missions.COURSES` al que se llegó: la tarjeta queda hasta que se elija cómo seguir.
var _ended: int = Rules.NONE
var _next: Button
var _stay: Button
var _tip: Control
var _tip_icon: TextureRect
var _tip_text: Label
var _tip_left: float = 0.0
var _due: float = 0.0


func setup(sim: GameSim) -> void:
	_sim = sim
	_ship = sim.ships[sim.me]
	custom_minimum_size.x = 372.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row: HBoxContainer = _card()
	_mission = row.get_parent()
	var face: TextureRect = Ui.portrait(56.0)
	# Vega es de la facción de la nave.
	face.texture = _ship.race.portrait
	face.tooltip_text = "Vega, control de vuelo"
	row.add_child(face)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	var head := HBoxContainer.new()
	words.add_child(head)
	_mission_icon = Ui.picture(&"planet", 18.0)
	head.add_child(_mission_icon)
	_mission_title = Ui.label("", &"LabelDim")
	_mission_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_mission_title)
	_mission_say = Ui.label("")
	_mission_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(_mission_say)
	_mission_hint = Ui.label("")
	_mission_hint.modulate = Palette.color(&"neon")
	_mission_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(_mission_hint)
	var choices := HFlowContainer.new()
	words.add_child(choices)
	_next = Ui.button("", func() -> void: course_wanted.emit(Missions.COURSES[_ended]))
	_next.draw.connect(func() -> void: _next.draw_style_box(Ui.neon(), Rect2(Vector2.ZERO, _next.size)))
	choices.add_child(_next)
	_stay = Ui.button("Quedarme aquí", func() -> void:
		_ended = Rules.NONE
		get_viewport().gui_release_focus())
	_stay.tooltip_text = "La partida sigue, sin más lecciones."
	choices.add_child(_stay)
	_next.hide()
	_stay.hide()
	var skip: Button = Ui.button("✕", func() -> void:
		_ended = Rules.NONE
		_skipping = true
		skipped.emit())
	skip.tooltip_text = "Saltar las misiones"
	skip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(skip)
	row = _card()
	_tip = row.get_parent()
	_tip_icon = Ui.picture(&"tip", 26.0, &"energy")
	row.add_child(_tip_icon)
	_tip_text = Ui.label("")
	_tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_tip_text)
	_mission.hide()
	_tip.hide()


func _card() -> HBoxContainer:
	var panel := PanelContainer.new()
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	panel.add_child(row)
	return row


## Hay una tarjeta del tutorial en pantalla, también la del último festejo.
func talking() -> bool:
	return _mission.visible


## Adónde manda la misión, o `Vector2.INF`.
func goal() -> Vector2:
	var spot: Vector2 = Missions.spot(_sim)
	if spot.is_finite():
		return spot
	var id: int = Missions.target(_sim)
	# A un planeta al que hay que disparar se le apunta aunque se lo esté orbitando.
	return _sim.planets[id].pos if id >= 0 and (_ship.orbit != id or Missions.LIST[_sim.mission].has("weapon")) else Vector2.INF


func _process(dt: float) -> void:
	if _sim == null:
		return
	_tip_left -= dt
	if _tip.visible and _tip_left <= 0.0:
		_tip.hide()
	_play_script(dt)
	_due -= dt
	if _due > 0.0:
		return
	_due = POLL
	if Settings.tips and not _tip.visible:
		for tip: Array in TIPS:
			if not Settings.tips_seen.has(tip[0]) and fits(tip[0]):
				_show_tip(tip)
				return


## Libreto: presenta el paso, festeja al cumplirlo y, si tarda, da una pista.
func _play_script(dt: float) -> void:
	_cheer_t = maxf(_cheer_t - dt, 0.0)
	_step_t += dt
	_mission_say.visible_characters += ceili(TYPING * dt)
	if _sim.mission != _shown:
		var last: int = _shown
		_shown = _sim.mission
		_step_t = 0.0
		# Al saltarlas no hay nada que festejar.
		if last >= 0 and (_shown == last + 1 or last + 1 in Missions.COURSES) and not _skipping:
			if last + 1 in Missions.COURSES:
				_ended = Missions.COURSES.find(last + 1)
			_cheer_t = CHEER + tr(Missions.LIST[last]["done"]).length() / READING
			_say(Missions.LIST[last]["done"], tr("+%s créditos") % Ui.number(Rules.MISSION_PAY[last]))
			return
	if _cheer_t > 0.0:
		return
	var closing: bool = _shown < 0 and _ended != Rules.NONE
	_next.visible = closing and _ended < Missions.NAMES.size()
	_stay.visible = closing
	_mission.visible = _shown >= 0 or closing
	if closing:
		_mission_title.text = tr("Curso completo: %s") % tr(Missions.NAMES[_ended - 1])
		_say(Missions.FAREWELL[_ended], "")
		if _next.visible:
			_next.text = tr("Seguir: %s") % tr(Missions.NAMES[_ended])
			_next.queue_redraw()
		return
	if not _mission.visible:
		return
	var step: Dictionary = Missions.LIST[_shown]
	_mission_icon.texture = Ui.icon(step["icon"])
	_mission_title.text = "%d/%d  %s" % [Missions.progress(_sim).x, Missions.progress(_sim).y, tr(step["title"])]
	_say(step["say"] if _step_t < STUCK else step["help"], step["hint"])


func _say(words: String, order: String) -> void:
	_mission_hint.text = order
	if _mission_say.text != words:
		_mission_say.text = words
		_mission_say.visible_characters = 0


func _show_tip(tip: Array) -> void:
	_tip_icon.texture = Ui.icon(tip[1])
	_tip_text.text = tip[2]
	_tip.show()
	_tip_left = TIP_TIME
	Settings.tips_seen.append(tip[0])
	# Las pruebas sin pantalla no gastan los consejos de quien juega en este equipo.
	if DisplayServer.get_name() != "headless":
		Settings.save_file()


## ¿Viene al caso ahora mismo?
func fits(key: StringName) -> bool:
	if key == &"lost":
		return not _ship.alive and not _ship.eliminated
	if not _ship.alive:
		return false
	match key:
		&"cloak":
			return _sim.shots.any(func(shot: ShotState) -> bool: return world.cloaked(shot) and _near(shot.pos, 4500.0))
		&"energy":
			return _ship.orbit < 0 and _ship.energy < _ship.max_energy() * 0.35
		&"guns":
			return _sim.planets.any(func(p: PlanetState) -> bool: return p.station() > 0 and _near(p.pos, Rules.STATION_RANGE * 1.5) and _sim.hostile_to(_ship, p))
		&"offer":
			return range(_sim.sides).any(func(side: int) -> bool: return _sim.offers[Diplomacy.at(side, _ship.side)] > 0)
		&"hold":
			return _ship.cargo >= _ship.max_cargo()
		&"rock":
			return _ship.cargo < _ship.max_cargo() and _sim.asteroids.any(func(rock: AsteroidState) -> bool: return _near(rock.pos, 2500.0))
		&"help":
			return _sim.planets.any(func(p: PlanetState) -> bool: return p.distress and _sim.side_of(p) == _ship.side)
		&"sick":
			return _sim.planets.any(func(p: PlanetState) -> bool: return p.plague > 1.0 and _sim.side_of(p) == _ship.side)
		&"crew":
			return _ship.colonists >= Rules.MIN_COLONY
		&"slow":
			return _sim.time > 60.0 and _ship.orbit < 0 and not _ship.boost and _ship.notch() > 2.5
		&"shelter":
			return _sim.time > 5.0 and _sim.shelter(_ship) > 1.0
	return false


func _near(pos: Vector2, reach: float) -> bool:
	return Rules.delta(_ship.pos, pos).length() < reach
