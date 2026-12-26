class_name PlanetState
extends RefCounted
## Un planeta. `empire` 0 significa deshabitado.

var id: int
var title: String
var pos: Vector2
var radius: int
var look_seed: int
var resources: float
var population: float = 0.0
var empire: int = 0
var affinity: float = 0.0
## Colonos disponibles: positivos para Verde, negativos para Rojo.
var colonists: float = 0.0
var shields: int = 0
var shield_heat: float = 0.0
var plague: float = 0.0
var distress: bool = false
## Máscara de capitanes que ya lo orbitaron.
var visited: int = 0
var react_every: float = Rules.REACT_MAX
var react_t: float = 0.0
var levels: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var stock: PackedFloat32Array = []


func _init() -> void:
	stock.resize(Rules.Item.size())


func reach() -> float:
	return radius * 64.0


func development() -> float:
	var sum: float = 0.0
	for level: float in levels:
		sum += level
	return sum / levels.size()


func percent(category: int) -> float:
	return levels[category] * 100.0 / Rules.SCALE


func max_population() -> float:
	return percent(Rules.Cat.FARMING) * Rules.MAX_POPULATION / 100.0


## Energía que da el puerto a una nave amiga.
func fuel() -> float:
	return levels[Rules.Cat.PORT] * 5999.0 / Rules.SCALE


func clear_society() -> void:
	resources = minf(resources + development(), Rules.MAX_RESOURCES)
	population = 0.0
	empire = 0
	affinity = 0.0
	colonists = 0.0
	shields = 0
	shield_heat = 0.0
	plague = 0.0
	distress = false
	levels.fill(0.0)
