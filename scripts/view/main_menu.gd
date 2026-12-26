class_name MainMenu
extends Control
## Portada y preparación de la partida.

const LOGO: Texture2D = preload("res://resources/brand/logo.svg")
const HELP: String = """Elige una raza y compite con hasta cinco facciones. Una facción cae sin naves o sin planetas afines. Ganas si quedas en pie, o con más puntuación al acabar el tiempo.

GANAR PLANETAS
· Invierte en uno indeciso hasta que se una a ti.
· Coloniza uno vacío: hacen falta 200 colonos, que suben solos al orbitar planetas afines.
· Si lo vacías con una bomba de neutrones queda arrasado: nadie lo habita por un segundo cada 2 habitantes.
· Desde un planeta tuyo con todas las mejoras sobre 50 % y 2.000 habitantes puedes mandar un crucero de batalla con escoltas (pestaña Flotas): bombardea un planeta rival o corta sus rutas. Si cae el crucero, las escoltas se retiran. Todos los planetas se defienden solos.\n· Cada mundo tiene sus límites: los oceánicos no admiten industria pesada; en los helados y volcánicos casi no crece nada. Las manchas del radar son la zona de cada facción.
· Bombardea uno hostil hasta despoblarlo y colonízalo.

GANAR DINERO
· Mina planetas vacíos y asteroides (E junto a la roca) y vende el mineral donde escaseen los recursos.
· Un planeta con minería, puerto y fabricación al 25 % manda su propia nave a los asteroides. Con todas sus mejoras al tope, también mina planetas vacíos de tu zona.
· Cada minuto cobras tributo de tus planetas.
· Abre rutas entre tus planetas: los cargueros pagan y los desarrollan, pero te los pueden asaltar.

CONTROLES
· Moderno: WASD mueve y el ratón apunta. Clásico: A y D giran, W empuja, Espacio dispara al frente.
· Mayús impulso · E orbitar · F escudos · 1-6 armas · clic en el radar: piloto automático
· C sigilo · X disruptor · V antiplaga · G y clic en el radar: salto · Esc pausa
· En la pausa puedes guardar la partida (solo un jugador)."""

static var _last := {"rivals": 1, "difficulty": 1, "minutes": 2, "alliance": 0, "styles": [0, 1, 2, 0, 1], "races": [0, 1, 2, 3, 4, 5]}

var _main: Control
var _setup: Control
var _help: Control
var _options: OptionsPanel
var _lobby: LobbyScreen
var _saves: SavesPanel
var _seed: LineEdit
var _rival_rows: Array[Control] = []
var _time: float = 0.0
var _stage: SubViewport
var _news: Label
var _model: MeshInstance3D
var _race_face: TextureRect
var _race_title: Label
var _race_text: Label

@onready var sky: ColorRect = $Stars


func _ready() -> void:
	Settings.load_file()
	Settings.apply()
	GameScreen.paint_sky(sky)
	_main = _page()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main.add_child(center)
	var column := VBoxContainer.new()
	center.add_child(column)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = LOGO.get_size() * 0.6
	column.add_child(logo)
	var motto: Label = Ui.label("Conquista la galaxia o arruínala", &"LabelHeading")
	motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(motto)
	column.add_child(Control.new())
	var buttons := VBoxContainer.new()
	buttons.custom_minimum_size.x = 340.0
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(buttons)
	buttons.add_child(Ui.button("Nueva partida", _open.bind(1)))
	var resume: Button = Ui.button("Cargar partida", _open.bind(5))
	resume.disabled = not SavesPanel.any()
	buttons.add_child(resume)
	buttons.add_child(Ui.button("Multijugador", _open.bind(4)))
	buttons.add_child(Ui.button("Cómo se juega", _open.bind(2)))
	buttons.add_child(Ui.button("Ajustes", _open.bind(3)))
	buttons.add_child(Ui.button("Salir", func() -> void: get_tree().quit()))
	var credit: Label = Ui.label("Un tributo a un clásico de 1994. © 2026 Jorge Gustavo Bozzarello", &"LabelDim")
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(credit)
	_news = Ui.label("", &"LabelDim")
	_news.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_news)
	Updater.begin(get_tree())
	if Updater.link != null:
		Updater.link.changed.connect(_show_news)
	_show_news()
	_build_setup()
	_help = _page()
	var help: VBoxContainer = Ui.dialog(_help, "Cómo se juega", 720.0)
	var text: Label = Ui.label(HELP)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_child(text)
	help.add_child(Ui.button("Volver", _open.bind(0)))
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
	_open(4 if Net.link != null or LobbyScreen.last_error != "" else 0)


func _show_news() -> void:
	var status: String = Updater.link.status if Updater.link != null else ""
	_news.text = status if status != "" else "Versión " + Updater.current()


func _process(dt: float) -> void:
	_time += dt
	if _model != null:
		_model.basis = Basis(Vector3.RIGHT, -0.65) * Basis(Vector3.UP, _time * 0.6)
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


func _build_setup() -> void:
	_setup = _page()
	var outer: VBoxContainer = Ui.dialog(_setup, "Nueva partida", 940.0)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override(&"separation", 28)
	outer.add_child(halves)
	var titles: PackedStringArray = []
	for race: RaceDef in Catalog.RACES:
		titles.append(race.title)
	halves.add_child(_build_hangar(titles))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(column)
	column.add_child(Ui.row("Rivales", Ui.choice(["1", "2", "3", "4", "5"], _last["rivals"], func(i: int) -> void:
		_last["rivals"] = i
		_show_rivals())))
	var styles: PackedStringArray = []
	for traits: Dictionary in CaptainAI.TRAITS:
		styles.append(traits["title"])
	for r: int in 5:
		var row: HBoxContainer = Ui.row("  Rival %s" % "ABCDE"[r], Ui.choice(titles, _last["races"][r + 1], func(i: int) -> void: _last["races"][r + 1] = i))
		(row.get_child(0) as Label).modulate = Palette.captain(r + 1)
		row.get_child(1).custom_minimum_size.x = 130.0
		var style: OptionButton = Ui.choice(styles, _last["styles"][r], func(i: int) -> void: _last["styles"][r] = i)
		style.custom_minimum_size.x = 130.0
		row.add_child(style)
		column.add_child(row)
		_rival_rows.append(row)
	column.add_child(Ui.row("Facciones", Ui.choice(["Todos contra todos", "Alianza rival"], _last["alliance"], func(i: int) -> void: _last["alliance"] = i)))
	column.add_child(Ui.row("Dificultad", Ui.choice(["Fácil", "Normal", "Difícil"], _last["difficulty"], func(i: int) -> void: _last["difficulty"] = i)))
	column.add_child(Ui.row("Duración", Ui.choice(["10 minutos", "20 minutos", "40 minutos", "Sin límite"], _last["minutes"], func(i: int) -> void: _last["minutes"] = i)))
	_seed = LineEdit.new()
	_seed.placeholder_text = "al azar"
	_seed.max_length = 12
	column.add_child(Ui.row("Semilla del mapa", _seed))
	outer.add_child(Ui.button("Despegar", start))
	outer.add_child(Ui.button("Volver", _open.bind(0)))
	_show_rivals()


## Elección de raza con su nave girando.
func _build_hangar(titles: PackedStringArray) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 360.0
	column.add_child(Ui.row("Tu raza", Ui.choice(titles, _last["races"][0], func(i: int) -> void:
		_last["races"][0] = i
		_show_race())))
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(360.0, 230.0)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(frame)
	_stage = SubViewport.new()
	_stage.transparent_bg = true
	_stage.own_world_3d = true
	_stage.msaa_3d = Viewport.MSAA_4X
	frame.add_child(_stage)
	ShipForge.light(_stage)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 58.0
	camera.position.y = 150.0
	camera.rotation.x = -PI / 2.0
	_stage.add_child(camera)
	_race_title = Ui.label("", &"LabelHeading")
	var about := HBoxContainer.new()
	about.add_theme_constant_override(&"separation", 14)
	column.add_child(about)
	_race_face = Ui.portrait(150.0)
	about.add_child(_race_face)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about.add_child(words)
	words.add_child(_race_title)
	_race_text = Ui.label("")
	_race_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_race_text.custom_minimum_size.y = 118.0
	words.add_child(_race_text)
	_show_race()
	return column


func _show_race() -> void:
	var index: int = _last["races"][0]
	if _model != null:
		_model.queue_free()
	_model = ShipForge.build(index, Palette.captain(0))
	_stage.add_child(_model)
	_race_face.texture = Catalog.RACES[index].portrait
	_race_title.text = Catalog.RACES[index].title
	_race_text.text = Catalog.RACES[index].summary + "\n" + "\n".join(perks(Catalog.RACES[index]))


## Ventajas y desventajas en palabras, a partir de los factores reales.
static func perks(race: RaceDef) -> PackedStringArray:
	var lines: PackedStringArray = []
	for pair: Array in [["velocidad", race.speed], ["daño recibido", race.damage], ["bodega", race.cargo], ["regeneración", race.regen], ["crecimiento", race.growth], ["influencia al invertir", race.influence], ["ingresos de rutas", race.trade]]:
		var change: int = roundi((float(pair[1]) - 1.0) * 100.0)
		if change != 0:
			lines.append("%+d %% %s" % [change, pair[0]])
	return lines


func _show_rivals() -> void:
	for r: int in 5:
		_rival_rows[r].visible = r <= _last["rivals"]


func _open(page: int) -> void:
	_main.visible = page == 0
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
	var first: Control = [_main, _setup, _help][page].find_next_valid_focus()
	if first != null:
		first.grab_focus()


func resume_match(saved: GameSim) -> void:
	GameScreen.next_sim = saved
	# Para que «Reiniciar mapa» repita esta partida y no la anterior.
	GameScreen.next_config = saved.config
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func start() -> void:
	var config := MatchConfig.new()
	# Una semilla de texto también vale: se usa su hash.
	var typed: String = _seed.text.strip_edges()
	config.seed_value = randi() if typed == "" else (typed.to_int() if typed.is_valid_int() else typed.hash())
	config.rivals = _last["rivals"] + 1
	config.difficulty = _last["difficulty"]
	config.minutes = [10, 20, 40, 0][_last["minutes"]]
	config.styles = PackedInt32Array([CaptainAI.Style.SETTLER] + _last["styles"])
	config.races = PackedInt32Array(_last["races"])
	config.alliance = _last["alliance"] == 1
	GameScreen.next_config = config
	get_tree().change_scene_to_file("res://scenes/game.tscn")
