class_name RaceDef
extends Resource
## Raza de un capitán o de una potencia neutral. Los factores multiplican la regla común.

@export var title: String
@export_multiline var summary: String
@export var portrait: Texture2D
@export var fleet_art: Texture2D
## Velocidad de crucero.
@export var speed: float = 1.0
## Daño recibido en el casco.
@export var damage: float = 1.0
## Capacidad de bodega.
@export var cargo: float = 1.0
## Regeneración de energía y carga.
@export var regen: float = 1.0
## Crecimiento de la población de sus colonias.
@export var growth: float = 1.0
## Afinidad ganada al invertir.
@export var influence: float = 1.0
## Ingresos de sus rutas comerciales.
@export var trade: float = 1.0
