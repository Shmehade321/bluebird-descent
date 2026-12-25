class_name SkierView extends Node3D
## The visible skier. Every pose is computed from the simulation, so nothing needs an animation file.

const REST_ARM := Vector3(0.7071, -0.7071, 0.0)
const PAL_FIXED := {3: "3a3f49", 4: "1c1e23", 6: "101018", 7: "d9a184", 9: "4a2b1a", 10: "1b1c20", 11: "aab0b8"}
const REGIONS := 12

# Bone lengths and joint offsets, read from the model.
var THIGH := 0.0
var SHIN := 0.0
var UPPER := 0.0
var FORE := 0.0
var _off: Dictionary[String, Vector3] = {}

var body: MeshInstance3D
var skel: Skeleton3D
var skis: Array[MeshInstance3D] = []
var poles: Array[MeshInstance3D] = []
var mat: ShaderMaterial
var ski_mat: ShaderMaterial
var pole_mat: ShaderMaterial
var ski_tips: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _rest: Array[Vector3] = []
var _parent: Array[int] = []
var _id := {}
var _g: Array[Transform3D] = []
# Smoothed pose inputs.
var crouch := 0.35
var tuck := 0.0
var lean := 0.0
var plow := 0.0
var air := 0.0
var grab := 0.0
var _grab_kind := 1
var _bump := 0.0
var _bump_v := 0.0
var _t := 0.0
var _swing := 0.0
var _swing_side := 1.0
var _up := Vector3.UP
var _face := 0.0
var _tumble := Vector3.ZERO


## `lite` uses the lighter body, for rivals and slow machines.
static func make(outfit: Array, ski: Dictionary, lite := false) -> SkierView:
	var v := SkierView.new()
	v._setup(outfit, ski, lite)
	return v


func _setup(outfit: Array, ski: Dictionary, lite: bool) -> void:
	skel = Skeleton3D.new()
	for b: Array in Models.meta("skier").bones:
		var i := skel.add_bone(b[0])
		var p := Vector3(b[2][0], b[2][1], b[2][2])
		_id[b[0]] = i; _rest.append(p); _parent.append(int(b[1])); _g.append(Transform3D(Basis(), p))
		if int(b[1]) >= 0: skel.set_bone_parent(i, int(b[1]))
		skel.set_bone_rest(i, Transform3D(Basis(), p - (_rest[int(b[1])] if int(b[1]) >= 0 else Vector3.ZERO)))
	THIGH = _rest[_id.thigh_l].distance_to(_rest[_id.shin_l]); SHIN = _rest[_id.shin_l].distance_to(_rest[_id.foot_l])
	UPPER = _rest[_id.arm_l].distance_to(_rest[_id.fore_l]); FORE = _rest[_id.fore_l].distance_to(_rest[_id.hand_l])
	for q: Array in [["spine", "hips"], ["chest", "spine"], ["head", "chest"], ["thigh_l", "hips"], ["thigh_r", "hips"], ["arm_l", "chest"], ["arm_r", "chest"]]: _off[q[0]] = _rest[_id[q[0]]] - _rest[_id[q[1]]]
	add_child(skel)
	mat = Models.shader_mat("skier", {weave = load("res://assets/textures/terlenka_nor_gl.jpg")})
	body = Models.node("skier_lo" if lite else "skier", mat)
	skel.add_child(body)
	var skin := skel.create_skin_from_rest_transforms()
	body.skin = skin
	body.skeleton = NodePath("..")
	body.custom_aabb = AABB(Vector3(-1.5, -1, -1.5), Vector3(3, 3.4, 3))
	ski_mat = Models.shader_mat("ski"); pole_mat = Models.shader_mat("prop", {use_tint = true})
	for i in 2:
		var s := Models.node("ski", ski_mat); add_child(s); skis.append(s)
		var p := Models.node("pole", pole_mat); add_child(p); poles.append(p)
	dress(outfit, ski)


func dress(outfit: Array, ski: Dictionary) -> void:
	var pal: Array[Color] = []
	for i in REGIONS: pal.append(Color(PAL_FIXED.get(i, "ffffff")))
	pal[0] = Color(outfit[0]); pal[1] = Color(outfit[1]); pal[2] = Color(outfit[2]); pal[5] = Color(outfit[3]); pal[8] = Color(outfit[2]).lerp(Color(outfit[1]), 0.25)
	mat.set_shader_parameter("pal", pal)
	ski_mat.set_shader_parameter("tint", Color(ski.a)); ski_mat.set_shader_parameter("tint_b", Color(ski.b))
	pole_mat.set_shader_parameter("tint", Color(outfit[1]))


func set_lamp(v: Vector3) -> void:
	mat.set_shader_parameter("lamp", v); ski_mat.set_shader_parameter("lamp", v)


func bump(v: float) -> void: _bump_v -= clampf(v, 0.0, 14.0) * 0.55


func plant(side: float) -> void: _swing = 1.0; _swing_side = side


## Follows the simulation. `pos` is the interpolated snow contact point.
func follow(sim: SkiSim, pos: Vector3, c: SkiSim.Controls, dt: float) -> void:
	_t += dt
	var k := 1.0 - exp(-9.0 * dt)
	var ground := sim.state == SkiSim.State.GROUND or sim.state == SkiSim.State.DONE
	var flying := sim.state == SkiSim.State.AIR
	var v := sim.speed()
	tuck = lerpf(tuck, 1.0 if c.tuck and not c.brake and ground and absf(sim.lean) < 0.75 else 0.0, k)
	plow = lerpf(plow, 1.0 if c.brake and ground else 0.0, k)
	if ground and signf(sim.lean) != signf(lean) and absf(sim.lean) > 0.12 and v > 5.0 and v < 24.0: plant(signf(sim.lean))
	lean = lerpf(lean, sim.lean if ground else 0.0, 1.0 - exp(-12.0 * dt))
	air = lerpf(air, 1.0 if flying else 0.0, k)
	grab = lerpf(grab, 1.0 if sim.grab else 0.0, 1.0 - exp(-13.0 * dt))
	if sim.grab: _grab_kind = sim.grab
	_swing = maxf(0.0, _swing - dt * 2.7)
	var want := 0.34 + sim.load * 0.42 + absf(lean) * 0.12 + plow * 0.10 + (0.30 if sim.state == SkiSim.State.RAIL else 0.0)
	if flying: want = 0.42 if absf(sim.flip) + absf(sim.spin) > 60.0 else 0.46
	if v < 1.0 and ground: want = 0.16
	crouch = lerpf(crouch, want, k)
	_bump_v += (-_bump * 130.0 - _bump_v * 15.0) * dt
	_bump = clampf(_bump + _bump_v * dt, -0.5, 0.16)

	position = pos
	_up = _up.lerp(sim.normal if not flying else Vector3.UP.lerp(sim.normal, 0.55), 1.0 - exp(-(16.0 if ground else 3.5) * dt)).normalized()
	var yaw := sim.yaw + (PI if sim.switched else 0.0) + deg_to_rad(sim.spin)
	if ground: yaw += -sim.lean * 0.02
	if sim.state == SkiSim.State.RAIL: yaw += PI * 0.42
	_face = yaw
	var fwd := SkiSim.dir(yaw)
	fwd = (fwd - _up * fwd.dot(_up)).normalized()
	basis = Basis.looking_at(fwd, _up)
	if flying and absf(sim.flip) > 0.1:
		var pivot := _up * 0.95
		var rot := Basis(basis.x, deg_to_rad(sim.flip))
		basis = rot * basis
		position = pos + pivot - rot * pivot
	if sim.state == SkiSim.State.CRASH:
		_tumble += Vector3(7.5, 3.1, 4.3) * dt * clampf(sim.crash_time * 0.9, 0.0, 1.0) * clampf(v * 0.12, 0.25, 1.5)
		var r := Basis.from_euler(_tumble)
		basis = basis * r
		position = pos + Vector3.UP * 0.35 - basis * Vector3(0, 0.75, 0) * 0.8
		pose_crash(clampf(sim.crash_time, 0.0, 1.0))
	else:
		_tumble = Vector3.ZERO
		pose()


## Two-bone reach: returns the middle joint between `a` and `b`, bent towards `hint`.
static func _bend(a: Vector3, b: Vector3, l1: float, l2: float, hint: Vector3) -> Vector3:
	var d := b - a
	var l := clampf(d.length(), 0.05, l1 + l2 - 0.002)
	var n := d.normalized()
	var x := (l1 * l1 - l2 * l2 + l * l) / (2.0 * l)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	return a + n * x + (hint - n * hint.dot(n)).normalized() * h


func _limb(name: String, at: Vector3, to: Vector3, front: Vector3) -> void:
	var y := (at - to).normalized()
	var z := -(front - y * front.dot(y)).normalized()
	_g[_id[name]] = Transform3D(Basis(y.cross(z), y, z), at)


func _arm(name: String, at: Vector3, to: Vector3, side: float) -> void:
	_g[_id[name]] = Transform3D(Basis(Quaternion(Vector3(REST_ARM.x * side, REST_ARM.y, 0.0), (to - at).normalized())), at)


func pose() -> void:
	var a := lean * 0.86                                             # body angle into the turn, radians
	var low := clampf(crouch + tuck * 0.36 - _bump, 0.02, 0.86)
	var hip_h := lerpf(0.90, 0.50, low)
	var hip := Vector3(sin(a) * hip_h, cos(a) * hip_h + 0.03, 0.06 + low * 0.30 + tuck * 0.05)
	var stance := lerpf(0.13, 0.17, low) + absf(lean) * 0.05
	var bob := sin(_t * 1.8) * 0.004
	hip.y += bob
	# Torso: folded forward, and tipped less than the legs so the skier stays over the outside ski.
	var fold := 0.22 + low * 0.62 + tuck * 0.62 + air * 0.12
	var tors := Basis(Vector3.FORWARD, a * 0.52) * Basis(Vector3.UP, -lean * 0.20) * Basis(Vector3.RIGHT, -fold)
	var hips := Basis(Vector3.FORWARD, a * 0.72) * Basis(Vector3.RIGHT, -fold * 0.62)
	_g[_id.hips] = Transform3D(hips, hip)
	var sp := hip + hips * _off["spine"]
	_g[_id.spine] = Transform3D(hips.slerp(tors, 0.55), sp)
	var ch := sp + hips.slerp(tors, 0.55) * _off["chest"]
	_g[_id.chest] = Transform3D(tors, ch)
	var hd := ch + tors * _off["head"]
	_g[_id.head] = Transform3D(Basis(Vector3.FORWARD, a * 0.22) * Basis(Vector3.UP, -lean * 0.28) * Basis(Vector3.RIGHT, -0.10 - tuck * 0.16), hd)

	var lead_arm := sin(_t * 2.6 + 0.8)                              # arms balance against each other in the air
	for i in 2:
		var sg := -1.0 if i == 0 else 1.0
		var n := "l" if i == 0 else "r"
		var lead := -lean * sg * 0.09                                  # inside ski leads
		var foot := Vector3(sg * (stance + plow * 0.12), 0.016 + absf(sin(a)) * 0.022, lead)
		var toe_in := sg * plow * 0.34
		var ski_b := Basis(Vector3.UP, toe_in) * Basis(Vector3.FORWARD, a * 1.02 - sg * plow * 0.30)
		if air > 0.01:                                               # legs draw up, and cross slightly for a grab
			foot.y += air * (0.10 + grab * 0.30)
			ski_b = Basis(Vector3.UP, sg * grab * (0.34 if _grab_kind != 4 else 0.05)) * Basis(Vector3.RIGHT, air * (0.10 - grab * (0.20 if _grab_kind == 4 else 0.0))) * ski_b
		skis[i].transform = Transform3D(ski_b, foot)
		var ankle := foot + ski_b * Vector3(0, 0.10 + 0.045, 0.0)
		var hj := hip + hips * _off["thigh_" + n]
		var knee := _bend(hj, ankle, THIGH, SHIN, Vector3(sin(a) * 0.55 - sg * plow * 0.35, 0.12, -1.0))
		_limb("thigh_" + n, hj, knee, Vector3(sin(a) * 0.4, 0.25, -1))
		_limb("shin_" + n, knee, ankle, ski_b * Vector3(0, 0, -1))
		_g[_id["foot_" + n]] = Transform3D(ski_b, foot + ski_b * Vector3(0, 0.145, 0))

		var sh := ch + tors * _off["arm_" + n]
		var free := sh + tors.slerp(Basis(), 0.45) * Vector3(sg * 0.23, -0.17, -0.33)
		var tight := ch + tors * Vector3(sg * 0.07, 0.06, -0.41)
		var hand := free.lerp(tight, tuck)
		if _swing > 0.0 and _swing_side == sg: hand += Vector3(0, 0.02, -0.20) * sin(_swing * PI) * (1.0 - tuck)
		hand += Vector3(sg * 0.05, 0.05 + 0.10 * lead_arm * sg, -0.02 - 0.10 * lead_arm * sg) * air * (1.0 - grab)
		var grabbing := grab > 0.02 and i == (1 if _grab_kind in [2, 4] else 0)
		if grabbing:
			var tip: Vector3 = [Vector3(sg * -0.02, 0.05, -0.28), Vector3(sg * 0.06, 0.05, 0.02), Vector3(sg * -0.02, 0.05, -0.55), Vector3(sg * 0.02, 0.05, 0.60)][_grab_kind - 1]
			hand = hand.lerp(foot + ski_b * tip, grab)
		elif grab > 0.02: hand = hand.lerp(sh + Vector3(sg * 0.40, 0.28, 0.12), grab)
		var reach := hand - sh
		if reach.length() > UPPER + FORE - 0.02: hand = sh + reach.normalized() * (UPPER + FORE - 0.02)
		var elbow := _bend(sh, hand, UPPER, FORE, Vector3(sg * 0.75, -0.45, 0.45).lerp(Vector3(sg * 0.25, -1.0, 0.1), tuck))
		_arm("arm_" + n, sh, elbow, sg); _arm("fore_" + n, elbow, hand, sg)
		_g[_id["hand_" + n]] = Transform3D(_g[_id["fore_" + n]].basis, hand)
		var back := Vector3(sg * 0.16, -0.80, 0.62).lerp(Vector3(sg * 0.05, 0.06, 1.0), tuck).lerp(Vector3(sg * 0.5, -0.5, 0.9), air * 0.7)
		if _swing > 0.0 and _swing_side == sg: back = back.lerp(Vector3(sg * 0.10, -1.0, -0.28), sin(_swing * PI) * (1.0 - tuck))
		_pole(i, hand + (_g[_id["fore_" + n]].basis * Vector3(sg * 0.050, -0.050, -0.018)), back)
	_commit()


func _pole(i: int, at: Vector3, down: Vector3) -> void:
	poles[i].transform = Transform3D(Basis(Quaternion(Vector3.DOWN, down.normalized())), at)


func pose_crash(k: float) -> void:
	crouch = 0.6; lean = 0.0; tuck = 0.0
	pose()
	for n: String in ["arm_l", "arm_r", "fore_l", "fore_r", "thigh_l", "thigh_r"]:
		var j: int = _id[n]
		var f := Basis.from_euler(Vector3(sin(_t * 9.0 + j), cos(_t * 7.0 + j * 2.0), sin(_t * 8.0 + j * 3.0)) * 0.45 * k)
		_g[j].basis = f * _g[j].basis
	for i in 2:
		skis[i].transform = Transform3D(Basis.from_euler(Vector3(0.5 - i, (0.6 - i * 1.2), 0.4) * k) * skis[i].transform.basis, skis[i].position)
	_commit()


func _commit() -> void:
	for i in _g.size():
		var p := _parent[i]
		if p < 0: skel.set_bone_pose(i, _g[i])
		else: skel.set_bone_pose(i, _g[p].affine_inverse() * _g[i])


## Snow contact of each ski in world space, for tracks.
func track_point(i: int) -> Vector3: return to_global(skis[i].position * Vector3(1, 0, 1))
