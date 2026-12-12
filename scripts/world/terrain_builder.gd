extends Node3D

const TerrainData = preload("res://scripts/world/terrain_data.gd")
## Procedurally generates the faceted low-poly countryside terrain, collision, and creek water.

const GRID_RES: int = 110
const TRAIL_OUTER_PAD: float = 0.8
const CREEK_WET_PAD: float = 0.6
const ROCK_SLOPE_THRESHOLD: float = 0.78
const SUN_DIR: Vector3 = Vector3(0.45, 0.78, 0.43)

const COLOR_TRAIL_DIRT: Color = Color(0.58, 0.40, 0.25)
const COLOR_TRAIL_RUT: Color = Color(0.46, 0.30, 0.18)
const COLOR_TRAIL_EDGE: Color = Color(0.64, 0.52, 0.38)
const COLOR_ROCK: Color = Color(0.46, 0.47, 0.49)
const COLOR_CREEK_BED: Color = Color(0.32, 0.28, 0.22)
const COLOR_GRASS_SUN: Color = Color(0.35, 0.64, 0.21)
const COLOR_GRASS_MOSS: Color = Color(0.24, 0.47, 0.16)

var terrain_mesh: ArrayMesh = null
var _is_built: bool = false


func _ready() -> void:
	build_terrain()


func build_terrain() -> void:
	if _is_built:
		return
	_is_built = true

	terrain_mesh = _build_terrain_mesh()

	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = "TerrainMesh"
	mesh_instance.mesh = terrain_mesh
	add_child(mesh_instance)

	var body: StaticBody3D = _build_collision_body(terrain_mesh)
	add_child(body)

	var water_plane: MeshInstance3D = _build_water_plane()
	add_child(water_plane)


func _build_terrain_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = _sample_height_grid()
	var stride: int = GRID_RES + 1
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for iz: int in range(GRID_RES):
		var row0: int = iz * stride
		var row1: int = (iz + 1) * stride
		for ix: int in range(GRID_RES):
			var p00: Vector3 = verts[row0 + ix]
			var p10: Vector3 = verts[row0 + ix + 1]
			var p01: Vector3 = verts[row1 + ix]
			var p11: Vector3 = verts[row1 + ix + 1]
			if ((ix + iz) & 1) == 0:
				_emit_triangle(st, p00, p10, p11)
				_emit_triangle(st, p00, p11, p01)
			else:
				_emit_triangle(st, p00, p10, p01)
				_emit_triangle(st, p10, p11, p01)

	st.set_material(_create_terrain_material())
	return st.commit()


func _sample_height_grid() -> PackedVector3Array:
	var half: float = TerrainData.WORLD_HALF_SIZE
	var step: float = (half * 2.0) / float(GRID_RES)
	var stride: int = GRID_RES + 1
	var verts: PackedVector3Array = PackedVector3Array()
	verts.resize(stride * stride)

	for iz: int in range(stride):
		var z: float = -half + float(iz) * step
		var row: int = iz * stride
		for ix: int in range(stride):
			var x: float = -half + float(ix) * step
			verts[row + ix] = Vector3(x, TerrainData.get_height(x, z), z)

	return verts


func _emit_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var raw_normal: Vector3 = (c - a).cross(b - a)
	var face_normal: Vector3 = raw_normal.normalized() if raw_normal.length_squared() >= 0.000001 else Vector3.UP
	var cx: float = (a.x + b.x + c.x) / 3.0
	var cz: float = (a.z + b.z + c.z) / 3.0
	var face_color: Color = _compute_face_color(cx, cz)

	st.set_normal(face_normal)
	st.set_color(face_color)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _compute_face_color(cx: float, cz: float) -> Color:
	var n: Vector3 = TerrainData.get_normal(cx, cz)
	var trail_d: float = TerrainData.get_trail_distance(cx, cz)
	var h: float = TerrainData.get_height(cx, cz)
	var water_y: float = TerrainData.get_water_level()

	var height_t: float = clampf((h - 1.0) / 14.0, 0.0, 1.0)
	var sun_t: float = clampf(n.dot(SUN_DIR.normalized()) * 0.5 + 0.5, 0.0, 1.0)
	var col: Color = COLOR_GRASS_MOSS.lerp(COLOR_GRASS_SUN, clampf(height_t * 0.55 + sun_t * 0.45, 0.0, 1.0))

	if n.y < ROCK_SLOPE_THRESHOLD:
		var rock_t: float = clampf((ROCK_SLOPE_THRESHOLD - n.y) / 0.14, 0.35, 1.0)
		col = col.lerp(COLOR_ROCK, rock_t)

	if h < water_y + CREEK_WET_PAD:
		var wet_t: float = 1.0 - smoothstep(water_y - 0.5, water_y + CREEK_WET_PAD, h)
		col = col.lerp(COLOR_CREEK_BED, wet_t)

	var trail_limit: float = TerrainData.TRAIL_HALF_WIDTH + TRAIL_OUTER_PAD
	if trail_d <= trail_limit and h >= water_y + 0.15:
		var trail_col: Color = _compute_trail_color(trail_d, trail_limit)
		var trail_blend: float = 1.0 - smoothstep(TerrainData.TRAIL_HALF_WIDTH - 0.35, trail_limit, trail_d)
		col = col.lerp(trail_col, trail_blend)

	var v: float = _hash_2d(cx, cz) * 0.042
	return Color(clampf(col.r + v, 0.0, 1.0), clampf(col.g + v * 1.1, 0.0, 1.0), clampf(col.b + v * 0.85, 0.0, 1.0), 1.0)


func _compute_trail_color(trail_d: float, trail_limit: float) -> Color:
	var norm_d: float = clampf(trail_d / maxf(trail_limit, 0.01), 0.0, 1.0)
	var rut_t: float = 1.0 - smoothstep(0.0, 0.48, norm_d)
	var edge_t: float = smoothstep(0.65, 1.0, norm_d)
	var col: Color = COLOR_TRAIL_DIRT.lerp(COLOR_TRAIL_RUT, rut_t * 0.72)
	return col.lerp(COLOR_TRAIL_EDGE, edge_t * 0.65)


func _hash_2d(x: float, z: float) -> float:
	var s: float = sin(x * 12.9898 + z * 78.233) * 43758.5453
	return fposmod(s, 1.0) * 2.0 - 1.0


func _create_terrain_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.94
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return mat


func _build_collision_body(mesh: ArrayMesh) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TerrainBody"

	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.name = "TerrainCollider"
	collider.shape = mesh.create_trimesh_shape()
	body.add_child(collider)
	return body


func _build_water_plane() -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	var span: float = TerrainData.WORLD_HALF_SIZE * 2.0
	plane.size = Vector2(span, span)
	plane.subdivide_width = 24
	plane.subdivide_depth = 24

	var water: MeshInstance3D = MeshInstance3D.new()
	water.name = "WaterPlane"
	water.mesh = plane
	water.position = Vector3(0.0, TerrainData.get_water_level(), 0.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.material_override = _create_water_material()
	return water


func _create_water_material() -> ShaderMaterial:
	var shader: Shader = Shader.new()
	shader.code = """shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;

uniform vec3 shallow_color : source_color = vec3(0.22, 0.68, 0.72);
uniform vec3 deep_color : source_color = vec3(0.10, 0.44, 0.56);
uniform float alpha_base : hint_range(0.0, 1.0) = 0.74;

void vertex() {
	float w1 = sin(VERTEX.x * 0.45 + TIME * 1.4) * 0.05;
	float w2 = cos(VERTEX.z * 0.38 - TIME * 1.1) * 0.04;
	VERTEX.y += w1 + w2;
}

void fragment() {
	vec2 p = UV * 42.0;
	float r1 = sin(p.x * 1.7 + TIME * 1.2) * cos(p.y * 1.5 - TIME * 0.9);
	float r2 = sin((p.x + p.y) * 1.1 - TIME * 1.5);
	float ripple = (r1 + r2) * 0.25 + 0.5;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	vec3 col = mix(deep_color, shallow_color, clamp(ripple * 0.55 + fresnel * 0.45, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = 0.18;
	SPECULAR = 0.65;
	ALPHA = clamp(alpha_base + fresnel * 0.18, 0.0, 0.92);
}
"""
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	return mat
