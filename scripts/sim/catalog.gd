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
	preload("res://resources/items/hull.tres"),
]
const CATEGORIES: PackedStringArray = ["Minería", "Educación", "Puerto espacial", "Fabricación", "Agricultura", "Defensa"]
