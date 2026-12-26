class_name PlanetState
extends RefCounted
## Un planeta. `empire` 0 significa deshabitado.

var id: int
var title: String
var pos: Vector2
var radius: int
var look_seed: int
## Tipo de mundo: índice de `Catalog.WORLDS`.
var kind: int = 0
var resources: float
var population: float = 0.0
var empire: int = 0
## Afinidad propia con cada bando.
var standing: PackedFloat32Array = []
## Colonos dispuestos a embarcar, y el bando al que siguen.
var colonists: float = 0.0
var colonist_side: int = Rules.NONE
var shields: int = 0
var shield_heat: float = 0.0
var plague: float = 0.0
var distress: bool = false
## Segundos que faltan para que se pueda volver a habitar tras un ataque nuclear.
var ruin_t: float = 0.0
## Segundos hasta que el hangar pueda lanzar otra flota.
var fleet_t: float = 0.0
## Máscara de capitanes que ya lo orbitaron.
var visited: int = 0
var react_every: float = Rules.REACT_MAX
var react_t: float = 0.0
var levels: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var stock: PackedFloat32Array = []


func _init() -> void:
	stock.resize(Rules.Item.size())
	standing.resize(Rules.CAPTAINS)


func reach() -> float:
	return radius * 64.0


func development() -> float:
	var sum: float = 0.0
	for level: float in levels:
		sum += level
	return sum / levels.size()


## Nivel de su estación orbital, de 0 (no tiene) a `Rules.STATION_TIERS`.
func station() -> int:
	return mini(int(development() * 100.0 / Rules.SCALE / Rules.STATION_STEP), Rules.STATION_TIERS) if empire > 0 else 0


## Abajo a un costado, distinto en cada planeta: arriba va su emblema.
func station_pos() -> Vector2:
	var turn: float = PI * (0.12 if id % 2 == 0 else 0.88) + 0.12 * sin(id * 2.4)
	return Rules.wrap_pos(pos + Vector2.from_angle(turn) * (reach() + Rules.STATION_SIZE[station()] + 60.0))


func world() -> WorldDef:
	return Catalog.WORLDS[kind]


func percent(category: int) -> float:
	return levels[category] * 100.0 / Rules.SCALE


func level(category: int) -> int:
	return int(levels[category] / Rules.LEVEL + 0.0001)


## Hasta qué nivel deja llegar este mundo.
func top_level(category: int) -> int:
	return roundi(world().cap(category) / Rules.LEVEL)


## Toneladas que repone solo en cada turno, con estos puntos de Minería.
static func ore_gain(points: float) -> int:
	return int(points / 8192.0)


## Escudos que puede levantar con estos puntos de Defensa.
static func shield_slots(points: float) -> int:
	return int(points * 5.0 / Rules.SCALE)


## Escoltas de su flota con estos puntos de Defensa.
static func escorts(points: float) -> int:
	return clampi(ceili(points * Rules.FLEET_ESCORTS / Rules.SCALE), 1, Rules.FLEET_ESCORTS)


func max_population() -> float:
	return percent(Rules.Cat.FARMING) * Rules.MAX_POPULATION / 100.0


## Energía que da el puerto a una nave amiga.
func fuel() -> float:
	return levels[Rules.Cat.PORT] * 5999.0 / Rules.SCALE


func clear_society() -> void:
	resources = minf(resources + development(), Rules.MAX_RESOURCES)
	population = 0.0
	empire = 0
	standing.fill(0.0)
	colonists = 0.0
	colonist_side = Rules.NONE
	shields = 0
	shield_heat = 0.0
	plague = 0.0
	distress = false
	levels.fill(0.0)
