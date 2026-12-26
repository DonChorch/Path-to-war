class_name Palette
extends RefCounted
## Único acceso a los colores. Los valores viven en `main_theme.tres`, tipo "Palette".

const THEME: Theme = preload("res://resources/theme/main_theme.tres")
const CAPTAINS: Array[StringName] = [&"player", &"rival_a", &"rival_b", &"rival_c", &"rival_d", &"rival_e"]


static func color(name: StringName, alpha: float = 1.0) -> Color:
	var c: Color = THEME.get_color(name, &"Palette")
	c.a *= alpha
	return c


## Color de un capitán; fuera de rango (imperios neutrales) devuelve el neutral.
static func captain(index: int, alpha: float = 1.0) -> Color:
	return color(CAPTAINS[index] if index >= 0 and index < CAPTAINS.size() else &"neutral", alpha)
