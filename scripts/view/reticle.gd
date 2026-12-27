class_name Reticle
extends RefCounted
## Puntero del ratón sobre el espacio: una mira por arma. En los paneles sigue la flecha del sistema.

## Color de cada arma, en el orden de `Rules.Weapon`. Es también el de sus explosiones.
const COLORS: Array[StringName] = [&"player", &"mineral", &"alert", &"rival_c", &"text", &"energy"]
const SHAPES: Array[Texture2D] = [
	preload("res://resources/cursors/laser.svg"), preload("res://resources/cursors/torpedo.svg"),
	preload("res://resources/cursors/mine.svg"), preload("res://resources/cursors/plasma.svg"),
	preload("res://resources/cursors/neutron.svg"), preload("res://resources/cursors/plague.svg"),
]
const SIZE: float = 44.0

## Lo que tarda en cerrarse y volver al disparar, y cuánto se cierra.
const KICK_TIME: float = 0.18
const KICK: float = 0.35

enum Look { OFF, READY, EMPTY }

static var _shown: Vector3i = Vector3i.ZERO
static var _kick: float = 0.0
static var _empty: bool = false
static var _cache: Dictionary[Vector3i, ImageTexture] = {}


## Golpe del disparo: la mira se cierra y vuelve. `empty`: en rojo, porque no queda munición.
static func kick(empty: bool = false) -> void:
	_kick = KICK_TIME * (2.0 if empty else 1.0)
	_empty = empty


## Pone la mira de `weapon`, apagada si no puede disparar. `scale` es la de la ventana.
static func aim(tree: SceneTree, weapon: int, ready: bool, scale: float, dt: float) -> void:
	_kick = maxf(_kick - dt, 0.0)
	var look: Look = Look.EMPTY if _empty and _kick > 0.0 else (Look.READY if ready else Look.OFF)
	# Pasos de 4 píxeles: pocas imágenes distintas, que quedan guardadas.
	var full: float = clampf(SIZE * scale, 32.0, 128.0)
	var wanted := Vector3i(weapon, look, roundi(full * (1.0 - KICK * sin(PI * minf(_kick / KICK_TIME, 1.0))) / 4.0) * 4)
	if wanted == _shown:
		return
	if _shown == Vector3i.ZERO:
		_shape(tree, Input.CURSOR_CROSS)
	_shown = wanted
	if not _cache.has(wanted):
		_cache[wanted] = ImageTexture.create_from_image(paint(weapon, look, wanted.z))
	Input.set_custom_mouse_cursor(_cache[wanted], Input.CURSOR_CROSS, Vector2.ONE * wanted.z / 2.0)


## Devuelve la flecha del sistema.
static func clear(tree: SceneTree) -> void:
	if _shown == Vector3i.ZERO:
		return
	_shown = Vector3i.ZERO
	_kick = 0.0
	_cache.clear()
	Input.set_custom_mouse_cursor(null, Input.CURSOR_CROSS)
	_shape(tree, Input.CURSOR_ARROW)


## El dibujo es blanco con borde negro: al multiplicar, solo toma color lo blanco.
static func paint(weapon: int, look: Look, side: int) -> Image:
	var image: Image = SHAPES[weapon].get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(side, side, Image.INTERPOLATE_LANCZOS)
	var tint: Color = [Palette.color(&"text_dim", 0.55), Palette.color(COLORS[weapon]), Palette.color(&"alert")][look]
	for y: int in side:
		for x: int in side:
			image.set_pixel(x, y, image.get_pixel(x, y) * tint)
	return image


## Las zonas de ayuda del HUD dejan disparar: también llevan la mira.
static func _shape(tree: SceneTree, shape: Input.CursorShape) -> void:
	Input.set_default_cursor_shape(shape)
	tree.set_group(&"help", &"mouse_default_cursor_shape", shape)
