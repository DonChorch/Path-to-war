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


func pack() -> Array:
	return [seed_value, rivals, difficulty, minutes, styles, races, alliance, humans, names, map_size]


## `null` si los datos no tienen la forma esperada.
static func unpack(data: Array) -> MatchConfig:
	var c := MatchConfig.new()
	var shape: Array = c.pack()
	# Las partidas guardadas antes de elegir el tamaño son del mapa grande.
	if data.size() == shape.size() - 1:
		data = data + [8]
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
	return c
