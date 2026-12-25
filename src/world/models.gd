class_name Models
## Loads the generated .bbm meshes and shares meshes and materials between everything that uses them.

static var _mesh := {}
static var _meta := {}
static var _mat := {}
static var _noise: ImageTexture


static func mesh(name: String) -> ArrayMesh:
	if not _mesh.has(name): _load(name)
	return _mesh[name]


static func meta(name: String) -> Dictionary:
	mesh(name)
	return _meta[name]


static func _load(name: String) -> void:
	var f := FileAccess.open("res://assets/models/%s.bbm" % name, FileAccess.READ)
	assert(f != null, "missing model " + name)
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var n := int(head.verts)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
	var raw := f.get_buffer(n * 4)
	var col := PackedColorArray(); col.resize(n)
	for i in n: col[i] = Color8(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3])
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = f.get_buffer(int(head.indices) * 4).to_int32_array()
	if head.get("uv", false): a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
	if head.skinned:
		a[Mesh.ARRAY_BONES] = f.get_buffer(n * 16).to_int32_array()
		a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(n * 16).to_float32_array()
	var m := ArrayMesh.new()
	if n > 6000:                                              # detailed models get lighter versions for the distance
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a); im.generate_lods(60.0, 25.0, [])
		m = im.get_mesh()
	else: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mesh[name] = m; _meta[name] = head.meta


static func noise() -> ImageTexture:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.seed = 5; n.frequency = 0.012; n.fractal_octaves = 5
		var img := n.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise


static func shader_mat(shader: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://src/shaders/%s.gdshader" % shader)
	for k in params: m.set_shader_parameter(k, params[k])
	return m


## A material shared by name, so scenery stays in few draw batches.
static func shared(key: String, shader: String, params := {}) -> ShaderMaterial:
	if not _mat.has(key): _mat[key] = shader_mat(shader, params)
	return _mat[key]


static func prop() -> ShaderMaterial: return shared("prop", "prop")
static func tree() -> ShaderMaterial: return shared("tree", "tree")
static func fir(name: String) -> ShaderMaterial: return shared("fir_" + name, "fir", {map = load("res://assets/trees/%s.webp" % name), nor = load("res://assets/trees/%s_n.webp" % name)})
static func far_tree() -> ShaderMaterial: return shared("far_tree", "fir_far", {map = load("res://assets/trees/far.webp"), nor = load("res://assets/trees/far_n.webp")})


static func node(name: String, mat: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh(name)
	m.material_override = mat if mat else prop()
	return m


static func multi(name: String, xf: Array[Transform3D], mat: Material = null, custom := PackedColorArray()) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom.size() > 0; mm.use_colors = mm.use_custom_data
	mm.mesh = mesh(name)
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if custom.size(): mm.set_instance_custom_data(i, custom[i]); mm.set_instance_color(i, Color.WHITE)
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat if mat else prop()
	return n
