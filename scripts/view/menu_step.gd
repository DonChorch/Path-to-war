class_name MenuStep
extends Button
## Elección en el lugar: ‹ valor ›. Izquierda y derecha con teclado; con el ratón, la mitad que se pulse.

signal picked(index: int)

var options: PackedStringArray = []
var index: int = 0


static func make(choices: PackedStringArray, selected: int, action: Callable, width: float = 196.0) -> MenuStep:
	var node := MenuStep.new()
	node.options = choices
	node.index = clampi(selected, 0, choices.size() - 1)
	node.text = choices[node.index]
	node.custom_minimum_size.x = width
	node.picked.connect(action)
	return node


func move(way: int) -> void:
	index = posmod(index + way, options.size())
	text = options[index]
	Sfx.tick()
	picked.emit(index)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left"):
		move(-1)
		accept_event()
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_accept"):
		move(1)
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		grab_focus()
		move(-1 if event.position.x < size.x / 2.0 else 1)
		accept_event()


func _draw() -> void:
	var live: bool = has_focus() or is_hovered()
	var ink: Color = Palette.color(&"text", 1.0 if live else 0.4)
	for way: float in [-1.0, 1.0]:
		var at := Vector2(13.0 if way < 0.0 else size.x - 13.0, size.y / 2.0)
		draw_polyline([at + Vector2(-3.0 * way, -5.0), at + Vector2(3.0 * way, 0.0), at + Vector2(-3.0 * way, 5.0)], ink, 2.0, true)
