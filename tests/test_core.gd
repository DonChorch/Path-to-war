extends TestCase
## Ajustes, audio y textos de interfaz.

const TEMP: String = "user://test_settings.cfg"


func test_settings_survive_and_reject_garbage() -> void:
	var before: float = Settings.volume
	Settings.volume = 0.25
	Settings.save_file(TEMP)
	Settings.volume = 1.0
	Settings.load_file(TEMP)
	near(Settings.volume, 0.25, "ida y vuelta")
	var file := ConfigFile.new()
	file.set_value("game", "volume", "mucho")
	file.set_value("game", "shake", 99.0)
	file.save(TEMP)
	Settings.load_file(TEMP)
	near(Settings.volume, 0.25, "tipo incorrecto: se ignora")
	near(Settings.shake, 1.0, "fuera de rango: se recorta")
	DirAccess.remove_absolute(TEMP)
	Settings.volume = before
	Settings.shake = 0.6


func test_sounds_are_audible_and_not_clipped() -> void:
	for name_: StringName in Synth.RECIPES:
		var data: PackedByteArray = Synth.make(name_).data
		var peak: int = 0
		for i: int in range(0, data.size(), 2):
			peak = maxi(peak, absi(data.decode_s16(i)))
		ok(peak > 1500 and peak < 32000, "%s con pico %d" % [name_, peak])


func test_ambience_loops_without_jump() -> void:
	var data: PackedByteArray = Synth.make_ambience().data
	ok(absi(data.decode_s16(0) - data.decode_s16(data.size() - 2)) < 600, "bucle continuo")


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
