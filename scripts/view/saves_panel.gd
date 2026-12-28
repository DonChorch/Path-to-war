class_name SavesPanel
extends Control
## Lista de partidas guardadas, para guardar (desde la pausa) o cargar (desde la portada).

signal closed
signal loaded(sim: GameSim)

## Partida que se guarda; `null` si el panel es para cargar.
var sim: GameSim
var _slots: Array[Button] = []
var _back: Button
var _note: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var column: VBoxContainer = Ui.dialog(self, "Guardar partida" if sim != null else "Cargar partida", 560.0)
	for i: int in SaveGame.SLOTS:
		var node: Button = Ui.button("", _on_pressed.bind(i))
		node.alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(node)
		_slots.append(node)
	_note = Ui.label("", &"LabelDim")
	column.add_child(_note)
	_back = Ui.button("Volver", close)
	column.add_child(_back)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	_note.text = "Elegir un lugar ocupado reemplaza esa partida." if sim != null else ""
	_refresh()
	show()
	for node: Button in _slots + [_back]:
		if not node.disabled:
			node.grab_focus()
			break


func close() -> void:
	hide()
	closed.emit()


## ¿Hay algún archivo que cargar?
static func any() -> bool:
	return range(SaveGame.SLOTS).any(func(i: int) -> bool: return FileAccess.file_exists(SaveGame.path_of(i)))


func _refresh() -> void:
	for i: int in SaveGame.SLOTS:
		var path: String = SaveGame.path_of(i)
		var text: String = tr("vacío")
		var saved: GameSim = SaveGame.read(path)
		if saved != null:
			var ship: ShipState = saved.ships[saved.me]
			text = tr("{0}, {1}, minuto {2}  ·  {3}").format([tr(ship.race.title), Hud.planets_text(saved.count_planets(ship.side)), Ui.clock(saved.time), _date(path)])
		elif FileAccess.file_exists(path):
			text = tr("dañada o de otra versión del juego")
		_slots[i].text = "%d.  %s" % [i + 1, text]
		_slots[i].disabled = sim == null and saved == null


static func _date(path: String) -> String:
	var zone: int = Time.get_time_zone_from_system()["bias"] * 60
	var at: Dictionary = Time.get_datetime_dict_from_unix_time(FileAccess.get_modified_time(path) + zone)
	return TranslationServer.translate("{day}/{month} {hour}:{minute}").format({"day": "%02d" % at["day"], "month": "%02d" % at["month"], "hour": "%02d" % at["hour"], "minute": "%02d" % at["minute"]})


func _on_pressed(slot: int) -> void:
	if sim == null:
		var saved: GameSim = SaveGame.read(SaveGame.path_of(slot))
		if saved != null:
			loaded.emit(saved)
		return
	var error: Error = SaveGame.save(sim, SaveGame.path_of(slot))
	_refresh()
	_note.text = tr("Partida guardada en el lugar %d.") % (slot + 1) if error == OK else tr("No se pudo guardar: %s") % error_string(error)
