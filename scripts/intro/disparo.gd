extends SceneTree
## Filma el Planetbreaker del juego, con su propio shader, para `escena.py`: así la introducción y la partida muestran el mismo disparo.
## Uso: godot --path . --fixed-fps 60 --resolution 320x180 -s scripts/intro/disparo.gd -- carpeta
## Los tiempos y el radio son los de `escena.py`: desde `CHARGE` hasta un poco después de `IMPACT`, a 60 cuadros.
const FIRST: int = 174
const FIRE: int = 324
const LAST: int = 450
const FLIGHT: int = 114
const LONG: float = 40.0

var _stage := SubViewport.new()
var _look := ShaderMaterial.new()
var _n: int = -3


func _initialize() -> void:
	_stage.size = Vector2i(WorldView.BREAKER_SIZE * 3.2)
	_stage.transparent_bg = true
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_stage)
	var rect := ColorRect.new()
	rect.size = _stage.size
	_look.shader = WorldView.BREAKER_SHADER
	_look.set_shader_parameter(&"size", WorldView.BREAKER_SIZE)
	for tone: Array in WorldView.BREAKER_TONES:
		_look.set_shader_parameter(tone[0], Palette.color(tone[1]))
	rect.material = _look
	_stage.add_child(rect)


func _process(_dt: float) -> bool:
	if _n > 0:
		_stage.get_texture().get_image().save_png("%s/%04d.png" % [OS.get_cmdline_user_args()[0], _n])
	_n += 1
	var gone: float = maxf(FIRST + _n - 1 - FIRE, 0.0) / FLIGHT
	_look.set_shader_parameter(&"tail", minf(LONG * gone, 16.5))
	return _n > LAST - FIRST + 1
