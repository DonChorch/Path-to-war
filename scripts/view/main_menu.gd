class_name MainMenu
extends Control
## Portada y preparación de la partida.

const HELP: String = """Tu bando es Verde. Ganas si el rival se queda sin naves o sin planetas afines, o con más puntuación al acabar el tiempo.

GANAR PLANETAS
· Invierte en uno indeciso hasta que se una a ti.
· Coloniza uno vacío: hacen falta 200 colonos, que suben solos al orbitar planetas afines.
· Bombardea uno hostil hasta despoblarlo y colonízalo.

GANAR DINERO
· Mina planetas vacíos y vende el mineral donde escaseen los recursos.
· Cada minuto cobras tributo de tus planetas.

CONTROLES
· Moderno: WASD mueve y el ratón apunta. Clásico: A y D giran, W empuja, Espacio dispara al frente.
· Mayús impulso · E orbitar · F escudos · 1-6 armas · clic en el radar: piloto automático
· C sigilo · X disruptor · V antiplaga · G y clic en el radar: salto · Esc pausa"""

static var _last := {"rivals": 0, "difficulty": 1, "minutes": 2, "styles": [0, 1, 2]}

var _main: Control
var _setup: Control
var _help: Control
var _options: OptionsPanel
var _seed: LineEdit
var _rival_rows: Array[Control] = []
var _time: float = 0.0

@onready var sky: ColorRect = $Stars


func _ready() -> void:
	Settings.load_file()
	Settings.apply()
	GameScreen.paint_sky(sky)
	_main = _page()
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	column.position = Vector2(110.0, -190.0)
	column.custom_minimum_size.x = 320.0
	_main.add_child(column)
	column.add_child(Ui.label("PATH TO WAR", &"LabelTitle"))
	column.add_child(Ui.label("Conquista, comercio y guerra en 64 mundos", &"LabelDim"))
	column.add_child(Control.new())
	column.add_child(Ui.button("Nueva partida", _open.bind(1)))
	column.add_child(Ui.button("Cómo se juega", _open.bind(2)))
	column.add_child(Ui.button("Ajustes", _open.bind(3)))
	column.add_child(Ui.button("Salir", func() -> void: get_tree().quit()))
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
	_open(0)


func _process(dt: float) -> void:
	_time += dt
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
	var column: VBoxContainer = Ui.dialog(_setup, "Nueva partida")
	column.add_child(Ui.row("Rivales", Ui.choice(["1", "2", "3"], _last["rivals"], func(i: int) -> void:
		_last["rivals"] = i
		_show_rivals())))
	var styles: PackedStringArray = []
	for traits: Dictionary in CaptainAI.TRAITS:
		styles.append(traits["title"])
	for r: int in 3:
		var row: HBoxContainer = Ui.row("  Capitán %s" % ["A", "B", "C"][r], Ui.choice(styles, _last["styles"][r], func(i: int) -> void: _last["styles"][r] = i))
		column.add_child(row)
		_rival_rows.append(row)
	column.add_child(Ui.row("Dificultad", Ui.choice(["Fácil", "Normal", "Difícil"], _last["difficulty"], func(i: int) -> void: _last["difficulty"] = i)))
	column.add_child(Ui.row("Duración", Ui.choice(["10 minutos", "20 minutos", "40 minutos", "Sin límite"], _last["minutes"], func(i: int) -> void: _last["minutes"] = i)))
	_seed = LineEdit.new()
	_seed.placeholder_text = "al azar"
	_seed.max_length = 12
	column.add_child(Ui.row("Semilla del mapa", _seed))
	column.add_child(Ui.button("Despegar", start))
	column.add_child(Ui.button("Volver", _open.bind(0)))
	_show_rivals()


func _show_rivals() -> void:
	for r: int in 3:
		_rival_rows[r].visible = r <= _last["rivals"]


func _open(page: int) -> void:
	_main.visible = page == 0
	_setup.visible = page == 1
	_help.visible = page == 2
	if page == 3:
		_options.open()
		return
	_options.hide()
	var first: Control = [_main, _setup, _help][page].find_next_valid_focus()
	if first != null:
		first.grab_focus()


func start() -> void:
	var config := MatchConfig.new()
	# Una semilla de texto también vale: se usa su hash.
	var typed: String = _seed.text.strip_edges()
	config.seed_value = randi() if typed == "" else (typed.to_int() if typed.is_valid_int() else typed.hash())
	config.rivals = _last["rivals"] + 1
	config.difficulty = _last["difficulty"]
	config.minutes = [10, 20, 40, 0][_last["minutes"]]
	config.styles = PackedInt32Array([CaptainAI.Style.SETTLER, _last["styles"][0], _last["styles"][1], _last["styles"][2]])
	GameScreen.next_config = config
	get_tree().change_scene_to_file("res://scenes/game.tscn")
