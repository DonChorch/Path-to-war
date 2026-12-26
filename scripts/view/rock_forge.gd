class_name RockForge
extends RefCounted
## Asteroides: esferas deformadas con ruido, cráteres y vetas de mineral. Medidas como en `ShipForge`.

const VARIANTS: int = 5
const RINGS: int = 28

static var _made: Dictionary[int, ArrayMesh] = {}


static func build(index: int, size: float) -> MeshInstance3D:
	var kind: int = index % VARIANTS
	if not _made.has(kind):
		_made[kind] = _forge(kind)
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.roughness = 0.95
	var node := MeshInstance3D.new()
	node.mesh = _made[kind]
	node.material_override = stone
	node.scale = Vector3.ONE * lerpf(13.0, 27.0, size / Rules.ASTEROID_MAX)
	node.rotation = Vector3(index * 1.7, index * 2.3, index)
	return node


static func _forge(kind: int) -> ArrayMesh:
	var lumps := FastNoiseLite.new()
	lumps.seed = kind * 31 + 7
	lumps.frequency = 0.9
	var grit := FastNoiseLite.new()
	grit.seed = kind + 90
	grit.frequency = 3.5
	var rng := RandomNumberGenerator.new()
	rng.seed = kind + 400
	var craters: Array[Vector4] = []
	for _i: int in 9:
		var way := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		craters.append(Vector4(way.x, way.y, way.z, rng.randf_range(0.18, 0.5)))
	var stretch := Vector3(1.0, rng.randf_range(0.65, 0.9), rng.randf_range(0.6, 0.85))
	var dark: Color = Palette.color(&"dust").lerp(Palette.color(&"hull_dark"), 0.6)
	var pale: Color = Palette.color(&"hull").lerp(Palette.color(&"dust"), 0.45)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in RINGS + 1:
		for step: int in RINGS * 2 + 1:
			var tilt: float = PI * ring / RINGS
			var turn: float = TAU * (step % (RINGS * 2)) / (RINGS * 2)
			var way := Vector3(sin(tilt) * cos(turn), cos(tilt), sin(tilt) * sin(turn))
			var height: float = 1.0 + lumps.get_noise_3dv(way) * 0.55 + grit.get_noise_3dv(way) * 0.07
			var shade: float = 0.5 + grit.get_noise_3dv(way * 2.0) * 0.7
			for c: Vector4 in craters:
				var near: float = way.distance_to(Vector3(c.x, c.y, c.z)) / c.w
				height += -0.14 * c.w * 2.0 * (1.0 - smoothstep(0.5, 0.95, near)) + 0.05 * exp(-pow((near - 1.05) * 6.0, 2.0))
				shade -= 0.25 * (1.0 - smoothstep(0.4, 0.9, near))
			var paint: Color = dark.lerp(pale, clampf(shade, 0.0, 1.0))
			# Vetas: donde el ruido pasa por cero.
			paint = paint.lerp(Palette.color(&"mineral"), 0.55 * (1.0 - smoothstep(0.0, 0.05, absf(lumps.get_noise_3dv(way * 1.7 + Vector3.ONE * 5.0)))))
			tool.set_color(paint)
			tool.set_smooth_group(0)
			tool.add_vertex(way * height * stretch)
	for ring: int in RINGS:
		for step: int in RINGS * 2:
			var a: int = ring * (RINGS * 2 + 1) + step
			var b: int = a + RINGS * 2 + 1
			for corner: int in [a, a + 1, b, a + 1, b + 1, b]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()
