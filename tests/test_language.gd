extends TestCase
## El inglés está completo y dice lo mismo: cada texto del código y de los recursos tiene el suyo, con los mismos datos.

const PO: String = "res://resources/i18n/en.po"
## Herramienta del editor: no llega al jugador.
const SKIP: PackedStringArray = ["balance_panel.gd"]
## Se ven igual en los dos idiomas, o no llegan al jugador.
const SAME: PackedStringArray = ["Español", "English", "Idioma / Language", "© 2026 Jorge Gustavo Bozzarello", "K7QM-4XWP", "ABCDE", "Accept: */*", "Planetbreakers.zip", "User-Agent: PathToWar", "PathToWar %s %s", "Planetbreakers", "Hud", "Button", "Music", "Net", "NetClosed", "áéíóú", "Balance del combate"]
## Archivos con sílabas y soles inventados, y nombres de nodos de Epic.
const NAMES_IN: PackedStringArray = ["galaxy.gd", "dyson.gd"]

var _english: Dictionary[String, String] = _pairs()


func _files(folder: String, ending: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(ending) and not file in SKIP:
			out.append(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		out.append_array(_files(folder.path_join(inner), ending))
	return out


## Cada texto entre comillas: [archivo, texto, lo que hay antes, lo que hay después].
func _literals() -> Array[Array]:
	var out: Array[Array] = []
	var finder := RegEx.create_from_string("#.*$|([&^$]?)\"((?:[^\"\\\\]|\\\\.)*)\"")
	for folder: String in ["core", "net", "sim", "view"]:
		for path: String in _files("res://scripts/" + folder, ".gd"):
			for line: String in FileAccess.get_file_as_string(path).split("\n"):
				for found: RegExMatch in finder.search_all(line):
					if found.get_string(2) != "" and found.get_string(1) == "" and not line.contains("push_"):
						out.append([path.get_file(), found.get_string(2).c_unescape(), line.left(found.get_start()), line.substr(found.get_end())])
	return out


## Texto para personas: con tildes, varias palabras o mayúscula inicial.
func _human(file: String, text: String) -> bool:
	if text in SAME or file in NAMES_IN or text.contains("://") or text.begins_with("--") or text.begins_with("^"):
		return false
	return RegEx.create_from_string("[áéíóúñ¿¡…]|[a-z]{2,} [a-zA-Z(%{]|^ *[A-Z][a-z]+( |$|[:.,])").search(text) != null


func _has(text: String) -> bool:
	return _english.has(text)


func test_every_text_has_english() -> void:
	var used: Dictionary[String, bool] = {}
	var wrapped := RegEx.create_from_string("(\\btr|\\btr_n|translate|translate_plural)\\($")
	for entry: Array in _literals():
		var text: String = entry[1]
		used[text] = true
		if wrapped.search(entry[2]) != null:
			ok(_has(text), "%s: sin inglés «%s»" % [entry[0], text])
		elif _human(entry[0], text):
			ok(_has(text), "%s: sin inglés «%s»" % [entry[0], text])
			var after: String = (entry[3] as String).strip_edges()
			ok(not after.begins_with("%") and not after.begins_with(".format(") and not after.begins_with("+"), "%s: se arma sin traducir «%s»" % [entry[0], text])
	for path: String in _files("res://resources", ".tres"):
		var thing: Resource = load(path)
		for field: String in ["title", "summary", "help"]:
			if thing.get(field) is String and thing.get(field) != "":
				used[thing.get(field)] = true
				ok(_has(thing.get(field)), "%s: sin inglés «%s»" % [path.get_file(), thing.get(field)])
	for text: String in _english:
		ok(used.has(text), "sobra en en.po: «%s»" % text)


## Texto español → inglés, plurales incluidos, leído del archivo.
func _pairs() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	var many: String = ""
	var source: String = ""
	for line: String in FileAccess.get_file_as_string(PO).split("\n"):
		var body: String = line.substr(line.find("\"") + 1).trim_suffix("\"").c_unescape()
		if line.begins_with("msgid_plural"):
			many = body
		elif line.begins_with("msgid "):
			source = body
		elif line.begins_with("msgstr[1]"):
			out[many] = body
		elif line.begins_with("msgstr") and source != "":
			out[source] = body
	return out


func _marks(text: String, pattern: String) -> Array:
	return RegEx.create_from_string(pattern).search_all(text).map(func(found: RegExMatch) -> String: return found.get_string().replace(".", "").replace(",", ""))


func test_english_keeps_the_data() -> void:
	ok(_english.size() > 700, "se lee el archivo")
	for source: String in _english:
		var english: String = _english[source]
		ok(english != "", "vacío: «%s»" % source)
		# Los de «%» se llenan en orden; los de llaves, por nombre. En un texto con llaves, «%» es un signo.
		var by_name: bool = source.contains("{")
		if not by_name:
			eq(_marks(english, "%[+\\d.]*[sdf%]"), _marks(source, "%[+\\d.]*[sdf%]") if source != " %" else [], "marcadores de «%s»" % source)
		var names: Array = [_marks(source, "\\{\\w+\\}"), _marks(english, "\\{\\w+\\}")]
		names[0].sort()
		names[1].sort()
		eq(names[1], names[0], "llaves de «%s»" % source)
		var numbers: Array = [_marks(source, "\\d[\\d.,]*"), _marks(english, "\\d[\\d.,]*")]
		numbers[0].sort()
		numbers[1].sort()
		eq(numbers[1], numbers[0], "números de «%s»" % source)
		ok(RegEx.create_from_string("[áéíóúñ¿¡]").search(english) == null, "resto de español: «%s»" % english)


func test_planet_names_are_never_translated() -> void:
	var sim := GameSim.new(MatchConfig.new())
	for p: PlanetState in sim.planets:
		ok(not _has(p.title), "un planeta se llama como un texto: " + p.title)


func test_notices_are_keys_and_checked() -> void:
	var sim := GameSim.new(MatchConfig.new())
	ok(Notices.valid(sim, Notices.TEXT, &"war", {"who": 0, "foe": 1}), "aviso bueno")
	ok(Notices.valid(sim, Notices.TEXT, &"barrier", {}), "aviso sin datos")
	for bad: Array in [[&"nada", {}], [&"war", {"who": 0}], [&"war", {"who": 0, "foe": 99}], [&"war", {"who": 0, "foe": -1}], [&"war", {"who": 0, "foe": "Ana"}], [&"war", {"who": 0, "n": 1}], [&"barrier", {"n": 1}], [&"distress", {"planet": sim.planets.size()}]]:
		ok(not Notices.valid(sim, Notices.TEXT, bad[0], bad[1]), "rechaza %s %s" % bad)
	for table: Dictionary in [Notices.TEXT, Notices.ENDINGS]:
		for key: StringName in table:
			var args: Dictionary = {}
			for mark: String in _marks(table[key], "\\{\\w+\\}"):
				args[mark.trim_prefix("{").trim_suffix("}")] = 1
			ok(Notices.valid(sim, table, key, args) and not Hud.say(sim, table[key], args).contains("{"), "se dice entero: %s" % key)


func _play(locale: String) -> Array:
	TranslationServer.set_locale(locale)
	var config := MatchConfig.new()
	config.seed_value = 7
	config.rivals = 3
	var sim := GameSim.new(config)
	var heard: Array = []
	sim.notice.connect(func(captain: int, key: StringName, args: Dictionary, _kind: StringName) -> void: heard.append([captain, key, args]))
	for _i: int in 1200:
		sim.tick(0.25)
	return [heard, sim.ships.map(func(s: ShipState) -> Array: return [s.pos, s.credits]), sim.planets.map(func(p: PlanetState) -> Array: return [p.title, p.population])]


func test_the_match_does_not_depend_on_the_language() -> void:
	var spanish: Array = _play("es")
	var english: Array = _play("en")
	TranslationServer.set_locale("es")
	ok(not spanish[0].is_empty(), "hubo avisos")
	ok(spanish == english, "misma partida en los dos idiomas")


func test_changes_with_the_locale() -> void:
	var sim := GameSim.new(MatchConfig.new())
	var spanish: Array = [Hud.say(sim, Notices.TEXT[&"gift"], {"who": 0, "n": 5}), Hud.planets_text(1), Hud.planets_text(2), Ui.number(25000.0)]
	eq(spanish.slice(1), ["1 planeta", "2 planetas", "25.000"], "español")
	TranslationServer.set_locale("en")
	eq([Hud.say(sim, Notices.TEXT[&"gift"], {"who": 0, "n": 5}), Hud.planets_text(1), Hud.planets_text(2), Ui.number(25000.0)], ["Terran sends you 5 credits", "1 planet", "2 planets", "25,000"], "inglés")
	eq(Net.room_name(74), "Distant Pulsar", "en inglés el rasgo va delante")
	TranslationServer.set_locale("es")
	var before: String = Settings.language
	Settings.language = "en"
	eq(Settings.tongue(), "en", "manda el elegido")
	Settings.language = ""
	eq(Settings.tongue(), "es" if OS.get_locale_language() == "es" else "en", "sin elegir, el del sistema")
	Settings.language = before
