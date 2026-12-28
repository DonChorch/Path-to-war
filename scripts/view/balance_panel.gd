class_name BalancePanel
extends Control
## Herramienta de desarrollo: sube o baja cada pieza del combate durante una partida de un jugador. Guarda al cerrar.

signal closed

const GROUPS: Dictionary[String, Dictionary] = {
	"Daño de las armas": {
		Balance.Part.LASER: ["Láser", "También cambia el láser de planetas, estaciones y flotas."],
		Balance.Part.TORPEDO: ["Misiles", "La salva entera, la dispare quien la dispare."],
		Balance.Part.MINE: ["Mina", "Lo dispare quien lo dispare."],
		Balance.Part.PLASMA: ["Lanza solar", "Lo dispare quien lo dispare."],
		Balance.Part.NEUTRON: ["Planetbreaker", "Lo dispare quien lo dispare."],
		Balance.Part.PLAGUE: ["Plaga", "Cuánto infecta cada impacto."],
	},
	"Naves": {
		Balance.Part.RECHARGE: ["Recarga de disparos", "Más alto: disparas más seguido y duran más los dispositivos."],
		Balance.Part.HULL: ["Casco de los capitanes", "Más alto: aguantan más."],
		Balance.Part.SHIELD: ["Aguante de cada escudo", "Más alto: cuesta más quitar una capa a cualquier nave."],
		Balance.Part.SHIELD_REGEN: ["Recuperación del escudo", "Más alto: la capa se repone antes."],
		Balance.Part.FLEET_HULL: ["Casco de las flotas", "Más alto: drones, cruceros y cargueros aguantan más."],
		Balance.Part.MINE_SLOW: ["Freno de las minas", "Más alto: la nave alcanzada tarda más en recuperar su velocidad."],
	},
	"Planetas": {
		Balance.Part.PLANET_LAYER: ["Aguante de cada capa", "Más bajo: el escudo del planeta cae con menos disparos."],
		Balance.Part.PLANET_RECOVERY: ["Recuperación del escudo", "Más bajo: el daño al escudo del planeta se conserva más tiempo."],
		Balance.Part.PLANET_LASER: ["Láser del planeta", "Se suma al ajuste general del láser."],
		Balance.Part.STATION: ["Láser de las estaciones", "Se suma al ajuste general del láser."],
	},
}

var _sliders: Dictionary[int, HSlider] = {}


## Solo al correr desde el proyecto: ni el juego publicado ni las pruebas usan el ajuste.
static func available() -> bool:
	return not OS.has_feature("template") and DisplayServer.get_name() != "headless" and Net.link == null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var column: VBoxContainer = Ui.dialog(self, "Balance del combate", 600.0)
	column.add_child(Ui.label("×1 es la regla del juego. Se nota al instante y queda guardado en este equipo.", &"LabelDim"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = 400.0
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for title: String in GROUPS:
		list.add_child(Ui.label(title, &"LabelHeading"))
		for part: int in GROUPS[title]:
			list.add_child(_row(part, GROUPS[title][part][0], GROUPS[title][part][1]))
	column.add_child(Ui.button("Volver todo a ×1", func() -> void:
		for part: int in _sliders:
			_sliders[part].value = 1.0))
	column.add_child(Ui.button("Volver", close))


func _row(part: int, title: String, help: String) -> Control:
	var value: Label = Ui.label("")
	value.custom_minimum_size.x = 56.0
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var show_value: Callable = func(v: float) -> void:
		value.text = "×" + ("%.2f" % v).replace(".", ",")
		value.modulate = Palette.color(&"text_dim" if is_equal_approx(v, 1.0) else (&"energy" if v > 1.0 else &"alert"))
	var slider := HSlider.new()
	slider.min_value = Balance.LOWEST
	slider.max_value = Balance.HIGHEST
	slider.step = 0.05
	slider.value = Balance.of(part)
	slider.custom_minimum_size.x = 220.0
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	show_value.call(slider.value)
	slider.value_changed.connect(show_value)
	slider.value_changed.connect(func(v: float) -> void: Balance.tune(part, v))
	_sliders[part] = slider
	var box := HBoxContainer.new()
	box.add_child(slider)
	box.add_child(value)
	box.add_child(_gap())
	var row: HBoxContainer = Ui.row(title, box)
	row.tooltip_text = help
	slider.tooltip_text = help
	return row


## Deja libre la barra de desplazamiento.
func _gap() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.x = 10.0
	return gap


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	show()
	_sliders[Balance.Part.LASER].grab_focus()


func close() -> void:
	hide()
	Settings.tuning = Balance.pack()
	Settings.save_file()
	closed.emit()
