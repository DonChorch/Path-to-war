class_name Ui
extends RefCounted
## Atajos para armar la interfaz por código con el tema común.


static var _icons: Dictionary[StringName, Texture2D] = {}


## Ícono blanco de `resources/icons`; el color se lo da quien lo dibuja.
static func icon(name: StringName) -> Texture2D:
	if not _icons.has(name):
		_icons[name] = load("res://resources/icons/%s.svg" % name)
	return _icons[name]


## Los ítems, armas y categorías se llaman igual que su ícono.
static func item_icon(item: int) -> StringName:
	return StringName((Rules.Item.keys()[item] as String).to_lower())


static func picture(name: StringName, side: float, color: StringName = &"text") -> TextureRect:
	var node: TextureRect = portrait(side)
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.texture = icon(name)
	node.modulate = Palette.color(color)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func label(text: String, variation: StringName = &"") -> Label:
	var node := Label.new()
	node.text = text
	node.theme_type_variation = variation
	return node


## Latido de lo que ilumina la guía: despacio, se nota sin parpadear.
static func beat() -> float:
	return 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.004)


static var _neon: StyleBoxFlat


## Marco y halo de lo que ilumina la guía.
static func neon() -> StyleBoxFlat:
	if _neon == null:
		_neon = StyleBoxFlat.new()
		_neon.set_border_width_all(2)
		_neon.set_corner_radius_all(4)
		_neon.shadow_size = 5
	_neon.bg_color = Palette.color(&"neon", 0.16 * beat())
	_neon.border_color = Palette.color(&"neon", beat())
	_neon.shadow_color = Palette.color(&"neon", 0.35 * beat())
	return _neon


## Retrato de una raza, cuadrado.
static func portrait(side: float) -> TextureRect:
	var node := TextureRect.new()
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.custom_minimum_size = Vector2(side, side)
	node.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return node


## Los botones del HUD dan órdenes, que ya tienen su propio sonido.
static func _tick(node: Node) -> void:
	if node.find_parent("Hud") == null:
		Sfx.tick()


static func button(text: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = text
	node.pressed.connect(_tick.bind(node))
	node.pressed.connect(action)
	return node


## Botón con ícono; `help` sale al pasar el ratón.
static func icon_button(name: StringName, text: String, help: String, action: Callable) -> Button:
	var node: Button = button(text, action)
	node.icon = icon(name)
	node.add_theme_constant_override(&"icon_max_width", 20)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.tooltip_text = help
	return node


static func choice(options: PackedStringArray, selected: int, action: Callable) -> OptionButton:
	var node := OptionButton.new()
	for option: String in options:
		node.add_item(option)
	node.select(clampi(selected, 0, options.size() - 1))
	node.pressed.connect(_tick.bind(node))
	node.get_popup().index_pressed.connect(func(_i: int) -> void: _tick(node))
	node.item_selected.connect(action)
	return node


static func toggle(text: String, on: bool, action: Callable) -> CheckButton:
	var node := CheckButton.new()
	node.text = text
	node.button_pressed = on
	node.pressed.connect(_tick.bind(node))
	node.toggled.connect(action)
	return node


## Fila con etiqueta a la izquierda y control a la derecha.
static func row(text: String, control: Control) -> HBoxContainer:
	var box := HBoxContainer.new()
	var name_: Label = label(text)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(name_)
	control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, 196.0)
	box.add_child(control)
	return box


## Aspecto de la portada mientras está abierta; fuera de ella, `null` y rige el panel común.
static var skin: MenuSkin


## Panel centrado con una columna. Devuelve la columna; el panel es su padre.
static func dialog(parent: Control, title: String, width: float = 440.0) -> VBoxContainer:
	if skin != null and parent is not GoalsPanel:
		return skin.sheet(parent, title, width)
	var dim := ColorRect.new()
	dim.color = Palette.color(&"space", 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	if title != "":
		column.add_child(label(title, &"LabelHeading"))
	return column


## Minutos y segundos que faltan.
static func clock(seconds: float) -> String:
	return "%d:%02d" % [ceili(seconds) / 60, ceili(seconds) % 60]


static func spanish() -> bool:
	return TranslationServer.get_locale().begins_with("es")


## Decimales con la coma o el punto del idioma.
static func decimal(text: String) -> String:
	return text.replace(".", ",") if spanish() else text


## 1234567 → «1.234.567» en español y «1,234,567» en inglés.
static func number(value: float) -> String:
	var digits: String = str(absi(int(value)))
	var comma: String = "." if spanish() else ","
	var out: String = ""
	while digits.length() > 3:
		out = comma + digits.right(3) + out
		digits = digits.left(-3)
	return ("-" if value <= -1.0 else "") + digits + out
