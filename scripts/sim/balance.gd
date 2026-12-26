class_name Balance
extends RefCounted
## Ajuste fino del combate: multiplicadores sobre los números de `Rules` y `resources/weapons`. ×1 es la regla del juego.

enum Part {
	LASER, TORPEDO, MINE, PLASMA, NEUTRON, PLAGUE,
	RECHARGE, HULL, SHIELD, SHIELD_REGEN, FLEET_HULL,
	PLANET_LAYER, PLANET_RECOVERY, PLANET_LASER, STATION,
	MINE_SLOW,
}

const LOWEST: float = 0.1
const HIGHEST: float = 3.0

## Las armas van primero, en el orden de `Rules.Weapon`.
static var _factors: Dictionary[int, float] = {}


static func of(part: int) -> float:
	return _factors.get(part, 1.0)


static func tune(part: int, factor: float) -> void:
	if part >= 0 and part < Part.size() and is_finite(factor):
		_factors[part] = clampf(factor, LOWEST, HIGHEST)


## Nombre de la pieza → multiplicador, solo las que no están en ×1.
static func pack() -> Dictionary:
	var out: Dictionary = {}
	for part: int in _factors:
		if not is_equal_approx(_factors[part], 1.0):
			out[Part.keys()[part]] = _factors[part]
	return out


## Reemplaza todo el ajuste; sin datos, vuelve a ×1. Lo que no se entienda se ignora.
static func apply(data: Dictionary = {}) -> void:
	_factors.clear()
	for name: Variant in data:
		if name is String and Part.has(name) and (data[name] is float or data[name] is int):
			tune(Part[name], data[name])
