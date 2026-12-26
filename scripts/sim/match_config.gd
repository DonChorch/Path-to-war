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
## Los rivales forman un solo bando, como en el original. Si no, cada uno va por su cuenta.
var alliance: bool = false
var player_is_bot: bool = false
