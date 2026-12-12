extends Node3D

const TerrainData = preload("res://scripts/world/terrain_data.gd")
## Procedurally generates low-poly terrain, pre-baked detail/trail shader, collision, and creek water.

const GRID_RES: int = 76
const DIST_TEX_SIZE: int = 256
const DETAIL_TEX_SIZE: int = 128
const DETAIL_VOR_CELLS: int = 6
const DIST_MAX_RANGE: float = 10.0
const DIST_STAMP_PAD: float = 9.0

const TERRAIN_SHADER_CODE: String = """shader_type spatial;
render_mode cull_back;
uniform sampler2D trail_dist_tex : filter_linear, repeat_disable;
uniform sampler2D detail_tex : filter_linear, repeat_enable;
uniform float half_size = 175.0;
uniform float trail_half_width = 3.8;
uniform float water_level = -2.2;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = normalize(world_normal);
	vec2 uv = (world_pos.xz + vec2(half_size)) / (half_size * 2.0);
	float trail_dist = texture(trail_dist_tex, uv).r * 10.0;
	vec4 det_fine = texture(detail_tex, world_pos.xz * 0.14);
	vec4 det_macro = texture(detail_tex, world_pos.xz * 0.022);
	float w_dist = max(0.0, trail_dist + (det_macro.b - 0.5) * 1.1 + (det_fine.b - 0.5) * 0.45);
	float patch_n = det_macro.b * 0.72 + det_fine.b * 0.28;
	float h_t = clamp((world_pos.y - 0.5) / 14.0, 0.0, 1.0);
	float sun_t = clamp(dot(n, normalize(vec3(0.45, 0.78, 0.43))) * 0.5 + 0.5, 0.0, 1.0);
	vec3 col = mix(vec3(0.13, 0.30, 0.08), vec3(0.24, 0.48, 0.11), clamp(h_t * 0.35 + sun_t * 0.35 + patch_n * 0.30, 0.0, 1.0));
	col += vec3(0.02, 0.035, 0.01) * (det_fine.a - 0.5);
	vec3 rock_col = vec3(0.34, 0.36, 0.38) + vec3(sin(world_pos.y * 2.4 + patch_n * 3.0) * 0.04);
	col = mix(col, rock_col, smoothstep(0.78, 0.62, n.y));
	float cobble = det_fine.r * (0.65 + 0.35 * det_fine.a); float crack = det_fine.g;
	float rut_t = 1.0 - smoothstep(0.0, trail_half_width * 0.52, w_dist);
	float edge_t = smoothstep(trail_half_width - 0.85, trail_half_width + 0.40, w_dist);
	vec3 dirt_col = mix(vec3(0.46, 0.28, 0.16), vec3(0.32, 0.19, 0.10), rut_t * 0.65);
	dirt_col = mix(dirt_col, vec3(0.56, 0.38, 0.23), cobble * 0.52);
	dirt_col = mix(dirt_col, vec3(0.22, 0.13, 0.07), crack * 0.74);
	dirt_col = mix(dirt_col, vec3(0.30, 0.31, 0.14), edge_t * 0.55);
	float above_water = smoothstep(water_level + 0.05, water_level + 0.55, world_pos.y);
	float trail_mask = (1.0 - smoothstep(trail_half_width - 0.35, trail_half_width + 0.65, w_dist)) * above_water;
	col = mix(col, dirt_col, trail_mask);
	col = mix(col, vec3(0.20, 0.17, 0.13), 1.0 - smoothstep(water_level - 0.5, water_level + 0.6, world_pos.y));
	ALBEDO = col; ROUGHNESS = 0.94; SPECULAR = 0.12;
}
"""

const WATER_SHADER_CODE: String = """shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;
uniform vec3 shallow_color : source_color = vec3(0.22, 0.68, 0.72);
uniform vec3 deep_color : source_color = vec3(0.10, 0.44, 0.56);
uniform float alpha_base : hint_range(0.0, 1.0) = 0.74;
void vertex() {
	VERTEX.y += sin(VERTEX.x * 0.45 + TIME * 1.4) * 0.05 + cos(VERTEX.z * 0.38 - TIME * 1.1) * 0.04;
}
void fragment() {
	vec2 p = UV * 42.0;
	float ripple = (sin(p.x * 1.7 + TIME * 1.2) * cos(p.y * 1.5 - TIME * 0.9) + sin((p.x + p.y) * 1.1 - TIME * 1.5)) * 0.25 + 0.5;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	ALBEDO = mix(deep_color, shallow_color, clamp(ripple * 0.55 + fresnel * 0.45, 0.0, 1.0));
	ROUGHNESS = 0.18; SPECULAR = 0.65; ALPHA = clamp(alpha_base + fresnel * 0.18, 0.0, 0.92);
}
"""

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
	add_child(_build_collision_body(terrain_mesh))
	add_child(_build_water_plane())

func _build_terrain_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = _sample_height_grid()
	var stride: int = GRID_RES + 1
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz: int in range(GRID_RES):
		var row0: int = iz * stride; var row1: int = (iz + 1) * stride
		for ix: int in range(GRID_RES):
			var p00: Vector3 = verts[row0 + ix]; var p10: Vector3 = verts[row0 + ix + 1]
			var p01: Vector3 = verts[row1 + ix]; var p11: Vector3 = verts[row1 + ix + 1]
			if ((ix + iz) & 1) == 0:
				_emit_triangle(st, p00, p10, p11); _emit_triangle(st, p00, p11, p01)
			else:
				_emit_triangle(st, p00, p10, p01); _emit_triangle(st, p10, p11, p01)
	st.set_material(_create_terrain_material())
	return st.commit()

func _sample_height_grid() -> PackedVector3Array:
	var half: float = TerrainData.WORLD_HALF_SIZE
	var step: float = (half * 2.0) / float(GRID_RES)
	var stride: int = GRID_RES + 1
	var verts: PackedVector3Array = PackedVector3Array()
	verts.resize(stride * stride)
	for iz: int in range(stride):
		var z: float = -half + float(iz) * step; var row: int = iz * stride
		for ix: int in range(stride):
			var x: float = -half + float(ix) * step
			verts[row + ix] = Vector3(x, TerrainData.get_height(x, z), z)
	return verts

func _emit_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var raw_normal: Vector3 = (c - a).cross(b - a)
	st.set_normal(raw_normal.normalized() if raw_normal.length_squared() >= 0.000001 else Vector3.UP)
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)

func _build_trail_distance_texture() -> ImageTexture:
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(DIST_TEX_SIZE * DIST_TEX_SIZE); buf.fill(255)
	var pts: PackedVector3Array = TerrainData.get_trail_points(); var count: int = pts.size()
	var half: float = TerrainData.WORLD_HALF_SIZE; var span: float = half * 2.0
	var inv_span: float = float(DIST_TEX_SIZE) / span; var cell: float = span / float(DIST_TEX_SIZE)
	for i: int in range(count):
		var a: Vector3 = pts[i]; var b: Vector3 = pts[(i + 1) % count]
		var x0: int = maxi(0, int(floor((minf(a.x, b.x) - DIST_STAMP_PAD + half) * inv_span)))
		var x1: int = mini(DIST_TEX_SIZE - 1, int(ceil((maxf(a.x, b.x) + DIST_STAMP_PAD + half) * inv_span)))
		var z0: int = maxi(0, int(floor((minf(a.z, b.z) - DIST_STAMP_PAD + half) * inv_span)))
		var z1: int = mini(DIST_TEX_SIZE - 1, int(ceil((maxf(a.z, b.z) + DIST_STAMP_PAD + half) * inv_span)))
		var dx: float = b.x - a.x; var dz: float = b.z - a.z; var l2: float = dx * dx + dz * dz
		for py: int in range(z0, z1 + 1):
			var wz: float = -half + (float(py) + 0.5) * cell; var row: int = py * DIST_TEX_SIZE
			for px: int in range(x0, x1 + 1):
				var wx: float = -half + (float(px) + 0.5) * cell
				var t: float = clampf(((wx - a.x) * dx + (wz - a.z) * dz) / l2, 0.0, 1.0) if l2 > 0.000001 else 0.0
				var ex: float = wx - (a.x + dx * t); var ez: float = wz - (a.z + dz * t)
				var dist: float = sqrt(ex * ex + ez * ez)
				if dist < DIST_MAX_RANGE:
					var q: int = clampi(int(round((dist / DIST_MAX_RANGE) * 255.0)), 0, 255)
					if q < buf[row + px]:
						buf[row + px] = q
	return ImageTexture.create_from_image(Image.create_from_data(DIST_TEX_SIZE, DIST_TEX_SIZE, false, Image.FORMAT_L8, buf))

func _build_detail_texture() -> ImageTexture:
	var n: int = DETAIL_VOR_CELLS
	var pts_x: PackedFloat32Array = PackedFloat32Array(); var pts_y: PackedFloat32Array = PackedFloat32Array()
	var cell_val: PackedFloat32Array = PackedFloat32Array()
	pts_x.resize(n * n); pts_y.resize(n * n); cell_val.resize(n * n)
	for cy: int in range(n):
		for cx: int in range(n):
			var ci: int = cy * n + cx
			var h1: int = (((cx * 374761393) ^ (cy * 668265263) ^ 1442695041) * 1274126177) & 0x7FFFFFFF
			var h2: int = (((h1 ^ (h1 >> 13)) * 1274126177) & 0x7FFFFFFF)
			pts_x[ci] = float(cx) + 0.15 + 0.70 * float(h1 & 0xFF) / 255.0
			pts_y[ci] = float(cy) + 0.15 + 0.70 * float((h1 >> 8) & 0xFF) / 255.0
			cell_val[ci] = 0.55 + 0.45 * float(h2 & 0xFF) / 255.0
	var buf: PackedByteArray = PackedByteArray()
	buf.resize(DETAIL_TEX_SIZE * DETAIL_TEX_SIZE * 4)
	var scale: float = float(n) / float(DETAIL_TEX_SIZE); var ang_step: float = TAU / float(DETAIL_TEX_SIZE)
	var off: int = 0
	for py: int in range(DETAIL_TEX_SIZE):
		var v: float = float(py) * scale; var ay: float = float(py) * ang_step; var by: int = int(v)
		for px: int in range(DETAIL_TEX_SIZE):
			var u: float = float(px) * scale; var ax: float = float(px) * ang_step; var bx: int = int(u)
			var d1: float = 9.0; var d2: float = 9.0; var cv: float = 0.75
			for oy: int in range(-1, 2):
				var ny: int = (by + oy + n) % n; var wy: float = float(by + oy - ny)
				for ox: int in range(-1, 2):
					var nx: int = (bx + ox + n) % n; var ci: int = ny * n + nx
					var dx: float = pts_x[ci] + float(bx + ox - nx) - u; var dy: float = pts_y[ci] + wy - v
					var d: float = dx * dx + dy * dy
					if d < d1:
						d2 = d1; d1 = d; cv = cell_val[ci]
					elif d < d2:
						d2 = d
			var edge: float = sqrt(d2) - sqrt(d1)
			var dapple: float = clampf(0.5 + 0.22 * sin(ax + 0.4) * cos(ay - 0.3) + 0.16 * cos(ax * 2.0 - ay + 1.1) + 0.12 * sin(ax * 3.0 + ay * 2.0 + 2.3), 0.0, 1.0)
			var hp: int = (((px * 374761393) ^ (py * 668265263)) * 1274126177) & 0x7FFFFFFF
			buf[off] = clampi(int(round(smoothstep(0.12, 0.40, edge) * cv * 255.0)), 0, 255)
			buf[off + 1] = clampi(int(round((1.0 - smoothstep(0.03, 0.12, edge)) * 255.0)), 0, 255)
			buf[off + 2] = clampi(int(round(dapple * 255.0)), 0, 255)
			buf[off + 3] = (hp >> 16) & 255
			off += 4
	return ImageTexture.create_from_image(Image.create_from_data(DETAIL_TEX_SIZE, DETAIL_TEX_SIZE, false, Image.FORMAT_RGBA8, buf))

func _create_terrain_material() -> ShaderMaterial:
	var shader: Shader = Shader.new(); shader.code = TERRAIN_SHADER_CODE
	var mat: ShaderMaterial = ShaderMaterial.new(); mat.shader = shader
	mat.set_shader_parameter("trail_dist_tex", _build_trail_distance_texture())
	mat.set_shader_parameter("detail_tex", _build_detail_texture())
	mat.set_shader_parameter("half_size", TerrainData.WORLD_HALF_SIZE)
	mat.set_shader_parameter("trail_half_width", TerrainData.TRAIL_HALF_WIDTH)
	mat.set_shader_parameter("water_level", TerrainData.get_water_level())
	return mat

func _build_collision_body(mesh: ArrayMesh) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new(); body.name = "TerrainBody"
	var collider: CollisionShape3D = CollisionShape3D.new(); collider.name = "TerrainCollider"
	collider.shape = mesh.create_trimesh_shape()
	body.add_child(collider)
	return body

func _build_water_plane() -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	var span: float = TerrainData.WORLD_HALF_SIZE * 2.0
	plane.size = Vector2(span, span); plane.subdivide_width = 24; plane.subdivide_depth = 24
	var water: MeshInstance3D = MeshInstance3D.new()
	water.name = "WaterPlane"; water.mesh = plane
	water.position = Vector3(0.0, TerrainData.get_water_level(), 0.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.material_override = _create_water_material()
	return water

func _create_water_material() -> ShaderMaterial:
	var shader: Shader = Shader.new(); shader.code = WATER_SHADER_CODE
	var mat: ShaderMaterial = ShaderMaterial.new(); mat.shader = shader
	return mat
