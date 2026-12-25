class_name Course extends RefCounted
## One mountain run: heights, piste, gates, jumps, rails and obstacles. No rendering in here.
##
## Distance down the run is `s`; the world position is (x, height, -s).

const CELL := 2.0
const HALF := 160.0
const COLS := 161
const S0 := -90.0
const RUNOUT := 150.0
const HASH := 8.0

enum Kind { SPRUCE, FIR, SAPLING, ASPEN, ROCK_A, ROCK_B, ROCK_C, HOODOO }

var spec: Dictionary
var type := "gs"
var length := 1000.0
var rows := 0
var h := PackedFloat32Array()
var center := PackedFloat32Array()   # piste centre per row
var half_w := PackedFloat32Array()   # piste half width per row
var line := PackedFloat32Array()     # racing line per row
var line_v := PackedFloat32Array()   # speed the line allows per row
var elev := PackedFloat32Array()     # centreline height per row
var gates: Array[Dictionary] = []    # {s, x, w, side}
var kickers: Array[Dictionary] = []  # {s, x, len, w, height}
var rails: Array[Dictionary] = []    # {a, b}
var rings: Array[Dictionary] = []    # {pos, r}
# Obstacles, one entry per tree or rock.
var o_pos := PackedVector3Array()
var o_scale := PackedFloat32Array()
var o_kind := PackedByteArray()
var o_rad := PackedFloat32Array()
var _hash := {}
var _bumps: Array[Vector4] = []      # rollers: s, half length, height, 0
var _noise := FastNoiseLite.new()
var _rough := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()


static func build(p_spec: Dictionary) -> Course:
	var c := Course.new()
	c.spec = p_spec
	c._generate()
	return c


func _generate() -> void:
	type = spec.type
	length = float(spec.length)
	rng.seed = int(spec.seed)
	_noise.seed = int(spec.seed); _noise.frequency = 1.0 / 70.0; _noise.fractal_octaves = 3
	_rough.seed = int(spec.seed) + 9; _rough.frequency = 1.0 / 13.0; _rough.fractal_octaves = 2
	rows = int((length + RUNOUT - S0) / CELL) + 1
	_plan_features()
	_plan_centreline()
	_fill_heights()
	_place_gates()
	_place_rails_and_rings()
	_plan_line()
	_scatter()


func row_f(s: float) -> float: return clampf((s - S0) / CELL, 0.0, rows - 1.001)

func sample(arr: PackedFloat32Array, s: float) -> float:
	var f := row_f(s); var i := int(f)
	return lerpf(arr[i], arr[i + 1], f - i)


# ---------------------------------------------------------------- layout

func _plan_features() -> void:
	var jumpy: bool = type in ["slopestyle", "skicross", "freeride", "avalanche"]
	if not jumpy and type != "downhill": return
	var s := 95.0
	var rail_next := false
	while s < length - 110.0:
		match type:
			"slopestyle":
				if rail_next:
					rails.append({s = s, side = (-1.0 if rng.randf() < 0.5 else 1.0) * 4.5})
					s += 62.0
				else:
					var big := rng.randf_range(2.3, 3.5) * lerpf(0.85, 1.1, s / length)
					kickers.append({s = s, x = 0.0, len = 7.0 + big * 1.9, w = 10.0, height = big})
					s += 118.0
				rail_next = not rail_next
			"skicross":
				if rng.randf() < 0.5:
					for k in 3: _bumps.append(Vector4(s + k * 15.0, 6.0, rng.randf_range(0.8, 1.15), 0))
					s += 118.0
				else:
					kickers.append({s = s, x = 0.0, len = 11.0, w = 60.0, height = rng.randf_range(1.5, 2.3)})
					s += 135.0
			"downhill":
				kickers.append({s = s + 90.0, x = 0.0, len = 15.0, w = 80.0, height = rng.randf_range(1.3, 2.0)})
				s += rng.randf_range(420.0, 560.0)
			_:
				kickers.append({s = s, x = rng.randf_range(-26.0, 26.0), len = 12.0, w = 13.0, height = rng.randf_range(2.0, 3.3)})
				s += rng.randf_range(80.0, 125.0)


func _plan_centreline() -> void:
	center.resize(rows); half_w.resize(rows); elev.resize(rows)
	var pitch: float = spec.pitch
	var bend: float = spec.get("bend", 34.0)
	var width: float = spec.get("width", 17.0)
	var free := type in ["freeride", "avalanche"]
	var y := 0.0
	for j in rows:
		var s := S0 + j * CELL
		var ease_in := smoothstep(20.0, 170.0, s) * (1.0 - smoothstep(length - 160.0, length - 20.0, s))
		center[j] = (_noise.get_noise_2d(s * 0.24, 500.0) * 1.9 * bend + sin(s / 210.0 + spec.seed) * bend * 0.45) * ease_in
		half_w[j] = width * (1.0 + 0.18 * _noise.get_noise_2d(s * 0.5, -900.0)) + 9.0 * smoothstep(length - 60.0, length, s)
		var p := pitch * (1.0 + (0.16 if type == "slopestyle" else 0.55) * _noise.get_noise_2d(s * 0.28, 77.0))
		if type == "slopestyle":
			for k in kickers: p += 0.10 * smoothstep(8.0, 20.0, s - k.s) * (1.0 - smoothstep(45.0, 70.0, s - k.s)) - 0.07 * smoothstep(-38.0, -22.0, s - k.s) * (1.0 - smoothstep(-6.0, 4.0, s - k.s))
		if free: p = maxf(p, pitch * 0.75)
		p *= smoothstep(-8.0, 16.0, s) * (1.0 - smoothstep(length - 25.0, length + 45.0, s))
		p -= 0.16 * smoothstep(length + 55.0, length + 130.0, s)
		y -= p * CELL
		elev[j] = y


func _fill_heights() -> void:
	h.resize(rows * COLS)
	var tasks := mini(8, OS.get_processor_count())
	var parts: Array[PackedFloat32Array] = []
	parts.resize(tasks)
	var per := ceili(float(rows) / tasks)
	var id := WorkerThreadPool.add_group_task(func(k: int) -> void:
		var from := k * per
		var to := mini(rows, from + per)
		var out := PackedFloat32Array()
		out.resize(maxi(0, to - from) * COLS)
		var i := 0
		for j in range(from, to):
			for c in COLS:
				out[i] = _raw_height(-HALF + c * CELL, S0 + j * CELL, j)
				i += 1
		parts[k] = out, tasks, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(id)
	h = PackedFloat32Array()
	for p in parts: h.append_array(p)


func _raw_height(x: float, s: float, j: int) -> float:
	var free := type == "freeride" or type == "avalanche"
	var d := x - center[j]
	var a := absf(d)
	var off := a - half_w[j]
	var y := elev[j]
	var live := smoothstep(8.0, 60.0, s) * (1.0 - smoothstep(length - 70.0, length - 5.0, s))
	if off > 0.0:
		var soft := smoothstep(0.0, 24.0, off)
		y += off * 0.10 * soft + off * off * 0.0030 + _noise.get_noise_2d(x, s) * 7.0 * soft + _rough.get_noise_2d(x, s) * 0.85 * soft
	if free:
		y += (_noise.get_noise_2d(x * 1.3, s * 0.9) * 5.5 + _rough.get_noise_2d(x * 0.6, s * 0.6) * 0.8) * live * (1.0 - smoothstep(0.0, 30.0, off))
	else:
		y += _rough.get_noise_2d(x * 0.7, s * 0.7) * 0.14 * live
		if type == "skicross" and j > 1 and j < rows - 2:      # banked turns
			var curve := (center[j + 1] - 2.0 * center[j] + center[j - 1]) * 120.0
			y -= clampf(curve, -1.0, 1.0) * d * 0.16 * live * clampf(1.0 - off / 20.0, 0.0, 1.0)
	for b in _bumps:
		var u := absf(s - b.x) / b.y
		if u < 1.0: y += b.z * (0.5 + 0.5 * cos(u * PI)) * (1.0 - smoothstep(0.0, 5.0, off))
	return y


# ---------------------------------------------------------------- queries

func grid_height(x: float, z: float) -> float:
	var fc := clampf((x + HALF) / CELL, 0.0, COLS - 1.001)
	var fr := clampf((-z - S0) / CELL, 0.0, rows - 1.001)
	var c := int(fc); var r := int(fr); var i := r * COLS + c
	fc -= c; fr -= r
	return lerpf(lerpf(h[i], h[i + 1], fc), lerpf(h[i + COLS], h[i + COLS + 1], fc), fr)


## Height added by a jump at this spot, and its uphill gradient along s.
func kicker_at(x: float, s: float) -> Vector2:
	for k in kickers:
		var t: float = (s - k.s + k.len) / k.len
		if t > 0.0 and t <= 1.0:
			var side: float = absf(x - k.wx) - k.w * 0.5
			if side < 1.2:
				var m := 1.0 - clampf(side / 1.2, 0.0, 1.0)
				return Vector2(k.height * pow(t, 1.9), 1.9 * k.height / k.len * pow(t, 0.9)) * m
	return Vector2.ZERO


func height(x: float, z: float) -> float:
	return grid_height(x, z) + kicker_at(x, -z).x


func normal(x: float, z: float) -> Vector3:
	var dx := (grid_height(x + 1.2, z) - grid_height(x - 1.2, z)) / 2.4
	var dz := (grid_height(x, z + 1.2) - grid_height(x, z - 1.2)) / 2.4
	return Vector3(-dx, 1.0, -(dz - kicker_at(x, -z).y)).normalized()


## Metres outside the groomed run; negative while on it.
func off_piste(x: float, s: float) -> float: return absf(x - sample(center, s)) - sample(half_w, s)


## Did a skier moving from `a` to `b` pass through ring `i`? Generous above, so jumps over it count.
func ring_hit(i: int, a: Vector3, b: Vector3) -> bool:
	var p: Vector3 = rings[i].pos
	var q := a.lerp(b, clampf(inverse_lerp(a.z, b.z, p.z), 0.0, 1.0)) if absf(a.z - b.z) > 0.001 else b
	return absf(q.x - p.x) < 5.0 and q.y - p.y > -4.0 and q.y - p.y < 9.0


func point(x: float, s: float, lift := 0.0) -> Vector3: return Vector3(x, height(x, -s) + lift, -s)


func drop() -> float: return elev[int(row_f(0.0))] - elev[int(row_f(length))]


# ---------------------------------------------------------------- course furniture

func _place_gates() -> void:
	for k in kickers: k.wx = clampf(sample(center, k.s) + k.x, -HALF + 20.0, HALF - 20.0)
	var gap := 0.0; var swing := 0.0; var w := 0.0
	match type:
		"slalom": gap = 24.0; swing = 4.6; w = 6.5
		"gs": gap = 42.0; swing = 9.5; w = 9.0
		"downhill": gap = 96.0; swing = 9.0; w = 13.0
		"skicross": gap = 150.0; swing = 0.0; w = 26.0
		_: return
	var s := 62.0; var side := 1.0 if rng.randf() < 0.5 else -1.0
	while s < length - 40.0:
		var blocked := false
		for k in kickers: blocked = blocked or (s > k.s - k.len - 6.0 and s < k.s + 34.0)
		if blocked:
			s += 12.0
			continue
		gates.append({s = s, x = sample(center, s) + side * swing * rng.randf_range(0.8, 1.12), w = w, side = side})
		side = -side
		s += gap * rng.randf_range(0.93, 1.1)


func _place_rails_and_rings() -> void:
	for r in rails:
		var x: float = sample(center, r.s) + r.side
		r.a = point(x, r.s, 0.55); r.b = point(x, r.s + 17.0, 0.95)
	if type != "freeride" and type != "avalanche": return
	var s := 80.0; var x_prev := 0.0
	while s < length - 60.0:
		var w := sample(half_w, s) * 0.55
		var x := clampf(x_prev + rng.randf_range(-22.0, 22.0), -w, w)
		for k in kickers:                                        # rings sit in the flight path of nearby jumps
			if s > k.s - 26.0 and s < k.s + 26.0: x = k.x; s = k.s + 13.0
		var lift := 2.0
		for k in kickers: if absf(s - k.s - 13.0) < 0.1: lift = 3.4
		x_prev = x
		rings.append({pos = point(sample(center, s) + x, s, lift), r = 4.2})
		s += rng.randf_range(58.0, 82.0)


func _plan_line() -> void:
	var pts := PackedVector2Array([Vector2(S0, 0.0), Vector2(0.0, 0.0), Vector2(26.0, sample(center, 26.0))])
	if type in ["slalom", "gs", "downhill"]:
		for g in gates: pts.append(Vector2(g.s, g.x - g.side * g.w * 0.22))
	elif type == "slopestyle":
		for k in kickers: pts.append(Vector2(k.s - 24.0, k.wx)); pts.append(Vector2(k.s + 34.0, k.wx))
		for r in rails: pts.append(Vector2(r.s - 14.0, r.a.x)); pts.append(Vector2(r.s + 20.0, r.a.x))
	elif rings:
		for r in rings: pts.append(Vector2(-r.pos.z, r.pos.x))
	else:
		var s := 40.0
		while s < length: pts.append(Vector2(s, sample(center, s))); s += 30.0
	pts.append(Vector2(length + 8.0, sample(center, length)))
	pts.append(Vector2(length + RUNOUT, sample(center, length + RUNOUT)))
	var arr: Array = Array(pts)
	arr.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	line.resize(rows)
	var i := 0
	for j in rows:
		var s := S0 + j * CELL
		while i < arr.size() - 2 and arr[i + 1].x < s: i += 1
		var a: Vector2 = arr[i]; var b: Vector2 = arr[i + 1]
		var t := clampf((s - a.x) / maxf(b.x - a.x, 0.01), 0.0, 1.0)
		line[j] = lerpf(a.y, b.y, (1.0 - cos(t * PI)) * 0.5)
	for pass_i in (3 if type == "slalom" else 7):
		var src := line.duplicate()
		for j in range(1, rows - 1): line[j] = (src[j - 1] + 2.0 * src[j] + src[j + 1]) * 0.25
	line_v.resize(rows)
	line_v.fill(60.0)
	for j in range(3, rows - 3):
		var k := absf(line[j + 3] - 2.0 * line[j] + line[j - 3]) / 36.0
		line_v[j] = minf(60.0, sqrt(11.5 / maxf(k, 0.0005)))
	for j in range(rows - 2, 0, -1):                              # brake in time for the next turn
		line_v[j] = minf(line_v[j], sqrt(line_v[j + 1] * line_v[j + 1] + 2.0 * 3.2 * CELL))


func _scatter() -> void:
	var free := type == "freeride" or type == "avalanche"
	var kinds: Array = spec.get("trees", [Kind.SPRUCE, Kind.FIR, Kind.SAPLING])
	var density: float = spec.get("density", 0.6)
	var step := 5.6
	var s := -70.0
	while s < length + RUNOUT - 12.0:
		var mid := sample(center, s); var w := sample(half_w, s); var ln := sample(line, s)
		var near_ends := s < 34.0 or s > length - 14.0
		var x := -HALF + 6.0
		while x < HALF - 6.0:
			var px := x + rng.randf_range(-2.4, 2.4); var ps := s + rng.randf_range(-2.4, 2.4)
			var off := absf(px - mid) - w
			x += step
			var p := density * smoothstep(-0.35, 0.4, _noise.get_noise_2d(px * 1.5, ps * 1.5 + 4000.0))
			if near_ends and off < 26.0: continue
			if off < 5.0:
				if not free or absf(px - ln) < 9.0: continue
				p *= 0.13
			else: p *= smoothstep(3.0, 22.0, off) * 0.75 + 0.25
			if rng.randf() > p: continue
			if free and _near_kicker(px, ps): continue
			var kind: int = kinds[rng.randi() % kinds.size()]
			if rng.randf() < float(spec.get("rocks", 0.05)): kind = spec.get("rock_kinds", [Kind.ROCK_A, Kind.ROCK_B, Kind.ROCK_C])[rng.randi() % 3]
			_add_obstacle(kind, px, ps, rng.randf_range(0.72, 1.28))
		s += step


func _near_kicker(x: float, s: float) -> bool:
	for k in kickers: if absf(x - k.wx) < 13.0 and s > k.s - 45.0 and s < k.s + 60.0: return true
	return false


func _add_obstacle(kind: int, x: float, s: float, scale: float) -> void:
	var rad := 0.42 * scale
	match kind:
		Kind.SAPLING: rad = 0.0
		Kind.ASPEN: rad = 0.25 * scale
		Kind.ROCK_A, Kind.ROCK_B, Kind.ROCK_C: scale *= rng.randf_range(0.8, 2.1); rad = 0.95 * scale
		Kind.HOODOO: scale *= rng.randf_range(1.2, 2.4); rad = 0.9 * scale
	var i := o_pos.size()
	o_pos.append(point(x, s)); o_scale.append(scale); o_kind.append(kind); o_rad.append(rad)
	if rad > 0.0:
		var key := Vector2i(floori(x / HASH), floori(s / HASH))
		if not _hash.has(key): _hash[key] = PackedInt32Array()
		_hash[key].append(i)


## Index of the solid obstacle nearest to (x, s) within `reach` of its surface, or -1.
func obstacle_near(x: float, s: float, reach: float) -> int:
	var best := -1; var bd := reach
	var kx := floori(x / HASH); var ks := floori(s / HASH)
	for i in range(kx - 1, kx + 2):
		for j in range(ks - 1, ks + 2):
			var list: Variant = _hash.get(Vector2i(i, j))
			if list == null: continue
			for id: int in list:
				var p := o_pos[id]
				var d := Vector2(p.x - x, -p.z - s).length() - o_rad[id]
				if d < bd: bd = d; best = id
	return best
