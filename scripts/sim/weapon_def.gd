class_name WeaponDef
extends Resource
## Arma. `ammo` es un `Rules.Item`, o -1 si no gasta munición.

@export var title: String
@export var power: int
@export var speed: float
@export var cooldown: float
@export var ammo: int = -1
