class_name FleetView
extends Sprite2D
## Naves 3D dibujadas en un visor transparente que coincide píxel a píxel con la cámara 2D.

## Inclinación de los modelos hacia quien mira: deja ver el costado.
const TILT: float = -0.42
const CLOAK_SHADER: Shader = preload("res://shaders/ship_cloak.gdshader")
## Lado de la distorsión del velo, en radios de escudo.
const CLOAK_SPAN: float = 3.6
## Capa 3D de las naves con velo: las dibuja otro visor, para poder deformarlas.
const CLOAK_LAYER: int = 2
const SHIELD_SHADER: Shader = preload("res://shaders/shield.gdshader")
## Escombros: segundos que duran, y pedazos a la vez.
const WRECK_TIME: float = 45.0
const WRECKS: int = 48
const SHARDS: int = 4

## Luz de cada sol sobre las naves: alcance en píxeles, altura sobre ellas y fuerza.
const SUN_REACH: float = 1000.0
const SUN_HEIGHT: float = 40.0
const SUN_LIGHT: float = 170.0

var _world: WorldView
var _suns: Array[OmniLight3D] = []
## Luz general: cede cerca de un sol, para que mande la de él.
var _key: DirectionalLight3D
var _stage := SubViewport.new()
var _camera := Camera3D.new()
var _models: Dictionary[int, MeshInstance3D] = {}
## Velo de cada nave que lo usa, de 0 (a la vista) a 1 (oculta), y su distorsión.
var _veils: Dictionary[int, float] = {}
var _warps: Dictionary[int, ColorRect] = {}
var _cloaked := SubViewport.new()
var _cloak_eye := Camera3D.new()
## Quién ocupa cada modelo: los huecos de drones y cargueros se reutilizan.
var _pilots: Dictionary[int, ShipState] = {}
var _spin: float = 0.0
var _rolls: Dictionary[int, Vector2] = {}
var _rocks: Array[MeshInstance3D] = []
var _stations: Dictionary[int, MeshInstance3D] = {}
## Raza, nivel y color de cada estación: si algo cambia, se rehace.
var _looks: Dictionary[int, Array] = {}
var _mines: Dictionary[int, MeshInstance3D] = {}
var _shields: Dictionary[int, MeshInstance3D] = {}
## Últimos impactos en cada escudo: dirección, segundos y fuerza.
var _hits: Dictionary[int, PackedVector4Array] = {}
var _bubble := SphereMesh.new()
## Pedazos de naves: `node`, `pos`, `drift`, `pivot`, `base`, `axis`, `spin`, `age`.
var _wrecks: Array[Dictionary] = []


func setup(world: WorldView) -> void:
	_world = world
	_stage.transparent_bg = true
	_stage.own_world_3d = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_stage)
	_key = ShipForge.light(_stage)
	ShipForge.warm()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.rotation.x = -PI / 2.0
	_camera.far = 400.0
	_stage.add_child(_camera)
	_camera.cull_mask = ~CLOAK_LAYER
	_cloaked.transparent_bg = true
	_cloaked.msaa_3d = Viewport.MSAA_4X
	_cloaked.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_cloaked)
	_cloaked.world_3d = _stage.find_world_3d()
	_cloak_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cloak_eye.rotation.x = -PI / 2.0
	_cloak_eye.far = _camera.far
	_cloak_eye.cull_mask = CLOAK_LAYER
	_cloaked.add_child(_cloak_eye)
	texture = _stage.get_texture()
	for i: int in world.sim.suns.size():
		var lamp := OmniLight3D.new()
		lamp.omni_range = SUN_REACH
		lamp.omni_attenuation = 0.6
		lamp.light_color = Palette.color(&"mineral").lerp(Palette.color(&"text"), 0.12)
		lamp.light_specular = 2.0
		_stage.add_child(lamp)
		_suns.append(lamp)
	_bubble.radius = 1.0
	_bubble.height = 2.0
	for i: int in world.sim.asteroids.size():
		var rock: MeshInstance3D = RockForge.build(i, world.sim.asteroids[i].size)
		_stage.add_child(rock)
		_rocks.append(rock)


static func design_of(ship: ShipState) -> int:
	var kind: int = ShipForge.DRONE if ship.is_drone else ShipForge.MOTHER
	if ship.trader_of != Rules.NONE:
		kind = ShipForge.TRADER
	elif ship.mission == Rules.Mission.MINE:
		kind = ShipForge.MINER
	elif ship.mission == Rules.Mission.BUILD and ship.flagship == ship.id:
		kind = ShipForge.BUILDER
	elif ship.mission != Rules.Mission.NONE:
		kind = ShipForge.CRUISER if ship.flagship == ship.id else ShipForge.ESCORT
	return kind + maxi(Catalog.RACES.find(ship.race), 0)


func refresh(dt: float) -> void:
	_spin += dt * Rules.STATION_SPIN
	var view: Vector2 = get_viewport_rect().size
	var lens: Camera2D = get_viewport().get_camera_2d()
	var zoom: float = lens.zoom.x if lens != null else 1.0
	position = lens.offset if lens != null else Vector2.ZERO
	_stage.size = get_window().size.max(Vector2i(2, 2))
	scale = view / zoom / Vector2(_stage.size)
	_camera.size = view.y / zoom
	_camera.position = Vector3(position.x, 200.0, position.y)
	var reach: float = view.length() / zoom * 0.5 + 60.0
	var near: float = 0.0
	for i: int in _suns.size():
		var from: Vector2 = _world.to_view(_world.sim.suns[i])
		var shine: float = _world.sunshine(i)
		_suns[i].visible = from.length() < reach + SUN_REACH
		_suns[i].position = Vector3(from.x, SUN_HEIGHT, from.y)
		_suns[i].light_energy = SUN_LIGHT * shine * (1.0 + 0.05 * sin(_spin * 9.0 + i))
		near = maxf(near, shine * (1.0 - smoothstep(250.0, SUN_REACH, from.length())))
	_key.light_energy = ShipForge.KEY_LIGHT * (1.0 - 0.75 * near)
	for i: int in _rocks.size():
		var spot: Vector2 = _world.to_view(_world.sim.asteroids[i].pos)
		_rocks[i].visible = spot.length() < reach
		# Bajo las naves, girando cada una a su ritmo.
		_rocks[i].position = Vector3(spot.x, -60.0, spot.y)
		_rocks[i].rotate(Vector3(1.0, 0.6, i % 3 - 1.0).normalized(), dt * (0.05 + 0.02 * (i % 5)))
	for p: PlanetState in _world.sim.planets:
		_place_station(p, reach)
	_place_mines(reach)
	var veiled: bool = false
	for ship: ShipState in _world.sim.ships:
		var at: Vector2 = _world.to_view(ship.pos)
		_track_veil(ship, dt)
		var shown: bool = ship.alive and at.length() < reach and _world.sim.ships[_world.sim.me].sees(ship)
		if not shown:
			if _models.has(ship.id):
				_models[ship.id].hide()
			if _shields.has(ship.id):
				_shields[ship.id].hide()
			if _warps.has(ship.id):
				_warps[ship.id].hide()
			continue
		var model: MeshInstance3D = _model(ship)
		model.show()
		# (giro anterior, alabeo): se inclina hacia donde vira.
		var roll: Vector2 = _rolls.get(ship.id, Vector2(ship.heading, 0.0))
		if dt > 0.0:
			var lean: float = clampf(angle_difference(roll.x, ship.heading) / dt * 0.22, -0.75, 0.75)
			roll = Vector2(ship.heading, lerpf(roll.y, lean, 1.0 - exp(-7.0 * dt)))
		_rolls[ship.id] = roll
		model.position = Vector3(at.x, 0.0, at.y)
		model.basis = Basis(Vector3.RIGHT, TILT) * Basis(Vector3.UP, -ship.heading) * Basis(Vector3.RIGHT, roll.y)
		veiled = _place_warp(ship, model, at) or veiled
		(model.material_override as ShaderMaterial).set_shader_parameter(&"sick", WorldView.sickness(ship))
		_place_shield(ship, model, dt)
	_cloaked.render_target_update_mode = SubViewport.UPDATE_ALWAYS if veiled else SubViewport.UPDATE_DISABLED
	if veiled:
		_cloaked.size = _stage.size
		_cloak_eye.size = _camera.size
		_cloak_eye.position = _camera.position
	_drift_wrecks(dt, reach)


## Cuánto la tapa el velo, de 0 a 1.
func veil(ship: ShipState) -> float:
	return _veils.get(ship.id, 0.0)


## ¿La distingue quien mira aunque esté oculta? La propia, o una dentro de su detector.
func known(ship: ShipState) -> bool:
	var me: ShipState = _world.sim.ships[_world.sim.me]
	return ship == me or me.spots(ship.pos)


## Velo que sigue a `now` tras `dt` segundos. Oculta para las reglas, oculta en pantalla.
static func next_veil(now: float, ship: ShipState, dt: float) -> float:
	return 1.0 if ship.hidden() else move_toward(now, float(ship.stealth), dt / Rules.STEALTH_SHIFT)


## Sigue a la nave aunque no se la vea: al reaparecer, la transición arranca desde oculta.
func _track_veil(ship: ShipState, dt: float) -> void:
	if not ship.alive:
		_veils.erase(ship.id)
	elif ship.stealth or _veils.has(ship.id):
		_veils[ship.id] = next_veil(veil(ship), ship, dt)
		if _veils[ship.id] == 0.0 and not ship.stealth:
			_veils.erase(ship.id)


## Distorsión sobre una nave con velo. Devuelve si la hay.
func _place_warp(ship: ShipState, model: MeshInstance3D, at: Vector2) -> bool:
	var on: bool = _veils.has(ship.id)
	model.layers = CLOAK_LAYER if on else 1
	if not on:
		if _warps.has(ship.id):
			_warps[ship.id].hide()
		return false
	if not _warps.has(ship.id):
		var glass := ShaderMaterial.new()
		glass.shader = CLOAK_SHADER
		glass.set_shader_parameter(&"hull", _cloaked.get_texture())
		glass.set_shader_parameter(&"tint", Palette.color(&"shield"))
		glass.set_shader_parameter(&"spark", Palette.color(&"text"))
		var warp := ColorRect.new()
		warp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		warp.material = glass
		_world.warps.add_child(warp)
		_warps[ship.id] = warp
	var rect: ColorRect = _warps[ship.id]
	rect.show()
	rect.size = Vector2.ONE * shield_radius(ship) * CLOAK_SPAN
	rect.position = at - rect.size / 2.0
	var look: ShaderMaterial = rect.material
	look.set_shader_parameter(&"veil", veil(ship))
	look.set_shader_parameter(&"known", float(known(ship)))
	look.set_shader_parameter(&"heading", ship.heading)
	look.set_shader_parameter(&"glare", Settings.shake)
	return true


## Burbuja a la medida del casco.
func _place_shield(ship: ShipState, model: MeshInstance3D, dt: float) -> void:
	var layers: int = _world.sim.effective_layers(ship)
	var hits: PackedVector4Array = _hits.get(ship.id, PackedVector4Array())
	for i: int in hits.size():
		hits[i].z += dt
		if hits[i].z > 1.5:
			hits[i].w = 0.0
	_hits[ship.id] = hits
	if not _shields.has(ship.id):
		if layers == 0:
			return
		var paint := ShaderMaterial.new()
		paint.shader = SHIELD_SHADER
		paint.set_shader_parameter(&"tint", Palette.color(&"shield"))
		paint.set_shader_parameter(&"spark", Palette.color(&"text"))
		var bubble := MeshInstance3D.new()
		bubble.mesh = _bubble
		bubble.material_override = paint
		_stage.add_child(bubble)
		_shields[ship.id] = bubble
	var node: MeshInstance3D = _shields[ship.id]
	# Al caer la última capa, la burbuja sigue un instante para mostrar el golpe.
	var struck: bool = false
	for hit: Vector4 in hits:
		struck = struck or (hit.w > 0.0 and hit.z < 0.5)
	node.visible = layers > 0 or struck
	if not node.visible:
		return
	var box: AABB = model.mesh.get_aabb()
	var long: float = shield_radius(ship)
	# Casi redonda, aunque la nave sea angosta.
	var size := Vector3(long, 12.0, maxf(box.size.z * 0.62 + 6.0, long * 0.94))
	node.position = model.position
	node.basis = Basis(Vector3.UP, -ship.heading) * Basis.from_scale(size)
	var look: ShaderMaterial = node.material_override
	look.set_shader_parameter(&"layers", layers)
	look.set_shader_parameter(&"left", ship.shield_pool / Rules.SHIELD_POOL)
	look.set_shader_parameter(&"power", 0.0 if layers == 0 else (0.35 if ship.stealth else minf(_world.sim.shelter(ship), 2.0)))
	hits = hits.duplicate()
	hits.resize(4)
	look.set_shader_parameter(&"hits", hits)


func shield_radius(ship: ShipState) -> float:
	return _model(ship).mesh.get_aabb().size.x * 0.62 + 6.0


## El escudo ondula desde el lado de `from`.
func strike(ship: ShipState, from: Vector2, damage: int) -> void:
	var way: Vector2 = Rules.delta(ship.pos, from).normalized().rotated(-ship.heading)
	var hits: PackedVector4Array = _hits.get(ship.id, PackedVector4Array())
	if hits.size() >= 4:
		hits.remove_at(0)
	hits.append(Vector4(way.x, way.y, 0.0, clampf(0.5 + damage / 500.0, 0.5, 1.2)))
	_hits[ship.id] = hits


## Parte el casco en pedazos que quedan a la deriva.
func wreck(ship: ShipState) -> void:
	var whole: MeshInstance3D = _model(ship)
	var box: AABB = whole.mesh.get_aabb()
	var facing := Basis(Vector3.RIGHT, TILT) * Basis(Vector3.UP, -ship.heading)
	var cuts: PackedVector2Array = []
	for i: int in SHARDS:
		# Repartidos a lo largo del casco, alternando banda.
		cuts.append(Vector2(box.position.x + box.size.x * (i + randf_range(0.25, 0.75)) / SHARDS, box.get_center().z + box.size.z * randf_range(0.05, 0.3) * (1.0 if i % 2 else -1.0)))
	for i: int in SHARDS:
		var piece := MeshInstance3D.new()
		piece.mesh = whole.mesh
		var paint: ShaderMaterial = whole.material_override.duplicate()
		paint.set_shader_parameter(&"shard", i)
		paint.set_shader_parameter(&"cuts", cuts)
		paint.set_shader_parameter(&"molten", Palette.color(&"rival_e"))
		paint.set_shader_parameter(&"ghost", 0.0)
		piece.material_override = paint
		_stage.add_child(piece)
		var pivot := Vector3(cuts[i].x, 0.0, cuts[i].y)
		var out: Vector3 = facing * pivot
		var push: Vector2 = (Vector2(out.x, out.z).normalized() + Vector2.from_angle(randf() * TAU) * 0.4) * randf_range(9.0, 26.0)
		_wrecks.append({
			"node": piece, "pos": ship.pos, "drift": push * WorldView.UNITS + ship.vel.limit_length(400.0) * 0.3, "pivot": pivot, "base": facing,
			"axis": Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.4).normalized(), "spin": randf_range(0.2, 0.8), "age": 0.0,
		})
	while _wrecks.size() > WRECKS:
		(_wrecks.pop_front()["node"] as MeshInstance3D).queue_free()


func _drift_wrecks(dt: float, reach: float) -> void:
	for bit: Dictionary in _wrecks:
		bit["age"] += dt
		var age: float = bit["age"]
		var node: MeshInstance3D = bit["node"]
		if age >= WRECK_TIME:
			node.queue_free()
			continue
		# Salen despedidos y casi se frenan: quedan flotando cerca.
		var drift: Vector2 = bit["drift"]
		bit["pos"] = Rules.wrap_pos(Vector2(bit["pos"]) + drift * dt * (0.06 + 2.0 * exp(-age * 1.6)))
		var at: Vector2 = _world.to_view(bit["pos"])
		node.visible = at.length() < reach
		if not node.visible:
			continue
		var base: Basis = bit["base"]
		var pivot: Vector3 = bit["pivot"]
		var turned: Basis = Basis(bit["axis"], float(bit["spin"]) * (age + 1.5 * (1.0 - exp(-age * 2.0)))) * base
		node.transform = Transform3D(turned, Vector3(at.x, -25.0, at.y) + base * pivot - turned * pivot)
		var paint: ShaderMaterial = node.material_override
		paint.set_shader_parameter(&"heat", exp(-age * 0.16))
		paint.set_shader_parameter(&"ghost", clampf((age - WRECK_TIME + 4.0) / 4.0, 0.0, 1.0))
	_wrecks = _wrecks.filter(func(bit: Dictionary) -> bool: return bit["age"] < WRECK_TIME)


## Solo se ve en planetas ya explorados, como su emblema.
func _place_station(p: PlanetState, reach: float) -> void:
	var tier: int = p.station() if p.visited & 1 << _world.sim.me else 0
	var at: Vector2 = _world.to_view(p.station_pos())
	if tier == 0 or at.length() > reach + Rules.STATION_SIZE[tier] / WorldView.UNITS:
		if _stations.has(p.id):
			_stations[p.id].hide()
		return
	var look: Array = [Catalog.RACES.find(_world.sim.race_of(p)), tier, _world.planet_color(p)]
	if _looks.get(p.id) != look:
		if _stations.has(p.id):
			_stations[p.id].queue_free()
		_looks[p.id] = look
		_stations[p.id] = ShipForge.build(ShipForge.STATION + tier * ShipForge.TIER + look[0], look[2])
		_stage.add_child(_stations[p.id])
	var node: MeshInstance3D = _stations[p.id]
	node.show()
	# Entre las rocas y las naves, que pasan por encima.
	node.position = Vector3(at.x, -45.0, at.y)
	node.basis = Basis(Vector3.RIGHT, TILT) * Basis(Vector3.UP, _spin + p.id)


## Minas a la vista, con el modelo de la raza que las puso. Las ajenas camufladas no aparecen.
func _place_mines(reach: float) -> void:
	var seen: Dictionary[int, bool] = {}
	for shot: ShotState in _world.sim.shots:
		var at: Vector2 = _world.to_view(shot.pos)
		if shot.weapon != Rules.Weapon.MINE or at.length() > reach or _world.cloaked(shot):
			continue
		seen[shot.id] = true
		if not _mines.has(shot.id):
			var race: RaceDef = _world.sim.ships[shot.owner].race if shot.owner >= 0 and shot.owner < _world.sim.ships.size() else null
			_mines[shot.id] = ShipForge.build(ShipForge.MINE + maxi(Catalog.RACES.find(race), 0), _world.shot_color(shot))
			_stage.add_child(_mines[shot.id])
		_mines[shot.id].position = Vector3(at.x, -30.0, at.y)
		_mines[shot.id].basis = Basis(Vector3.RIGHT, TILT) * Basis(Vector3.UP, _spin * 2.0 + shot.id)
	for id: int in _mines.keys():
		if not seen.has(id):
			_mines[id].queue_free()
			_mines.erase(id)


func _model(ship: ShipState) -> MeshInstance3D:
	if _pilots.get(ship.id) != ship:
		if _models.has(ship.id):
			_models[ship.id].queue_free()
		_pilots[ship.id] = ship
		_rolls.erase(ship.id)
		_models[ship.id] = ShipForge.build(design_of(ship), Palette.captain(ship.trader_of if ship.trader_of >= 0 else (_world.sim.head_of(ship.side) if ship.is_drone else ship.id)))
		_stage.add_child(_models[ship.id])
	return _models[ship.id]
