class_name ShotState
extends RefCounted
## Proyectil en vuelo o mina armada.

var id: int
var weapon: int
## Id de nave, o -(planeta + 1).
var owner: int
var side: int
var power: int
var pos: Vector2
var vel: Vector2
var life: float
var armed: bool = false
