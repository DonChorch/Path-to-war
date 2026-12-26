class_name FleetView
extends Sprite2D
## Naves 3D dibujadas en un visor transparente que coincide píxel a píxel con la cámara 2D.

## Inclinación de los modelos hacia quien mira: deja ver el costado.
const TILT: float = -0.42

var _world: WorldView
var _stage := SubViewport.new()
var _camera := Camera3D.new()
var _models: Dictionary[int, MeshInstance3D] = {}
## Quién ocupa cada modelo: los huecos de drones y cargueros se reutilizan.
var _pilots: Dictionary[int, ShipState] = {}
var _spin: float = 0.0
var _rolls: Dictionary[int, Vector2] = {}
var _rocks: Array[MeshInstance3D] = []
var _stations: Dictionary[int, MeshInstance3D] = {}
## Raza, nivel y color de cada estación: si algo cambia, se rehace.
var _looks: Dictionary[int, Array] = {}


func setup(world: WorldView) -> void:
	_world = world
	_stage.transparent_bg = true
	_stage.own_world_3d = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_stage)
	ShipForge.light(_stage)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.rotation.x = -PI / 2.0
	_camera.far = 400.0
	_stage.add_child(_camera)
	texture = _stage.get_texture()
	for i: int in world.sim.asteroids.size():
		var rock: MeshInstance3D = RockForge.build(i, world.sim.asteroids[i].size)
		_stage.add_child(rock)
		_rocks.append(rock)


static func design_of(ship: ShipState) -> int:
	if ship.trader_of != Rules.NONE:
		return ShipForge.TRADER
	if ship.mission == Rules.Mission.MINE:
		return ShipForge.MINER
	if ship.mission != Rules.Mission.NONE:
		return (ShipForge.CRUISER if ship.flagship == ship.id else ShipForge.ESCORT) + Catalog.RACES.find(ship.race)
	return ShipForge.DRONE if ship.is_drone else Catalog.RACES.find(ship.race)


func refresh(dt: float) -> void:
	_spin += dt * 0.12
	var view: Vector2 = get_viewport_rect().size
	var lens: Camera2D = get_viewport().get_camera_2d()
	var zoom: float = lens.zoom.x if lens != null else 1.0
	position = lens.offset if lens != null else Vector2.ZERO
	_stage.size = get_window().size.max(Vector2i(2, 2))
	scale = view / zoom / Vector2(_stage.size)
	_camera.size = view.y / zoom
	_camera.position = Vector3(position.x, 200.0, position.y)
	var reach: float = view.length() / zoom * 0.5 + 60.0
	for i: int in _rocks.size():
		var spot: Vector2 = _world.to_view(_world.sim.asteroids[i].pos)
		_rocks[i].visible = spot.length() < reach
		# Bajo las naves, girando cada una a su ritmo.
		_rocks[i].position = Vector3(spot.x, -60.0, spot.y)
		_rocks[i].rotate(Vector3(1.0, 0.6, i % 3 - 1.0).normalized(), dt * (0.05 + 0.02 * (i % 5)))
	for p: PlanetState in _world.sim.planets:
		_place_station(p, reach)
	for ship: ShipState in _world.sim.ships:
		var at: Vector2 = _world.to_view(ship.pos)
		var shown: bool = ship.alive and at.length() < reach and (not ship.hidden() or ship.id == _world.sim.me)
		if not shown:
			if _models.has(ship.id):
				_models[ship.id].hide()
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
		(model.material_override as ShaderMaterial).set_shader_parameter(&"ghost", 0.6 if ship.stealth else 0.0)


## Solo se ve en planetas ya explorados, como su emblema.
func _place_station(p: PlanetState, reach: float) -> void:
	var tier: int = p.station() if p.visited & 1 << _world.sim.me else 0
	var room: float = StationForge.RADIUS[tier]
	# Abajo a un costado, distinto en cada planeta: arriba va el emblema.
	var turn: float = PI * (0.12 if p.id % 2 == 0 else 0.88) + 0.12 * sin(p.id * 2.4)
	var at: Vector2 = _world.to_view(p.pos) + Vector2.from_angle(turn) * (p.reach() / WorldView.UNITS + room + 6.0)
	if tier == 0 or at.length() > reach + room:
		if _stations.has(p.id):
			_stations[p.id].hide()
		return
	var look: Array = [Catalog.RACES.find(_world.sim.race_of(p)), tier, _world.planet_color(p)]
	if _looks.get(p.id) != look:
		if _stations.has(p.id):
			_stations[p.id].queue_free()
		_looks[p.id] = look
		_stations[p.id] = StationForge.station(look[0], tier, look[2])
		_stage.add_child(_stations[p.id])
	var node: MeshInstance3D = _stations[p.id]
	node.show()
	# Entre las rocas y las naves, que pasan por encima.
	node.position = Vector3(at.x, -45.0, at.y)
	node.basis = Basis(Vector3.RIGHT, TILT) * Basis(Vector3.UP, _spin + p.id)


func _model(ship: ShipState) -> MeshInstance3D:
	if _pilots.get(ship.id) != ship:
		if _models.has(ship.id):
			_models[ship.id].queue_free()
		_pilots[ship.id] = ship
		_rolls.erase(ship.id)
		_models[ship.id] = ShipForge.build(design_of(ship), Palette.captain(ship.trader_of if ship.trader_of >= 0 else (_world.sim.head_of(ship.side) if ship.is_drone else ship.id)))
		_stage.add_child(_models[ship.id])
	return _models[ship.id]
