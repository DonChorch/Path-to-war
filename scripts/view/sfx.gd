class_name Sfx
extends Node
## Reproduce los efectos de `resources/sfx` con un grupo fijo de voces. Los crea `scripts/make_sounds.py`.

const VOICES: int = 24
## Segundos mínimos entre dos alarmas.
const ALERT_GAP: float = 3.0

## Volumen de cada sonido: los iguala, porque los archivos vienen con niveles muy distintos.
const GAIN: Dictionary[StringName, float] = {
	&"laser": 1.6, &"torpedo": 0.4, &"plasma": 0.65, &"mine": 0.6, &"neutron": 0.5, &"plague": 0.7,
	&"boom": 0.75, &"boom_big": 0.75, &"nuke": 0.8, &"hit": 0.48, &"shield_down": 0.8, &"alert": 0.5,
	&"warp": 0.45, &"dock": 0.4, &"stealth": 0.5, &"scream": 0.5, &"fleet": 0.7,
	&"click": 1.0, &"deny": 1.0, &"coin": 0.4, &"colony": 0.8,
	&"ambience": 0.2, &"victory": 0.7, &"defeat": 0.65,
}

static var _bank: Dictionary[StringName, AudioStreamMP3] = {}

## Voz de los menús: cuelga de la raíz para no cortarse al cambiar de pantalla.
static var _menu_voice: AudioStreamPlayer

var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last_alert: int = -100000


## Nulo sin los archivos, que no están sueltos en git: el juego sigue en silencio.
static func stream(name_: StringName) -> AudioStreamMP3:
	if not _bank.has(name_):
		var path: String = "res://resources/sfx/%s.mp3" % name_
		_bank[name_] = load(path) if ResourceLoader.exists(path) else null
	return _bank[name_]


## Clic de menú, sin necesitar una partida.
static func tick() -> void:
	# Sin pantalla (pruebas) no suena: ver `Music`.
	if DisplayServer.get_name() == "headless":
		return
	if _menu_voice == null:
		_menu_voice = AudioStreamPlayer.new()
		_menu_voice.stream = stream(&"click")
		_menu_voice.volume_linear = GAIN[&"click"]
		(Engine.get_main_loop() as SceneTree).root.add_child(_menu_voice)
	_menu_voice.pitch_scale = randf_range(0.94, 1.06)
	_menu_voice.play()


func _ready() -> void:
	for name_: StringName in GAIN:
		stream(name_)
	for i: int in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	if stream(&"ambience") == null:
		return
	var ambience := AudioStreamPlayer.new()
	stream(&"ambience").loop = true
	ambience.stream = stream(&"ambience")
	ambience.volume_linear = GAIN[&"ambience"]
	add_child(ambience)
	ambience.play()


## `loudness` de 0 a 1. El tono varía un poco para que no canse.
func play(name_: StringName, loudness: float = 1.0, pitch: float = 1.0) -> void:
	if loudness < 0.03:
		return
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = stream(name_)
	voice.volume_linear = loudness * GAIN[name_]
	voice.pitch_scale = pitch * randf_range(0.94, 1.06)
	voice.play()


## Alarma de cabina. Varios avisos juntos suenan una sola vez.
func alarm() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_alert >= ALERT_GAP * 1000.0:
		_last_alert = now
		play(&"alert")
