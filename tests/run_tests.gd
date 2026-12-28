extends SceneTree
## Corredor mínimo: ejecuta cada método `test_*` de los scripts `tests/test_*.gd`.

func _initialize() -> void:
	TranslationServer.set_locale("es")
	var total: int = 0
	var failures: PackedStringArray = []
	for file: String in DirAccess.get_files_at("res://tests"):
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			failures.append("%s: no carga" % file)
			continue
		for method: Dictionary in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			var case: TestCase = script.new()
			total += 1
			case.call(name)
			if case.checks == 0:
				failures.append("%s.%s: sin comprobaciones" % [file, name])
			for text: String in case.failures:
				failures.append("%s.%s: %s" % [file, name, text])
	for text: String in failures:
		print("FALLO ", text)
	print("OK %d pruebas" % total if failures.is_empty() else "%d fallos en %d pruebas" % [failures.size(), total])
	quit(0 if failures.is_empty() and total > 0 else 1)
