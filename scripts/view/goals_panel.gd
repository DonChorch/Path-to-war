class_name GoalsPanel
extends Control
## Metas de las misiones secretas: el anfitrión las ajusta dentro de sus márgenes; los demás solo las ven.

var _config: MatchConfig
## Recibe los ajustes nuevos; vacía si quien mira no puede cambiarlos.
var _change: Callable
var _from: Control
var _rows: Array[Dictionary] = []
var _note: Label
var _reset: Button
var _close: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var column: VBoxContainer = Ui.dialog(self, "Metas de las misiones", 640.0)
	_note = Ui.label("", &"LabelDim")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_note)
	for quest: int in Secrets.LIST.size():
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(Ui.picture(Secrets.LIST[quest]["icon"], 22.0, &"player"))
		var name_: Label = Ui.label(Secrets.LIST[quest]["title"])
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_)
		var less: Button = Ui.button("-", _move.bind(quest, -1))
		var value: Label = Ui.label("")
		value.custom_minimum_size.x = 110.0
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var more: Button = Ui.button("+", _move.bind(quest, 1))
		for button: Button in [less, more]:
			button.custom_minimum_size.x = 40.0
			button.tooltip_text = (tr("%s: pedir menos") if button == less else tr("%s: pedir más")) % tr(Secrets.LIST[quest]["title"])
		row.add_child(less)
		row.add_child(value)
		row.add_child(more)
		var limits: Label = Ui.label("", &"LabelDim")
		limits.custom_minimum_size.x = 190.0
		limits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(limits)
		column.add_child(row)
		_rows.append({"row": row, "less": less, "value": value, "more": more, "limits": limits})
	_reset = Ui.button("Usar las recomendadas", func() -> void: _apply(MatchConfig.clean_goals(null)))
	column.add_child(_reset)
	_close = Ui.button("Volver", close)
	column.add_child(_close)


## Texto del botón que abre el panel.
static func title(goals: PackedInt32Array) -> String:
	return TranslationServer.translate("Metas de las misiones: recomendadas" if goals.count(0) == goals.size() else "Metas de las misiones: ajustadas")


## `from`: quien recupera el foco al cerrar.
func open(config: MatchConfig, change: Callable, from: Control) -> void:
	_change = change
	_from = from
	show()
	show_config(config)
	_close.grab_focus()


func close() -> void:
	hide()
	_from.grab_focus()


func show_config(config: MatchConfig) -> void:
	_config = config
	if not visible:
		return
	_note.text = tr("Dependen de los jugadores, el mapa y la duración. Cada bando recibe dos misiones y elige una.")
	if config.alliance:
		_note.text += " " + tr("En equipo se multiplican por sus capitanes, salvo Dominio y Magnate.")
	for quest: int in _rows.size():
		var row: Dictionary = _rows[quest]
		var limit: Vector3i = Secrets.bounds(config, quest)
		var unit: String = tr(" %") if quest == Rules.Quest.DOMINION else ""
		(row["row"] as Control).tooltip_text = (tr("Ten el %s %% de los planetas habitados durante 3 minutos seguidos.") if unit != "" else tr(Secrets.LIST[quest]["text"])) % Ui.number(Secrets.amount(config, quest))
		(row["value"] as Label).text = Ui.number(Secrets.amount(config, quest)) + unit
		(row["value"] as Label).modulate = Palette.color(&"mineral" if config.goals[quest] != 0 else &"text")
		(row["limits"] as Label).text = tr("de {0} a {1}").format([Ui.number(limit.x), Ui.number(limit.z)]) + unit
		if quest == Rules.Quest.NEMESIS and config.rivals < 2:
			(row["limits"] as Label).text = "con 2 rivales o más"
		(row["less"] as Button).disabled = not _change.is_valid() or _next(quest, -1) == config.goals[quest]
		(row["more"] as Button).disabled = not _change.is_valid() or _next(quest, 1) == config.goals[quest]
	_reset.visible = _change.is_valid()
	_reset.disabled = config.goals.count(0) == config.goals.size()


## El siguiente ajuste que cambia la cantidad, o el mismo si ya está en el margen.
func _next(quest: int, way: int) -> int:
	var tried := MatchConfig.unpack(_config.pack())
	tried.goals = _config.goals.duplicate()
	for step: int in range(_config.goals[quest] + way, (Rules.QUEST_STEPS + 1) * way, way):
		tried.goals[quest] = step
		if Secrets.amount(tried, quest) != Secrets.amount(_config, quest):
			return step
	return _config.goals[quest]


func _move(quest: int, way: int) -> void:
	var goals: PackedInt32Array = _config.goals.duplicate()
	goals[quest] = _next(quest, way)
	_apply(goals)


func _apply(goals: PackedInt32Array) -> void:
	_config.goals = goals
	_change.call(goals)
	show_config(_config)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
