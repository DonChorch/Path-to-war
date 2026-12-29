extends TestCase
## Ajustes, audio y textos de interfaz.

const TEMP: String = "user://test_settings.cfg"


func test_settings_survive_and_reject_garbage() -> void:
	var before: float = Settings.volume
	Settings.volume = 0.25
	var music: float = Settings.music
	Settings.music = 0.35
	Settings.save_file(TEMP)
	Settings.volume = 1.0
	Settings.music = 1.0
	Settings.load_file(TEMP)
	near(Settings.volume, 0.25, "ida y vuelta")
	near(Settings.music, 0.35, "música: ida y vuelta")
	var file := ConfigFile.new()
	file.set_value("game", "volume", "mucho")
	file.set_value("game", "shake", 99.0)
	file.save(TEMP)
	Settings.load_file(TEMP)
	near(Settings.volume, 0.25, "tipo incorrecto: se ignora")
	near(Settings.shake, 1.0, "fuera de rango: se recorta")
	DirAccess.remove_absolute(TEMP)
	Settings.volume = before
	Settings.music = music
	Settings.shake = 0.6


func test_lost_match_is_offered_for_a_while() -> void:
	Settings.remember_match("PLANETBREAKERS:algo")
	ok(Settings.can_rejoin(), "recién cortada")
	Settings.rejoin_at -= Settings.REJOIN_TIME + 1.0
	ok(not Settings.can_rejoin(), "vieja: ya no")
	Settings.remember_match("")
	ok(not Settings.can_rejoin(), "terminada: tampoco")


func test_sounds_are_audible_and_not_clipped() -> void:
	# En GitHub no están: ver docs/MUSICA.md.
	if not DirAccess.dir_exists_absolute("res://resources/sfx"):
		ok(Sfx.stream(&"click") == null, "sin los archivos sigue en silencio")
		return
	var rate: float = AudioServer.get_mix_rate()
	var gains: Dictionary = Sfx.GAIN.duplicate()
	for cue: Array in MenuIntro.CUES:
		gains[cue[0]] = cue[2]
	for name_: StringName in gains:
		var stream: AudioStreamMP3 = Sfx.stream(name_)
		ok(stream != null and stream.get_length() > 0.3, "%s existe" % name_)
		var playback: AudioStreamPlayback = stream.instantiate_playback()
		playback.start(0.0)
		var peak: float = 0.0
		for frame: Vector2 in playback.mix_audio(1.0, int(minf(stream.get_length(), 5.0) * rate)):
			peak = maxf(peak, absf(frame.x))
		ok(peak * gains[name_] > 0.05 and peak * gains[name_] <= 1.0, "%s con pico %.2f" % [name_, peak * gains[name_]])


func test_every_sound_used_exists() -> void:
	var used: RegEx = RegEx.create_from_string("(?:sfx\\.play\\(|_act\\(.*, |command\\(.*, )&\"(\\w+)\"")
	var found: int = 0
	for path: String in ["res://scripts/view/game.gd", "res://scripts/view/orbit_panel.gd"]:
		for hit: RegExMatch in used.search_all(FileAccess.get_file_as_string(path)):
			found += 1
			ok(Sfx.GAIN.has(StringName(hit.get_string(1))), "sonido %s" % hit.get_string(1))
	ok(found > 20, "encontró %d usos" % found)


func test_cloak_view_follows_the_rules() -> void:
	var ship: ShipState = load("res://tests/test_galaxy.gd").game(1).ships[0]
	ship.set_stealth(true)
	near(FleetView.next_veil(0.0, ship, Rules.STEALTH_SHIFT / 2.0), 0.5, "a mitad de camino")
	ship.stealth_t = 0.0
	eq(FleetView.next_veil(0.5, ship, 0.0), 1.0, "oculta para las reglas, oculta en pantalla")
	ship.set_stealth(false)
	eq(FleetView.next_veil(1.0, ship, 0.0), 1.0, "reaparece desde oculta")
	eq(FleetView.next_veil(1.0, ship, Rules.STEALTH_SHIFT), 0.0, "y queda a la vista")


func test_number_format() -> void:
	eq(Ui.number(1234567.0), "1.234.567", "miles")
	eq(Ui.number(-1500.0), "-1.500", "negativo")
	eq(Ui.number(0.0), "0", "cero")


func test_everything_for_sale_is_explained() -> void:
	for def: ItemDef in Catalog.ITEMS:
		ok(def.help.length() > 30, "%s explica para qué sirve" % def.title)
	for race: RaceDef in Catalog.RACES:
		ok(race.portrait != null, "%s tiene retrato" % race.title)
	eq(Catalog.CATEGORY_HELP.size(), Catalog.CATEGORIES.size(), "una ayuda por mejora")


func test_music_follows_the_fight() -> void:
	var music := Music.new()
	music.play(&"explore")
	music.fight()
	music._process(Music.CALM_AFTER - 1.0)
	eq(music._track, &"combat", "sigue en combate")
	music.fight()
	music._process(2.0)
	eq(music._track, &"combat", "otro golpe lo prolonga")
	music._process(Music.CALM_AFTER)
	eq(music._track, &"explore_2", "vuelve con el tema siguiente")
	music.fight()
	music.stop()
	music.fight()
	music._process(Music.CALM_AFTER + 1.0)
	eq(music._track, &"", "terminada la partida no vuelve a sonar")
	music.free()
