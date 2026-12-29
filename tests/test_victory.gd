extends TestCase
## Misiones secretas y Esfera de Dyson: reparto, cuentas, victoria, red y guardado.


func _sim(minutes: int = 20, rivals: int = 2, humans: int = 1, map_size: int = 4) -> GameSim:
	var config := MatchConfig.new()
	config.seed_value = 7
	config.minutes = minutes
	config.rivals = rivals
	config.humans = humans
	config.map_size = map_size
	var sim := GameSim.new(config)
	# Sin IA: aquí solo pasa lo que hace la prueba.
	sim.brains.clear()
	return sim


func _give(sim: GameSim, side: int, quest: int) -> void:
	sim.deals[side * 2] = quest
	sim.quests[side] = quest


func _ends(sim: GameSim) -> Array:
	var seen: Array = []
	# Débil: la partida no puede guardarse a sí misma en su propia señal.
	var game: WeakRef = weakref(sim)
	sim.game_over.connect(func(winner: int, reason: StringName, args: Dictionary) -> void: seen.append_array([winner, Hud.say(game.get_ref(), Notices.ENDINGS[reason], args)]))
	return seen


func _seconds(sim: GameSim, count: int) -> void:
	for _i: int in count * 4:
		sim.tick(0.25)


func test_deals_are_two_different_and_feasible() -> void:
	for seed_value: int in 30:
		var config := MatchConfig.new()
		config.seed_value = seed_value
		config.rivals = 1 + seed_value % 5
		config.minutes = [10, 20, 40, 0][seed_value % 4]
		config.map_size = Rules.MAP_SIZES[seed_value % 3]
		config.alliance = seed_value % 2 == 0
		var sim := GameSim.new(config)
		for side: int in sim.sides:
			ok(sim.deals[side * 2] != sim.deals[side * 2 + 1] and sim.deals[side * 2] >= 0, "dos distintas")
			for i: int in 2:
				ok(Secrets.feasible(sim, side, sim.deals[side * 2 + i]), "se puede cumplir")
		if config.rivals == 1:
			ok(sim.deals.find(Rules.Quest.NEMESIS) == Rules.NONE, "Némesis pide dos rivales")
	eq(GameSim.new(_sim().config).deals, _sim().deals, "misma semilla, mismo reparto")


func test_deals_come_from_one_deck() -> void:
	for seed_value: int in 20:
		var config := MatchConfig.new()
		config.seed_value = seed_value
		config.rivals = 3
		var sim := GameSim.new(config)
		var dealt: Array = Array(sim.deals.slice(0, sim.sides * 2))
		for quest: int in dealt:
			eq(dealt.count(quest), 1, "con cuatro bandos ninguna se repite")


func test_dominion_goal_never_moves() -> void:
	var sim: GameSim = _sim(20, 2, 1, 8)
	eq(Secrets.goal(sim, 0, Rules.Quest.DOMINION), 20.0, "tres bandos en mapa grande")
	for p: PlanetState in sim.planets:
		p.empire = 1
	eq(Secrets.goal(sim, 0, Rules.Quest.DOMINION), 20.0, "colonizar no la sube")


func test_alliance_multiplies_what_a_team_adds_up() -> void:
	var config: MatchConfig = _sim(20, 5, 1, 6).config
	config.alliance = true
	var sim := GameSim.new(config)
	eq(Secrets.goal(sim, 0, Rules.Quest.SCOURGE), 3000.0, "un capitán solo, la tabla")
	eq(Secrets.goal(sim, 1, Rules.Quest.SCOURGE), 15000.0, "cinco, cinco veces")
	eq(Secrets.goal(sim, 1, Rules.Quest.MAGNATE), 1000000.0, "el más rico no suma con otros")
	eq(Secrets.goal(sim, 1, Rules.Quest.DOMINION), 16.0, "los planetas del mapa no crecen con el equipo")
	ok(not Secrets.feasible(sim, 1, Rules.Quest.HUNTER), "no hay tantas naves que destruir")


func test_goals_stay_inside_their_limits() -> void:
	var config := MatchConfig.new()
	for minutes: int in [10, 20, 40, 0]:
		for map_size: int in Rules.MAP_SIZES:
			for rivals: int in range(1, Rules.CAPTAINS):
				config.minutes = minutes
				config.map_size = map_size
				config.rivals = rivals
				for quest: int in Secrets.LIST.size():
					var limit: Vector3i = Secrets.bounds(config, quest)
					ok(limit.x > 0 and limit.x <= limit.y and limit.y <= limit.z, "%s: márgenes en orden" % Secrets.LIST[quest]["title"])
					var last: int = 0
					for step: int in range(-Rules.QUEST_STEPS, Rules.QUEST_STEPS + 1):
						config.goals[quest] = step
						ok(Secrets.amount(config, quest) >= last, "más pasos nunca piden menos")
						last = Secrets.amount(config, quest)
						if step == -Rules.QUEST_STEPS:
							eq(last, limit.x, "el primero es el mínimo")
					eq(last, limit.z, "el último es el máximo")
					config.goals[quest] = 0
					eq(Secrets.amount(config, quest), limit.y, "sin tocar, la recomendada")
	config.rivals = 1
	eq(Secrets.bounds(config, Rules.Quest.HUNTER).z, 3, "contra uno solo, la mitad de sus naves")


func test_host_goals_change_the_match() -> void:
	var config: MatchConfig = _sim(20, 2, 1, 6).config
	config.goals[Rules.Quest.ROUTES] = Rules.QUEST_STEPS
	config.goals[Rules.Quest.DOMINION] = Rules.QUEST_STEPS
	config.goals[Rules.Quest.NEMESIS] = -Rules.QUEST_STEPS
	var sim := GameSim.new(MatchConfig.unpack(config.pack()))
	eq(Secrets.goal(sim, 0, Rules.Quest.ROUTES), 2000000.0, "la meta elegida llega a la partida")
	eq(Secrets.goal(sim, 0, Rules.Quest.DOMINION), 21.0, "Dominio también")
	eq(Secrets.mark_minimum(sim), 1, "el mínimo por marcado cabe en la meta")
	eq(MatchConfig.clean_goals(PackedInt32Array([99, -99, 0, 0, 0, 0, 0, 0, 0])).slice(0, 2), PackedInt32Array([5, -5]), "fuera de margen se recorta")
	for bad: Variant in [null, "x", [1], PackedInt32Array([1])]:
		eq(MatchConfig.clean_goals(bad).count(0), 9, "lo que no se entiende son las recomendadas")


func test_choice_is_final_and_defaults_to_first() -> void:
	var sim: GameSim = _sim()
	ok(not sim.order(0, &"choose_quest", [2]), "opción inexistente")
	ok(sim.order(0, &"choose_quest", [1]), "elige la segunda")
	eq(sim.quests[0], sim.deals[1], "y le toca esa")
	ok(not sim.order(0, &"choose_quest", [0]), "no se cambia")
	_seconds(sim, 29)
	eq(sim.quests[1], Rules.NONE, "el otro aún puede elegir")
	_seconds(sim, 2)
	eq(sim.quests[1], sim.deals[2], "a los 30 s le queda la primera")


func test_counters_only_feed_their_own_quest() -> void:
	var sim: GameSim = _sim()
	_give(sim, 0, Rules.Quest.HUNTER)
	_give(sim, 1, Rules.Quest.ROUTES)
	sim.damage_ship(sim.ships[1], 999999, 0)
	eq(Secrets.measure(sim, 0, sim.quests[0]), 1.0, "una nave")
	eq(sim.quest_sum[1], 0.0, "la del otro no suma")
	sim.damage_ship(sim.ships[2], 999999, 1)
	eq(sim.quest_sum[0], 1.0, "la que destruye otro tampoco")


func test_nemesis_needs_both_and_replaces_the_gone() -> void:
	var sim: GameSim = _sim(40, 3)
	_give(sim, 0, Rules.Quest.NEMESIS)
	sim.marks[0] = 1
	sim.marks[1] = 2
	for _i: int in 5:
		Secrets.killed(sim, 0, sim.ships[1])
	eq(Secrets.measure(sim, 0, Rules.Quest.NEMESIS), 3.0, "faltan dos del otro")
	sim.ships[2].eliminated = true
	eq(Secrets.measure(sim, 0, Rules.Quest.NEMESIS), 5.0, "si queda fuera, su mínimo se da por cumplido")
	sim.quest_sum[0] = 1.0
	sim.ships[1].eliminated = true
	Secrets.tick(sim)
	eq(sim.marks[0], 3, "sin marcados, toca otro rival")


func test_magnate_holds_and_loses_a_quarter() -> void:
	var sim: GameSim = _sim(20, 2, 1, 6)
	var seen: Array = _ends(sim)
	_give(sim, 0, Rules.Quest.MAGNATE)
	_give(sim, 1, Rules.Quest.HUNTER)
	sim.ships[0].credits = 1200000
	_seconds(sim, 60)
	ok(sim.quest_hold[0] > 50.0 and not sim.over, "hay que retenerlos")
	sim.damage_ship(sim.ships[0], 999999, Rules.NONE)
	var others: int = sim.ships[1].credits
	sim.damage_ship(sim.ships[1], 999999, Rules.NONE)
	eq(sim.ships[1].credits, others, "los demás no pierden nada")
	ok(sim.ships[0].credits < 1000000, "pierde un cuarto")
	_seconds(sim, 2)
	eq(sim.quest_hold[0], 0.0, "y vuelve a empezar")
	sim.ships[0].credits = 1200000
	_seconds(sim, 125)
	eq(seen, [0, "misión secreta cumplida, Magnate"], "gana una sola vez")


func test_warning_is_anonymous_and_unique() -> void:
	var sim: GameSim = _sim(40)
	var seen: Array = []
	sim.notice.connect(func(captain: int, key: StringName, args: Dictionary, _kind: StringName) -> void:
		if key == &"quest_near":
			seen.append([captain, args]))
	_give(sim, 1, Rules.Quest.ROUTES)
	sim.quest_sum[1] = Secrets.goal(sim, 1, Rules.Quest.ROUTES) * 0.76
	_seconds(sim, 5)
	ok(Secrets.rival_near(sim, 0) and not Secrets.rival_near(sim, 1), "cartel fijo para los rivales, no para el propio")
	sim.quest_sum[1] *= 0.5
	_seconds(sim, 2)
	ok(not Secrets.rival_near(sim, 0), "si baja, se va")
	sim.quest_sum[1] *= 2.0
	_seconds(sim, 2)
	ok(Secrets.rival_near(sim, 0), "si vuelve a subir, vuelve")
	eq(seen, [[Rules.NONE, {}]], "una vez, para todos y sin nombre")


func test_bombs_and_fleets_count_people() -> void:
	var sim: GameSim = _sim()
	_give(sim, 0, Rules.Quest.SCOURGE)
	var p: PlanetState = sim.planets[1]
	var before: float = p.population
	sim._launch(0, 0, Rules.Weapon.PLASMA, 4000, p.pos, p.pos)
	sim.tick(0.01)
	near(sim.quest_sum[0], before - p.population, "los habitantes perdidos", 1.0)
	ok(sim.quest_sum[0] > 0.0, "son más que cero")
	sim = _sim()
	_give(sim, 0, Rules.Quest.ADMIRAL)
	sim.ships[0].credits = 100000
	ok(sim.attack_planet(sim.ships[0], 1), "sale su flota")
	p = sim.planets[1]
	p.population = 10.0
	sim._launch(sim.captains, 0, Rules.Weapon.PLASMA, 4000, p.pos, p.pos)
	sim.tick(0.01)
	eq(p.empire, 0, "queda vacío")
	eq(sim.quest_sum[0], 1.0, "lo vació su flota")
	sim = _sim()
	_give(sim, 0, Rules.Quest.ADMIRAL)
	sim.ships[0].credits = 100000
	p = sim.planets[1]
	p.population = Rules.ADMIRAL_PEOPLE - 10.0
	ok(sim.attack_planet(sim.ships[0], 1), "sale contra una colonia chica")
	p.population = 10.0
	sim._launch(sim.captains, 0, Rules.Weapon.PLASMA, 4000, p.pos, p.pos)
	sim.tick(0.01)
	eq([p.empire, sim.quest_sum[0]], [0, 0.0], "la vacía, pero no cuenta")
	ok(String(Secrets.LIST[Rules.Quest.ADMIRAL]["tip"]).contains(Ui.number(Rules.ADMIRAL_PEOPLE)), "y la carta dice cuántos hacen falta")


func test_suns_by_map_and_length() -> void:
	for i: int in 3:
		eq(_sim(20, 2, 1, Rules.MAP_SIZES[i]).suns.size(), [1, 2, 4][i], "soles del mapa %d" % i)
	var short: GameSim = _sim(10)
	eq(short.suns.size(), 0, "ninguno en 10 minutos")
	ok(not short.order(0, &"build_sphere", [0, 0]), "ni flota de construcción")
	var worst: float = INF
	for seed_value: int in 12:
		var config := MatchConfig.new()
		config.seed_value = seed_value
		config.rivals = 5
		config.map_size = Rules.MAP_SIZES[seed_value % 3]
		var sim := GameSim.new(config)
		for sun: Vector2 in sim.suns:
			for p: PlanetState in sim.planets:
				worst = minf(worst, Rules.delta(sun, p.pos).length())
	ok(worst > 1500.0, "ningún sol pegado a un planeta: %d" % worst)


## Manda la flota y la pone a un paso de su sol.
func _start_sphere(sim: GameSim) -> void:
	sim.ships[0].credits = Dyson.price(sim)
	ok(sim.order(0, &"build_sphere", [0, 0]), "sale la flota")
	eq(sim.ships[0].credits, 0, "se paga entera")
	Dyson.voyages(sim)[0].pos = sim.suns[0]
	_seconds(sim, 1)


func test_sphere_travels_builds_holds_and_wins() -> void:
	var sim: GameSim = _sim()
	var seen: Array = _ends(sim)
	ok(not sim.order(0, &"build_sphere", [0, 0]), "sin créditos no sale")
	sim.ships[0].credits = 5000000
	for bad: Array in [[1, 0], [-1, 0], [99, 0], [0, 1], [0, -1]]:
		ok(not sim.order(0, &"build_sphere", bad), "rechaza %s" % [bad])
	_start_sphere(sim)
	eq(sim.spheres[0], 0, "construye al llegar")
	eq(Dyson.voyages(sim).size(), 0, "la constructora se usa")
	_seconds(sim, 40)
	ok(Dyson.built(sim, 0) >= 1.0 and not sim.over, "cerrada, y hay que retenerla")
	_seconds(sim, 118)
	eq(seen, [0, "completó la Esfera de Dyson en Inti"], "gana")


func test_trip_time_and_loss_of_home() -> void:
	var sim: GameSim = _sim(40, 5, 1, 8)
	sim.ships[0].credits = 5000000
	var near_sun: int = 0
	for sun: int in sim.suns.size():
		if Rules.delta(sim.planets[0].pos, sim.suns[sun]).length() < Rules.delta(sim.planets[0].pos, sim.suns[near_sun]).length():
			near_sun = sun
	ok(sim.order(0, &"build_sphere", [0, near_sun]), "sale")
	ok(Dyson.arrival(sim, Dyson.voyages(sim)[0]) <= 100.0, "llega pronto: %d s" % Dyson.arrival(sim, Dyson.voyages(sim)[0]))
	sim.planets[0].clear_society()
	_seconds(sim, 5)
	eq(Dyson.voyages(sim).size(), 1, "sigue aunque pierda el planeta de salida")


func test_sphere_damage_repair_and_fall() -> void:
	var sim: GameSim = _sim()
	_start_sphere(sim)
	var full: float = Dyson.toughness(sim)
	eq(sim.sphere_hp[0], full, "empieza entera")
	sim._launch(1, 1, Rules.Weapon.NEUTRON, 32000, sim.suns[0], sim.suns[0])
	sim.tick(0.01)
	eq(sim.sphere_hp[0], full - Rules.SPHERE_MAX_HIT, "ningún golpe pasa del tope")
	sim._launch(0, 0, Rules.Weapon.NEUTRON, 32000, sim.suns[0], sim.suns[0])
	sim.tick(0.01)
	eq(sim.sphere_hp[0], full - Rules.SPHERE_MAX_HIT, "los propios no la dañan")
	sim.sphere_hp[0] = 1000.0
	var clock: float = sim.sphere_t[0]
	sim.planets[0].fleet_t = 0.0
	sim.ships[0].credits = Dyson.price(sim)
	ok(sim.order(0, &"build_sphere", [0, 0]), "admite refuerzos")
	Dyson.voyages(sim)[0].pos = sim.suns[0]
	sim.tick(0.01)
	eq(sim.sphere_hp[0], 1000.0 + full / 2.0, "repara la mitad")
	near(sim.sphere_t[0] - clock, 6.0, "y ahorra 6 s de obra", 1.0)
	sim.sphere_t[0] = 34.0
	_reinforce(sim)
	ok(sim.sphere_t[0] <= 36.0, "sin comerse la retención")
	sim.sphere_t[0] = 60.0
	_reinforce(sim)
	ok(sim.sphere_t[0] <= 61.0, "ya cerrada, solo repara")
	sim.sphere_hp[0] = 1.0
	sim._launch(1, 1, Rules.Weapon.LASER, 500, sim.suns[0], sim.suns[0])
	sim.tick(0.01)
	eq(sim.spheres[0], Rules.NONE, "cae y el sol queda libre")


func _reinforce(sim: GameSim) -> void:
	sim.planets[0].fleet_t = 0.0
	sim.ships[0].credits = Dyson.price(sim)
	ok(sim.order(0, &"build_sphere", [0, 0]), "sale otra")
	Dyson.voyages(sim)[0].pos = sim.suns[0]
	sim.tick(0.01)


func test_builder_is_tougher_than_the_sphere() -> void:
	var sim: GameSim = _sim()
	sim.ships[0].credits = Dyson.price(sim)
	ok(sim.order(0, &"build_sphere", [0, 0]), "sale la flota")
	var builder: ShipState = Dyson.voyages(sim)[0]
	for _i: int in 39:
		sim.damage_ship(builder, 999999, 1)
	ok(builder.alive, "aguanta 39 de los golpes más fuertes")
	sim.damage_ship(builder, 999999, 1)
	ok(not builder.alive, "y cae con 40")


func test_one_sphere_per_sun_and_side() -> void:
	var sim: GameSim = _sim(20, 2, 1, 6)
	_start_sphere(sim)
	ok(not Dyson.open_to(sim, 0, 1), "una por facción")
	ok(not Dyson.open_to(sim, 1, 0), "y una por sol")
	ok(Dyson.open_to(sim, 1, 1), "el otro sol sigue libre")
	sim._fall(0)
	eq(sim.spheres[0], Rules.NONE, "si la facción cae, la esfera también")


func test_net_sends_only_own_quest() -> void:
	var host: GameSim = _sim(20, 3, 2)
	var copy: GameSim = _sim(20, 3, 2)
	copy.me = 1
	Secrets.clear(copy)
	_give(host, 0, Rules.Quest.SCOURGE)
	_give(host, 1, Rules.Quest.NEMESIS)
	host.marks[2] = 0
	host.marks[3] = 3
	_start_sphere(host)
	host.quest_now[0] = 1234.0
	host.quest_now[1] = 2.0
	host.quest_warned[0] = 1
	var books: Array = bytes_to_var(var_to_bytes(NetSync.pack_books(host, 1)))
	NetSync.apply_books(copy, books)
	eq([copy.quests[1], copy.quest_now[1], copy.marks[2], copy.marks[3]], [Rules.Quest.NEMESIS, 2.0, 0, 3], "la propia llega")
	eq([copy.quests[0], copy.deals[0], copy.quest_now[0]], [Rules.NONE, Rules.NONE, 0.0], "la ajena no")
	ok(Secrets.rival_near(copy, 1), "llega que un rival está cerca")
	eq([copy.spheres, copy.sphere_hp], [host.spheres, host.sphere_hp], "la esfera la ven todos")
	eq(copy.suns, host.suns, "los mismos soles")
	NetSync.apply_event(copy, [&"revealed", host.quests, host.quest_now])
	eq(copy.quests[0], Rules.Quest.SCOURGE, "al final se muestran todas")
	for bad: Array in [[&"revealed", PackedInt32Array([1]), host.quest_now], [&"revealed", PackedInt32Array([99, 0, 0, 0, 0, 0]), host.quest_now]]:
		NetSync.apply_event(copy, bad)
	Secrets.unpack(copy, 1, [99.0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	Secrets.unpack(copy, 1, [0, 0, 0, 0, 0, 77.0, 0, 0, 0, 0])
	Dyson.unpack(copy, [1.0])
	Dyson.unpack(copy, [44.0, 1.0, 1.0, 9999.0, 3.0])
	eq([copy.quests[0], copy.quests[1], copy.marks[2], copy.spheres[0]], [Rules.Quest.SCOURGE, Rules.Quest.NEMESIS, 0, Rules.NONE], "los datos rotos se ignoran")


func test_old_saves_have_no_quests() -> void:
	var sim: GameSim = _sim()
	_start_sphere(sim)
	var data: Dictionary = SaveGame.freeze(sim)
	var same: GameSim = SaveGame.thaw(bytes_to_var(var_to_bytes(data)))
	eq([same.deals, same.spheres, same.sphere_hp], [sim.deals, sim.spheres, sim.sphere_hp], "se guardan")
	for name: String in ["deals", "quests", "quest_sum", "quest_now", "quest_hold", "quest_warned", "marks", "mark_kills", "suns", "spheres", "sphere_hp", "sphere_t"]:
		data["sim"].erase(name)
	var old: GameSim = SaveGame.thaw(data)
	ok(old != null, "las de antes cargan")
	eq(old.deals.count(Rules.NONE), Rules.CAPTAINS * 2, "sin misiones")
	_seconds(old, 35)
	eq(old.quests[0], Rules.NONE, "y sin elegir ninguna")


func test_bots_defend_and_attack_spheres() -> void:
	var sim: GameSim = _sim()
	_start_sphere(sim)
	sim.time = 600.0
	sim._seconds = 600
	for i: int in 2:
		sim.ships[i].inv[Rules.Item.TORPEDO] = 60
		sim.ships[i].inv[Rules.Item.SHIELD] = 5
		sim.ships[i].inv[Rules.Item.ENERGY_POD] = 5
		sim.ships[i].energy = sim.ships[i].max_energy()
		sim.leave_orbit(sim.ships[i])
	var rival := CaptainAI.new(sim.ships[1])
	sim.sphere_t[0] = 40.0
	rival._choose(sim)
	eq(rival.state, CaptainAI.State.SIEGE, "el rival la ataca")
	sim.ships[1].pos = Rules.wrap_pos(sim.suns[0] + Vector2(3000.0, 0.0))
	var before: float = sim.sphere_hp[0]
	for _i: int in 100:
		rival.think(sim, 0.05)
		sim.tick(0.05)
	ok(sim.sphere_hp[0] < before, "y le quita resistencia")
	var owner := CaptainAI.new(sim.ships[0])
	owner._choose(sim)
	eq([owner.state, owner.target], [CaptainAI.State.FIGHT, 1], "el dueño sale a defenderla")


func test_every_quest_is_explained_to_the_player() -> void:
	for teams: bool in [false, true]:
		var config := MatchConfig.new()
		config.rivals = 3
		config.alliance = teams
		config.humans = 2 if teams else 1
		var sim := GameSim.new(config)
		var panel := CommsPanel.new()
		panel.setup(sim)
		sim.quests[0] = Rules.NONE
		panel.refresh()
		ok(panel.choosing(), "pide elegir")
		for quest: int in Secrets.LIST.size():
			sim.quests[0] = quest
			panel.refresh()
			var title: String = Secrets.LIST[quest]["title"]
			for text: String in [panel._text.text, panel._tip.text]:
				ok(text.length() > 15 and not text.contains("%") and not text.contains(" 1 "), "%s: «%s»" % [title, text])
		sim.time = 5.0
		panel.receive(&"distress", {"planet": 0}, &"alert")
		panel.refresh()
		ok(panel._log.visible, "guarda los mensajes")
		panel.tall = 1.0
		panel.refresh()
		ok(not panel._log.visible and panel._quest.visible, "si falta lugar, ceden los mensajes y no la misión")
		panel.free()
