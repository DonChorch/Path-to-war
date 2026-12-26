class_name StationForge
extends ShipForge
## Estaciones orbitales: una por raza y nivel. Cada nivel conserva el anterior y le suma estructura.
## Vistas desde arriba y girando sobre Y. Mismas medidas y materiales que las naves.

## Radio de cada nivel, en píxeles con zoom 1.
const RADIUS: PackedFloat32Array = [0.0, 18.0, 28.0, 42.0]

static var _stations: Dictionary[Vector2i, ArrayMesh] = {}


## `tier` de 1 a `Rules.STATION_TIERS`.
static func station(race: int, tier: int, accent: Color) -> MeshInstance3D:
	var key := Vector2i(race, tier)
	if not _stations.has(key):
		_stations[key] = StationForge.new()._raise(race, tier)
	return dress(_stations[key], accent)


func _raise(race: int, tier: int) -> ArrayMesh:
	match race:
		0: _terran_station(tier)
		1: _krath_station(tier)
		2: _veyl_station(tier)
		3: _dromar_station(tier)
		4: _syndar_station(tier)
		_: _oolu_station(tier)
	return _mesh()


## Rueda clásica: eje con paneles solares, luego un anillo habitado y al final el astillero.
func _terran_station(tier: int) -> void:
	_lathe([[-9, 2], [-6, 5], [4, 5.4], [7, 3.6], [8, 3.4]], 12, HULL)
	_lathe([[7.8, 2.6], [9.4, 1.8]], 12, LIGHT)
	_around(2, func() -> void:
		_box(Vector3(10, 0, 0), Vector3(14, 1.6, 1.6), DARK)
		for z: float in [-4.6, 4.6]:
			_box(Vector3(12.5, 0.6, z), Vector3(9, 0.7, 7.4), STRIPE))
	if tier < 2:
		return
	_hoop(23, 3.2, 2.6, 0, 36, HULL)
	_hoop(23, 1.1, 0.7, 2.4, 36, LIGHT)
	_around(2, func() -> void: _box(Vector3(13, 0, 0), Vector3(18, 2.4, 2.4), HULL), PI / 2.0)
	_around(8, func() -> void: _box(Vector3(23, 0.4, 0), Vector3(7.4, 5.4, 3), DARK), PI / 8.0)
	if tier < 3:
		return
	_hoop(35, 1.8, 2.2, -1, 48, DARK)
	_around(6, func() -> void:
		_box(Vector3(30, -0.6, 0), Vector3(8, 1.8, 2), DARK)
		_box(Vector3(36, 0, 0), Vector3(9, 5, 8), HULL)
		_box(Vector3(36, 2.8, 0), Vector3(5, 0.8, 8.4), STRIPE)
		_box(Vector3(41, 0, 0), Vector3(1.4, 1.6, 5), LIGHT), PI / 6.0)
	_lathe([[7, 6.4], [8.6, 7], [10, 5.4]], 12, STRIPE)
	_lathe([[9.8, 4], [12.5, 2.6]], 12, LIGHT)


## Colmena: capullo segmentado, garras curvas y, al final, una corona de mandíbulas con crías.
func _krath_station(tier: int) -> void:
	_lathe([[-6, 3], [-2, 8], [2, 8.6], [4, 6]], 8, HULL)
	_lathe([[3.6, 6.6], [6, 5.6], [9, 2.4]], 8, STRIPE)
	_lathe([[8.6, 2], [10.6, 0.6]], 8, LIGHT)
	_around(5, func() -> void:
		_plate([Vector2(6, -3), Vector2(13, -3.4), Vector2(18, 2.6), Vector2(11, 1.4), Vector2(6, 3)], 1.0, 1, 1.5, DARK)
		_plate([Vector2(12, -2.4), Vector2(18.5, 3.2), Vector2(12.5, 0.4)], 1.0, 2, 1, STRIPE))
	if tier < 2:
		return
	_around(5, func() -> void:
		_loft([[23, 1, 1, 0], [20, 4, 3.2, 0.4], [15, 4.6, 3.6, 0.6], [11, 2, 2, 0.4]], HULL, 0.0, 8)
		_loft([[20, 0.8, 0.8, 3.4], [17.5, 2, 1.4, 4], [14.5, 0.8, 0.8, 3.6]], LIGHT, 0.0, 6)
		_plate([Vector2(18, 3), Vector2(25, 5.6), Vector2(28, 12), Vector2(22, 8.4)], 1.0, 0.6, 1.2, STRIPE), PI / 5.0)
	if tier < 3:
		return
	_around(5, func() -> void:
		_hoop(32, 2.8, 2.6, 0, 10, HULL, TAU * 0.15)
		_plate([Vector2(29, 10), Vector2(27, 17), Vector2(37, 24), Vector2(33, 14)], 1.0, 0.8, 1.6, DARK)
		_plate([Vector2(33, -3), Vector2(38, 2), Vector2(42, 10), Vector2(35, 5)], 1.0, 1.4, 1.4, STRIPE)
		_plate([Vector2(12, -2), Vector2(31, -1.6), Vector2(31, 1.6), Vector2(12, 2)], 1.0, -1, 1, DARK)
		_loft([[36, 0.6, 0.6, 2.4], [33, 2.4, 2, 3], [30, 0.6, 0.6, 2.4]], LIGHT, 0.0, 8))


## Cristales en torno a una aguja encendida; los niveles suman órbitas de esquirlas sueltas.
func _veyl_station(tier: int) -> void:
	_lathe([[-12, 0.3], [0, 6], [14, 0.3]], 6, HULL)
	_around(6, func() -> void: _shard(Vector3(17.5, 0, 0), Vector3(5, 0, 0), 2.4, 1.0, STRIPE))
	_around(3, func() -> void: _shard(Vector3(10, 5, 0), Vector3(2, 6, 0), 1.7, 1.0, LIGHT), PI / 6.0)
	if tier < 2:
		return
	_hoop(17, 0.7, 0.7, 0, 36, DARK)
	_around(6, func() -> void:
		_shard(Vector3(28, 0, 0), Vector3(12, 0, 0), 3.4, 1.0, HULL)
		_shard(Vector3(20, 2.6, 0), Vector3(14, 2.6, 0), 1.2, 1.0, LIGHT), PI / 6.0)
	if tier < 3:
		return
	_hoop(31, 0.8, 0.8, 0, 48, DARK)
	_around(6, func() -> void:
		_shard(Vector3(42, 0, 0), Vector3(20, 0, 0), 3.8, 1.0, STRIPE)
		_shard(Vector3(35, 0, 7), Vector3(26, 0, 6), 2, 1.0, HULL)
		_shard(Vector3(35, 0, -7), Vector3(26, 0, -6), 2, 1.0, HULL))
	_around(12, func() -> void: _shard(Vector3(33.5, 1.4, 0), Vector3(28.5, 1.4, 0), 1.2, 1.0, LIGHT), PI / 12.0)
	_lathe([[2, 4.6], [9, 3], [19, 0.3]], 6, LIGHT)


## Fortaleza por bloques: torre blindada, muelles en cruz y muralla con baterías.
func _dromar_station(tier: int) -> void:
	_box(Vector3.ZERO, Vector3(17, 10, 17), HULL)
	_box(Vector3(0, 6, 0), Vector3(11, 4, 11), DARK)
	_box(Vector3(0, 8.6, 0), Vector3(5, 1.6, 5), LIGHT)
	_around(4, func() -> void:
		_box(Vector3(11.5, 0, 0), Vector3(8, 6, 9), DARK)
		_box(Vector3(12, 3.4, 0), Vector3(5, 1, 6.4), STRIPE))
	if tier < 2:
		return
	_around(4, func() -> void:
		_box(Vector3(17, 0, 0), Vector3(6, 4, 4), DARK)
		for z: float in [-5.4, 5.4]:
			_box(Vector3(22, 0, z), Vector3(10, 8, 9.4), HULL)
			_box(Vector3(22, 4.4, z), Vector3(6.4, 0.9, 6), STRIPE)
		_box(Vector3(27.4, 0, 0), Vector3(1.4, 2, 12), LIGHT))
	if tier < 3:
		return
	_around(4, func() -> void:
		_box(Vector3(34, 0, 0), Vector3(7, 8, 46), HULL)
		_box(Vector3(34, 4.6, 0), Vector3(3.6, 1.2, 38), STRIPE)
		_box(Vector3(29.5, 0, 0), Vector3(5, 5, 9), DARK)
		_box(Vector3(38, 0.6, 0), Vector3(1.2, 2, 16), LIGHT))
	_around(4, func() -> void:
		_box(Vector3(41, 0, 0), Vector3(13, 10, 13), DARK)
		_turret(41, 7, 0, 3.4), PI / 4.0)


## Geometría exacta: núcleo hexagonal, tres cuchillas y aros partidos.
func _syndar_station(tier: int) -> void:
	_lathe([[-4, 4], [-1, 8], [2, 8], [4, 4.6]], 6, DARK)
	_lathe([[3.8, 4], [6, 2.6]], 6, LIGHT)
	_around(3, func() -> void:
		_plate([Vector2(18, 0), Vector2(9, 4.4), Vector2(5, 4.4), Vector2(5, -4.4), Vector2(9, -4.4)], 1.0, 0, 1.6, HULL)
		_plate([Vector2(16, 0), Vector2(9.4, 1.6), Vector2(9.4, -1.6)], 1.0, 1.4, 0.7, STRIPE), PI / 6.0)
	if tier < 2:
		return
	_around(3, func() -> void:
		_hoop(20, 2.2, 1.4, 0, 8, HULL, TAU * 0.24)
		_hoop(20, 0.7, 0.6, 1.3, 8, STRIPE, TAU * 0.22)
		_plate([Vector2(28, 0), Vector2(20, 3), Vector2(8, 1.4), Vector2(8, -1.4), Vector2(20, -3)], 1.0, 0, 1.2, DARK)
		_loft([[25, 0.4, 0.4, 1], [21, 1, 0.8, 1.6], [16, 0.4, 0.4, 1.2]], LIGHT, 0.0, 6), -PI / 6.0)
	if tier < 3:
		return
	_around(6, func() -> void:
		_hoop(33, 2.4, 1.6, 0, 6, HULL, TAU * 0.12)
		_hoop(33, 0.8, 0.6, 1.5, 6, STRIPE, TAU * 0.1), PI / 6.0)
	_around(3, func() -> void:
		_plate([Vector2(43, 0), Vector2(31, 4.4), Vector2(17, 2.4), Vector2(17, -2.4), Vector2(31, -4.4)], 1.0, 0, 2, HULL)
		_plate([Vector2(40, 0), Vector2(31, 2), Vector2(24, 0), Vector2(31, -2)], 1.0, 1.8, 0.8, STRIPE)
		for m: float in [-1.0, 1.0]:
			_shard(Vector3(41, 0, 9 * m), Vector3(27, 0, 7 * m), 1.6, 1.0, DARK), PI / 6.0)
	_around(3, func() -> void: _loft([[36, 0.4, 0.4, 0.6], [33, 1.5, 1.2, 1.6], [30, 0.4, 0.4, 0.6]], LIGHT, 0.0, 6), -PI / 6.0)


## Medusa: campana luminosa, pétalos curvos y un atolón de burbujas.
func _oolu_station(tier: int) -> void:
	_lathe([[-3, 5], [0, 9.6], [3, 8.6], [6, 5.6], [7.4, 2]], 18, HULL)
	_lathe([[7, 2.6], [8.6, 1.8], [9.4, 0.5]], 14, LIGHT)
	_around(6, func() -> void:
		_plate([Vector2(8, -2.4), Vector2(13, -2.8), Vector2(18, 1.6), Vector2(13, 2.6), Vector2(8, 2.4)], 1.0, -0.6, 1.2, STRIPE)
		_loft([[8.4, 0.3, 0.3, 3], [7, 0.9, 0.7, 4], [5.6, 0.3, 0.3, 5.4]], LIGHT, 0.0, 8))
	if tier < 2:
		return
	_around(6, func() -> void:
		_plate([Vector2(9, -4), Vector2(18, -6), Vector2(26, -1), Vector2(28, 6), Vector2(20, 5), Vector2(10, 3)], 1.0, -1.6, 1.8, HULL)
		_plate([Vector2(20, -3.4), Vector2(26, 0), Vector2(27.6, 5.6), Vector2(22, 2.4)], 1.0, 0, 1, STRIPE)
		_loft([[20, 0.4, 0.4, 0.4], [17, 1.6, 1, 0.8], [14, 0.4, 0.4, 0.6]], LIGHT, -0.8, 8), PI / 6.0)
	if tier < 3:
		return
	_hoop(34, 1.6, 1.4, -1, 54, HULL)
	_around(6, func() -> void:
		_loft([[40, 1.4, 1, 0], [38, 4.6, 3.4, 0], [34, 6, 4.6, 0], [30, 4.6, 3.4, 0], [28, 1.4, 1, 0]], HULL, 0.0, 14)
		_loft([[37, 0.6, 0.6, 3.6], [34, 2.8, 1.8, 4.2], [31, 0.6, 0.6, 3.6]], LIGHT, 0.0, 12)
		_plate([Vector2(37, 4), Vector2(42, 8), Vector2(40, 15), Vector2(35, 9)], 1.0, 0, 1, STRIPE))
	_around(6, func() -> void: _loft([[36, 0.5, 0.5, 0], [34, 2.2, 1.8, 0.4], [32, 0.5, 0.5, 0]], STRIPE, 0.0, 10), PI / 6.0)


# --- Piezas ------------------------------------------------------------------

## Repite `piece`, dibujada hacia +X, `count` veces alrededor del eje.
func _around(count: int, piece: Callable, turn: float = 0.0) -> void:
	for i: int in count:
		var from: int = _points.size()
		piece.call()
		var spin := Basis(Vector3.UP, turn + TAU * i / count)
		for k: int in range(from, _points.size()):
			_points[k] = spin * _points[k]
			_normals[k] = spin * _normals[k]


## Cuerpo de torno sobre el eje vertical, por secciones [altura, radio].
func _lathe(sections: Array, edges: int, paint: Vector3) -> void:
	for i: int in sections.size() - 1:
		var low := Vector3(0.0, sections[i][0], 0.0)
		var high := Vector3(0.0, sections[i + 1][0], 0.0)
		for k: int in edges:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / edges)
			var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / edges)
			var wide: float = sections[i][1]
			var tight: float = sections[i + 1][1]
			_tri(low + a * wide, low + b * wide, high + b * tight, (low + high) / 2.0, paint)
			_tri(low + a * wide, high + b * tight, high + a * tight, (low + high) / 2.0, paint)
			if i == 0:
				_tri(low, low + a * wide, low + b * wide, high, paint)
			if i == sections.size() - 2:
				_tri(high, high + a * tight, high + b * tight, low, paint)


## Aro de sección hexagonal, o un arco de él que empieza en +X.
func _hoop(radius: float, wide: float, tall: float, height: float, edges: int, paint: Vector3, arc: float = TAU) -> void:
	var rings: Array[PackedVector3Array] = []
	var hearts: PackedVector3Array = []
	for i: int in edges + 1:
		var out := Vector3.RIGHT.rotated(Vector3.UP, arc * i / edges)
		var heart: Vector3 = out * radius + Vector3.UP * height
		var ring: PackedVector3Array = []
		for k: int in 6:
			var turn := Vector2.from_angle(TAU * k / 6.0)
			ring.append(heart + out * turn.x * wide + Vector3.UP * turn.y * tall)
		rings.append(ring)
		hearts.append(heart)
	for i: int in edges:
		var heart: Vector3 = (hearts[i] + hearts[i + 1]) / 2.0
		for k: int in 6:
			var n: int = (k + 1) % 6
			_tri(rings[i][k], rings[i][n], rings[i + 1][n], heart, paint)
			_tri(rings[i][k], rings[i + 1][n], rings[i + 1][k], heart, paint)
	if arc < TAU:
		for k: int in 6:
			_tri(hearts[0], rings[0][k], rings[0][(k + 1) % 6], hearts[1], paint)
			_tri(hearts[edges], rings[edges][k], rings[edges][(k + 1) % 6], hearts[edges - 1], paint)
