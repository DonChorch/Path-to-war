class_name Music
extends Node
## Música de fondo de `resources/music`: cruza un tema con otro, y cada uno consigo mismo para repetirse sin corte.

## Segundos que dura el cruce. Los ritmos no coinciden: en el medio los dos quedan bajos para que no choquen.
const FADE: float = 8.0
## Para entrar en combate o callar al final de la partida.
const FADE_FAST: float = 4.0
## Segundo de cada tema en que vuelve a empezar: después se apaga solo.
const LOOP_AT: Dictionary[StringName, float] = {
	&"menu": 163.0, &"lobby": 158.0, &"explore": 104.0, &"explore_2": 168.0, &"combat": 158.0,
}
## Temas que se alternan; los demás se repiten.
const NEXT: Dictionary[StringName, StringName] = {&"explore": &"explore_2", &"explore_2": &"explore"}
## Segundos sin pelea para volver a la calma: así no salta a cada disparo.
const CALM_AFTER: float = 15.0

static var _shared: Music

var _track: StringName = &""
var _voice: AudioStreamPlayer
var _rise: Tween
var _fight: float = 0.0
## Tema que sigue después de la pelea.
var _calm: StringName = &"explore"


## La única del juego: cuelga de la raíz para no cortarse al cambiar de pantalla.
static func shared() -> Music:
	if _shared == null:
		_shared = Music.new()
		# La raíz está ocupada mientras se arma una pantalla; el tema empieza en `_ready`.
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_shared)
	return _shared


func _ready() -> void:
	_cross()


func _process(dt: float) -> void:
	if _fight > 0.0:
		_fight -= dt
		if _fight <= 0.0:
			_change(_calm)
	if _voice != null and _voice.get_playback_position() >= LOOP_AT[_track]:
		_track = NEXT.get(_track, _track)
		_cross()


## Pedir el tema que ya suena no lo reinicia.
func play(track: StringName) -> void:
	_fight = 0.0
	_change(track)


func _change(track: StringName) -> void:
	if track != _track:
		_track = track
		_cross()


## Hay pelea cerca: pasa a combate, o lo prolonga.
func fight() -> void:
	if _track == &"":
		return
	_calm = NEXT.get(_track, _calm)
	_fight = CALM_AFTER
	_change(&"combat")


## Se apaga hasta el próximo `play`.
func stop() -> void:
	play(&"")


func _cross() -> void:
	var seconds: float = FADE_FAST if _track in [&"combat", &""] else FADE
	if _voice != null:
		_rise.kill()
		var fall: Tween = _voice.create_tween()
		fall.tween_property(_voice, ^"volume_linear", 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		fall.tween_callback(_voice.queue_free)
		_voice = null
	var path: String = "res://resources/music/%s.mp3" % _track
	# La música no está en el repositorio: sin ella, el juego sigue en silencio.
	# Sin pantalla (pruebas) tampoco suena: cerrar con un tema sonando deja un ERROR de Godot.
	if DisplayServer.get_name() == "headless" or not is_inside_tree() or not ResourceLoader.exists(path):
		return
	_voice = AudioStreamPlayer.new()
	_voice.stream = load(path)
	_voice.bus = &"Music"
	_voice.volume_linear = 0.0
	add_child(_voice)
	_voice.play()
	_rise = _voice.create_tween()
	_rise.tween_property(_voice, ^"volume_linear", 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
