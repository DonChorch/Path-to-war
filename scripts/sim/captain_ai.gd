class_name CaptainAI
extends RefCounted
## Capitán automático. Se completa en la fase 5.

enum Style { CORSAIR, MERCHANT, SETTLER }

var ship: ShipState
var style: int


func _init(captain: ShipState, captain_style: int) -> void:
	ship = captain
	style = captain_style


func think(_sim: GameSim, _dt: float) -> void:
	pass
