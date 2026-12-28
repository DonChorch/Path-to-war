class_name Catalog
extends RefCounted
## Datos de armas e ítems, en el orden de `Rules.Weapon` y `Rules.Item`.

const WEAPONS: Array[WeaponDef] = [
	preload("res://resources/weapons/laser.tres"), preload("res://resources/weapons/torpedo.tres"),
	preload("res://resources/weapons/mine.tres"), preload("res://resources/weapons/plasma.tres"),
	preload("res://resources/weapons/neutron.tres"), preload("res://resources/weapons/plague.tres"),
]
const ITEMS: Array[ItemDef] = [
	preload("res://resources/items/torpedo.tres"), preload("res://resources/items/mine.tres"),
	preload("res://resources/items/plasma.tres"), preload("res://resources/items/neutron.tres"),
	preload("res://resources/items/plague.tres"), preload("res://resources/items/shield.tres"),
	preload("res://resources/items/stealth.tres"), preload("res://resources/items/scream.tres"),
	preload("res://resources/items/antiplague.tres"), preload("res://resources/items/warp.tres"),
	preload("res://resources/items/cargo_pod.tres"), preload("res://resources/items/energy_pod.tres"),
	preload("res://resources/items/charge_pod.tres"), preload("res://resources/items/guide.tres"),
	preload("res://resources/items/hull.tres"), preload("res://resources/items/detector.tres"),
	preload("res://resources/items/engine.tres"), preload("res://resources/items/boost_tank.tres"),
]
const CATEGORIES: PackedStringArray = ["Minería", "Educación", "Puerto", "Fabricación", "Agricultura", "Defensa"]
## Para qué sirve mejorar cada categoría.
const CATEGORY_HELP: PackedStringArray = [
	"El planeta repone mineral por su cuenta y no se agota.\nCon minería, puerto y fabricación en nivel 2, manda una nave a traer mineral de los asteroides.",
	"El planeta paga más tributo, una vez por minuto.",
	"Recarga más vida a las naves de tu facción que orbitan.",
	"La tienda repone sus artículos más rápido.",
	"Admite más población y la hace crecer más rápido:\nmás tributo y más puntos.",
	"El planeta levanta más escudos, si tiene capas en su tienda,\ny su flota lleva más escoltas, con más vida y más torpedos.",
]
## Orden estable: el índice es `PlanetState.kind`. El 0 es el de todas las bases.
const WORLDS: Array[WorldDef] = [
	preload("res://resources/worlds/temperate.tres"), preload("res://resources/worlds/ocean.tres"),
	preload("res://resources/worlds/desert.tres"), preload("res://resources/worlds/frozen.tres"),
	preload("res://resources/worlds/volcanic.tres"), preload("res://resources/worlds/giant.tres"),
]
## Orden estable: el índice es el que guarda `MatchConfig.races`.
const RACES: Array[RaceDef] = [
	preload("res://resources/races/terran.tres"), preload("res://resources/races/krath.tres"),
	preload("res://resources/races/veyl.tres"), preload("res://resources/races/dromar.tres"),
	preload("res://resources/races/syndar.tres"), preload("res://resources/races/oolu.tres"),
]
## Potencias neutrales, por número de imperio.
const POWERS: PackedStringArray = [
	"", "Liga Auriga", "Dominio de Sarn", "Coro de Ilhue", "Forja Karon", "Red Omicron", "Mareas de Nuum",
	"Pacto Tessara", "Colmena Vhar", "Prisma Eterno", "Clanes Brundar", "Matriz Quor", "Consejo Lirio",
]
