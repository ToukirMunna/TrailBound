extends Node3D

## Generates the Tier 1 stylized low-poly test playground with hills, flush wedge ramps, and trees.

var _grass_mat: StandardMaterial3D
var _dirt_mat: StandardMaterial3D
var _wood_mat: StandardMaterial3D
var _leaf_mat: StandardMaterial3D


func _ready() -> void:
	_init_materials()
	_build_ground()
	_build_trail_and_ramps()
	_build_hills_and_trees()


func _init_materials() -> void:
	_grass_mat = _mat(Color(0.36, 0.65, 0.24), 0.92)
	_dirt_mat = _mat(Color(0.58, 0.41, 0.27), 0.96)
	_wood_mat = _mat(Color(0.38, 0.25, 0.16), 0.9)
	_leaf_mat = _mat(Color(0.22, 0.5, 0.18), 0.85)


func _build_ground() -> void:
	_add_box_body("Ground", Vector3(280.0, 2.0, 280.0), Vector3(0.0, -1.0, 0.0), Vector3.ZERO, _grass_mat)


func _build_trail_and_ramps() -> void:
	# Main straightaway & jump line (flush wedge ramps with zero entry lip)
	_add_box_body("TrailStraight", Vector3(6.5, 0.08, 95.0), Vector3(0.0, -0.02, -35.0), Vector3.ZERO, _dirt_mat)
	_add_wedge_ramp("RampGentle", Vector3(5.6, 1.35, 6.5), Vector3(0.0, 0.0, -24.0), false, _dirt_mat)

	_add_wedge_ramp("TabletopUp", Vector3(5.6, 2.1, 7.5), Vector3(0.0, 0.0, -52.0), false, _dirt_mat)
	_add_box_body("TabletopFlat", Vector3(5.6, 2.1, 6.0), Vector3(0.0, 1.05, -58.75), Vector3.ZERO, _dirt_mat)
	_add_wedge_ramp("TabletopDown", Vector3(5.6, 2.1, 7.5), Vector3(0.0, 0.0, -65.5), true, _dirt_mat)

	# Return loop & rollers
	_add_box_body("TrailLoopEast", Vector3(6.5, 0.08, 95.0), Vector3(36.0, -0.02, -35.0), Vector3.ZERO, _dirt_mat)
	_add_box_body("TrailLoopNorth", Vector3(42.0, 0.08, 6.5), Vector3(18.0, -0.02, -80.0), Vector3.ZERO, _dirt_mat)
	_add_box_body("TrailLoopSouth", Vector3(42.0, 0.08, 6.5), Vector3(18.0, -0.02, 10.0), Vector3.ZERO, _dirt_mat)

	for i in range(4):
		var z_pos := -18.0 - float(i) * 14.0
		_add_wedge_ramp("RollerUp_%d" % i, Vector3(5.6, 0.95, 4.5), Vector3(36.0, 0.0, z_pos), false, _dirt_mat)
		_add_wedge_ramp("RollerDown_%d" % i, Vector3(5.6, 0.95, 4.5), Vector3(36.0, 0.0, z_pos - 4.5), true, _dirt_mat)


func _build_hills_and_trees() -> void:
	# Big climbable hill on the west side (flush wedge slopes)
	_add_wedge_ramp("WestHillUp", Vector3(24.0, 5.5, 24.0), Vector3(-32.0, 0.0, -30.0), false, _grass_mat)
	_add_box_body("WestHillTop", Vector3(24.0, 5.5, 14.0), Vector3(-32.0, 2.75, -49.0), Vector3.ZERO, _grass_mat)
	_add_wedge_ramp("WestHillDown", Vector3(24.0, 5.5, 24.0), Vector3(-32.0, 0.0, -68.0), true, _grass_mat)

	var tree_spots := [
		Vector3(-12, 0, -14), Vector3(-14, 0, -45), Vector3(16, 0, -25),
		Vector3(18, 0, -58), Vector3(50, 0, -15), Vector3(52, 0, -55),
		Vector3(-48, 0, -20), Vector3(-50, 0, -68), Vector3(8, 0, 22)
	]
	for i in range(tree_spots.size()):
		_add_tree("Tree_%d" % i, tree_spots[i])


func _add_wedge_ramp(node_name: String, size: Vector3, pos: Vector3, flip_z: bool, mat: StandardMaterial3D) -> void:
	var hx := size.x * 0.5
	var hy := size.y
	var hz := size.z * 0.5
	var z_low := -hz if flip_z else hz
	var z_high := hz if flip_z else -hz

	var verts := PackedVector3Array([
		Vector3(-hx, 0.0, z_low), Vector3(hx, 0.0, z_low),
		Vector3(-hx, 0.0, z_high), Vector3(hx, 0.0, z_high),
		Vector3(-hx, hy, z_high), Vector3(hx, hy, z_high)
	])

	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	add_child(body)

	var col := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = verts
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	mi.mesh = _build_wedge_mesh(hx, hy, z_low, z_high, flip_z)
	mi.material_override = mat
	body.add_child(mi)


func _build_wedge_mesh(hx: float, hy: float, z_low: float, z_high: float, flip_z: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fl := Vector3(-hx, 0.0, z_low)
	var fr := Vector3(hx, 0.0, z_low)
	var bl := Vector3(-hx, 0.0, z_high)
	var br := Vector3(hx, 0.0, z_high)
	var tl := Vector3(-hx, hy, z_high)
	var tr := Vector3(hx, hy, z_high)

	var tris: Array[Vector3] = [
		fl, fr, tr, fl, tr, tl,
		bl, tl, tr, bl, tr, br,
		fl, tl, bl, fr, br, tr
	]
	if flip_z:
		tris.reverse()
	for v in tris:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _add_box_body(node_name: String, size: Vector3, pos: Vector3, rot: Vector3, mat: StandardMaterial3D) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation = rot
	add_child(body)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)


func _add_tree(node_name: String, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.add_to_group("hazard")
	add_child(body)

	var col := CollisionShape3D.new()
	var col_shape := CylinderShape3D.new()
	col_shape.radius = 0.45
	col_shape.height = 4.0
	col.shape = col_shape
	col.position = Vector3(0, 2.0, 0)
	body.add_child(col)

	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.28
	trunk_mesh.bottom_radius = 0.42
	trunk_mesh.height = 3.2
	trunk_mesh.radial_segments = 8
	trunk.mesh = trunk_mesh
	trunk.material_override = _wood_mat
	trunk.position = Vector3(0, 1.6, 0)
	body.add_child(trunk)

	var crown := MeshInstance3D.new()
	var crown_mesh := CylinderMesh.new()
	crown_mesh.top_radius = 0.2
	crown_mesh.bottom_radius = 2.2
	crown_mesh.height = 4.2
	crown_mesh.radial_segments = 7
	crown.mesh = crown_mesh
	crown.material_override = _leaf_mat
	crown.position = Vector3(0, 4.6, 0)
	body.add_child(crown)


func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m
