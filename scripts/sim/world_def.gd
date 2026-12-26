class_name WorldDef
extends Resource
## Tipo de exoplaneta: hasta dónde puede crecer cada mejora y cómo se ve.

@export var title: String
@export_multiline var summary: String
## Cuántos salen por cada 100 planetas, aproximadamente.
@export var weight: int = 10
## Tope de cada mejora en %, en el orden de `Rules.Cat`.
@export var limits: PackedFloat32Array = [100.0, 100.0, 100.0, 100.0, 100.0, 100.0]
## Aspecto: parte cubierta de mar, de hielo y de lava, de 0 a 1.
@export var water: float = 0.5
@export var frost: float = 0.0
@export var molten: float = 0.0
## Tono y saturación del suelo, de 0 a 1.
@export var hue: float = 0.3
@export var tint: float = 0.42


## Tope de una mejora en las unidades de `PlanetState.levels`.
func cap(category: int) -> float:
	return limits[category] * Rules.SCALE / 100.0
