class_name MenuLine
extends Button
## Opción de la portada en letra grande. La elegida va sobre una placa de corteza al rojo.

const PX: int = 40

## `text` queda vacío: la letra la dibuja `_draw`.
var title: String = ""
var _lit: float = 0.0


static func make(words: String, action: Callable) -> MenuLine:
	var node := MenuLine.new()
	node.title = words
	node.accessibility_name = words
	node.pressed.connect(Sfx.tick)
	node.pressed.connect(action)
	return node


func _ready() -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	custom_minimum_size = Vector2(430.0, PX + 12.0)
	mouse_entered.connect(func() -> void:
		if not disabled:
			grab_focus())


func _process(dt: float) -> void:
	var to: float = float(has_focus())
	if not is_equal_approx(_lit, to):
		_lit = move_toward(_lit, to, dt * 7.0)
		queue_redraw()


func _draw() -> void:
	var h: float = size.y
	var long: float = lerpf(0.0, size.x, ease(_lit, 0.4))
	if _lit > 0.01:
		var hot: Color = Palette.color(&"rival_e")
		var core: Color = Palette.color(&"glow_dromar")
		# Placa partida: el canto izquierdo es medio hexágono, el derecho se deshace.
		draw_polygon([Vector2(-14.0, h / 2.0), Vector2(0.0, 0.0), Vector2(long, 0.0), Vector2(long * 0.93, h / 2.0), Vector2(long * 0.97, h), Vector2(0.0, h)], [hot, hot, Color(core, 0.0), Color(core, 0.0), Color(core, 0.0), core])
	var ink: Color = Palette.color(&"text_dim", 0.45) if disabled else Palette.color(&"text").lerp(Palette.color(&"space"), _lit)
	draw_string(MenuSkin.display_font(), Vector2(8.0 + 10.0 * _lit, h / 2.0 + PX * 0.36), tr(title), HORIZONTAL_ALIGNMENT_LEFT, -1.0, PX, ink)
