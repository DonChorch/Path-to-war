extends SceneTree
## Humo determinista: maneja la escena real con entrada simulada.

var _frame: int = 0
var _game: GameScreen
var _start: Vector2
var _errors: PackedStringArray = []


func _initialize() -> void:
	seed(1)
	GameScreen.next_config = MatchConfig.new()
	GameScreen.next_config.seed_value = 7
	_game = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(_game)


func _process(_dt: float) -> bool:
	_frame += 1
	match _frame:
		2:
			_start = _game.player.pos
			Input.action_press(&"right")
		90:
			_check(Rules.delta(_start, _game.player.pos).length() > 500.0, "la nave se mueve")
			_check(_game.player.orbit == Rules.NONE, "sale de órbita al empujar")
			Input.action_release(&"right")
			Input.action_press(&"fire")
		120:
			_check(_game.player.charge < 999.0, "dispara y gasta carga")
			Input.action_release(&"fire")
		600:
			for text: String in _errors:
				print("FALLO humo: ", text)
			print("HUMO %s: 600 fotogramas" % ("bien" if _errors.is_empty() else "mal"))
			_game.queue_free()
			quit(0 if _errors.is_empty() else 1)
	return false


func _check(condition: bool, text: String) -> void:
	if not condition:
		_errors.append(text)
