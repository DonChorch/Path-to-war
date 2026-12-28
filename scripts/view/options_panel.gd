class_name OptionsPanel
extends Control
## Ajustes, común al menú y a la pausa. Guarda al cerrar.

signal closed

var _first: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var column: VBoxContainer = Ui.dialog(self, "Ajustes")
	_first = Ui.choice(["Español", "English"], Settings.LANGUAGES.find(Settings.tongue()), func(i: int) -> void:
		Settings.language = Settings.LANGUAGES[i]
		Settings.apply())
	column.add_child(Ui.row("Idioma / Language", _first))
	column.add_child(Ui.label("Jugabilidad", &"LabelDim"))
	var controls: OptionButton = Ui.choice(["Moderno", "Clásico"], int(Settings.classic_controls), func(i: int) -> void: Settings.classic_controls = i == 1)
	column.add_child(Ui.row("Controles", controls))
	var gauge: CheckButton = Ui.toggle("Indicador en la nave", Settings.ship_gauge, func(on: bool) -> void: Settings.ship_gauge = on)
	gauge.tooltip_text = "Vida, escudo e impulso junto a tu nave.\nSin él, siguen abajo a la izquierda."
	column.add_child(gauge)
	column.add_child(Ui.toggle("Pausa táctica en órbita", Settings.pause_in_orbit, func(on: bool) -> void: Settings.pause_in_orbit = on))
	var tips: CheckButton = Ui.toggle("Consejos en la partida", Settings.tips, func(on: bool) -> void:
		Settings.tips = on
		Settings.tips_seen.clear())
	tips.tooltip_text = "Cada consejo sale una vez.\nApágalo y enciéndelo para volver a verlos."
	column.add_child(tips)
	column.add_child(Ui.label("Sonido y pantalla", &"LabelDim"))
	column.add_child(Ui.row("Volumen", _slider(Settings.volume, func(v: float) -> void:
		Settings.volume = v
		Settings.apply())))
	column.add_child(Ui.row("Música", _slider(Settings.music, func(v: float) -> void:
		Settings.music = v
		Settings.apply())))
	column.add_child(Ui.row("Sacudida y destellos", _slider(Settings.shake, func(v: float) -> void: Settings.shake = v)))
	column.add_child(Ui.toggle("Pantalla completa", Settings.fullscreen, func(on: bool) -> void:
		Settings.fullscreen = on
		Settings.apply()))
	column.add_child(Ui.button("Volver", close))


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	show()
	_first.grab_focus()


func close() -> void:
	hide()
	Settings.save_file()
	closed.emit()


func _slider(value: float, action: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(action)
	slider.value_changed.connect(func(_v: float) -> void: Sfx.tick())
	return slider
