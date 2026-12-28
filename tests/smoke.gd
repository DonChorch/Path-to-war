extends SceneTree
## Humo determinista: recorre la aplicación real, del menú al final, con entrada simulada.
## Con `-- en` la recorre en inglés y busca restos de español en cada control visible.

var _frame: int = 0
var _start: Vector2
var _paused_at: float = 0.0
var _nodes: int = 0
var _errors: PackedStringArray = []


func _initialize() -> void:
	seed(1)
	Settings.place = "user://settings_humo.cfg"
	DirAccess.remove_absolute(Settings.place)
	change_scene_to_file("res://scenes/main_menu.tscn")


func _process(_dt: float) -> bool:
	_frame += 1
	# El humo va más rápido que el reloj: el hilo de audio necesita tiempo real para soltar las voces.
	if _frame > 580:
		OS.delay_msec(20)
	var game := current_scene as GameScreen
	if _frame > 2 and _frame % 5 == 0 and not Ui.spanish():
		_check_english()
	match _frame:
		1:
			_switch("en" if "en" in OS.get_cmdline_user_args() else "es")
		3:
			var menu := current_scene as MainMenu
			_check(menu._intro != null and not menu._main.visible, "la introducción sale antes que la portada")
			_check(menu._intro._film.stream == null, "sin empezar, el video no bloquea la actualización")
			_tap(&"ui_accept")
		4:
			_check((current_scene as MainMenu)._intro._started and MenuIntro.rolling, "la barra espaciadora arranca la introducción")
			_tap(&"ui_accept")
		5:
			_check((current_scene as MainMenu)._intro == null, "otra pulsación salta la introducción")
			_check((current_scene as MainMenu)._update.is_visible_in_tree() and (current_scene as MainMenu)._update.text == "Buscar actualizaciones", "el menú deja buscar actualizaciones")
			_press("Buscar actualizaciones")
			_check((current_scene as MainMenu)._news.text.begins_with("Solo se actualiza"), "sin juego instalado, lo explica")
			Updater.link = Updater.new()
			Updater.link.available = "9.9.9"
			(current_scene as MainMenu)._show_news()
			_check((current_scene as MainMenu)._update.is_visible_in_tree() and (current_scene as MainMenu)._update.text.contains("9.9.9"), "el menú avisa de la versión nueva")
			Updater.link.free()
			Updater.link = null
			(current_scene as MainMenu)._show_news()
			_press("¿Cómo jugar?")
		10:
			for title: String in Missions.NAMES:
				_check((current_scene as MainMenu)._help.find_children("*", "Button", true, false).any(func(node: Button) -> bool: return node.text == title and node.is_visible_in_tree()), "«¿Cómo jugar?» ofrece " + title)
			_press("Volver")
			_press("Ajustes")
		15:
			var escape := InputEventAction.new()
			escape.action = &"ui_cancel"
			escape.pressed = true
			Input.parse_input_event(escape)
		18:
			_check(not (current_scene as MainMenu)._options.visible, "Esc cierra los ajustes")
			_press("Nueva partida")
		20:
			_check(root.gui_get_focus_owner() != null, "el menú se puede manejar con teclado")
			(current_scene as MainMenu)._seed.text = "7"
			_press("Despegar")
			# La partida se arma en español y cambia sobre la marcha: lo escrito una sola vez también tiene que cambiar.
			if not Ui.spanish():
				_switch("es")
		30:
			if "en" in OS.get_cmdline_user_args():
				_switch("en")
				# Lo ya dicho queda como se dijo: se apaga solo en unos segundos.
				game.hud._feed.get_child(0).free()
			_check(game != null, "se abre la partida")
			_check(not MenuIntro.rolling, "terminada, deja actualizar")
			if game == null:
				return _finish()
			_check(game.sim.config.seed_value == 7, "respeta la semilla")
			_nodes = root.get_child_count() + game.get_child_count()
			_check(game.hud.comms.visible, "el pad se abre para elegir la misión")
			game.hud.comms._options[1].pressed.emit()
			_check(game.sim.quests[0] == game.sim.deals[1], "elige la misión desde el pad")
			game.hud.diplomacy.toggle()
			_check(not game.hud.comms.visible, "Diplomacia y el pad no se pisan")
			game.hud.diplomacy.toggle()
			root.gui_release_focus()
			_start = game.player.pos
			Input.action_press(&"right")
		90:
			_check(Rules.delta(_start, game.player.pos).length() > 400.0, "la nave se mueve")
			_check(game.player.orbit == Rules.NONE, "sale de órbita al empujar")
			Input.action_release(&"right")
			Input.action_press(&"fire")
			_check(not GameScreen.far, "la vista empieza normal")
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = true
			game._unhandled_input(wheel)
		120:
			_check(GameScreen.far and game.camera.zoom.x < 0.9, "la rueda aleja la vista")
			GameScreen.far = false
			_check(game.player.charge < 999.0, "dispara y gasta carga")
			_check(Reticle._shown.x == game.weapon and Reticle._shown.y == 1, "la mira es la del arma elegida")
			Input.action_release(&"fire")
			game.sim.config.difficulty = Rules.Difficulty.HARD
			game._on_map_picked(Rules.wrap_pos(game.player.pos + Vector2.ONE * Rules.world / 2.0), Rules.NONE)
			_check(not game.waypoint.is_finite(), "el piloto no cruza una barrera mortal")
			game.sim.config.difficulty = Rules.Difficulty.NORMAL
			game._on_map_picked(game.sim.planets[40].pos, 40)
			game.player.pos = Rules.wrap_pos(game.sim.planets[40].pos + Vector2(1500.0, 0.0))
		260:
			_check(game.player.orbit == 40, "el piloto automático llega y orbita")
			game.sim.planets[40].resources = 20000.0
			_press("Minar")
			root.size = Vector2i(2560, 1440)
		330:
			_check(game.player.cargo > 900.0, "mina")
			_check(game.world.get_viewport_transform().get_scale().x > game.camera.zoom.x * 1.9, "la ventana grande escala")
			_check(game.world.view_reach() * game.camera.zoom.x > root.get_visible_rect().size.length() / 2.0, "en una ventana grande se dibuja hasta el borde")
			root.size = Vector2i(1280, 720)
			game.player.colonists = 400
			game.hud.orbit._due = 0.0
		335:
			_press(tr("Dejar %s colonos") % "400")
			_check(game.sim.owner_of(game.sim.planets[40]) == 0, "coloniza desde la interfaz")
			game.player.credits = 500000
			game.hud.orbit._due = 0.0
			game.hud.orbit._tabs.current_tab = 1
		340:
			_press(tr("Subir %s") % Ui.number(2000.0))
			_check(game.sim.planets[40].level(0) == 1, "mejora desde la interfaz")
			var foe: PlanetState = game.sim.planets[1]
			game.player.plague = Rules.SCALE * 0.5
			game.sim._launch(0, 0, Rules.Weapon.NEUTRON, 32000, foe.pos, foe.pos)
		345:
			_check(game.sim.planets[1].empire == 0, "el bombardeo despuebla")
			var home: PlanetState = game.sim.planets[40]
			var prey: ShipState = game.sim.ships[1]
			prey.pos = Rules.wrap_pos(game.player.pos + Vector2(900.0, 0.0))
			prey.inv[Rules.Item.SHIELD] = 0
			game.sim.damage_ship(prey, 999999, 0)
			_check(game.world.fleet._wrecks.size() == FleetView.SHARDS, "la nave destruida deja escombros")
			game.sim._launch(1, 1, Rules.Weapon.NEUTRON, 32000, home.pos, home.pos)
		348:
			_check(game.fx._nukes.size() == 1 and game.world._burns.has(40), "la bomba quema el planeta a la vista")
			game.fx._raze(game.sim.planets[40])
			_check(game.fx._pops.back()["text"] == ("ARRASADO" if Ui.spanish() else "OBLITERATED"), "el cartel de planeta arrasado sale en su idioma")
			game.set_paused(true)
			_paused_at = game.sim.time
		360:
			_check(game.sim.time == _paused_at, "la pausa detiene la simulación")
			_press("Reiniciar mapa")
		370:
			_check(game != null and game.sim.time < 1.0, "reinicia limpio")
			_check(root.get_child_count() + game.get_child_count() == _nodes, "sin nodos sobrantes")
			game.sim._finish(Rules.Side.GREEN, &"time")
		380:
			_press("Menú principal")
		390:
			_check(current_scene is MainMenu, "vuelve al menú")
			_check(Reticle._shown == Vector3i.ZERO, "en el menú vuelve la flecha")
			_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0.0, "sin nodos huérfanos")
			current_scene.queue_free()
		600:
			return _finish()
	return false


func _finish() -> bool:
	for text: String in _errors:
		print("FALLO humo: ", text)
	print("HUMO %s: %d fotogramas" % ["bien" if _errors.is_empty() else "mal", _frame])
	quit(0 if _errors.is_empty() else 1)
	return true


func _switch(language: String) -> void:
	Settings.language = language
	Settings.apply()


## Nada de lo que se ve, ni su ayuda, queda en español.
func _check_english() -> void:
	var spanish := RegEx.create_from_string("(?i)[áéíóúñ¿¡]|\\b(el|los|las|una|con|para|que|tus?|sin|por|del|en|y|de|planetas?|mundo)\\b")
	for node: Node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var text: String = str(control.get("text")) if "text" in control and control.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else ""
		for shown: String in [control.atr(text), control.atr(control.tooltip_text)]:
			if spanish.search(shown) != null and not shown in ["Español", "Idioma / Language"] and not shown.contains("©"):
				_errors.append("en español: «%s»" % shown)


## Pulsa el botón visible y activo con ese texto exacto.
func _press(text: String) -> void:
	for node: Node in root.find_children("*", "Button", true, false):
		var button := node as Button
		# Las opciones de la portada dibujan su letra: se llaman por su nombre accesible.
		if (button.text == text or button.accessibility_name == tr(text)) and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			return
	_errors.append("no hay botón activo «%s»" % text)


func _tap(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)


func _check(condition: bool, text: String) -> void:
	if not condition:
		_errors.append(text)
