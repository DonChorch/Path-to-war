class_name ShipForge
extends RefCounted
## Modelos 3D propios, generados por código. Eje X = proa, Y = arriba, Z = estribor.
## Medida: 1 unidad = 1 píxel con zoom 1.

const TRADER: int = 100
const DRONE: int = 101
const MINER: int = 102
## Constructora de la Esfera de Dyson: la misma para todas las razas.
const BUILDER: int = 103
## Caza de flota de la raza `ESCORT + índice`: rasgos de su nave nodriza en un casco pequeño.
const ESCORT: int = 200
## Crucero de batalla que guía la flota de la raza `CRUISER + índice`.
const CRUISER: int = 300
## Material de cada pieza: franja, luz, oscuro.
const HULL := Vector3.ZERO
const STRIPE := Vector3.RIGHT
const LIGHT := Vector3.UP
const DARK := Vector3.BACK

const SHADER: Shader = preload("res://shaders/ship_hull.gdshader")

## Toberas (x, z, radio) para dibujar la llama.
static var ENGINES: Dictionary[int, PackedVector3Array] = {
	0: PackedVector3Array([Vector3(-25, -13, 4), Vector3(-25, 13, 4), Vector3(-24, 0, 3)]),
	1: PackedVector3Array([Vector3(-27, -5, 4), Vector3(-27, 5, 4)]),
	2: PackedVector3Array([Vector3(-20, 0, 5)]),
	3: PackedVector3Array([Vector3(-27, -15, 4.5), Vector3(-27, -5, 4), Vector3(-27, 5, 4), Vector3(-27, 15, 4.5)]),
	4: PackedVector3Array([Vector3(-19, -9, 3.5), Vector3(-19, 9, 3.5)]),
	5: PackedVector3Array([Vector3(-15, -9, 4), Vector3(-15, 9, 4)]),
	TRADER: PackedVector3Array([Vector3(-23, -5, 3.5), Vector3(-23, 5, 3.5)]),
	MINER: PackedVector3Array([Vector3(-17, -6, 3), Vector3(-17, 6, 3)]),
	DRONE: PackedVector3Array([Vector3(-8, 0, 2.5)]),
	BUILDER: PackedVector3Array([Vector3(-47, -9, 5), Vector3(-47, 9, 5), Vector3(-41, -27, 4), Vector3(-41, 27, 4)]),
	ESCORT: PackedVector3Array([Vector3(-13, 0, 3.2)]),
	ESCORT + 1: PackedVector3Array([Vector3(-13, -3, 2), Vector3(-13, 3, 2)]),
	ESCORT + 2: PackedVector3Array([Vector3(-12, 0, 2.6)]),
	ESCORT + 3: PackedVector3Array([Vector3(-13, -7, 2.8), Vector3(-13, 7, 2.8)]),
	ESCORT + 4: PackedVector3Array([Vector3(-10, 0, 2.6)]),
	ESCORT + 5: PackedVector3Array([Vector3(-9, 0, 3)]),
	CRUISER: PackedVector3Array([Vector3(-43, -7, 4), Vector3(-43, 7, 4), Vector3(-36, -17, 3), Vector3(-36, 17, 3)]),
	CRUISER + 1: PackedVector3Array([Vector3(-41, 0, 5), Vector3(-33, -9, 3.5), Vector3(-33, 9, 3.5)]),
	CRUISER + 2: PackedVector3Array([Vector3(-36, 0, 6), Vector3(-26, -13, 3), Vector3(-26, 13, 3)]),
	CRUISER + 3: PackedVector3Array([Vector3(-42, -18, 5), Vector3(-42, -6, 5), Vector3(-42, 6, 5), Vector3(-42, 18, 5)]),
	CRUISER + 4: PackedVector3Array([Vector3(-32, 0, 5), Vector3(-30, -12, 3), Vector3(-30, 12, 3)]),
	CRUISER + 5: PackedVector3Array([Vector3(-26, -12, 4.5), Vector3(-26, 0, 4), Vector3(-26, 12, 4.5)]),
}
static var _made: Dictionary[int, ArrayMesh] = {}

var _points: PackedVector3Array = []
var _normals: PackedVector3Array = []
var _colors: PackedColorArray = []


## Nave lista para usar. `design`: índice de raza, `ESCORT` o `CRUISER` + raza, `TRADER`, `MINER`, `BUILDER` o `DRONE`.
static func build(design: int, accent: Color) -> MeshInstance3D:
	if not _made.has(design):
		_made[design] = ShipForge.new()._forge(design)
	return dress(_made[design], accent)


static func dress(mesh: ArrayMesh, accent: Color) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter(&"metal", Palette.color(&"hull"))
	paint.set_shader_parameter(&"shade", Palette.color(&"hull_dark"))
	paint.set_shader_parameter(&"accent", accent)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	return node


## Luces y ambiente comunes al vuelo y a la vista previa. El sol coincide con el de los planetas.
static func light(stage: SubViewport) -> void:
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	sun.basis = Basis.looking_at(Vector3(0.55, -0.75, 0.6))
	sun.light_energy = 1.7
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


func _forge(design: int) -> ArrayMesh:
	match design:
		0: _terran()
		1: _krath()
		2: _veyl()
		3: _dromar()
		4: _syndar()
		5: _oolu()
		ESCORT: _terran_escort()
		ESCORT + 1: _krath_escort()
		ESCORT + 2: _veyl_escort()
		ESCORT + 3: _dromar_escort()
		ESCORT + 4: _syndar_escort()
		ESCORT + 5: _oolu_escort()
		CRUISER: _terran_cruiser()
		CRUISER + 1: _krath_cruiser()
		CRUISER + 2: _veyl_cruiser()
		CRUISER + 3: _dromar_cruiser()
		CRUISER + 4: _syndar_cruiser()
		CRUISER + 5: _oolu_cruiser()
		TRADER: _trader()
		MINER: _miner()
		BUILDER: _builder()
		_: _drone()
	return _mesh()


func _mesh() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# --- Diseños -----------------------------------------------------------------

## Fragata clásica: fuselaje afilado, alas en flecha y dos góndolas.
func _terran() -> void:
	_loft([[31, 0.6, 0.6, 0], [22, 3, 2.4, 0], [8, 5.5, 4.2, 0.5], [-10, 6.5, 5, 0.5], [-21, 5, 4, 0], [-24, 3.4, 3, 0]], HULL, 0.0, 10)
	_loft([[17, 1, 0.8, 3], [11, 2.3, 2.2, 4], [4, 2, 1.8, 4.6], [0, 0.8, 0.8, 4.6]], LIGHT, 0.0, 8)
	_loft([[-1, 1.5, 1.5, 5], [-7, 2.6, 2.5, 6], [-17, 2.2, 2, 5.4]], DARK, 0.0, 6)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(9, 4), Vector2(-6, 27), Vector2(-15, 28), Vector2(-14, 4)], m, 0, 1.3, HULL)
		_plate([Vector2(-3, 20), Vector2(-6.5, 27.5), Vector2(-15.5, 28.5), Vector2(-14.5, 20)], m, 0.4, 1.7, STRIPE)
		_plate([Vector2(20, 2.5), Vector2(14, 8), Vector2(10, 8), Vector2(11, 3)], m, 0.5, 0.8, STRIPE)
		_loft([[2, 1.2, 1.2, -0.5], [-1, 3.6, 3.4, -0.5], [-18, 3.8, 3.6, -0.5], [-24, 2.8, 2.8, -0.5]], DARK, 13.0 * m, 10)
		_loft([[-23.5, 2.6, 2.6, -0.5], [-25, 2, 2, -0.5]], LIGHT, 13.0 * m, 10)
		_loft([[8, 0.5, 0.5, 0.5], [-4, 0.9, 0.9, 0.5]], DARK, 25.0 * m, 6)
		_plate([Vector2(-12, 3.5), Vector2(-21, 9), Vector2(-26, 9), Vector2(-22, 3.5)], m, 5, 0.8, STRIPE)
	_loft([[-23.5, 2.8, 2.4, 0], [-25, 2, 1.8, 0]], LIGHT, 0.0, 10)


## Insecto de guerra: mandíbulas, caparazón segmentado y garras hacia delante.
func _krath() -> void:
	_loft([[20, 2, 1.5, 0], [15, 6, 4, 0.5], [7, 7, 5, 1], [3, 4, 3, 1]], HULL, 0.0, 8)
	_loft([[5, 5, 3.5, 1], [-1, 9, 6, 1.5], [-8, 8, 5.5, 1.5], [-11, 5, 4, 1]], HULL, 0.0, 8)
	_loft([[-9, 6, 4, 1], [-15, 8, 5, 1], [-22, 5.5, 3.6, 0.5], [-28, 1.5, 1.2, 0]], HULL, 0.0, 8)
	for x: float in [1.0, -13.0]:
		_loft([[x, 2, 1.5, 6.3], [x - 4, 3, 2, 6.8], [x - 9, 0.5, 0.5, 5.5]], STRIPE, 0.0, 6)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(17, 3), Vector2(27, 9), Vector2(33, 4), Vector2(25, 5)], m, 0, 1.4, STRIPE)
		_plate([Vector2(3, 7), Vector2(6, 19), Vector2(-2, 22), Vector2(-7, 8)], m, 1, 1.6, HULL)
		_plate([Vector2(6, 18), Vector2(23, 25), Vector2(8, 26), Vector2(-3, 21)], m, 0.5, 1.3, DARK)
		_plate([Vector2(12, 20.5), Vector2(29, 24), Vector2(14, 25)], m, 0.8, 0.9, STRIPE)
		_plate([Vector2(-11, 6), Vector2(-14, 17), Vector2(-27, 23), Vector2(-19, 7)], m, 0.5, 1.2, DARK)
		_loft([[17, 0.6, 0.6, 3], [14.5, 1.7, 1.5, 3.8], [11, 0.7, 0.7, 4.6]], LIGHT, 4.0 * m, 6)
		_loft([[-19, 2.6, 2.4, 0], [-26, 2.6, 2.4, 0]], DARK, 5.0 * m, 8)
		_loft([[-25.8, 2.1, 1.9, 0], [-27, 1.6, 1.5, 0]], LIGHT, 5.0 * m, 8)


## Racimo de cristales alrededor de un núcleo encendido.
func _veyl() -> void:
	_loft([[33, 0.2, 0.2, 0], [6, 6, 5, 1], [-12, 4, 4, 0.5], [-22, 0.6, 0.6, 0]], HULL, 0.0, 6)
	_loft([[15, 0.4, 0.4, 5], [3, 2.6, 2.4, 5.5], [-9, 0.4, 0.4, 4.5]], LIGHT, 0.0, 4)
	for m: float in [-1.0, 1.0]:
		_shard(Vector3(23, 0, 9), Vector3(-15, 0, 12), 3.4, m, HULL)
		_shard(Vector3(12, 1, 17), Vector3(-19, 0, 20), 2.8, m, STRIPE)
		_shard(Vector3(1, 0, 25), Vector3(-17, 0, 26), 1.9, m, HULL)
		_shard(Vector3(4, 2, 6), Vector3(-26, -1, 7), 2.2, m, STRIPE)
		_plate([Vector2(5, 4), Vector2(0, 24), Vector2(-3, 24), Vector2(-6, 4)], m, 0, 0.7, DARK)
		_shard(Vector3(-1, 1.5, 13), Vector3(-7, 1.5, 14), 1.5, m, LIGHT)


## Remolcador blindado: bloques, bodegas laterales y cuatro toberas.
func _dromar() -> void:
	_loft([[22, 6, 4, 0], [18, 9, 6, 0], [-18, 10, 7, 0], [-23, 8, 6, 0]], HULL, 0.0, 4)
	_loft([[29, 8, 1.6, -1], [23, 11, 3, -1], [20, 10, 3, -1]], STRIPE, 0.0, 4)
	_box(Vector3(9, 7, 0), Vector3(8, 4, 8), DARK)
	_box(Vector3(12.6, 7.6, 0), Vector3(1.4, 1.6, 6.5), LIGHT)
	_box(Vector3(-6, 7, 0), Vector3(14, 3, 11), HULL)
	for x: float in [-10.0, -5.0, 0.0]:
		_box(Vector3(x, 8.8, 0), Vector3(2.4, 1.2, 8), STRIPE)
	for m: float in [-1.0, 1.0]:
		_box(Vector3(1, 0, 10.5 * m), Vector3(26, 4, 4), DARK)
		for x: float in [9.0, -1.5, -12.0]:
			_box(Vector3(x, 0.5, 17 * m), Vector3(9.5, 9, 10), HULL)
			_box(Vector3(x, 5.2, 17 * m), Vector3(6, 0.8, 6), STRIPE)
		_box(Vector3(17, 0, 17 * m), Vector3(5, 5, 7), DARK)
		_box(Vector3(20, 1, 17 * m), Vector3(1.2, 1.5, 4.5), LIGHT)
		for e: float in [5.0, 15.0]:
			_loft([[-17, 4.4, 4.4, 0], [-25, 3.8, 3.8, 0]], DARK, e * m, 8)
			_loft([[-24.8, 3, 3, 0], [-26.4, 2.4, 2.4, 0]], LIGHT, e * m, 8)


## Geometría exacta: dos púas, anillo de cuchillas y núcleo.
func _syndar() -> void:
	_loft([[8, 2, 1.2, 0], [4, 6.5, 3.5, 0], [-6, 6.5, 3.5, 0], [-12, 2.5, 1.5, 0]], DARK, 0.0, 6)
	_loft([[3.5, 1, 1, 3], [0, 3.6, 2.4, 3.4], [-3.5, 1, 1, 3]], LIGHT, 0.0, 12)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(34, 6.5), Vector2(8, 12), Vector2(-16, 12), Vector2(-18, 6), Vector2(4, 5)], m, 0, 1.8, HULL)
		_plate([Vector2(28, 7.4), Vector2(8, 10.4), Vector2(-10, 10.4), Vector2(-10, 8)], m, 1.7, 0.6, STRIPE)
		_plate([Vector2(2, 13), Vector2(-9, 29), Vector2(-26, 32), Vector2(-14, 13)], m, 0, 0.9, HULL)
		_plate([Vector2(-7, 25), Vector2(-10, 29.5), Vector2(-27, 32.5), Vector2(-14, 24)], m, 0.3, 1.1, STRIPE)
		_plate([Vector2(-10, 3), Vector2(-24, 5), Vector2(-28, 3), Vector2(-14, 1)], m, 1, 0.8, DARK)
		_loft([[-10, 2.4, 2.2, 0], [-18, 2.4, 2.2, 0]], DARK, 9.0 * m, 6)
		_loft([[-17.8, 1.9, 1.7, 0], [-19.4, 1.4, 1.2, 0]], LIGHT, 9.0 * m, 6)
		_loft([[31, 0.4, 0.4, 0.6], [24, 0.8, 0.7, 1.8], [18, 0.3, 0.3, 1.8]], LIGHT, 8.0 * m, 4)


## Manta oceánica: cuerpo ancho, aletas curvas y cola.
func _oolu() -> void:
	_loft([[22, 2, 1.2, 0], [18, 8, 3, 0], [10, 13, 5, 0.5], [0, 14, 6, 0.8], [-9, 9, 4.6, 0.6], [-16, 4, 2.6, 0.2], [-24, 1.4, 1.2, 0], [-36, 0.3, 0.3, 0]], HULL, 0.0, 16)
	_loft([[12, 1, 0.8, 5], [5, 3.6, 2, 6], [-4, 3, 1.8, 6], [-11, 0.6, 0.6, 4.4]], STRIPE, 0.0, 10)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(14, 9), Vector2(9, 20), Vector2(-3, 22), Vector2(-8, 9)], m, 0.4, 2.2, HULL)
		_plate([Vector2(9.5, 19), Vector2(1, 30), Vector2(-9, 31), Vector2(-4, 20)], m, 0.8, 1.4, HULL)
		_plate([Vector2(0, 28.5), Vector2(-9, 36), Vector2(-17, 34), Vector2(-9, 29)], m, 1.6, 0.8, STRIPE)
		_plate([Vector2(17, 5), Vector2(27, 9), Vector2(25, 12), Vector2(15, 10)], m, 0, 1.1, STRIPE)
		_loft([[17, 0.4, 0.4, 2.4], [14, 1.6, 1.1, 3.6], [10.5, 0.4, 0.4, 4.6]], LIGHT, 6.0 * m, 8)
		for x: float in [3.0, -1.0, -5.0]:
			_loft([[x + 1.2, 0.3, 0.3, 2.6], [x, 1.1, 0.7, 2.8], [x - 1.2, 0.3, 0.3, 2.6]], LIGHT, 17.0 * m, 6)
		_loft([[-6, 3.4, 2.6, 0], [-14, 2.8, 2.2, 0]], DARK, 9.0 * m, 10)
		_loft([[-13.8, 2.2, 1.7, 0], [-15.4, 1.6, 1.2, 0]], LIGHT, 9.0 * m, 10)


## Interceptor: el fuselaje de la fragata con un solo motor y alas en equis cortas.
func _terran_escort() -> void:
	_loft([[17, 0.4, 0.4, 0], [10, 2, 1.7, 0], [2, 3, 2.6, 0.3], [-9, 2.8, 2.6, 0], [-12, 2.4, 2.2, 0]], HULL, 0.0, 10)
	_loft([[8, 0.5, 0.5, 1.8], [4, 1.4, 1.4, 2.7], [-1, 0.5, 0.5, 2.7]], LIGHT, 0.0, 8)
	_loft([[-11.5, 1.9, 1.8, 0], [-13, 1.4, 1.3, 0]], LIGHT, 0.0, 10)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(3, 2), Vector2(-4, 12), Vector2(-10, 13), Vector2(-9, 2)], m, 0, 0.9, HULL)
		_plate([Vector2(-1.5, 8), Vector2(-4, 12.4), Vector2(-10.4, 13.4), Vector2(-9.6, 8)], m, 0.3, 1.1, STRIPE)
		_loft([[4, 0.3, 0.3, 0.2], [-6, 0.7, 0.7, 0.2]], DARK, 12.4 * m, 6)
		_plate([Vector2(-6, 1.5), Vector2(-11, 4.5), Vector2(-14, 4.5), Vector2(-11, 1.5)], m, 2.6, 0.6, STRIPE)


## Avispa del enjambre: tres segmentos, mandíbulas y dos guadañas.
func _krath_escort() -> void:
	_loft([[11, 0.8, 0.7, 0], [8, 3, 2.2, 0.3], [4, 3.2, 2.4, 0.5], [2, 1.6, 1.4, 0.4]], HULL, 0.0, 8)
	_loft([[3, 2, 1.6, 0.4], [-1, 3.8, 2.6, 0.6], [-5, 1.8, 1.5, 0.4]], HULL, 0.0, 8)
	_loft([[-4, 2, 1.5, 0.4], [-8, 3.4, 2.2, 0.4], [-15, 0.5, 0.5, 0]], STRIPE, 0.0, 8)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(9, 1.5), Vector2(14, 4.5), Vector2(17, 2), Vector2(13, 2.4)], m, 0, 0.8, STRIPE)
		_plate([Vector2(0, 3), Vector2(3, 9), Vector2(14, 12), Vector2(3, 12.5), Vector2(-4, 4)], m, 0.4, 0.8, DARK)
		_loft([[9, 0.3, 0.3, 1.6], [7.4, 0.9, 0.8, 2], [5.6, 0.3, 0.3, 2.5]], LIGHT, 2.0 * m, 6)
		_loft([[-9, 1.3, 1.2, 0], [-12, 1.2, 1.1, 0]], DARK, 3.0 * m, 8)
		_loft([[-11.8, 0.9, 0.8, 0], [-13, 0.6, 0.6, 0]], LIGHT, 3.0 * m, 8)


## Esquirla: un cristal mayor y dos astillas sueltas que lo acompañan.
func _veyl_escort() -> void:
	_loft([[18, 0.2, 0.2, 0], [2, 3.4, 2.8, 0.3], [-7, 2, 1.8, 0.2], [-13, 0.3, 0.3, 0]], HULL, 0.0, 6)
	_loft([[8, 0.3, 0.3, 2], [1, 1.5, 1.4, 2.8], [-5, 0.3, 0.3, 2]], LIGHT, 0.0, 4)
	for m: float in [-1.0, 1.0]:
		_shard(Vector3(9, 0, 7.5), Vector3(-11, 0, 9.5), 1.8, m, STRIPE)
		_plate([Vector2(1, 2), Vector2(-2, 8.5), Vector2(-4, 8.5), Vector2(-4, 2)], m, 0, 0.4, DARK)


## Martillo: bloque blindado, dos motores grandes y cañón doble.
func _dromar_escort() -> void:
	_box(Vector3(0, 0, 0), Vector3(20, 6, 8), HULL)
	_loft([[14, 4.6, 1, -0.5], [10, 5.6, 2, -0.5], [8, 5, 2, -0.5]], STRIPE, 0.0, 4)
	_box(Vector3(3, 3.8, 0), Vector3(5, 2.4, 4.6), DARK)
	_box(Vector3(5.6, 4, 0), Vector3(1, 1, 3.6), LIGHT)
	_box(Vector3(-5, 3.4, 0), Vector3(3, 1, 6), STRIPE)
	for m: float in [-1.0, 1.0]:
		_box(Vector3(-3, 0, 7 * m), Vector3(12, 6, 5.4), HULL)
		_box(Vector3(-3, 3.2, 7 * m), Vector3(7, 0.6, 3.4), STRIPE)
		_loft([[13, 0.8, 0.8, 0], [2, 1, 1, 0]], DARK, 7.0 * m, 6)
		_loft([[-8, 2.7, 2.7, 0], [-12, 2.4, 2.4, 0]], DARK, 7.0 * m, 8)
		_loft([[-11.8, 1.8, 1.8, 0], [-13, 1.4, 1.4, 0]], LIGHT, 7.0 * m, 8)


## Aguja partida: dos cuchillas unidas por un núcleo encendido.
func _syndar_escort() -> void:
	_loft([[3, 1, 0.7, 0], [0, 3, 2, 0], [-5, 2.4, 1.6, 0], [-9, 1.6, 1.2, 0]], DARK, 0.0, 6)
	_loft([[1.6, 0.4, 0.4, 1.8], [-1, 1.7, 1.3, 2], [-3.6, 0.4, 0.4, 1.8]], LIGHT, 0.0, 12)
	_loft([[-8.8, 1.2, 1, 0], [-10, 0.8, 0.7, 0]], LIGHT, 0.0, 6)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(18, 3), Vector2(3, 5.5), Vector2(-9, 5.5), Vector2(-10, 2.6), Vector2(1, 2.4)], m, 0, 1, HULL)
		_plate([Vector2(0, 5.8), Vector2(-7, 12), Vector2(-14, 13), Vector2(-8, 5.8)], m, 0, 0.6, STRIPE)


## Cría de manta: cuerpo redondo, dos aletas curvas y cola corta.
func _oolu_escort() -> void:
	_loft([[11, 1, 0.7, 0], [8, 4, 1.8, 0], [2, 6, 3, 0.3], [-4, 4.4, 2.4, 0.2], [-9, 1.4, 1.1, 0], [-19, 0.2, 0.2, 0]], HULL, 0.0, 14)
	_loft([[5, 0.4, 0.4, 2.6], [1, 1.8, 1.1, 3.2], [-4, 0.4, 0.4, 2.4]], STRIPE, 0.0, 10)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(6, 4), Vector2(3, 10), Vector2(-4, 14), Vector2(-9, 13), Vector2(-4, 4)], m, 0.4, 1, HULL)
		_plate([Vector2(0, 11.6), Vector2(-5, 15.6), Vector2(-11, 14.4), Vector2(-6, 11.6)], m, 0.9, 0.6, STRIPE)
		_loft([[8.4, 0.2, 0.2, 1.4], [6.8, 0.8, 0.6, 2], [5, 0.2, 0.2, 2.4]], LIGHT, 2.8 * m, 8)
	_loft([[-7.6, 1.7, 1.2, -0.6], [-9.2, 1.2, 0.8, -0.6]], LIGHT, 0.0, 10)


## Torreta con dos cañones hacia proa.
func _turret(x: float, y: float, z: float, size: float) -> void:
	_loft([[x + size * 1.3, size * 0.6, size * 0.4, y], [x + size * 0.6, size, size * 0.8, y], [x - size, size, size * 0.8, y]], DARK, z, 8)
	for side: float in [-0.45, 0.45]:
		_loft([[x + size * 3.4, 0.45, 0.45, y + 0.4], [x, 0.6, 0.6, y + 0.4]], STRIPE, z + side * size, 6)


## Acorazado: casco largo escalonado, puente alto y torretas en línea.
func _terran_cruiser() -> void:
	_loft([[46, 1, 1, 0], [34, 5, 4, 0], [14, 7.5, 6, 0], [8, 10, 6.5, 0], [-22, 11.5, 7.5, 0], [-36, 10, 6.5, 0], [-40, 8, 5, 0]], HULL, 0.0, 8)
	_loft([[-3, 4, 2.5, 7], [-8, 5.5, 4.5, 9], [-20, 5, 4, 9], [-26, 3, 2, 7]], HULL, 0.0, 6)
	_loft([[-6, 2, 1, 12.4], [-9, 3.6, 1.8, 12.8], [-15, 2.4, 1.2, 12.6]], LIGHT, 0.0, 6)
	_turret(25, 5, 0, 2.6)
	_turret(11, 7, 0, 3.2)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(30, 4.5), Vector2(24, 12), Vector2(17, 12), Vector2(16, 6)], m, 0, 1.2, STRIPE)
		_plate([Vector2(2, 9), Vector2(-12, 23), Vector2(-34, 24), Vector2(-34, 9)], m, 0, 2.2, HULL)
		_plate([Vector2(-8, 19), Vector2(-12.5, 23.6), Vector2(-34.6, 24.6), Vector2(-34.6, 19)], m, 0.5, 2.6, STRIPE)
		_turret(-14, 4, 15 * m, 2.4)
		_loft([[-20, 3, 3, 0], [-36, 3.2, 3, 0]], DARK, 17.0 * m, 8)
		_loft([[-35.8, 2.4, 2.2, 0], [-37, 1.8, 1.6, 0]], LIGHT, 17.0 * m, 8)
		_loft([[-38, 4, 3.8, 0], [-42, 3.4, 3.2, 0]], DARK, 7.0 * m, 10)
		_loft([[-41.8, 2.8, 2.6, 0], [-43.4, 2, 1.8, 0]], LIGHT, 7.0 * m, 10)


## Reina del enjambre: abdomen enorme, cuatro guadañas y espolones en el lomo.
func _krath_cruiser() -> void:
	_loft([[30, 2, 1.6, 0], [23, 7, 5, 0.5], [14, 8, 6, 1], [10, 5, 4, 1]], HULL, 0.0, 8)
	_loft([[12, 6, 5, 1], [4, 11, 7.5, 1.5], [-5, 9, 6.5, 1.5], [-9, 6, 5, 1]], HULL, 0.0, 8)
	for x: float in [-7.0, -17.0, -27.0]:
		var girth: float = 1.0 + (x + 7.0) * 0.016
		_loft([[x, 7 * girth, 5 * girth, 1], [x - 6, 12 * girth, 8 * girth, 1], [x - 12, 6 * girth, 4 * girth, 0.6]], HULL, 0.0, 8)
		_loft([[x - 1, 0.6, 0.6, 7 * girth], [x - 6, 2.6, 2.6, 9 * girth], [x - 14, 0.3, 0.3, 14 * girth]], STRIPE, 0.0, 6)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(26, 4), Vector2(38, 13), Vector2(48, 6), Vector2(36, 7)], m, 0, 1.8, STRIPE)
		_plate([Vector2(9, 8), Vector2(13, 24), Vector2(3, 28), Vector2(-3, 9)], m, 1, 2, HULL)
		_plate([Vector2(13, 23), Vector2(38, 31), Vector2(15, 34), Vector2(2, 27)], m, 0.6, 1.6, DARK)
		_plate([Vector2(-10, 9), Vector2(-9, 24), Vector2(-19, 30), Vector2(-21, 10)], m, 0.6, 1.8, HULL)
		_plate([Vector2(-10, 23), Vector2(4, 33), Vector2(-14, 35), Vector2(-20, 29)], m, 0.4, 1.4, STRIPE)
		_loft([[27, 0.8, 0.8, 3.4], [23.5, 2.2, 1.9, 4.6], [18, 0.8, 0.8, 5.6]], LIGHT, 4.6 * m, 6)
		_loft([[-22, 3.4, 3, 0], [-32, 3.4, 3, 0]], DARK, 9.0 * m, 8)
		_loft([[-31.8, 2.6, 2.4, 0], [-33.4, 2, 1.8, 0]], LIGHT, 9.0 * m, 8)
	_loft([[-37, 3.4, 3, 0], [-41, 2.4, 2.2, 0]], LIGHT, 0.0, 8)


## Catedral de cristal: una aguja mayor coronada por un abanico de esquirlas.
func _veyl_cruiser() -> void:
	_loft([[50, 0.2, 0.2, 0], [14, 8, 6.5, 1], [-18, 7, 6, 1], [-36, 1, 1, 0]], HULL, 0.0, 6)
	_loft([[24, 0.5, 0.5, 6.5], [8, 3.8, 3.6, 7.6], [-14, 0.5, 0.5, 6.5]], LIGHT, 0.0, 4)
	_loft([[2, 0.3, 0.3, 11], [-12, 2.4, 3.6, 11], [-30, 0.3, 0.3, 13]], STRIPE, 0.0, 4)
	for m: float in [-1.0, 1.0]:
		_shard(Vector3(34, 0, 11), Vector3(-26, 0, 14), 4.4, m, STRIPE)
		_shard(Vector3(20, 1, 21), Vector3(-26, 0, 24), 3.6, m, HULL)
		_shard(Vector3(5, 0, 31), Vector3(-24, 0, 34), 2.6, m, STRIPE)
		_plate([Vector2(9, 5), Vector2(0, 33), Vector2(-5, 33), Vector2(-9, 5)], m, 0, 1, DARK)
		_plate([Vector2(-14, 5), Vector2(-17, 24), Vector2(-20, 24), Vector2(-22, 4)], m, 0, 1, DARK)
		_shard(Vector3(2, 2.6, 17), Vector3(-8, 2.6, 18.5), 2, m, LIGHT)


## Fortaleza: proa de ariete, cubierta blindada y baterías pesadas.
func _dromar_cruiser() -> void:
	_box(Vector3(-4, 0, 0), Vector3(66, 13, 18), HULL)
	_loft([[46, 11, 2, -1], [38, 16, 5, -1], [28, 14, 6, -1]], STRIPE, 0.0, 4)
	_box(Vector3(-14, 9, 0), Vector3(22, 6, 12), HULL)
	_box(Vector3(-10, 14, 0), Vector3(9, 5, 9), DARK)
	_box(Vector3(-5.8, 14.6, 0), Vector3(1.4, 1.8, 7.4), LIGHT)
	_turret(20, 8, 0, 4.2)
	_turret(6, 9, 0, 4.2)
	for m: float in [-1.0, 1.0]:
		_box(Vector3(-8, 0, 17 * m), Vector3(48, 11, 13), HULL)
		_box(Vector3(18, 0, 17 * m), Vector3(6, 7, 9), DARK)
		for x: float in [8.0, -8.0, -24.0]:
			_box(Vector3(x, 6, 17 * m), Vector3(10, 1.2, 8), STRIPE)
		_turret(0, 7.4, 17 * m, 2.8)
		_box(Vector3(-10, 0, 24.5 * m), Vector3(30, 7, 3), DARK)
		for e: float in [6.0, 18.0]:
			_loft([[-32, 5.2, 5.2, 0], [-41, 4.6, 4.6, 0]], DARK, e * m, 8)
			_loft([[-40.8, 3.8, 3.8, 0], [-42.4, 3, 3, 0]], LIGHT, e * m, 8)


## Tridente: tres púas largas unidas por un aro de cuchillas.
func _syndar_cruiser() -> void:
	_loft([[50, 0.4, 0.4, 0], [20, 3.4, 2.6, 0], [-4, 6, 4.4, 0], [-24, 5, 3.6, 0], [-31, 3, 2.4, 0]], HULL, 0.0, 6)
	_loft([[8, 1, 0.8, 4], [0, 4.4, 3, 5], [-8, 1, 0.8, 4]], LIGHT, 0.0, 12)
	_loft([[-30, 3.6, 3, 0], [-32.4, 2.6, 2.2, 0]], LIGHT, 0.0, 6)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(42, 11), Vector2(10, 18), Vector2(-24, 18), Vector2(-28, 10), Vector2(4, 9)], m, 0, 2.4, HULL)
		_plate([Vector2(34, 12.4), Vector2(10, 16), Vector2(-18, 16), Vector2(-18, 13)], m, 2.2, 0.8, STRIPE)
		_plate([Vector2(6, 5), Vector2(3, 10), Vector2(-6, 10), Vector2(-4, 5)], m, 0, 1.6, DARK)
		_plate([Vector2(-14, 4), Vector2(-17, 10), Vector2(-24, 10), Vector2(-22, 4)], m, 0, 1.6, DARK)
		_plate([Vector2(8, 18), Vector2(-6, 36), Vector2(-20, 38), Vector2(-9, 18)], m, 0, 1.2, HULL)
		_plate([Vector2(-10, 18), Vector2(-26, 32), Vector2(-42, 33), Vector2(-24, 17)], m, 0, 1.2, STRIPE)
		_loft([[-20, 2.8, 2.6, 0], [-29, 2.8, 2.6, 0]], DARK, 12.0 * m, 6)
		_loft([[-28.8, 2.2, 2, 0], [-30.6, 1.6, 1.4, 0]], LIGHT, 12.0 * m, 6)
		_loft([[39, 0.5, 0.5, 1], [30, 1, 0.9, 2.2], [22, 0.4, 0.4, 2.2]], LIGHT, 12.4 * m, 4)


## Leviatán: cuerpo de ballena, dos pares de aletas y cola partida.
func _oolu_cruiser() -> void:
	_loft([[40, 4, 2.4, 0], [34, 10, 5, 0], [20, 14, 8, 0.8], [0, 14.5, 9, 1], [-16, 10, 6.6, 0.8], [-30, 5, 3.6, 0.4], [-46, 1.4, 1.2, 0]], HULL, 0.0, 16)
	_loft([[24, 1, 1, 8], [12, 4.4, 3, 9.4], [-8, 3.6, 2.8, 9], [-22, 0.6, 0.6, 6]], STRIPE, 0.0, 10)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(24, 11), Vector2(17, 28), Vector2(4, 36), Vector2(-6, 34), Vector2(2, 12)], m, 0.4, 2.4, HULL)
		_plate([Vector2(10, 31), Vector2(-1, 41), Vector2(-14, 40), Vector2(-3, 32)], m, 1, 1.4, STRIPE)
		_plate([Vector2(-8, 10), Vector2(-16, 24), Vector2(-28, 27), Vector2(-22, 8)], m, 0.4, 1.8, HULL)
		_plate([Vector2(-17, 22), Vector2(-24, 30), Vector2(-34, 29), Vector2(-27, 22)], m, 0.8, 1.2, STRIPE)
		_plate([Vector2(-38, 1), Vector2(-46, 12), Vector2(-56, 14), Vector2(-46, 1)], m, 0, 1.2, STRIPE)
		_plate([Vector2(35, 7), Vector2(48, 12), Vector2(46, 16), Vector2(31, 11)], m, 0, 1.4, STRIPE)
		_loft([[33, 0.5, 0.5, 3.6], [29, 2, 1.4, 5.4], [24, 0.5, 0.5, 7]], LIGHT, 7.0 * m, 8)
		for x: float in [14.0, 8.0, 2.0, -4.0]:
			_loft([[x + 1.8, 0.4, 0.4, 5], [x, 1.5, 1, 5.4], [x - 1.8, 0.4, 0.4, 5]], LIGHT, 12.0 * m, 6)
		_loft([[-14, 4.2, 3.4, -0.6], [-25, 3.4, 2.8, -0.6]], DARK, 12.0 * m, 10)
		_loft([[-24.8, 2.8, 2.2, -0.6], [-26.6, 2, 1.6, -0.6]], LIGHT, 12.0 * m, 10)


func _trader() -> void:
	_box(Vector3(-2, 0, 0), Vector3(36, 3, 3), DARK)
	_loft([[23, 2, 1.6, 0], [20, 4.5, 3.6, 0.5], [13, 5, 4.2, 0.8], [11, 4, 3.4, 0.6]], HULL, 0.0, 8)
	_box(Vector3(20, 3, 0), Vector3(1.6, 1.4, 5), LIGHT)
	for x: float in [6.0, -2.0, -10.0]:
		for m: float in [-1.0, 1.0]:
			_box(Vector3(x, 0, 5.2 * m), Vector3(7, 6.4, 7), STRIPE if (x == -2.0) == (m > 0.0) else HULL)
	_box(Vector3(-17, 0, 0), Vector3(6, 6, 13), DARK)
	for m: float in [-1.0, 1.0]:
		_loft([[-19, 2.8, 2.8, 0], [-22, 2.4, 2.4, 0]], DARK, 5.0 * m, 8)
		_loft([[-21.8, 2, 2, 0], [-23, 1.5, 1.5, 0]], LIGHT, 5.0 * m, 8)


## Barcaza minera: tolva ancha, cabina a un costado y dos brazos de perforación.
func _miner() -> void:
	_box(Vector3(-5, 0, 0), Vector3(20, 8, 16), HULL)
	_box(Vector3(-5, 4.6, 0), Vector3(15, 1.6, 11), DARK)
	for x: float in [-10.0, -5.0, 0.0]:
		_box(Vector3(x, 5, 0), Vector3(1.6, 2.2, 13), STRIPE)
	_loft([[13, 1.2, 1, 1], [9, 3, 2.6, 1.5], [3, 3.4, 3, 1.5]], HULL, 0.0, 8)
	_box(Vector3(9.5, 3.8, 0), Vector3(2, 1, 3.4), LIGHT)
	for m: float in [-1.0, 1.0]:
		_box(Vector3(9, 0, 8 * m), Vector3(12, 2, 2), DARK)
		_loft([[23, 0.3, 0.3, 0], [15, 2.4, 2.4, 0], [14, 1.4, 1.4, 0]], STRIPE, 8.0 * m, 6)
		_loft([[-14, 2.6, 2.6, 0], [-17, 2, 2, 0]], DARK, 6.0 * m, 8)
		_loft([[-16.8, 1.7, 1.7, 0], [-17.8, 1.3, 1.3, 0]], LIGHT, 6.0 * m, 8)


## Astillero ancho y sin cañones: cabina al frente, bastidor abierto y pilas de placas a los lados.
func _builder() -> void:
	_loft([[46, 3, 2, 1], [40, 8, 4.5, 1], [28, 9, 5.5, 1], [22, 5, 4, 0]], HULL, 0.0, 8)
	_loft([[43, 3, 1.2, 4.5], [35, 5, 2, 6.5], [31, 3, 1.2, 6.5]], LIGHT, 0.0, 6)
	_box(Vector3(-6, 0, 0), Vector3(66, 7, 8), DARK)
	_loft([[-24, 9, 6, 1], [-32, 13, 7.5, 1], [-43, 12, 7, 1]], HULL, 0.0, 8)
	for x: float in [21.0, -3.0, -27.0]:
		_box(Vector3(x, 1, 0), Vector3(4, 5, 74), HULL)
	for m: float in [-1.0, 1.0]:
		_box(Vector3(-3, 1, 37 * m), Vector3(56, 6, 4), HULL)
		_box(Vector3(-3, 4.5, 37 * m), Vector3(48, 1.5, 2.5), STRIPE)
		_loft([[-24, 4, 4, 0], [-38, 5, 5, 0], [-42, 4, 4, 0]], DARK, 27.0 * m, 8)
		_loft([[-42.5, 4, 4, 0], [-46, 5, 5, 0]], DARK, 9.0 * m, 8)
		_loft([[-46, 4, 4, 0], [-47.5, 3, 3, 0]], LIGHT, 9.0 * m, 8)
		# Dos pilas de placas hexagonales por banda, como las que cierran la esfera.
		for x: float in [9.0, -15.0]:
			for tier: int in 3:
				var plate: Array[Vector2] = []
				for k: int in 6:
					plate.append(Vector2(x, 20.5) + Vector2.from_angle(TAU * k / 6.0) * 12.0)
				_plate(plate, m, 3.0 + tier * 3.2, 0.9, STRIPE if tier == 1 else DARK)
			var top: Array[Vector2] = []
			for k: int in 6:
				top.append(Vector2(x, 20.5) + Vector2.from_angle(TAU * k / 6.0) * 7.0)
			_plate(top, m, 11.2, 0.8, STRIPE)


func _drone() -> void:
	_loft([[12, 0.4, 0.4, 0], [3, 3.2, 2.6, 0], [-6, 2.6, 2.2, 0], [-8, 1.6, 1.4, 0]], HULL, 0.0, 6)
	_loft([[5, 0.4, 0.4, 2], [2, 1.4, 1.2, 2.4], [-1, 0.4, 0.4, 2.2]], LIGHT, 0.0, 6)
	for m: float in [-1.0, 1.0]:
		_plate([Vector2(1, 2), Vector2(6, 9), Vector2(-8, 10), Vector2(-6, 2)], m, 0, 0.8, STRIPE)


# --- Piezas ------------------------------------------------------------------

## Cuerpo por secciones [x, medio ancho, medio alto, altura]; `side` lo desplaza en Z.
func _loft(sections: Array, paint: Vector3, side: float, edges: int) -> void:
	var rings: Array[PackedVector3Array] = []
	var hearts: PackedVector3Array = []
	for s: Array in sections:
		var ring: PackedVector3Array = []
		for k: int in edges:
			var turn := Vector2.from_angle(TAU * (k + 0.5) / edges)
			# Con cuatro lados, la sección llena el rectángulo.
			if edges == 4:
				turn *= sqrt(2.0)
			ring.append(Vector3(s[0], float(s[3]) + turn.y * float(s[2]), side + turn.x * float(s[1])))
		rings.append(ring)
		hearts.append(Vector3(s[0], s[3], side))
	for i: int in rings.size() - 1:
		var heart: Vector3 = (hearts[i] + hearts[i + 1]) / 2.0
		for k: int in edges:
			var n: int = (k + 1) % edges
			_tri(rings[i][k], rings[i][n], rings[i + 1][n], heart, paint)
			_tri(rings[i][k], rings[i + 1][n], rings[i + 1][k], heart, paint)
	var last: int = rings.size() - 1
	for k: int in edges:
		_tri(hearts[0], rings[0][k], rings[0][(k + 1) % edges], hearts[1], paint)
		_tri(hearts[last], rings[last][k], rings[last][(k + 1) % edges], hearts[last - 1], paint)


## Placa con canto biselado sobre un contorno (x, z). `mirror` ±1 elige la banda.
func _plate(outline: Array[Vector2], mirror: float, height: float, thick: float, paint: Vector3) -> void:
	var heart := Vector3(0.0, height, 0.0)
	for p: Vector2 in outline:
		heart += Vector3(p.x, 0.0, p.y * mirror) / outline.size()
	for way: float in [-1.0, 1.0]:
		var lid: Vector3 = heart + Vector3.UP * thick * way
		for i: int in outline.size():
			var a := Vector3(outline[i].x, height, outline[i].y * mirror)
			var next: Vector2 = outline[(i + 1) % outline.size()]
			var b := Vector3(next.x, height, next.y * mirror)
			var inner_a: Vector3 = a.lerp(heart, 0.22) + Vector3.UP * thick * way
			var inner_b: Vector3 = b.lerp(heart, 0.22) + Vector3.UP * thick * way
			_tri(a, b, inner_b, heart, paint)
			_tri(a, inner_b, inner_a, heart, paint)
			_tri(inner_a, inner_b, lid, heart, paint)


## Cristal bipiramidal entre dos puntas.
func _shard(tip: Vector3, tail: Vector3, width: float, mirror: float, paint: Vector3) -> void:
	tip.z *= mirror
	tail.z *= mirror
	var waist: Vector3 = tip.lerp(tail, 0.62)
	for k: int in 5:
		var a: Vector2 = Vector2.from_angle(TAU * k / 5.0) * width
		var b: Vector2 = Vector2.from_angle(TAU * (k + 1) / 5.0) * width
		for end: Vector3 in [tip, tail]:
			_tri(end, waist + Vector3(0.0, a.y, a.x), waist + Vector3(0.0, b.y, b.x), waist, paint)


func _box(center: Vector3, size: Vector3, paint: Vector3) -> void:
	var half: float = size.x / 2.0
	_loft([[center.x + half, size.z * 0.42, size.y * 0.42, center.y], [center.x + half * 0.86, size.z / 2.0, size.y / 2.0, center.y],
		[center.x - half * 0.86, size.z / 2.0, size.y / 2.0, center.y], [center.x - half, size.z * 0.42, size.y * 0.42, center.y]], paint, center.z, 4)


## Triángulo plano que mira hacia fuera de `heart`, con el giro que Godot espera.
func _tri(a: Vector3, b: Vector3, c: Vector3, heart: Vector3, paint: Vector3) -> void:
	var normal: Vector3 = (c - a).cross(b - a)
	if normal.length_squared() < 0.000001:
		return
	if normal.dot((a + b + c) / 3.0 - heart) < 0.0:
		var swap: Vector3 = b
		b = c
		c = swap
		normal = -normal
	for p: Vector3 in [a, b, c]:
		_points.append(p)
		_normals.append(normal.normalized())
		_colors.append(Color(paint.x, paint.y, paint.z))
