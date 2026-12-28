class_name ShipForge
extends RefCounted
## Naves, estaciones y minas: una malla con relieve y su pintura por raza, en `resources/ships/`.
## Eje X = proa, Y = arriba, Z = estribor. Medida: 1 unidad = 1 píxel con zoom 1.

## Diseño = tipo + índice de la raza en `Catalog.RACES`.
const MOTHER: int = 0
## Caza de flota: rasgos de su nave nodriza en un casco pequeño.
const ESCORT: int = 200
## Crucero de batalla que guía la flota.
const CRUISER: int = 300
const TRADER: int = 400
const DRONE: int = 500
const MINER: int = 600
## Constructora de la Esfera de Dyson.
const BUILDER: int = 700
const MINE: int = 800
## Estación orbital; el nivel suma `TIER` cada uno.
const STATION: int = 1000
const TIER: int = 100

const FILES: Dictionary[int, String] = {
	MOTHER: "mother", ESCORT: "escort", CRUISER: "cruiser", TRADER: "trader", DRONE: "drone", MINER: "miner", BUILDER: "builder", MINE: "mine",
	STATION + TIER: "station1", STATION + 2 * TIER: "station2", STATION + 3 * TIER: "station3",
}
## En el orden de `Catalog.RACES`.
const RACES: Array[String] = ["terran", "krath", "veyl", "dromar", "syndar", "oolu"]
const KEY_LIGHT: float = 1.7
const SHADER: Shader = preload("res://shaders/ship_hull.gdshader")

## Malla, pintura y relieve de cada diseño ya cargado.
static var _made: Dictionary[int, Array] = {}


## Modelo listo para usar, con las franjas del color `accent`.
static func build(design: int, accent: Color) -> MeshInstance3D:
	var kit: Array = _kit(design)
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter(&"skin", kit[1])
	paint.set_shader_parameter(&"relief", kit[2])
	paint.set_shader_parameter(&"accent", accent)
	paint.set_shader_parameter(&"gas", Palette.color(&"gas"))
	var node := MeshInstance3D.new()
	node.mesh = kit[0]
	node.material_override = paint
	return node


## Toberas (x, z, radio) para dibujar la llama.
static func jets(design: int) -> PackedVector3Array:
	return (_kit(design)[0] as ArrayMesh).get_meta(&"jets")


## Pide todos los modelos en segundo plano: cargarlos al aparecer cada nave daba un tirón de hasta 50 ms.
static func warm() -> void:
	# Sin pantalla, Godot falla si dos hilos crean mallas a la vez; ahí nadie ve el tirón.
	if DisplayServer.get_name() == "headless":
		return
	for kind: int in FILES:
		for race: int in RACES.size():
			if not _made.has(kind + race):
				for path: String in _paths(kind + race):
					ResourceLoader.load_threaded_request(path)


static func _paths(design: int) -> PackedStringArray:
	var path: String = "res://resources/ships/%s_%s" % [RACES[design % TIER], FILES[design - design % TIER]]
	return [path + ".res", path + ".webp", path + "_relief.webp"]


static func _kit(design: int) -> Array:
	if not _made.has(design):
		var kit: Array = []
		for path: String in _paths(design):
			var asked: bool = ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
			kit.append(ResourceLoader.load_threaded_get(path) if asked else load(path))
		_made[design] = kit
	return _made[design]


## Luces y ambiente comunes al vuelo y a la vista previa; devuelve la principal. El sol coincide con el de los planetas.
static func light(stage: SubViewport) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	sun.basis = Basis.looking_at(Vector3(0.55, -0.75, 0.6))
	sun.light_energy = KEY_LIGHT
	var rim := DirectionalLight3D.new()
	stage.add_child(rim)
	rim.basis = Basis.looking_at(Vector3(-0.8, -0.25, -0.5))
	rim.light_color = Palette.color(&"player")
	rim.light_energy = 0.5
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Palette.color(&"text")
	air.environment.ambient_light_energy = 0.32
	stage.add_child(air)
	return sun
