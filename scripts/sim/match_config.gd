class_name MatchConfig
extends RefCounted
## Parámetros de una partida nueva.

var seed_value: int = 1
var rivals: int = 1
var difficulty: int = Rules.Difficulty.NORMAL
## Minutos; 0 es sin límite.
var minutes: int = 0
## Personalidad por capitán (`CaptainAI.Style`); el 0 solo cuenta si `player_is_bot`.
var styles: PackedInt32Array = [2, 0, 1, 2, 0, 1]
## Raza por capitán (`Catalog.RACES`).
var races: PackedInt32Array = [0, 0, 0, 0, 0, 0]
## Personas contra IA, en dos bandos. Si no, cada capitán va por su cuenta.
var alliance: bool = false
var player_is_bot: bool = false
## Capitanes con una persona detrás: siempre los primeros. Los demás los lleva la IA.
var humans: int = 1
## Nombre por persona; vacío en partidas de un jugador.
var names: PackedStringArray = []
## Sectores por lado del mapa (`Rules.MAP_SIZES`).
var map_size: int = 8
## Ajuste de la meta de cada `Rules.Quest`, en pasos: 0 es la recomendada (`Secrets.amount`).
var goals: PackedInt32Array = [0, 0, 0, 0, 0, 0, 0, 0, 0]
## Niebla de batalla: ver `Fog`.
var fog: bool = false


func pack() -> Array:
	return [seed_value, rivals, difficulty, minutes, styles, races, alliance, humans, names, map_size, goals, fog]


## `null` si los datos no tienen la forma esperada.
static func unpack(data: Array) -> MatchConfig:
	var c := MatchConfig.new()
	var shape: Array = c.pack()
	# Las partidas guardadas antes de elegir el tamaño son del mapa grande, las de antes de ajustar metas usan las recomendadas, y las de antes de la niebla van sin ella.
	if data.size() == shape.size() - 3:
		data = data + [8]
	if data.size() == shape.size() - 2:
		data = data + [c.goals]
	if data.size() == shape.size() - 1:
		data = data + [c.fog]
	if data.size() != shape.size():
		return null
	for i: int in shape.size():
		if typeof(data[i]) != typeof(shape[i]):
			return null
	c.seed_value = data[0]
	c.rivals = clampi(data[1], 1, Rules.CAPTAINS - 1)
	c.difficulty = clampi(data[2], 0, 2)
	c.minutes = maxi(data[3], 0)
	c.alliance = data[6]
	c.humans = clampi(data[7], 1, c.rivals + 1)
	c.names = data[8]
	c.map_size = data[9]
	if c.map_size not in Rules.MAP_SIZES or data[4].size() != Rules.CAPTAINS or data[5].size() != Rules.CAPTAINS or c.names.size() > Rules.CAPTAINS:
		return null
	c.styles = data[4]
	c.races = data[5]
	c.goals = clean_goals(data[10])
	c.fog = data[11]
	return c


## Ajustes de metas dentro de los márgenes; los recomendados si no se entienden.
static func clean_goals(data: Variant) -> PackedInt32Array:
	var clean: PackedInt32Array = []
	clean.resize(Rules.Quest.size())
	if data is PackedInt32Array and data.size() == clean.size():
		for i: int in clean.size():
			clean[i] = clampi(data[i], -Rules.QUEST_STEPS, Rules.QUEST_STEPS)
	return clean
