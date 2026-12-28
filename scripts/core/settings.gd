class_name Settings
extends RefCounted
## Preferencias del jugador, guardadas en `user://settings.cfg`.

const LANGUAGES: PackedStringArray = ["es", "en"]

## Las pruebas lo cambian para no tocar los ajustes de quien juega.
static var place: String = "user://settings.cfg"
static var classic_controls: bool = false
static var volume: float = 0.7
static var music: float = 0.6
static var shake: float = 0.6
static var fullscreen: bool = false
static var pause_in_orbit: bool = false
## Vida, escudo e impulso junto a la nave.
static var ship_gauge: bool = true
static var player_name: String = ""
## «es» o «en»; vacío, el del sistema.
static var language: String = ""
static var last_invite: String = ""
static var race: int = 0
## Ajuste del combate (`Balance`), solo para desarrollo.
static var tuning: Dictionary = {}
## Consejos en la partida, y cuáles ya se mostraron.
static var tips: bool = true
static var tips_seen: PackedStringArray = []
## Identifica a esta persona para recuperar su nave si se corta la red.
static var token: String = ""
## Invitación de la partida en red empezada, y cuándo empezó: con ella se vuelve si se corta.
static var rejoin: String = ""
static var rejoin_at: float = 0.0
const REJOIN_TIME: float = 10800.0
## Falso en las pruebas, que no deben pisar los ajustes de quien juega.
static var _loaded: bool = false


static func load_file(path: String = place) -> void:
	var file := ConfigFile.new()
	_loaded = _loaded or path == place
	if file.load(path) != OK:
		return
	classic_controls = _read(file, "classic_controls", classic_controls)
	volume = clampf(_read(file, "volume", volume), 0.0, 1.0)
	music = clampf(_read(file, "music", music), 0.0, 1.0)
	shake = clampf(_read(file, "shake", shake), 0.0, 1.0)
	fullscreen = _read(file, "fullscreen", fullscreen)
	pause_in_orbit = _read(file, "pause_in_orbit", pause_in_orbit)
	player_name = _read(file, "player_name", player_name)
	# El nombre de fábrica de las versiones anteriores: ahora sale en el idioma de cada uno.
	if player_name == "Piloto":
		player_name = ""
	last_invite = _read(file, "last_invite", last_invite)
	var chosen: String = _read(file, "language", language)
	language = chosen if chosen in LANGUAGES else ""
	race = clampi(_read(file, "race", race), 0, Catalog.RACES.size() - 1)
	token = _read(file, "token", token)
	rejoin = _read(file, "rejoin", rejoin)
	rejoin_at = _read(file, "rejoin_at", rejoin_at)
	ship_gauge = _read(file, "ship_gauge", ship_gauge)
	tuning = _read(file, "tuning", tuning)
	tips = _read(file, "tips", tips)
	tips_seen = _read(file, "tips_seen", tips_seen)


static func save_file(path: String = place) -> void:
	var file := ConfigFile.new()
	file.set_value("game", "classic_controls", classic_controls)
	file.set_value("game", "volume", volume)
	file.set_value("game", "music", music)
	file.set_value("game", "shake", shake)
	file.set_value("game", "fullscreen", fullscreen)
	file.set_value("game", "pause_in_orbit", pause_in_orbit)
	file.set_value("game", "player_name", player_name)
	file.set_value("game", "last_invite", last_invite)
	file.set_value("game", "language", language)
	file.set_value("game", "race", race)
	file.set_value("game", "token", token)
	file.set_value("game", "rejoin", rejoin)
	file.set_value("game", "rejoin_at", rejoin_at)
	file.set_value("game", "ship_gauge", ship_gauge)
	file.set_value("game", "tuning", tuning)
	file.set_value("game", "tips", tips)
	file.set_value("game", "tips_seen", tips_seen)
	var error: Error = file.save(path)
	if error != OK:
		push_warning("No se pudieron guardar los ajustes: %s" % error_string(error))


## Anota la partida en red a la que se puede volver; vacío, ninguna.
static func remember_match(text: String) -> void:
	rejoin = text
	rejoin_at = Time.get_unix_time_from_system()
	if _loaded:
		save_file()


static func can_rejoin() -> bool:
	return rejoin != "" and absf(Time.get_unix_time_from_system() - rejoin_at) < REJOIN_TIME


static func ensure_token() -> void:
	if token.length() < 16:
		token = Crypto.new().generate_random_bytes(16).hex_encode()
		save_file()


## El idioma elegido o, sin elegir, español en un sistema en español e inglés en los demás.
static func tongue() -> String:
	if language != "":
		return language
	return "es" if OS.get_locale_language() == "es" else "en"


## Aplica idioma, pantalla y volúmenes. La música tiene su propio canal, dentro del general.
static func apply() -> void:
	if TranslationServer.get_locale() != tongue():
		TranslationServer.set_locale(tongue())
	AudioServer.set_bus_volume_linear(0, volume)
	if AudioServer.get_bus_index(&"Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, &"Music")
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(&"Music"), music)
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
