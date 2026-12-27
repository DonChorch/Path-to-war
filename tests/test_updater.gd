extends TestCase
## Actualización: versiones, firma e instalación.

const DIR: String = "user://prueba_actualizar"


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _pack(names: PackedStringArray) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var zip := ZIPPacker.new()
	zip.open(DIR + "/pack.zip")
	for title: String in names:
		zip.start_file(Updater.FOLDER + title)
		zip.write_file("nuevo".to_utf8_buffer())
		zip.close_file()
	zip.close()
	return DIR + "/pack.zip"


func _clean() -> void:
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + file)
	DirAccess.remove_absolute(DIR)


func test_versions_compare_as_numbers() -> void:
	ok(Updater.number("1.10.0") > Updater.number("1.9.9"), "1.10 es mayor que 1.9")
	ok(Updater.number(Updater.current()) > 0, "la versión del juego es válida")
	for bad: String in ["", "1.2", "1.2.x", "../1.2.3", "1.2.3-beta", "99999.0.0"]:
		eq(Updater.number(bad), -1, "rechaza «%s»" % bad)


func test_only_newer_releases_are_offered() -> void:
	eq(Updater.newer('{"tag_name": "v999.0.0"}'), "999.0.0", "avisa de una más nueva")
	eq(Updater.newer('{"tag_name": "v%s"}' % Updater.current()), "", "la misma no")
	eq(Updater.newer('{"tag_name": "v0.0.1"}'), "", "una vieja no")
	for bad: String in ["", "[]", "{}", '{"tag_name": 5}', '{"tag_name": "v9.9.9/../x"}']:
		eq(Updater.newer(bad), "", "ignora «%s»" % bad)


func test_only_the_right_signature_passes() -> void:
	var path: String = _pack(Updater.FILES)
	var crypto := Crypto.new()
	var key: CryptoKey = crypto.generate_rsa(2048)
	var signature: PackedByteArray = crypto.sign(HashingContext.HASH_SHA256, Updater.digest(path, "2.0.0"), key)
	ok(Updater.verify(path, "2.0.0", signature, key), "firma buena")
	ok(not Updater.verify(path, "3.0.0", signature, key), "un paquete viejo no pasa por nuevo")
	ok(not Updater.verify(path, "2.0.0", PackedByteArray(), key), "sin firma")
	ok(not Updater.verify(path, "2.0.0", signature, crypto.generate_rsa(2048)), "otra clave")
	_write(path, "cambiado")
	ok(not Updater.verify(path, "2.0.0", signature, key), "archivo cambiado")
	_clean()


func test_install_replaces_or_leaves_everything() -> void:
	var pack: String = _pack(Updater.FILES.slice(0, 3))
	for file: String in Updater.FILES:
		_write(DIR + "/" + file, "viejo")
	ok(not Updater.install(pack, DIR), "paquete incompleto")
	for file: String in Updater.FILES:
		eq(FileAccess.get_file_as_string(DIR + "/" + file), "viejo", "no toca " + file)
	eq(DirAccess.get_files_at(DIR).size(), 5, "sin restos")
	ok(Updater.install(_pack(Updater.FILES), DIR), "paquete completo")
	for file: String in Updater.FILES:
		eq(FileAccess.get_file_as_string(DIR + "/" + file), "nuevo", "cambia " + file)
	_clean()


func test_news_match_version() -> void:
	ok(Updater.number(Updater.current()) > 0, "la versión tiene la forma 1.2.3")
	var news: String = FileAccess.get_file_as_string("res://docs/NOVEDADES.md")
	eq(news.get_slice("\n## ", 1).get_slice("\n", 0).strip_edges(), Updater.current(), "la primera novedad es la de esta versión")
