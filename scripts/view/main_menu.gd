class_name MainMenu
extends Control
## Portada y preparación de la partida.

const LOGO: Texture2D = preload("res://resources/brand/logo.svg")
## Ícono, título y explicación corta.
const HELP: Array[Array] = [
	[&"target", "Objetivo", "Queda en pie, suma más puntos, cumple tu misión secreta o termina una Esfera de Dyson."],
	[&"mining", "Mina", "Planetas vacíos y asteroides. Vende donde escasee el mineral."],
	[&"affinity", "Gana planetas", "Mejora uno indeciso hasta que se una a ti."],
	[&"colonists", "Coloniza", "Junta 200 colonos orbitando un planeta tuyo y déjalos en uno vacío."],
	[&"routes", "Comercia", "Una ruta entre dos planetas tuyos paga sola. Pueden asaltarla."],
	[&"station", "Protégete", "Tu estación dispara y refuerza tus escudos en órbita."],
	[&"fleets", "Ataca", "Con sus mejoras en nivel 3 y 2.000 habitantes, un planeta lanza flotas."],
	[&"mine", "Cuidado", "Un remolino es una mina camuflada: te frena. Dispárale de lejos."],
]
const KEYS_HELP: String = "WASD mover · ratón apuntar y disparar · Mayús impulso · E orbitar o minar · F escudos · 1-6 armas\nC velo · X Banshee · V clemencia · G salto · Q diplomacia · T misión secreta · Esc pausa y guardar\nZ o rueda del ratón: alejar la vista · clic en el radar: piloto automático"

## Ícono y explicación de cada tutorial, en el orden de `Missions.NAMES`.
const COURSES: Array[Array] = [
	[&"planet", "Aprende jugando: misiones cortas, mapa chico y un rival tranquilo."],
	[&"target", "Prueba cada arma y cada aparato con blancos de práctica."],
	[&"neutron", "Derriba una nave nodriza, conquista un planeta y arrasa otro."],
	[&"diplomacy", "Suma un planeta sin pelear, y pacta la paz y una alianza."],
]

## Texto y página de cada opción de la portada.
const FRONT: Array[Array] = [
	["¿Cómo jugar?", 2], ["Nueva partida", 1], ["Cargar partida", 5], ["Multijugador", 4], ["Ajustes", 3], ["Salir", -1],
]

const FOG: PackedStringArray = ["Inactiva", "Activa"]
const FOG_HELP: String = "Fuera de tu vista, el radar muestra cada planeta como lo viste por última vez,\ny solo las naves rivales que estén cerca de lo tuyo.\nEl mapa estelar solo marca los habitados al empezar."

## La introducción se ve una vez por sesión, no al volver de cada partida.
static var intro_seen: bool = false
static var _last := {"rivals": 1, "difficulty": 1, "minutes": 2, "alliance": 0, "fog": 0, "styles": [0, 1, 2, 0, 1], "races": [0, 1, 2, 3, 4, 5], "goals": PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])}

var _main: Control
var _setup: Control
var _help: Control
var _options: OptionsPanel
var _lobby: LobbyScreen
## Vuelve a una partida en red que se cortó.
var _rejoin: Button
var _saves: SavesPanel
var _seed: LineEdit
var _goals: Button
var _goals_panel: GoalsPanel
var _rival_rows: Array[Control] = []
var _time: float = 0.0
var _stage: SubViewport
var _news: Label
var _update: Button
var _model: MeshInstance3D
var _race_title: Label
var _race_text: Label

## Idioma con el que se armó la portada.
var _locale: String

var _skin: MenuSkin
## Opciones de la portada, en el orden de `FRONT`.
var _lines: Array[MenuLine] = []
## Última elegida: ahí vuelve el foco.
var _last_line: int = 1
var _faces: Array[MenuFace] = []
var _rival_names: Array[MenuStep] = []
## Placas para elegir tu raza.
var _mine: Array[MenuFace] = []
## Mientras dura, la portada no se ve.
var _intro: MenuIntro

@onready var sky: ColorRect = $Stars


func _ready() -> void:
	Settings.load_file()
	Settings.apply()
	_locale = TranslationServer.get_locale()
	GameScreen.paint_sky(sky)
	_main = _page()
	_skin = MenuSkin.new()
	Ui.skin = _skin
	add_child(_skin)
	move_child(_skin, sky.get_index() + 1)
	theme = MenuSkin.build_theme()
	_build_front()
	# Zócalo: lejos de los botones, contra el borde de abajo.
	var foot := VBoxContainer.new()
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_main.add_child(foot)
	var credit: Label = Ui.label("© 2026 Jorge Gustavo Bozzarello", &"LabelDim")
	foot.offset_left = 80.0
	foot.add_child(credit)
	_news = Ui.label("", &"LabelDim")
	foot.add_child(_news)
	_update = Ui.icon_button(&"refresh", "", "", _on_update)
	_main.add_child(_update)
	# Dice el otro idioma en ese idioma: quien no lee este también lo encuentra.
	var tongue: Button = Ui.icon_button(&"globe", "English" if Ui.spanish() else "Español", "Idioma / Language", func() -> void:
		Settings.language = "en" if Ui.spanish() else "es"
		Settings.apply()
		Settings.save_file()
		_open(0))
	_main.add_child(tongue)
	tongue.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	Updater.begin(get_tree())
	if Updater.link != null:
		Updater.link.changed.connect(_show_news)
	_show_news()
	_build_setup()
	_build_help()
	_options = OptionsPanel.new()
	add_child(_options)
	_options.closed.connect(_open.bind(0))
	_saves = SavesPanel.new()
	add_child(_saves)
	_saves.closed.connect(_open.bind(0))
	_saves.loaded.connect(resume_match)
	_lobby = LobbyScreen.new()
	add_child(_lobby)
	_lobby.back.connect(_open.bind(0))
	var page: int = 4 if Net.link != null or LobbyScreen.last_error != "" else 0
	_open(page)
	if page == 0 and not intro_seen:
		_play_intro()
	intro_seen = true


func _play_intro() -> void:
	_main.hide()
	_intro = MenuIntro.new()
	_intro.setup(_skin)
	_intro.done.connect(_end_intro)
	add_child(_intro)
	# Debajo de la portada, que aparece encima del último cuadro.
	move_child(_intro, _skin.get_index() + 1)


## La portada aparece mientras el último cuadro se funde con el fondo.
func _end_intro() -> void:
	_intro = null
	_open(0)
	_main.modulate.a = 0.0
	create_tween().tween_property(_main, ^"modulate:a", 1.0, 0.5)


func _on_update() -> void:
	if Updater.link == null:
		_news.text = "Solo se actualiza el juego instalado en Windows"
	elif Updater.link.available != "":
		Updater.link.update()
	else:
		Updater.link.look()


func _show_news() -> void:
	var status: String = Updater.link.status if Updater.link != null else ""
	_news.text = status if status != "" else tr("Versión %s") % Updater.current()
	var found: String = Updater.link.available if Updater.link != null else ""
	_update.disabled = Updater.link != null and (Updater.link.updating or Updater.link.searching)
	_update.text = "Buscar actualizaciones"
	_update.tooltip_text = "Pregunta si hay una versión nueva."
	if _update.disabled:
		_update.text = "Actualizando…" if Updater.link.updating else "Buscando…"
	elif found != "":
		_update.text = tr("Actualizar a la %s") % found
		_update.tooltip_text = "Descarga la versión nueva. Al terminar, el juego se cierra y se abre solo."
	# Dorado solo cuando hay algo nuevo.
	_update.theme_type_variation = &"ButtonNews" if found != "" else &""
	_update.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)


func _process(dt: float) -> void:
	_time += dt
	if _model != null:
		_model.basis = Basis(Vector3.RIGHT, -0.65) * Basis(Vector3.UP, _time * 0.35)
	(sky.material as ShaderMaterial).set_shader_parameter(&"offset", Vector2(_time * 26.0, _time * 9.0))
	(sky.material as ShaderMaterial).set_shader_parameter(&"screen", sky.size)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _main.visible:
		_open(0)


func _page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(page)
	return page


func _exit_tree() -> void:
	Ui.skin = null


# ---- Portada ----

func _build_front() -> void:
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	column.offset_left = 72.0
	column.offset_right = 560.0
	column.offset_top = 96.0
	column.offset_bottom = -70.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 2)
	_main.add_child(column)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = LOGO.get_size() * 0.46
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(logo)
	var gap := Control.new()
	gap.custom_minimum_size.y = 20.0
	column.add_child(gap)
	_rejoin = Ui.icon_button(&"refresh", "Volver a la partida", "Tu nave sigue en juego con la IA al mando. Al volver, la recuperas.", func() -> void:
		_open(4)
		_lobby.rejoin())
	_rejoin.theme_type_variation = &"ButtonNews"
	_rejoin.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_rejoin)
	for entry: Array in FRONT:
		var page: int = entry[1]
		var line: MenuLine = MenuLine.make(entry[0], func() -> void:
			if page < 0:
				get_tree().quit()
			else:
				_open(page))
		line.focus_entered.connect(func() -> void:
			_skin.hot = page == 1
			_last_line = _lines.find(line))
		column.add_child(line)
		_lines.append(line)
	_lines[2].disabled = not SavesPanel.any()
	if _lines[2].disabled:
		_lines[2].focus_mode = Control.FOCUS_NONE


# ---- Nueva partida ----

func _build_setup() -> void:
	_setup = _page()
	_build_match()
	_goals_panel = GoalsPanel.new()
	_setup.add_child(_goals_panel)
	_show_race()
	_show_rivals()


func _titles() -> PackedStringArray:
	var out: PackedStringArray = []
	for race: RaceDef in Catalog.RACES:
		out.append(tr(race.title))
	return out


func _step(choices: Array, key: String, width: float, action: Callable = Callable()) -> MenuStep:
	var words: PackedStringArray = []
	for choice: String in choices:
		words.append(tr(choice))
	return MenuStep.make(words, _last[key], func(i: int) -> void:
		_last[key] = i
		if action.is_valid():
			action.call(), width)


## Las reglas de la partida: nombre y elección.
func _rules(width: float) -> Array[Array]:
	var fog: MenuStep = _step(FOG, "fog", width)
	fog.tooltip_text = FOG_HELP
	_seed = LineEdit.new()
	_seed.placeholder_text = "al azar"
	_seed.max_length = 12
	_seed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed.custom_minimum_size.x = width
	return [
		["Rivales", _step(["1", "2", "3", "4", "5"], "rivals", width, _show_rivals)],
		["Facciones", _step(["Todos contra todos", "Alianza rival"], "alliance", width)],
		["Dificultad", _step(["Fácil", "Normal", "Difícil"], "difficulty", width)],
		["Duración", _step(["10 minutos", "20 minutos", "40 minutos", "Sin límite"], "minutes", width)],
		["Niebla de batalla", fog],
		["Semilla del mapa", _seed],
	]


func _goals_button() -> Button:
	_goals = Ui.button(GoalsPanel.title(_last["goals"]), func() -> void: _goals_panel.open(_config(), _set_goals, _goals))
	return _goals


func _launch_bar() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 18)
	var back: Button = Ui.button("Volver", _open.bind(0))
	back.custom_minimum_size.x = 140.0
	bar.add_child(back)
	var launch: Button = Ui.button("Despegar", start)
	launch.theme_type_variation = &"ButtonMain"
	launch.custom_minimum_size.x = 240.0
	bar.add_child(launch)
	return bar


func _styles() -> PackedStringArray:
	var out: PackedStringArray = []
	for traits: Dictionary in CaptainAI.TRAITS:
		out.append(tr(traits["title"]))
	return out


## Retrato de un rival; al pulsarlo pasa a la raza siguiente.
func _rival(r: int) -> MenuFace:
	var face := MenuFace.new()
	face.race = _last["races"][r + 1]
	face.tone = Palette.captain(r + 1)
	face.chosen = true
	face.tooltip_text = "Cambiar de raza"
	face.pressed.connect(func() -> void:
		Sfx.tick()
		_last["races"][r + 1] = (_last["races"][r + 1] + 1) % Catalog.RACES.size()
		_show_rivals())
	_faces.append(face)
	return face


func _rival_words(r: int, width: float) -> Array[Control]:
	var name_: MenuStep = MenuStep.make(_titles(), _last["races"][r + 1], func(i: int) -> void:
		_last["races"][r + 1] = i
		_show_rivals(), width)
	name_.add_theme_font_override(&"font", MenuSkin.display_font())
	name_.add_theme_font_size_override(&"font_size", 22)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
		name_.add_theme_color_override(state, Palette.captain(r + 1))
	name_.add_theme_stylebox_override(&"normal", StyleBoxEmpty.new())
	_rival_names.append(name_)
	return [name_, MenuStep.make(_styles(), _last["styles"][r], func(i: int) -> void: _last["styles"][r] = i, width)]


## Nave de la raza elegida, girando.
func _ship_view(area: Vector2) -> SubViewportContainer:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = area
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage = SubViewport.new()
	_stage.transparent_bg = true
	_stage.own_world_3d = true
	_stage.msaa_3d = Viewport.MSAA_4X
	frame.add_child(_stage)
	ShipForge.light(_stage)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 82.0
	camera.position.y = 150.0
	camera.rotation.x = -PI / 2.0
	_stage.add_child(camera)
	return frame


func _race_words(width: float, px: int) -> VBoxContainer:
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 0)
	words.custom_minimum_size.x = width
	_race_title = MenuSkin.big("", px)
	words.add_child(_race_title)
	_race_text = Ui.label("")
	_race_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_race_text.custom_minimum_size = Vector2(width, 62.0)
	words.add_child(_race_text)
	return words


## Las razas son placas de la corteza; tu nave vuela frente al planeta.
func _build_match() -> void:
	var outer: VBoxContainer = Ui.dialog(_setup, "Nueva partida", 700.0)
	var plates := HBoxContainer.new()
	plates.add_theme_constant_override(&"separation", 2)
	outer.add_child(plates)
	for i: int in Catalog.RACES.size():
		var face := MenuFace.new()
		face.race = i
		face.tone = Palette.color(&"player")
		face.custom_minimum_size = Vector2(100.0, 114.0)
		face.tooltip_text = Catalog.RACES[i].title
		face.pressed.connect(_pick_race.bind(i))
		plates.add_child(face)
		_mine.append(face)
	var about := HBoxContainer.new()
	outer.add_child(about)
	about.add_child(_race_words(480.0, 36))
	var foes := HBoxContainer.new()
	foes.add_theme_constant_override(&"separation", 14)
	outer.add_child(foes)
	for r: int in 5:
		var cell := VBoxContainer.new()
		cell.custom_minimum_size.x = 128.0
		cell.add_theme_constant_override(&"separation", 3)
		var face: MenuFace = _rival(r)
		face.custom_minimum_size = Vector2(76.0, 84.0)
		face.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		cell.add_child(face)
		for node: Control in _rival_words(r, 128.0):
			cell.add_child(node)
		foes.add_child(cell)
		_rival_rows.append(cell)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 6)
	outer.add_child(grid)
	for entry: Array in _rules(196.0):
		var name_: Label = Ui.label(entry[0])
		name_.custom_minimum_size.x = 118.0
		grid.add_child(name_)
		grid.add_child(entry[1])
	_goals_button().size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	outer.add_child(_goals)
	outer.add_child(_launch_bar())
	var ship: SubViewportContainer = _ship_view(Vector2(430.0, 430.0))
	_setup.add_child(ship)
	ship.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	ship.offset_left = -470.0
	ship.offset_right = -40.0
	ship.offset_top = -150.0
	ship.offset_bottom = 280.0


func _pick_race(index: int) -> void:
	Sfx.tick()
	_last["races"][0] = index
	_show_race()


func _show_race() -> void:
	var index: int = _last["races"][0]
	if _model != null:
		_model.queue_free()
	_model = ShipForge.build(index, Palette.captain(0))
	_stage.add_child(_model)
	for i: int in _mine.size():
		_mine[i].chosen = i == index
	_race_title.text = Catalog.RACES[index].title
	_race_text.text = tr(Catalog.RACES[index].summary) + "\n" + "\n".join(perks(Catalog.RACES[index]))


func _show_rivals() -> void:
	for r: int in 5:
		_rival_rows[r].visible = r <= _last["rivals"]
		_rival_names[r].index = _last["races"][r + 1]
		_rival_names[r].text = _rival_names[r].options[_last["races"][r + 1]]
		_faces[r].race = _last["races"][r + 1]


## A la izquierda, las reglas y las teclas; a la derecha, los tutoriales.
func _build_help() -> void:
	_help = _page()
	var outer: VBoxContainer = Ui.dialog(_help, "¿Cómo jugar?", 1080.0)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override(&"separation", 28)
	outer.add_child(halves)
	var rules := VBoxContainer.new()
	rules.add_theme_constant_override(&"separation", 20)
	halves.add_child(rules)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 28)
	grid.add_theme_constant_override(&"v_separation", 16)
	rules.add_child(grid)
	for entry: Array in HELP:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		row.add_child(Ui.picture(entry[0], 38.0, &"player"))
		var words := VBoxContainer.new()
		words.add_theme_constant_override(&"separation", 0)
		words.custom_minimum_size.x = 270.0
		words.add_child(Ui.label(tr("Mina", &"order") if entry[0] == &"mining" else entry[1], &"LabelHeading"))
		var line: Label = Ui.label(entry[2])
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(line)
		row.add_child(words)
		grid.add_child(row)
	rules.add_child(Ui.label(KEYS_HELP, &"LabelDim"))
	halves.add_child(VSeparator.new())
	var courses := VBoxContainer.new()
	courses.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	courses.add_theme_constant_override(&"separation", 14)
	halves.add_child(courses)
	courses.add_child(Ui.label("Tutoriales", &"LabelHeading"))
	for i: int in COURSES.size():
		var course := VBoxContainer.new()
		course.add_child(Ui.icon_button(COURSES[i][0], Missions.NAMES[i], "", start_guided.bind(Missions.COURSES[i])))
		var about: Label = Ui.label(COURSES[i][1])
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		course.add_child(about)
		courses.add_child(course)
	outer.add_child(Ui.button("Volver", _open.bind(0)))


## Ventajas y desventajas en palabras, a partir de los factores reales.
static func perks(race: RaceDef) -> PackedStringArray:
	var lines: PackedStringArray = []
	for pair: Array in [["velocidad", race.speed], ["daño recibido", race.damage], ["bodega", race.cargo], ["regeneración", race.regen], ["crecimiento", race.growth], ["influencia al invertir", race.influence], ["ingresos de rutas", race.trade]]:
		var change: int = roundi((float(pair[1]) - 1.0) * 100.0)
		if change != 0:
			lines.append(TranslationServer.translate("%+d %% %s") % [change, TranslationServer.translate(pair[0])])
	return lines


func _open(page: int) -> void:
	if page == 0 and TranslationServer.get_locale() != _locale:
		# Los textos con datos ya están armados en el idioma anterior: la portada se rehace.
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		return
	_skin.page = page
	Music.shared().play(&"lobby" if page == 4 else &"menu")
	_main.visible = page == 0
	_rejoin.visible = Settings.can_rejoin()
	_setup.visible = page == 1
	_help.visible = page == 2
	if page == 3:
		_options.open()
		return
	if page == 5:
		_saves.open()
		return
	if page == 4:
		_lobby.open()
		return
	_options.hide()
	var first: Control = _lines[_last_line] if page == 0 else [_main, _setup, _help][page].find_next_valid_focus()
	if first != null:
		first.grab_focus()


func resume_match(saved: GameSim) -> void:
	GameScreen.next_sim = saved
	GameScreen.next_mission = Rules.NONE
	# Para que «Reiniciar mapa» repita esta partida y no la anterior.
	GameScreen.next_config = saved.config
	get_tree().change_scene_to_file("res://scenes/game.tscn")


## Mapa de práctica: chico, siempre el mismo, sin límite de tiempo y con un mercader que no busca pelea.
func start_guided(mission: int = 0) -> void:
	guide(mission)
	get_tree().change_scene_to_file("res://scenes/game.tscn")


static func guide(mission: int) -> void:
	GameScreen.next_config = practice(mission)
	GameScreen.next_mission = mission


static func practice(mission: int = 0) -> MatchConfig:
	var config := MatchConfig.new()
	config.seed_value = 5
	config.difficulty = Rules.Difficulty.EASY
	config.styles[1] = CaptainAI.Style.MERCHANT
	config.races[1] = 1
	config.races[2] = 2
	# Una alianza pide un tercero en pie.
	config.rivals = 2 if mission == Missions.ENVOY else 1
	config.map_size = Rules.MAP_SIZES[0]
	return config


func _set_goals(goals: PackedInt32Array) -> void:
	_last["goals"] = goals
	_goals.text = GoalsPanel.title(goals)


func start() -> void:
	var config: MatchConfig = _config()
	# Una semilla de texto también vale: se usa su hash.
	var typed: String = _seed.text.strip_edges()
	config.seed_value = randi() if typed == "" else (typed.to_int() if typed.is_valid_int() else typed.hash())
	GameScreen.next_config = config
	GameScreen.next_mission = Rules.NONE
	get_tree().change_scene_to_file("res://scenes/game.tscn")


## Lo elegido en «Nueva partida», sin la semilla.
static func _config() -> MatchConfig:
	var config := MatchConfig.new()
	config.rivals = _last["rivals"] + 1
	config.difficulty = _last["difficulty"]
	config.minutes = [10, 20, 40, 0][_last["minutes"]]
	config.styles = PackedInt32Array([CaptainAI.Style.SETTLER] + _last["styles"])
	config.races = PackedInt32Array(_last["races"])
	config.alliance = _last["alliance"] == 1
	config.goals = _last["goals"]
	config.fog = _last["fog"] == 1
	return config
