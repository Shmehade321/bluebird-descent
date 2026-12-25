class_name Mountain extends Node3D
## Turns a Course into scenery: snow, distant peaks, forest, gates and buildings.

const QUADS := 32                    # terrain cells per chunk side
const TREE_NAMES := ["spruce", "fir", "sapling", "aspen", "rock_a", "rock_b", "rock_c", "hoodoo"]

var course: Course
var mood: Dictionary
var snow_mat: ShaderMaterial
var lamps := PackedVector3Array()    # floodlight ground positions, for night events
var gate_nodes: Array[Node3D] = []
var ring_nodes: Array[MeshInstance3D] = []
var chairs: MultiMeshInstance3D
var _chair_path: Array[Vector3] = []
var _dem := PackedFloat32Array()    # real terrain around the resort, metres above the valley floor
var _org := Vector2.ZERO             # world x,z of the middle of that terrain
var _hits: Array[Dictionary] = []
var _time := 0.0


func build(p_course: Course, p_mood: Dictionary) -> void:
	course = p_course; mood = p_mood
	_load_range()
	if mood.get("lamps", 0.0) > 0.0:
		var s := -20.0; var side := 1.0
		while s < course.length + 60.0:
			lamps.append(course.point(course.sample(course.center, s) + side * (course.sample(course.half_w, s) + 7.0), s))
			side = -side; s += 34.0
	var utah: bool = course.spec.resort == "utah"
	var night: bool = lamps.size() > 0
	var tint := Color(0.66, 0.50, 0.42) if utah else Color(0.52, 0.51, 0.52)
	snow_mat = Models.shader_mat("snow", {detail_nor = load("res://assets/textures/snow_02_nor_gl.jpg"), wind_nor = load("res://assets/textures/snow_field_aerial_nor_gl.jpg"), marks = load("res://assets/textures/piste_marks.png"),
		rock_tex = load("res://assets/textures/cliff_side_diffuse.jpg"), rock_nor = load("res://assets/textures/cliff_side_nor_gl.jpg"),
		range_nor = load("res://assets/ranges/%s_n.png" % course.spec.resort), range_sun = _range_shadow(), range_org = _org, treeline = TREELINE[course.spec.resort] - _org_y,
		noise_tex = Models.noise(), ice = 1.0 if course.spec.get("snow") == "ice" else 0.0, worn = 0.25 if course.spec.get("snow") == "powder" else 1.0,
		haze = Color(mood.low).srgb_to_linear(), rock_tint = tint, warmth = 0.42 if utah else 0.12, sparkle = 0.35 if night else 1.0})
	Models.tree().set_shader_parameter("snow", {"overcast": 0.95, "storm": 1.0}.get(course.spec.sky, 0.78))
	RenderingServer.global_shader_parameter_set("tree_snow", {"overcast": 0.95, "storm": 1.0, "golden": 0.68, "bluebird": 0.82}.get(course.spec.sky, 0.80))
	Models.prop().set_shader_parameter("glow", 1.5 if night or course.spec.sky in ["aurora", "sunset"] else 0.55)
	_terrain()
	_kickers()
	_far()
	_forest()
	_tree_shade()
	_gates()
	_furniture()


# ---------------------------------------------------------------- snow

func _lamp_at(p: Vector3) -> float:
	if lamps.is_empty(): return 0.0
	var i := clampi(int((-p.z + 20.0) / 34.0), 0, lamps.size() - 1)
	var sum := 0.0
	for k in range(maxi(0, i - 1), mini(lamps.size(), i + 3)):
		var d := Vector2(p.x - lamps[k].x, p.z - lamps[k].z).length()
		sum += 1.0 / (1.0 + d * d * 0.010)
	return minf(sum * 0.95, 1.0) * (1.0 - smoothstep(20.0, 60.0, course.off_piste(p.x, -p.z)))


func lamp_color(p: Vector3) -> Vector3:
	var v := _lamp_at(p) * 0.75
	return Vector3(1.0, 0.86, 0.66) * v


func _terrain() -> void:
	var idx := _chunk_indices(1)
	var lods := {12.0: _chunk_indices(2), 34.0: _chunk_indices(4), 90.0: _chunk_indices(8)}
	var jobs: Array[Vector2i] = []
	for cz in ceili(float(course.rows - 1) / QUADS):
		for cx in (Course.COLS - 1) / QUADS: jobs.append(Vector2i(cx * QUADS, cz * QUADS))
	var out := []
	out.resize(jobs.size())
	var id := WorkerThreadPool.add_group_task(func(i: int) -> void: out[i] = _chunk_arrays(jobs[i]), jobs.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(id)
	for i in jobs.size():
		var a: Array = out[i]
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
		var n := MeshInstance3D.new()
		n.mesh = m
		n.position = Vector3(-Course.HALF + jobs[i].x * Course.CELL, 0, -(Course.S0 + jobs[i].y * Course.CELL))
		n.material_override = snow_mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)


## A (QUADS+1)^2 grid plus a skirt ring that hides cracks between detail levels.
func _chunk_arrays(at: Vector2i) -> Array:
	var side := QUADS + 1
	var pos := PackedVector3Array(); var nor := PackedVector3Array(); var col := PackedColorArray(); var uv := PackedVector2Array()
	var org := Vector3(-Course.HALF + at.x * Course.CELL, 0, -(Course.S0 + at.y * Course.CELL))
	for j in side:
		var r := mini(at.y + j, course.rows - 1)
		var s := Course.S0 + r * Course.CELL
		for i in side:
			var c := mini(at.x + i, Course.COLS - 1)
			var k := r * Course.COLS + c
			var y := course.h[k]
			var l := course.h[k - 1] if c > 0 else y
			var rr := course.h[k + 1] if c < Course.COLS - 1 else y
			var u := course.h[k - Course.COLS] if r > 0 else y
			var d := course.h[k + Course.COLS] if r < course.rows - 1 else y
			var x := -Course.HALF + c * Course.CELL
			pos.append(Vector3(x, y, -s) - org)
			nor.append(Vector3((l - rr) / 4.0, 1.0, (d - u) / 4.0).normalized())
			var off := absf(x - course.center[r]) - course.half_w[r]
			var groom := (1.0 - smoothstep(-1.0, 1.5, off)) if course.spec.get("snow") != "powder" else 0.0
			for kk in course.kickers:                                  # built snow around the jumps, never bare rock
				if absf(s - kk.s) < kk.len + 26.0 and absf(x - kk.wx) < kk.w * 0.5 + 9.0: groom = maxf(groom, 0.56)
			uv.append(Vector2(x - course.center[r], s))
			var hollow := clampf(((l + rr + u + d) * 0.25 - y) * 0.7, 0.0, 0.35)
			col.append(Color(groom, 0.0, _lamp_at(Vector3(x, y, -s)), 1.0 - hollow))
	for e in 4:
		for i in side:
			var k: int = [i, QUADS * side + i, i * side, i * side + QUADS][e]
			pos.append(pos[k] - Vector3(0, 5.0, 0)); nor.append(nor[k]); col.append(col[k]); uv.append(uv[k])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos; a[Mesh.ARRAY_NORMAL] = nor; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_TEX_UV] = uv
	return a


func _chunk_indices(st: int) -> PackedInt32Array:
	var o := PackedInt32Array(); var side := QUADS + 1; var base := side * side
	for j in range(0, QUADS, st):
		for i in range(0, QUADS, st):
			var a := j * side + i; var b := a + st; var c := a + st * side; var d := c + st
			o.append_array([a, c, b, b, c, d])
	for e in 4:
		for i in range(0, QUADS, st):
			var a: int = [i, QUADS * side + i, i * side, i * side + QUADS][e]
			var b: int = [i + st, QUADS * side + i + st, (i + st) * side, (i + st) * side + QUADS][e]
			var sa := base + e * side + i; var sb := sa + st
			if e == 0 or e == 3: o.append_array([a, b, sa, b, sb, sa])
			else: o.append_array([a, sa, b, b, sa, sb])
	return o


func _kickers() -> void:
	for k in course.kickers:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nx := maxi(4, int(k.w / 2.5)); var nz := 14
		var half: float = k.w * 0.5
		var pt := func(i: int, j: int) -> Vector3:
			var s: float = k.s - k.len + k.len * j / nz
			var x: float = k.wx + clampf(lerpf(-half - 1.2, half + 1.2, float(i) / nx), -half - 1.2, half + 1.2)
			var side := absf(x - k.wx) - half
			var m := 1.0 - clampf(side / 1.2, 0.0, 1.0)
			return Vector3(x, course.grid_height(x, -s) + k.height * pow(float(j) / nz, 1.9) * m + 0.015, -s)
		for j in nz:
			for i in nx:
				var p := [pt.call(i, j), pt.call(i + 1, j), pt.call(i, j + 1), pt.call(i + 1, j + 1)]
				st.set_color(Color(1, 0, _lamp_at(p[0]), 1)); st.set_smooth_group(0)
				for q in [0, 2, 1, 1, 2, 3]: st.set_uv(Vector2(p[q].x - course.sample(course.center, -p[q].z), -p[q].z)); st.add_vertex(p[q])
		st.set_smooth_group(-1)
		st.set_color(Color(1, 0, 0, 0.62)); st.set_uv(Vector2(500, 0))
		for i in nx:                                               # the face under the lip
			var a: Vector3 = pt.call(i, nz); var b: Vector3 = pt.call(i + 1, nz)
			var a2 := Vector3(a.x, course.grid_height(a.x, a.z) - 1.0, a.z); var b2 := Vector3(b.x, course.grid_height(b.x, b.z) - 1.0, b.z)
			for q: Vector3 in [a, a2, b, b, a2, b2]: st.add_vertex(q)
		st.generate_normals()
		var n := MeshInstance3D.new()
		n.mesh = st.commit(); n.material_override = snow_mat
		add_child(n)
		# Blue dye marks the lip, as real parks do. It lies in the plane of the last row of the jump.
		var dv := PackedVector3Array(); var du := PackedVector2Array(); var dn := PackedVector3Array()
		for i in nx + 1:
			var p: Vector3 = pt.call(i, nz - 1); var q: Vector3 = pt.call(i, nz)
			var long := p.distance_to(q)
			for e: float in [minf(0.75, long) / long, 0.12 / long]:
				dv.append(q.lerp(p, e)); du.append(Vector2(q.x, 0.0 if dv.size() % 2 else 1.0)); dn.append(Vector3(0, p.z - q.z, q.y - p.y).normalized())
		var da := []; da.resize(Mesh.ARRAY_MAX)
		da[Mesh.ARRAY_VERTEX] = dv; da[Mesh.ARRAY_TEX_UV] = du; da[Mesh.ARRAY_NORMAL] = dn
		var dm := ArrayMesh.new(); dm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, da)
		var dye := MeshInstance3D.new(); dye.mesh = dm; dye.material_override = Models.shared("dye", "dye", {noise_tex = Models.noise()}); dye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dye)


# ---------------------------------------------------------------- distance

const DEM_N := 512
const DEM_STEP := 32.0
const TREELINE := {"colorado": 330.0, "vermont": 2000.0, "michigan": 2000.0, "utah": 260.0, "california": 380.0, "alaska": 60.0}      # above the valley floor
var _org_y := 0.0

func _load_range() -> void:
	var f := FileAccess.open("res://assets/ranges/%s.rng" % course.spec.resort, FileAccess.READ)
	var lo := f.get_float(); var hi := f.get_float()
	var raw := f.get_buffer(f.get_length() - 8).decompress(DEM_N * DEM_N * 2, FileAccess.COMPRESSION_DEFLATE)
	_dem.resize(DEM_N * DEM_N)
	var k := (hi - lo) / 65535.0
	for i in _dem.size(): _dem[i] = lo + raw.decode_u16(i * 2) * k
	_org = Vector2(0, -(course.length + 260.0))
	_org_y = -(course.sample(course.elev, course.length + Course.RUNOUT) - 40.0)


func _range(x: float, z: float) -> float:
	var fx := clampf((x - _org.x) / DEM_STEP + DEM_N * 0.5 - 0.5, 0.0, DEM_N - 1.001); var fz := clampf((z - _org.y) / DEM_STEP + DEM_N * 0.5 - 0.5, 0.0, DEM_N - 1.001)
	var c := int(fx); var r := int(fz); var i := r * DEM_N + c
	fx -= c; fz -= r
	return lerpf(lerpf(_dem[i], _dem[i + 1], fx), lerpf(_dem[i + DEM_N], _dem[i + DEM_N + 1], fx), fz) - _org_y


## Which parts of the range the peaks around it keep in shadow. One sweep away from the sun.
func _range_shadow() -> ImageTexture:
	var az := deg_to_rad(mood.az); var to_sun := Vector2(-sin(az), -cos(az))
	var drop := tan(deg_to_rad(mood.elev)) * DEM_STEP
	var along_z := absf(to_sun.y) >= absf(to_sun.x)
	var slope := (to_sun.x / absf(to_sun.y)) if along_z else (to_sun.y / absf(to_sun.x))
	drop *= sqrt(1.0 + slope * slope)
	var fwd := (to_sun.y if along_z else to_sun.x) < 0.0          # start at the sunny edge
	var top := PackedFloat32Array(); top.resize(DEM_N); top.fill(-1e6)
	var px := PackedByteArray(); px.resize(DEM_N * DEM_N)
	for a in DEM_N:
		var row := a if fwd else DEM_N - 1 - a
		var next := PackedFloat32Array(); next.resize(DEM_N)
		for b in DEM_N:
			var q := clampf(b + slope, 0.0, DEM_N - 1.001); var j := int(q)
			var i := row * DEM_N + b if along_z else b * DEM_N + row
			var cast := lerpf(top[j], top[j + 1], q - j) - drop
			var y := _dem[i]
			next[b] = maxf(cast, y)
			px[i] = int(255.0 * (1.0 - clampf((cast - y) / 28.0, 0.0, 1.0)))
		top = next
	return ImageTexture.create_from_image(Image.create_from_data(DEM_N, DEM_N, false, Image.FORMAT_R8, px))


## Terrain height anywhere outside the course. Meets the course at its edges and the real range further out.
func macro(x: float, s: float) -> float:
	var end := course.length + Course.RUNOUT
	var ex := clampf(x, -Course.HALF, Course.HALF); var es := clampf(s, Course.S0, end)
	var side := absf(x - ex); var ends := absf(s - es)
	var d := sqrt(side * side + ends * ends)
	var y := course.grid_height(ex, -es) + 120.0 * (1.0 - exp(-side / 300.0))
	if s < Course.S0: y += minf(ends * 0.30, 60.0)
	if s > end: y -= 40.0 * (1.0 - exp(-ends / 400.0))
	return lerpf(y, _range(x, -s), smoothstep(60.0, 1300.0 if s < end else 900.0, d))


## A band of terrain around the course, from `d0` to `d1` metres away, in sectors so unseen parts cost nothing.
func _band(d0: float, d1: float, cols: int, rows: int, power: float, sectors: int, skirt: float) -> void:
	var end := course.length + Course.RUNOUT
	var w := Course.HALF; var l := end - Course.S0; var around := 4.0 * w + 2.0 * l
	var n := cols + 1
	var pos := PackedVector3Array(); pos.resize(n * (rows + 1)); var far := PackedFloat32Array(); far.resize(rows + 1)
	for v in rows + 1: far[v] = d0 if v == 0 else d0 + (d1 - d0) * pow(float(v - 1) / (rows - 1), power)
	var parts := []; parts.resize(rows + 1)
	var id := WorkerThreadPool.add_group_task(func(v: int) -> void:
		var line := PackedVector3Array(); line.resize(n)
		for u in n:
			var q := around * (u % cols) / cols; var r := Vector2.ZERO
			if q < 2.0 * w: r = Vector2(-w + q, end)
			elif q < 2.0 * w + l: r = Vector2(w, end - (q - 2.0 * w))
			elif q < 4.0 * w + l: r = Vector2(w - (q - 2.0 * w - l), Course.S0)
			else: r = Vector2(-w, Course.S0 + (q - 4.0 * w - l))
			var core := Vector2(0, clampf(r.y, Course.S0 + w, end - w))
			var p := r + (r - core).normalized() * far[v]
			line[u] = Vector3(p.x, macro(p.x, p.y) - (skirt if v == 0 else 0.0), -p.y)
		parts[v] = line, rows + 1, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(id)
	for v in rows + 1: for u in n: pos[v * n + u] = parts[v][u]
	for k in sectors:
		var c0 := cols * k / sectors; var c1 := cols * (k + 1) / sectors; var m := c1 - c0 + 1
		var p := PackedVector3Array(); var nor := PackedVector3Array(); var col := PackedColorArray(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
		var org := pos[(rows / 2) * n + (c0 + c1) / 2]
		for v in rows + 1:
			for u in range(c0, c1 + 1):
				p.append(pos[v * n + u] - org)
				var a := pos[mini(v + 1, rows) * n + u] - pos[maxi(v - 1, 1) * n + u]; var b := pos[v * n + (u + 1) % cols] - pos[v * n + (u - 1 + cols) % cols]
				var nn := a.cross(b).normalized()
				nor.append(nn if nn.y > 0.0 else -nn)
				col.append(Color(0, smoothstep(120.0, 900.0, far[v]), 0, 1)); uv.append(Vector2(500, 0))
		for v in rows:
			for u in m - 1:
				var a := v * m + u
				if (p[a + 1] - p[a]).cross(p[a + m] - p[a]).y < 0.0: idx.append_array([a, a + 1, a + m, a + 1, a + m + 1, a + m])
				else: idx.append_array([a, a + m, a + 1, a + 1, a + m, a + m + 1])
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = p; arr[Mesh.ARRAY_NORMAL] = nor; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var node := MeshInstance3D.new()
		node.mesh = am; node.position = org; node.material_override = snow_mat; node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _far() -> void:
	var around := 4.0 * Course.HALF + 2.0 * (course.length + Course.RUNOUT - Course.S0)
	_band(-1.0, 700.0, int(around / 14.0), 26, 1.5, 10, 1.0)
	_band(690.0, 7400.0, 900, 64, 1.6, 16, 30.0)


# ---------------------------------------------------------------- forest

var _casts := PackedVector3Array()                                # x, s and height of every tree

## Paints the shadow of every tree into one map of the slopes, for trees too far away for real shadows (and for the Low preset).
func _tree_shade() -> void:
	var half := 330; var s0 := -90; var w := half * 2; var h := int(course.length) + 420
	var px := PackedByteArray(); px.resize(w * h)
	var az := deg_to_rad(mood.az); var rise := tan(deg_to_rad(mood.elev))
	var dir := Vector2(sin(az), -cos(az))                           # (x, s) away from the sun
	for t in _casts:
		var up := (macro(t.x + dir.x * 8.0, t.y + dir.y * 8.0) - macro(t.x, t.y)) / 8.0
		var long := minf(t.z / maxf(rise + up, 0.12), 45.0); var wide := t.z * 0.17
		for k in int(long) + 1:
			var r := wide * (1.0 - k / (long + 1.0)) + 0.35
			var cx := t.x + dir.x * k + half; var cs := t.y + dir.y * k - s0
			for j in range(-ceili(r), ceili(r) + 1):
				var x := int(cx - dir.y * j); var y := int(cs + dir.x * j)
				if x < 1 or y < 1 or x >= w - 1 or y >= h - 1: continue
				var v := int(235.0 * clampf(r + 0.6 - absf(j), 0.0, 1.0)); var i := y * w + x
				if v > px[i]: px[i] = v
	snow_mat.set_shader_parameter("tree_shade", ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_R8, px)))
	snow_mat.set_shader_parameter("tree_box", Vector4(-half, s0, w, h))
	snow_mat.set_shader_parameter("tree_dark", {"overcast": 0.40, "storm": 0.25, "night": 0.45}.get(course.spec.sky, 0.88))
	var q := Settings.q()
	snow_mat.set_shader_parameter("tree_from", minf(q.shadow_dist, 62.0 * Settings.tree_range) * 0.95)
	_casts.clear()


func _forest() -> void:
	var cells := {}
	for i in course.o_pos.size():
		var p := course.o_pos[i]
		var key := Vector3i(int((p.x + Course.HALF) / 107.0), int((-p.z + 90.0) / 72.0), course.o_kind[i])
		if not cells.has(key): cells[key] = PackedInt32Array()
		cells[key].append(i)
	var r := RandomNumberGenerator.new(); r.seed = 4
	var firs := {}                                                # per patch of hill: tree name -> places, so each patch is few draws
	for key: Vector3i in cells:
		var ids: PackedInt32Array = cells[key]
		var kind := key.z
		var org := Vector3(-Course.HALF + key.x * 107.0 + 53.0, 0, -(key.y * 72.0 - 90.0 + 36.0))
		org.y = course.height(org.x, org.z)
		var xf: Array[Transform3D] = []
		for i in ids:
			var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * course.o_scale[i])
			if kind < Course.Kind.ROCK_A: b = Basis(Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)).normalized(), 0.02) * b
			xf.append(Transform3D(b, course.o_pos[i] - org - Vector3(0, 0.12, 0)))
			if kind < Course.Kind.ASPEN: _casts.append(Vector3(course.o_pos[i].x, -course.o_pos[i].z, 9.0 * course.o_scale[i]))
		if kind >= Course.Kind.ROCK_A: _tree_layer(TREE_NAMES[kind], org, xf, 0.0, 420.0, _rock_mat(), true)
		elif kind == Course.Kind.ASPEN:
			_tree_layer("aspen_0", org, xf, 0.0, 95.0, Models.tree(), true); _tree_layer("aspen_1", org, xf, 95.0, 900.0, Models.tree(), false)
		else:
			var at := Vector2i(key.x, key.y)
			if not firs.has(at): firs[at] = {org = org, pick = {}}
			_firs(kind, firs[at].pick, xf, r)
	for at: Vector2i in firs:
		for n: String in firs[at].pick:
			_tree_layer(n + "_0", firs[at].org, firs[at].pick[n], 0.0, 62.0, Models.fir(n), true)
			_tree_layer(n + "_1", firs[at].org, firs[at].pick[n], 62.0, 0.0, Models.far_tree(), false)
	# Loose forest on the slopes beyond the playable area, down to where the mountains take over.
	var tall: float = 1.0 if course.spec.resort != "alaska" else 0.12
	var patch := FastNoiseLite.new(); patch.seed = 11; patch.frequency = 1.0 / 130.0
	for sg: float in [-1.0, 1.0]:
		for block in ceili((course.length + 700.0) / 260.0):
			for belt in 2:
				var xf: Array[Transform3D] = []
				var org := Vector3(sg * (260.0 if belt == 0 else 520.0), 0, -(block * 260.0 - 60.0))
				org.y = macro(org.x, -org.z)
				for i in int((520 if belt == 0 else 700) * tall * clampf(Settings.tree_range, 0.6, 1.0)):
					var x := sg * (Course.HALF + 3.0 + (200.0 * r.randf() if belt == 0 else 200.0 + 420.0 * r.randf())); var s := -org.z + r.randf_range(-130.0, 130.0)
					if patch.get_noise_2d(x, s) < -0.12: continue
					var y := macro(x, s)
					if absf(macro(x + 3.0, s) - y) > 3.2 or y > TREELINE[course.spec.resort] - _org_y + 120.0: continue
					var t := Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.7, 1.35)), Vector3(x, y - 0.5, -s) - org)
					xf.append(t)
					if absf(x) < 320.0: _casts.append(Vector3(x, s, 9.0 * t.basis.y.length()))
				if xf.size(): _tree_layer("spruce_a_1" if (block + belt) % 2 else "spruce_b_1", org, xf, 0.0, 0.0, Models.far_tree(), false)


## Splits a patch of conifers between the scanned trees that suit it.
func _firs(kind: int, pick: Dictionary, xf: Array[Transform3D], r: RandomNumberGenerator) -> void:
	for t in xf:
		var n := "sapling_a"; var k := 1.0; var slim := r.randf_range(0.70, 0.92)
		if kind == Course.Kind.SPRUCE: n = "spruce_a" if r.randf() < 0.55 else "spruce_b"
		elif kind == Course.Kind.FIR:
			n = "pine_a" if r.randf() < 0.35 else "spruce_b"
			k = 0.95 if n == "pine_a" else 0.78
		if not pick.has(n): pick[n] = [] as Array[Transform3D]
		pick[n].append(Transform3D(t.basis.scaled(Vector3(k * slim, k, k * slim)), t.origin - Vector3(0, 0.25 if n != "sapling_a" else 0.1, 0)))


func _rock_mat() -> ShaderMaterial:
	var utah: bool = course.spec.resort == "utah"
	return Models.shared("rock_red" if utah else "rock_grey", "rock", {rock_tex = load("res://assets/textures/rock_face_03_diffuse.jpg"), tint = Color(0.62, 0.37, 0.28) if utah else Color(0.60, 0.60, 0.63)})


func _tree_layer(mesh: String, org: Vector3, xf: Array[Transform3D], from: float, to: float, mat: Material, shadow: bool) -> void:
	var n := Models.multi(mesh, xf, mat)
	n.position = org
	n.visibility_range_begin = from * Settings.tree_range
	n.visibility_range_end = to * Settings.tree_range
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


# ---------------------------------------------------------------- gates and buildings

const GATE_COLORS := [Color(0.90, 0.12, 0.10), Color(0.08, 0.30, 0.88)]

func _place(name: String, x: float, s: float, yaw := 0.0, scale := 1.0, sink := 0.0) -> MeshInstance3D:
	var n := Models.node(name, _building() if name in ["lodge", "cabin", "barn"] else null)
	n.position = course.point(x, s, -sink); n.rotation.y = yaw; n.scale = Vector3.ONE * scale
	n.visibility_range_end = 900.0
	add_child(n)
	if name in BASE: _bank(n, BASE[name] * scale)
	return n


const BASE := {lodge = Vector2(7.6, 10.1), cabin = Vector2(3.6, 4.6)}      # half width and depth

## Snow drifted against a building's walls. It follows the slope, so nothing hangs in the air on the downhill side.
func _bank(n: Node3D, half: Vector2) -> void:
	const N := 48; const OUT := [0.0, 0.18, 0.42, 0.70, 1.0]
	var pos := PackedVector3Array(); var nor := PackedVector3Array(); var col := PackedColorArray(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	var ground := func(p: Vector3) -> float: return macro(p.x, -p.z)
	for i in N + 1:
		var a := TAU * i / N; var d := Vector2(cos(a), sin(a))
		var wall := d / maxf(absf(d.x) / half.x, absf(d.y) / half.y)
		var turn := Basis(Vector3.UP, n.rotation.y); var w := n.position + turn * Vector3(wall.x, 0, wall.y); var away := turn * Vector3(d.x, 0, d.y)
		var top := maxf(ground.call(w) + 0.5, n.position.y + 1.25 + 0.25 * sin(a * 5.0 + n.position.x))
		var long := clampf((top - ground.call(w)) * 2.6, 2.0, 11.0)
		for t: float in OUT:
			var p := w + away * (t * long - 0.3)
			p.y = lerpf(top, ground.call(p) - 0.12, 1.0 - (1.0 - t) * (1.0 - t)); pos.append(p - n.position)
			col.append(Color(0.56, 0, _lamp_at(p), 1)); uv.append(Vector2(500, 0)); nor.append(Vector3.UP)
	var m := OUT.size()
	for i in N + 1:
		for j in m:
			var k := i * m + j
			var e := (pos[((i + 1) % N) * m + j] - pos[((i - 1 + N) % N) * m + j]).cross(pos[i * m + mini(j + 1, m - 1)] - pos[i * m + maxi(j - 1, 0)]).normalized()
			if e.y < 0.0: e = -e
			var g := Vector3(ground.call(n.position + pos[k] - Vector3(2, 0, 0)) - ground.call(n.position + pos[k] + Vector3(2, 0, 0)), 4.0, ground.call(n.position + pos[k] - Vector3(0, 0, 2)) - ground.call(n.position + pos[k] + Vector3(0, 0, 2))).normalized()
			nor[k] = e.lerp(g, OUT[j]).normalized()                    # takes on the slope's own shading at the edge
			if i < N and j < m - 1:
				for q: Array in [[k, k + 1, k + m], [k + 1, k + m + 1, k + m]]:
					if (pos[q[1]] - pos[q[0]]).cross(pos[q[2]] - pos[q[0]]).y > 0.0: q.reverse()
					idx.append_array(q)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_NORMAL] = nor; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var node := MeshInstance3D.new(); node.mesh = mesh; node.position = n.position; node.material_override = snow_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node.visibility_range_end = 900.0; add_child(node)


func _building() -> ShaderMaterial:
	var t := "res://assets/textures/"
	return Models.shared("building%d" % int(lamps.size() > 0), "building", {plank = load(t + "weathered_plank_siding_diffuse.jpg"), plank_n = load(t + "weathered_plank_siding_nor_gl.jpg"),
		stone = load(t + "rustic_stone_wall_diffuse.jpg"), stone_n = load(t + "rustic_stone_wall_nor_gl.jpg"), snow_n = load(t + "snow_02_nor_gl.jpg"),
		lit = 1.5 if lamps.size() else {"golden": 0.7, "storm": 0.6, "overcast": 0.35}.get(course.spec.sky, 0.65)})


func _gates() -> void:
	for gi in course.gates.size():
		var g := course.gates[gi]
		var root := Node3D.new()
		var color: Color = GATE_COLORS[gi % 2]
		if Settings.gate_palette == 1: color = [Color(1.0, 0.55, 0.0), Color(0.35, 0.10, 0.75)][gi % 2]
		var mat := Models.shared("gate_%d_%d" % [gi % 2, Settings.gate_palette], "prop", {tint = color, use_tint = true, lamp = Vector3.ONE * (0.55 if lamps.size() else 0.12)})
		for sg: float in [-1.0, 1.0]:
			var x: float = g.x + sg * g.w * 0.5
			var pole := Node3D.new()
			pole.position = course.point(x, g.s)
			var a := Models.node("gate_pole", mat); a.scale = Vector3(1.8, 1.0, 1.8); pole.add_child(a)
			if course.type != "slalom":
				var b := Models.node("gate_pole", mat); b.position.x = sg * 0.72; b.scale = Vector3(1.8, 1, 1.8); pole.add_child(b)
				var f := Models.node("gate_flag", mat); f.position.x = sg * 0.36; pole.add_child(f)
			root.add_child(pole)
		add_child(root)
		gate_nodes.append(root)
	for i in course.rings.size():
		var n := Models.node("ring", Models.shader_mat("ring", {color = Color(1.0, 0.72, 0.18) if course.type == "freeride" else Color(1.0, 0.28, 0.14)}))
		n.position = course.rings[i].pos; n.scale = Vector3.ONE * course.rings[i].r
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = 420.0
		add_child(n); ring_nodes.append(n)
	for r in course.rails:
		var n := Models.node("rail")
		var ab: Vector3 = r.b - r.a
		n.position = (r.a + r.b) * 0.5
		n.basis = Basis.looking_at(ab.normalized()).scaled_local(Vector3(1.6, 1.0, ab.length() / 12.0))
		add_child(n)


## Bends a gate pole out of the way after contact.
func hit_gate(i: int, side: int, push: float) -> void: _hits.append({n = gate_nodes[i].get_child(side), t = 0.0, p = clampf(push, 0.5, 1.6)})


func ring_done(i: int, got: bool) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(ring_nodes[i], "scale", ring_nodes[i].scale * (1.25 if got else 0.8), 0.30).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: ring_nodes[i].material_override.set_shader_parameter("fade", v), 1.0, 0.0, 0.25)


func _furniture() -> void:
	var c0 := course.sample(course.center, 0.0); var L := course.length; var c1 := course.sample(course.center, L)
	var w1 := course.sample(course.half_w, L)
	var wild: bool = Catalog.RESORTS[course.spec.resort].props == "wild"
	if not wild:
		_place("start_hut", c0, -3.5)
		_place("groomer", c0 + 19.0, -16.0, 0.6)
	var arch := _place("finish_arch", c1, L)
	for sg: float in [1.0, -1.0]:
		var t := _sign("FINISH", 190, Color.WHITE); t.position = Vector3(0, 7.2, sg * 0.56); t.rotation.y = 0.0 if sg > 0.0 else PI; arch.add_child(t)
	if wild: _place("cabin", c1 + 34.0, L + 60.0, -0.5); return

	# Crowd, banners and nets around the finish.
	var r := RandomNumberGenerator.new(); r.seed = 12
	var fans: Array[Transform3D] = []; var cols := PackedColorArray()
	for sg: float in [-1.0, 1.0]:
		for i in 150:
			var s := L - 18.0 + r.randf() * 90.0
			var x := c1 + sg * (w1 + 2.6 + r.randf() * 5.0)
			fans.append(Transform3D(Basis(Vector3.UP, -sg * PI * 0.5 + r.randf_range(-0.5, 0.5)).scaled(Vector3.ONE * r.randf_range(0.92, 1.08)), course.point(x, s)))
			var c := Color.from_hsv(r.randf(), r.randf_range(0.45, 0.85), r.randf_range(0.5, 0.95)); c.a = r.randf()
			cols.append(c)
		for i in 15: _banner(c1 + sg * (w1 + 1.4), L - 20.0 + i * 6.0, sg, i)
	for k in 3:
		var some: Array[Transform3D] = []; var tint := PackedColorArray()
		for i in range(k, fans.size(), 3): some.append(fans[i]); tint.append(cols[i])
		var crowd := Models.multi("fan_%d" % k, some, Models.shared("fans", "prop", {instance_tint = true, lamp = Vector3.ONE * (0.4 if lamps.size() else 0.0)}), tint)
		crowd.visibility_range_end = 380.0
		add_child(crowd)
	var props: String = Catalog.RESORTS[course.spec.resort].props
	_place("lodge", c1 + 4.0, L + 118.0, 0.0, 1.25, 1.1)
	for i in 5:
		var sg := -1.0 if i % 2 else 1.0
		_place("barn" if props == "village" and i == 1 else "cabin", c1 + sg * (w1 + 27.0 + i * 5.0), L + 22.0 + i * 22.0, sg * 1.2 + i * 0.3, 1.1, 0.9)
	if course.type in ["downhill", "gs", "skicross"]:
		var xf: Array[Transform3D] = []
		var s := 40.0
		while s < L - 30.0:
			for sg: float in [-1.0, 1.0]:
				var a := course.point(course.sample(course.center, s) + sg * (course.sample(course.half_w, s) + 2.6), s)
				var b := course.point(course.sample(course.center, s + 8.0) + sg * (course.sample(course.half_w, s + 8.0) + 2.6), s + 8.0)
				if fmod(s, 160.0) < 90.0: xf.append(Transform3D(Basis((b - a).cross(Vector3.UP).normalized(), Vector3.UP, (a - b) / 8.0), (a + b) * 0.5))
			s += 8.0
		for i in ceili(xf.size() / 24.0):
			var part: Array[Transform3D] = []
			part.assign(xf.slice(i * 24, i * 24 + 24))
			var org := part[0].origin
			for k in part.size(): part[k].origin -= org
			for kind: String in ["net", "net_posts"]:
				var n := Models.multi(kind, part, Models.shared("net", "net", {cords = load("res://assets/textures/net.png")}) if kind == "net" else null)
				n.position = org; n.visibility_range_end = 320.0
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(n)
	for i in lamps.size():
		var n := Models.node("floodlight")
		n.position = lamps[i]; n.rotation.y = 0.0 if i % 2 == 0 else PI
		n.visibility_range_end = 500.0; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	_lift()


func _sign(text: String, size: int, color: Color) -> Label3D:
	var t := Label3D.new()
	t.text = text; t.font = load("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf"); t.font_size = size; t.pixel_size = 0.01; t.outline_size = 0
	t.modulate = color; t.shaded = true; t.double_sided = false; t.alpha_cut = Label3D.ALPHA_CUT_DISCARD; t.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	t.visibility_range_end = 260.0
	return t


func _banner(x: float, s: float, sg: float, i: int) -> void:
	var n := _place("banner", x, s)
	var along := (course.point(x, s + 3.0) - course.point(x, s - 3.0)) / 6.0        # leans with the hill, so the fence has no gaps
	n.basis = Basis(along, Vector3.UP, along.cross(Vector3.UP).normalized())
	var t := _sign(["BLUEBIRD", "AMERICAN WINTER TOUR", "HALLORAN SKI CO", "SKI PATROL"][i % 4], 74, Color("14213d") if i % 4 == 2 else Color.WHITE)
	t.transform = Transform3D(Basis(-along * sg, Vector3.UP, Vector3(-sg, 0, 0)), n.position + Vector3(-sg * 0.06, 0.65, 0)); add_child(t)
	var c: Color = [Color("0f3c86"), Color("d8342f"), Color("f2b035"), Color("1f6b4f")][i % 4]
	n.material_override = Models.shared("banner%d" % (i % 4), "prop", {tint = c, use_tint = true, lamp = Vector3.ONE * (0.35 if lamps.size() else 0.0)})
	n.visibility_range_end = 300.0


func _lift() -> void:
	var s := -30.0
	while s < course.length + 20.0:
		var x := clampf(course.sample(course.center, course.length * 0.5) + 72.0, 60.0, 118.0)
		_place("lift_tower", x, s)
		_chair_path.append(course.point(x, s, 13.4))
		s += 62.0
	chairs = Models.multi("chair", [] as Array[Transform3D], Models.prop())
	chairs.multimesh.instance_count = mini(70, _chair_path.size() * 5)
	chairs.custom_aabb = AABB(Vector3(-200, -2000, -course.length - 200), Vector3(400, 4000, course.length + 400))
	chairs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chairs)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for sg: float in [-3.4, 3.4]:
		for i in _chair_path.size() - 1:
			for k in 6: im.surface_add_vertex(_cable(i + k / 6.0, sg)); im.surface_add_vertex(_cable(i + (k + 1) / 6.0, sg))
	im.surface_end()
	var n := MeshInstance3D.new(); n.mesh = im
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(0.10, 0.11, 0.14)
	n.material_override = m
	add_child(n)


func _cable(f: float, side: float) -> Vector3:
	var i := clampi(int(f), 0, _chair_path.size() - 2); var t := f - i
	return _chair_path[i].lerp(_chair_path[i + 1], t) + Vector3(side, -sin(t * PI) * 1.3, 0)


func _process(dt: float) -> void:
	_time += dt
	if chairs:
		var n := chairs.multimesh.instance_count; var span := float(_chair_path.size() - 1)
		for i in n:
			var f := fposmod(float(i) / n * 2.0 + _time * 0.0011 * 62.0 / span * 2.0, 2.0)
			var up := f > 1.0
			var p := _cable((2.0 - f if up else f) * span * 0.999, 3.4 if up else -3.4)
			chairs.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI if up else 0.0).rotated(Vector3.FORWARD, sin(_time * 0.9 + i) * 0.04), p))
	for i in range(_hits.size() - 1, -1, -1):
		var q := _hits[i]
		q.t += dt
		q.n.rotation.x = -q.p * exp(-q.t * 3.6) * cos(q.t * 17.0)
		if q.t > 1.6: q.n.rotation.x = 0.0; _hits.remove_at(i)
