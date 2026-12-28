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
	return Rules.wrap_pos(pos + Vector2.from_angle(turn) * (reach() * Rules.DOME + Rules.STATION_SIZE[station()] + 20.0))


## Dónde para un carguero que viene de `from`: en la estación, corrido `step` radianes del lado por el que llega, o en el planeta si no hay.
func berth(from: Vector2, step: float) -> Vector2:
	if station() == 0:
		return pos
	var dock: Vector2 = station_pos()
	var out: float = Rules.delta(pos, dock).angle()
	var side: float = clampf(angle_difference(out, Rules.delta(dock, from).angle()), -PI / 3.0, PI / 3.0)
	# Nunca sobre el planeta, tampoco después de girar con la estación.
	var swing: float = Rules.STATION_SPIN * Rules.TRADER_STOP / 2.0
	var turn: float = clampf(side + step, swing - Rules.BERTH_ARC, Rules.BERTH_ARC - swing) + swing
	return Rules.wrap_pos(dock + Vector2.from_angle(out + turn) * (Rules.STATION_SIZE[station()] + Rules.TRADER_NOSE))


func world() -> WorldDef:
	return Catalog.WORLDS[kind]


## Un nivel a medio romper se conserva: ver `Rules.LEVEL_SLACK`.
func level(category: int) -> int:
	return int(levels[category] / Rules.LEVEL + Rules.LEVEL_SLACK)


## Hasta qué nivel deja llegar este mundo.
func top_level(category: int) -> int:
	return roundi(world().cap(category) / Rules.LEVEL)


## Al que lleva la próxima compra: el siguiente, o el mismo si está dañado.
func next_level(category: int) -> int:
	return mini(int(levels[category] / Rules.LEVEL + 0.0001) + 1, top_level(category))


## Créditos que faltan para completar `next_level`; 0 si no queda nada por comprar.
func price(category: int) -> int:
	var next: int = next_level(category)
	return ceili(maxf(next - levels[category] / Rules.LEVEL, 0.0) * Rules.LEVEL_COST[next - 1] - 0.01) if next > 0 else 0


## Escoltas de su flota.
func escorts() -> int:
	return clampi(level(Rules.Cat.DEFENSE), 1, Rules.FLEET_ESCORTS)


## Cuánto valen la vida y los torpedos de su flota frente a los normales.
func fleet_grade() -> float:
	return Rules.FLEET_GRADE_BASE + Rules.FLEET_GRADE_STEP * maxi(level(Rules.Cat.DEFENSE), 1)


func max_population() -> float:
	return level(Rules.Cat.FARMING) * Rules.LEVEL / Rules.SCALE * Rules.MAX_POPULATION


## Cuántas veces más rápido crece su población por Agricultura.
func fertility() -> float:
	return 1.0 + Rules.FARMING_GROWTH * level(Rules.Cat.FARMING)


## Energía que da el puerto a una nave amiga.
func fuel() -> float:
	return level(Rules.Cat.PORT) * Rules.PORT_ENERGY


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
