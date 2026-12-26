class_name Coach
extends VBoxContainer
## Tarjetas para aprender: la misión actual y consejos que salen una sola vez, cuando hacen falta.

signal skipped

const TIP_TIME: float = 10.0
const POLL: float = 0.5
## Clave (la que se guarda como vista), ícono y texto.
const TIPS: Array[Array] = [
	[&"cloak", &"mine", "Ese remolino es una mina camuflada: rodéala, o compra un detector."],
	[&"energy", &"energy_pod", "Poca energía: orbita un planeta tuyo o quédate quieto."],
	[&"guns", &"station", "Las estaciones rivales disparan. Acércate con varios escudos."],
	[&"lost", &"hull", "Al perder la nave pierdes la carga y parte del equipo."],
	[&"hold", &"ore", "Bodega llena: vende donde escasee el mineral, pagan más."],
	[&"rock", &"mining", "Los asteroides también se minan: acércate y pulsa E."],
	[&"help", &"affinity", "Un planeta tuyo pide auxilio: orbítalo y te querrá más."],
	[&"sick", &"plague", "Un planeta tuyo tiene plaga: compra un antiplaga y úsalo allí."],
	[&"crew", &"colonists", "Ya tienes 200 colonos: déjalos en un planeta vacío y será tuyo."],
	[&"slow", &"engine", "¿Viaje largo? Mantén Mayús: vuelas mucho más rápido, pero gastas la carga de las armas."],
	[&"shelter", &"shield", "Junto a tu estación, tus escudos aguantan mucho más."],
	[&"offer", &"diplomacy", "Un rival te propone un trato: pulsa Q para contestar."],
]

var world: WorldView
var _sim: GameSim
var _ship: ShipState
var _mission: Control
var _mission_icon: TextureRect
var _mission_title: Label
var _mission_hint: Label
var _tip: Control
var _tip_icon: TextureRect
var _tip_text: Label
var _tip_left: float = 0.0
var _due: float = 0.0


func setup(sim: GameSim) -> void:
	_sim = sim
	_ship = sim.ships[sim.me]
	custom_minimum_size.x = 316.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row: HBoxContainer = _card()
	_mission = row.get_parent()
	_mission_icon = Ui.picture(&"planet", 30.0, &"mineral")
	row.add_child(_mission_icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	row.add_child(words)
	_mission_title = Ui.label("")
	words.add_child(_mission_title)
	_mission_hint = Ui.label("", &"LabelDim")
	_mission_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(_mission_hint)
	var skip: Button = Ui.button("✕", func() -> void: skipped.emit())
	skip.tooltip_text = "Saltar las misiones"
	skip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(skip)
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


## Adónde manda la misión, o `Vector2.INF`.
func goal() -> Vector2:
	var id: int = Missions.target(_sim)
	return _sim.planets[id].pos if id >= 0 and _ship.orbit != id else Vector2.INF


## Pestaña del panel orbital que hay que usar, o NONE.
func tab() -> int:
	return Missions.LIST[_sim.mission]["tab"] if _sim.mission >= 0 else Rules.NONE


func _process(dt: float) -> void:
	if _sim == null:
		return
	_tip_left -= dt
	if _tip.visible and _tip_left <= 0.0:
		_tip.hide()
	_due -= dt
	if _due > 0.0:
		return
	_due = POLL
	_mission.visible = _sim.mission >= 0
	if _mission.visible:
		var step: Dictionary = Missions.LIST[_sim.mission]
		_mission_icon.texture = Ui.icon(step["icon"])
		_mission_title.text = "%d/%d  %s" % [_sim.mission + 1, Missions.LIST.size(), step["title"]]
		_mission_hint.text = "%s  +%s cr" % [step["hint"], Ui.number(Rules.MISSION_PAY[_sim.mission])]
	if Settings.tips and not _tip.visible:
		for tip: Array in TIPS:
			if not Settings.tips_seen.has(tip[0]) and fits(tip[0]):
				_show_tip(tip)
				return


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
