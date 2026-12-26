class_name Sfx
extends Node
## Reproduce los sonidos de `Synth` con un grupo fijo de voces.

const VOICES: int = 14

static var _bank: Dictionary[StringName, AudioStreamWAV] = {}

var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
	if _bank.is_empty():
		for name_: StringName in Synth.RECIPES:
			_bank[name_] = Synth.make(name_)
		_bank[&"ambience"] = Synth.make_ambience()
	for i: int in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	var ambience := AudioStreamPlayer.new()
	ambience.stream = _bank[&"ambience"]
	ambience.volume_linear = 0.5
	add_child(ambience)
	ambience.play()


## `loudness` de 0 a 1. El tono varía un poco para que no canse.
func play(name_: StringName, loudness: float = 1.0) -> void:
	if loudness < 0.03:
		return
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _bank[name_]
	voice.volume_linear = loudness
	voice.pitch_scale = randf_range(0.92, 1.08)
	voice.play()
