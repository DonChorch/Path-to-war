class_name Synth
extends RefCounted
## Sonidos propios generados al arrancar: ningún archivo de audio.

const RATE: int = 22050

## Por sonido: duración, frecuencia inicial y final, mezcla de ruido (0-1), caída, volumen.
const RECIPES: Dictionary[StringName, Array] = {
	&"laser": [0.18, 1500.0, 320.0, 0.05, 9.0, 0.35],
	&"torpedo": [0.4, 260.0, 90.0, 0.55, 6.0, 0.45],
	&"heavy": [0.7, 170.0, 45.0, 0.5, 4.0, 0.6],
	&"boom": [0.9, 110.0, 28.0, 0.8, 5.0, 0.8],
	&"hit": [0.22, 420.0, 120.0, 0.6, 12.0, 0.5],
	&"alert": [0.45, 620.0, 610.0, 0.0, 3.0, 0.3],
	&"dock": [0.35, 440.0, 660.0, 0.0, 5.0, 0.3],
	&"coin": [0.2, 880.0, 1320.0, 0.0, 9.0, 0.25],
	&"click": [0.06, 720.0, 560.0, 0.1, 30.0, 0.25],
	&"deny": [0.16, 190.0, 150.0, 0.15, 9.0, 0.35],
	&"warp": [0.9, 120.0, 1400.0, 0.25, 2.5, 0.4],
}


static func make(name: StringName) -> AudioStreamWAV:
	var r: Array = RECIPES[name]
	var count: int = int(float(r[0]) * RATE)
	var data: PackedByteArray = []
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = name.hash()
	var phase: float = 0.0
	var smooth: float = 0.0
	for i: int in count:
		var t: float = float(i) / count
		phase += TAU * lerpf(r[1], r[2], sqrt(t)) / RATE
		smooth = lerpf(smooth, rng.randf_range(-1.0, 1.0), 0.35)
		var tone: float = sin(phase) + 0.3 * sin(phase * 2.01)
		var envelope: float = minf(i / 60.0, 1.0) * exp(-t * float(r[4])) * (1.0 - t)
		data.encode_s16(i * 2, int(clampf(lerpf(tone, smooth * 1.8, r[3]) * envelope * float(r[5]), -1.0, 1.0) * 32000.0))
	return _wav(data)


## Fondo continuo: acordes graves con frecuencias que cierran el bucle sin salto.
static func make_ambience() -> AudioStreamWAV:
	var seconds: int = 8
	var count: int = RATE * seconds
	var data: PackedByteArray = []
	data.resize(count * 2)
	for i: int in count:
		var t: float = float(i) / RATE
		var swell: float = 0.6 + 0.4 * sin(TAU * t / seconds)
		var v: float = sin(TAU * 55.0 * t) + 0.6 * sin(TAU * 82.5 * t) * swell + 0.35 * sin(TAU * 110.25 * t) + 0.2 * sin(TAU * 164.75 * t) * (1.0 - swell)
		data.encode_s16(i * 2, int(v * 0.11 * 32000.0))
	var wav: AudioStreamWAV = _wav(data)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav


static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
