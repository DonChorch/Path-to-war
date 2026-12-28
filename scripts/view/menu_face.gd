class_name MenuFace
extends Button
## Capitán en una placa hexagonal de la corteza.

var race: int = 0:
	set(value):
		race = value
		queue_redraw()
var tone: Color = Palette.color(&"player")
## Elegido aunque no tenga el foco.
var chosen: bool = false
## 0, apagado; 1, a plena luz.
var _lit: float = 0.0


func _ready() -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _outline() -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in 6:
		out.append(size / 2.0 + Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * (size.y / 2.0 - 2.0))
	return out


func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _outline())


func _process(dt: float) -> void:
	var to: float = 1.0 if chosen else (0.7 if has_focus() or is_hovered() else 0.0)
	if not is_equal_approx(_lit, to):
		_lit = move_toward(_lit, to, dt * 5.0)
	queue_redraw()


func _draw() -> void:
	var points: PackedVector2Array = _outline()
	var uvs: PackedVector2Array = []
	for p: Vector2 in points:
		uvs.append((p - Vector2((size.x - size.y) / 2.0, 0.0)) / size.y)
	draw_polygon(points, [Palette.color(&"space").lerp(modulate, lerpf(0.45, 1.0, _lit))], uvs, Catalog.RACES[race].portrait)
	points.append(points[0])
	draw_polyline(points, Color(tone, 0.45 + 0.55 * _lit), 2.0 + 1.5 * _lit, true)
	# El foco del teclado se ve aunque la placa ya esté elegida.
	if has_focus():
		draw_polyline(points, Palette.color(&"text"), 1.5, true)
