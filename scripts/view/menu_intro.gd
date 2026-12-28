class_name MenuIntro
extends Control
## Introducción: título sobre la galaxia y, al pulsar espacio, el video en que la nave terrana rompe el planeta.
## El último cuadro calza con `MenuSkin`. Otra pulsación la salta. El video sale de `scripts/intro/escena.py`.

signal done

const FILM: VideoStream = preload("res://resources/menu/intro.ogv")
const LOGO: Texture2D = preload("res://resources/brand/logo.svg")
## Ancho sobre alto del video. Va pegado a la derecha: en pantallas angostas se pierde cielo, nunca el planeta.
const SHAPE: float = 2048.0 / 864.0
const FADE_IN: float = 0.35
## Segundo del video en que aparece la portada, y cuánto tarda en fundirse.
const MENU: float = 11.35
const FADE_OUT: float = 0.8
## Sonido, segundo del video y volumen. Los segundos son los de `scripts/intro/escena.py`; sonando juntos no pasan de 0,95 de pico.
const CUES: Array[Array] = [
	[&"intro_space", 0.0, 0.5], [&"intro_arrive", 0.45, 1.0], [&"intro_charge", 2.75, 0.4], [&"intro_fire", 5.4, 0.34],
	[&"intro_fly", 5.7, 0.36], [&"intro_impact", 7.3, 0.42], [&"intro_burn", 7.4, 0.38], [&"intro_burn", 8.3, 0.45], [&"intro_burst", 9.25, 0.95],
]

## Con el video cargado, el .exe queda abierto para leerlo y no se puede reemplazar: `Updater` espera.
static var rolling: bool = false

var _skin: MenuSkin
var _film: VideoStreamPlayer
var _title: Control
var _prompt: Label
var _clock: float = 0.0
var _started: bool = false
var _over: bool = false
## Próximo sonido de `CUES`.
var _cue: int = 0
var _voices: Array[AudioStreamPlayer] = []


func setup(skin: MenuSkin) -> void:
	_skin = skin
	_skin.hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	_film = VideoStreamPlayer.new()
	_film.expand = true
	_film.mouse_filter = MOUSE_FILTER_IGNORE
	_film.modulate.a = 0.0
	add_child(_film)
	resized.connect(_fit)
	_fit()
	_build_title()
	# Cargados de antemano: leerlos a mitad del video lo haría saltar.
	for cue: Array in CUES:
		Sfx.stream(cue[0])


func _fit() -> void:
	var wide: float = maxf(size.y * SHAPE, size.x)
	_film.size = Vector2(wide, wide / SHAPE)
	_film.position = Vector2(size.x - wide, (size.y - _film.size.y) / 2.0)


func _build_title() -> void:
	_title = CenterContainer.new()
	_title.set_anchors_preset(PRESET_FULL_RECT)
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_title)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 78)
	_title.add_child(column)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = LOGO.get_size() * 0.78
	column.add_child(logo)
	_prompt = MenuSkin.big("Presiona la barra espaciadora", 30)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_prompt)


## `_input` y no `_unhandled_input`: mientras dura, ningún botón de atrás recibe la tecla.
func _input(event: InputEvent) -> void:
	if _over or event.is_echo():
		return
	var tap: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not (tap or event.is_action_pressed(&"ui_accept") or (_started and event.is_action_pressed(&"ui_cancel"))):
		return
	get_viewport().set_input_as_handled()
	# Quien apagó «Sacudida y destellos» no ve la explosión.
	if _started or Settings.shake <= 0.0:
		for voice: AudioStreamPlayer in _voices:
			if is_instance_valid(voice):
				voice.create_tween().tween_property(voice, ^"volume_linear", 0.0, 0.25).finished.connect(voice.queue_free)
		_finish(0.25)
		return
	Sfx.tick()
	_started = true
	rolling = true
	_film.stream = FILM
	_film.play()
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(_film, ^"modulate:a", 1.0, FADE_IN)
	tween.tween_property(_title, ^"modulate:a", 0.0, FADE_IN)
	tween.tween_property(_title, ^"position:y", -size.y * 0.25, FADE_IN * 2.0).set_ease(Tween.EASE_IN)


func _exit_tree() -> void:
	_film.stream = null
	rolling = false


## Deja la portada como queda siempre y se retira.
func _finish(seconds: float) -> void:
	_over = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_skin.sway = 0.0
	_skin.show()
	done.emit()
	var tween: Tween = create_tween()
	tween.tween_property(self, ^"modulate:a", 0.0, seconds)
	tween.tween_callback(queue_free)


func _process(dt: float) -> void:
	_clock += dt
	_prompt.modulate.a = 0.62 + 0.38 * sin(_clock * 3.2)
	if not _started or _over:
		return
	var now: float = _film.stream_position
	while _cue < CUES.size() and now >= CUES[_cue][1]:
		_play(CUES[_cue])
		_cue += 1
	# Si el video no pudo arrancar o ya terminó, no deja a nadie esperando.
	if now >= MENU or not _film.is_playing():
		_finish(FADE_OUT)


func _play(cue: Array) -> void:
	# Sin pantalla (pruebas) no suena: ver `Music`.
	if DisplayServer.get_name() == "headless":
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = Sfx.stream(cue[0])
	voice.volume_linear = cue[2]
	voice.finished.connect(voice.queue_free)
	# Cuelga del menú: la explosión sigue sonando cuando la introducción ya se retiró.
	get_parent().add_child(voice)
	_voices.append(voice)
	voice.play()
