class_name Settings
extends RefCounted
## Preferencias del jugador, guardadas en `user://settings.cfg`.

const PATH: String = "user://settings.cfg"

static var classic_controls: bool = false
static var volume: float = 0.7
static var shake: float = 0.6
static var fullscreen: bool = false
static var pause_in_orbit: bool = false


static func load_file(path: String = PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	classic_controls = _read(file, "classic_controls", classic_controls)
	volume = clampf(_read(file, "volume", volume), 0.0, 1.0)
	shake = clampf(_read(file, "shake", shake), 0.0, 1.0)
	fullscreen = _read(file, "fullscreen", fullscreen)
	pause_in_orbit = _read(file, "pause_in_orbit", pause_in_orbit)


static func save_file(path: String = PATH) -> void:
	var file := ConfigFile.new()
	file.set_value("game", "classic_controls", classic_controls)
	file.set_value("game", "volume", volume)
	file.set_value("game", "shake", shake)
	file.set_value("game", "fullscreen", fullscreen)
	file.set_value("game", "pause_in_orbit", pause_in_orbit)
	var error: Error = file.save(path)
	if error != OK:
		push_warning("No se pudieron guardar los ajustes: %s" % error_string(error))


## Aplica pantalla y volumen general.
static func apply() -> void:
	AudioServer.set_bus_volume_linear(0, volume)
	# Solo si cambia: forzar el modo ventana desharía una ventana maximizada.
	var is_full: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if DisplayServer.get_name() != "headless" and is_full != fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## Un valor de tipo distinto (archivo editado a mano) se descarta.
static func _read(file: ConfigFile, key: String, fallback: Variant) -> Variant:
	var value: Variant = file.get_value("game", key, fallback)
	if typeof(value) == typeof(fallback) and not (value is float and not is_finite(value)):
		return value
	return fallback
