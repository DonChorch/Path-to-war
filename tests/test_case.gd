class_name TestCase
extends RefCounted
## Base de las pruebas: acumula fallos en lugar de abortar.

var failures: PackedStringArray = []
var checks: int = 0


func ok(condition: bool, text: String) -> void:
	checks += 1
	if not condition:
		failures.append(text)


func eq(actual: Variant, expected: Variant, text: String) -> void:
	ok(actual == expected, "%s: esperado %s, obtenido %s" % [text, expected, actual])


func near(actual: float, expected: float, text: String, tolerance: float = 0.01) -> void:
	ok(absf(actual - expected) <= tolerance, "%s: esperado %s, obtenido %s" % [text, expected, actual])
