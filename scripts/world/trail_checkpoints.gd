extends Node3D

const TerrainData = preload("res://scripts/world/terrain_data.gd")
## Trail checkpoint flag gates, active beacon guidance, and lap/split timer.

const FLAG_OFFSET_X: float = 4.4
const POLE_HEIGHT: float = 4.2
const TRIGGER_RADIUS: float = 7.0
const BEACON_HEIGHT: float = 28.0

var _checkpoints: Array[Transform3D] = []
var _pennant_pivots: Array[Node3D] = []
var _beacon: MeshInstance3D
var _beacon_mat: StandardMaterial3D
var _active_index: int = 0
var _lap: int = 1
var _lap_timer: float = 0.0
var _last_split_time: float = 0.0
var _best_lap_time: float = 0.0
var _anim_time: float = 0.0

func _ready() -> void:
	_checkpoints = TerrainData.get_checkpoint_transforms()
	_build_checkpoint_gates()
	_build_active_beacon()
	_update_beacon_position()
	if not GameEvents.bike_dynamics_updated.is_connected(_on_bike_dynamics_updated):
		GameEvents.bike_dynamics_updated.connect(_on_bike_dynamics_updated)

func _process(delta: float) -> void:
	_lap_timer += delta
	_anim_time += delta
	for i: int in range(_pennant_pivots.size()):
		var pivot: Node3D = _pennant_pivots[i]
		var phase: float = _anim_time * 4.6 + float(i) * 0.9
		pivot.rotation.y = sin(phase) * 0.24 + sin(phase * 1.9) * 0.08
		pivot.rotation.z = cos(phase * 1.3) * 0.06
	if _beacon != null and _beacon_mat != null:
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 3.6)
		_beacon_mat.albedo_color = Color(1.0, 0.78, 0.26, lerpf(0.18, 0.34, pulse))
		var s: float = lerpf(0.92, 1.08, pulse)
		_beacon.scale = Vector3(s, 1.0, s)

func _on_bike_dynamics_updated(
	_front_comp: float,
	_rear_comp: float,
	_steer: float,
	_lean: float,
	_drift: float,
	_braking: bool,
	world_pos: Vector3,
	_heading_rad: float
) -> void:
	if _checkpoints.is_empty():
		return
	var target: Vector3 = _checkpoints[_active_index].origin
	var dx: float = world_pos.x - target.x
	var dz: float = world_pos.z - target.z
	if dx * dx + dz * dz <= TRIGGER_RADIUS * TRIGGER_RADIUS:
		_advance_checkpoint()

func _advance_checkpoint() -> void:
	var total: int = _checkpoints.size()
	if total == 0:
		return
	var split_time: float = _lap_timer - _last_split_time
	_last_split_time = _lap_timer
	var completed_loop: bool = (_active_index == total - 1)
	var next_idx: int = (_active_index + 1) % total
	_active_index = next_idx
	_update_beacon_position()
	GameEvents.checkpoint_reached.emit(next_idx, total, _lap, split_time)
	if completed_loop:
		var lap_time: float = _lap_timer
		if _best_lap_time <= 0.0 or lap_time < _best_lap_time:
			_best_lap_time = lap_time
		GameEvents.lap_completed.emit(_lap, lap_time, _best_lap_time)
		_lap += 1
		_lap_timer = 0.0
		_last_split_time = 0.0

func _build_checkpoint_gates() -> void:
	var pole_mat: StandardMaterial3D = StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.95, 0.96, 0.97)
	pole_mat.roughness = 0.45
	var flag_mat: StandardMaterial3D = StandardMaterial3D.new()
	flag_mat.albedo_color = Color(0.90, 0.14, 0.14)
	flag_mat.roughness = 0.62
	flag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pole_mesh: CylinderMesh = CylinderMesh.new()
	pole_mesh.top_radius = 0.06
	pole_mesh.bottom_radius = 0.08
	pole_mesh.height = POLE_HEIGHT
	pole_mesh.radial_segments = 8
	var flag_mesh: PrismMesh = PrismMesh.new()
	flag_mesh.left_to_right = 0.5
	flag_mesh.size = Vector3(0.75, 1.45, 0.06)
	for i: int in range(_checkpoints.size()):
		var xf: Transform3D = _checkpoints[i]
		var gate: Node3D = Node3D.new()
		gate.name = "Checkpoint_%02d" % i
		add_child(gate)
		for side: float in [-1.0, 1.0]:
			_add_flagpole(gate, xf, side, pole_mesh, flag_mesh, pole_mat, flag_mat)

func _add_flagpole(
	parent: Node3D,
	xf: Transform3D,
	side: float,
	pole_mesh: CylinderMesh,
	flag_mesh: PrismMesh,
	pole_mat: StandardMaterial3D,
	flag_mat: StandardMaterial3D
) -> void:
	var world_xz: Vector3 = xf * Vector3(side * FLAG_OFFSET_X, 0.0, 0.0)
	var ground_y: float = TerrainData.get_height(world_xz.x, world_xz.z)
	var pole_root: Node3D = Node3D.new()
	pole_root.position = Vector3(world_xz.x, ground_y, world_xz.z)
	pole_root.basis = xf.basis
	parent.add_child(pole_root)
	var pole: MeshInstance3D = MeshInstance3D.new()
	pole.mesh = pole_mesh
	pole.material_override = pole_mat
	pole.position = Vector3(0.0, POLE_HEIGHT * 0.5, 0.0)
	pole_root.add_child(pole)
	var pivot: Node3D = Node3D.new()
	pivot.position = Vector3(0.0, POLE_HEIGHT - 0.45, 0.0)
	pole_root.add_child(pivot)
	var pennant: MeshInstance3D = MeshInstance3D.new()
	pennant.mesh = flag_mesh
	pennant.material_override = flag_mat
	pennant.rotation = Vector3(0.0, 0.0, -PI * 0.5 * side)
	pennant.position = Vector3(side * 0.72, 0.0, 0.0)
	pivot.add_child(pennant)
	_pennant_pivots.append(pivot)

func _build_active_beacon() -> void:
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(1.0, 0.78, 0.26, 0.26)
	_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam_mesh: CylinderMesh = CylinderMesh.new()
	beam_mesh.top_radius = 0.48
	beam_mesh.bottom_radius = 1.05
	beam_mesh.height = BEACON_HEIGHT
	beam_mesh.radial_segments = 12
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	_beacon = MeshInstance3D.new()
	_beacon.name = "ActiveCheckpointBeacon"
	_beacon.mesh = beam_mesh
	_beacon.material_override = _beacon_mat
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon)

func _update_beacon_position() -> void:
	if _beacon == null or _checkpoints.is_empty():
		return
	var origin: Vector3 = _checkpoints[_active_index].origin
	_beacon.position = Vector3(origin.x, origin.y + BEACON_HEIGHT * 0.5, origin.z)
