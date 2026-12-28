class_name MenuSkin
extends Control
## Aspecto de la portada y de los menús que salen de ella: el planeta roto. No interviene en la partida.

const CORE: Texture2D = preload("res://resources/menu/planeta_roto.webp")
const CORE_SHADER: Shader = preload("res://shaders/menu_core.gdshader")
const GLIDE: float = 5.0
const SPARKS: int = 70

## Página abierta de `MainMenu`.
var page: int = 0
## Hay que avivar el fuego: está elegida «Nueva partida».
var hot: bool = false
## Cuánto sigue el planeta al ratón. La introducción lo deja en cero para calzar con el último cuadro.
var sway: float = 1.0
var _art: TextureRect
var _heat: float = 1.0
## Lugar y tamaño del planeta sin el ratón.
var _box := Rect2()
var _sparks: PackedVector4Array = []
var _clock: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_art = TextureRect.new()
	_art.texture = CORE
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.mouse_filter = MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	var fire := ShaderMaterial.new()
	fire.shader = CORE_SHADER
	_art.material = fire
	add_child(_art)
	for i: int in SPARKS:
		_sparks.append(Vector4(randf(), randf(), randf_range(0.3, 1.0), randf() * TAU))


## Dónde va el planeta: entero en la portada; en un menú la cámara se acerca y lo corre.
func _place() -> Rect2:
	var tall: float = size.y * (1.12 if page == 0 else 1.25)
	var box := Vector2(tall * CORE.get_width() / CORE.get_height(), tall)
	var shown: float = 0.93 if page == 0 else (0.76 if page in [2, 4] else 0.88)
	return Rect2(Vector2(size.x - box.x * shown, -size.y * (0.07 if page == 0 else 0.1)), box)


func _process(dt: float) -> void:
	_clock += dt
	sway = minf(sway + dt * 0.5, 1.0)
	var ease_: float = 1.0 - exp(-GLIDE * dt)
	var to: Rect2 = _place()
	if _box.size.x < 1.0:
		_box = to
	_box.position = _box.position.lerp(to.position, ease_)
	_box.size = _box.size.lerp(to.size, ease_)
	var mouse: Vector2 = (get_local_mouse_position() / size.max(Vector2.ONE) - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	_art.size = _box.size
	_art.position = _box.position - mouse * 22.0 * smoothstep(0.0, 1.0, sway)
	_heat = lerpf(_heat, 1.35 if hot else 1.0, ease_ * 0.6)
	(_art.material as ShaderMaterial).set_shader_parameter(&"heat", _heat)
	queue_redraw()


## Brasas que suben de la grieta.
func _draw() -> void:
	for s: Vector4 in _sparks:
		var life: float = fposmod(s.y + _clock * 0.035 * s.z, 1.0)
		var at: Vector2 = _art.position + _art.size * Vector2(0.98 - s.x * 0.36 - life * 0.42, 0.52 - 0.5 * life + 0.02 * sin(_clock * s.z + s.w))
		draw_circle(at, 0.6 + 1.5 * s.z * (1.0 - life), Palette.color(&"rival_e", sin(life * PI) * 0.9), true, -1.0, true)


static func display_font() -> Font:
	var font := FontVariation.new()
	font.base_font = ThemeDB.get_project_theme().get_font(&"font", &"LabelHeading")
	var tags: TextServer = TextServerManager.get_primary_interface()
	font.variation_opentype = {tags.name_to_tag("wght"): 700, tags.name_to_tag("wdth"): 75}
	return font


static func big(text: String, px: int) -> Label:
	var node: Label = Ui.label(text)
	node.add_theme_font_override(&"font", display_font())
	node.add_theme_font_size_override(&"font_size", px)
	return node


## Controles sin caja: una línea al pie que se pone al rojo.
static func build_theme() -> Theme:
	var out := Theme.new()
	var tone: Color = Palette.color(&"rival_e")
	var plain := StyleBoxFlat.new()
	plain.bg_color = Palette.color(&"space", 0.62)
	plain.content_margin_left = 14.0
	plain.content_margin_right = 14.0
	plain.content_margin_top = 8.0
	plain.content_margin_bottom = 8.0
	plain.border_width_bottom = 2
	plain.border_color = Palette.color(&"hull_dark")
	var hover: StyleBoxFlat = _tinted(plain, Color(tone, 0.2), tone)
	var pressed: StyleBoxFlat = _tinted(plain, Color(tone, 0.3), tone)
	var off: StyleBoxFlat = _tinted(plain, Palette.color(&"space", 0.25), Palette.color(&"hull_dark", 0.3))
	var ring: StyleBoxFlat = _tinted(plain, tone, tone)
	ring.draw_center = false
	ring.set_border_width_all(2)
	for type: StringName in [&"Button", &"OptionButton", &"LineEdit"]:
		out.set_stylebox(&"normal", type, plain)
		out.set_stylebox(&"hover", type, hover)
		out.set_stylebox(&"pressed", type, pressed)
		out.set_stylebox(&"disabled", type, off)
		out.set_stylebox(&"focus", type, ring)
		out.set_color(&"font_pressed_color", type, Palette.color(&"text"))
	# La acción que manda en la pantalla.
	out.set_type_variation(&"ButtonMain", &"Button")
	var main: StyleBoxFlat = _tinted(plain, tone, tone)
	out.set_stylebox(&"normal", &"ButtonMain", main)
	out.set_stylebox(&"pressed", &"ButtonMain", main)
	out.set_stylebox(&"hover", &"ButtonMain", _tinted(plain, tone.lightened(0.35), tone))
	out.set_stylebox(&"focus", &"ButtonMain", _tinted(ring, tone, Palette.color(&"text")))
	for name_: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
		out.set_color(name_, &"ButtonMain", Palette.color(&"space"))
	out.set_font(&"font", &"ButtonMain", display_font())
	out.set_font_size(&"font_size", &"ButtonMain", 28)
	return out


static func _tinted(from: StyleBoxFlat, fill: Color, edge: Color) -> StyleBoxFlat:
	var out: StyleBoxFlat = from.duplicate()
	out.bg_color = fill
	out.border_color = edge
	return out


## Reemplaza al panel centrado: el contenido va suelto sobre la escena, con sombra detrás para que se lea.
func sheet(parent: Control, title: String, width: float) -> VBoxContainer:
	var fall := Gradient.new()
	fall.colors = [Palette.color(&"space", 0.94), Palette.color(&"space", 0.86), Palette.color(&"space", 0.0)]
	fall.offsets = [0.0, 0.8, 1.0]
	var wash := GradientTexture2D.new()
	wash.gradient = fall
	var shade := TextureRect.new()
	shade.texture = wash
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(PRESET_LEFT_WIDE)
	shade.offset_right = width + 330.0
	parent.add_child(shade)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	panel.set_anchors_preset(PRESET_LEFT_WIDE)
	panel.offset_top = 28.0
	panel.offset_bottom = -28.0
	panel.offset_left = 56.0
	panel.offset_right = 56.0 + width
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)
	if title != "":
		column.add_child(big(title, 60))
	_tidy.call_deferred(column)
	return column


## «Volver» deja de ocupar todo el ancho.
func _tidy(column: VBoxContainer) -> void:
	for node: Node in column.get_children():
		if node is Button and (node as Button).text == "Volver":
			(node as Button).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			(node as Button).custom_minimum_size.x = 160.0
