class_name Trail extends Node3D
## Ski tracks. Finished stretches become static meshes; only the newest few metres are rebuilt.

const SEG := 14
const KEEP := 64
var _pts: Array[Vector3] = []
var _dir: Array[Vector3] = []
var _up: Array[Vector3] = []
var _wid := PackedFloat32Array()
var _live := MeshInstance3D.new()     # the piece being skied
var _tail := MeshInstance3D.new()     # from its last fixed point to the ski, redrawn every frame
var _done: Array[MeshInstance3D] = []
var _mat := Models.shared("trail", "trail", {noise_tex = Models.noise()})
var lamp := Callable()               # floodlight strength at a point, on night runs
var _s := 0.0                        # metres skied, so the texture runs on across pieces
var _from := PackedFloat32Array()


func _ready() -> void:
	_live.material_override = _mat
	add_child(_live)
	_tail.material_override = _mat
	add_child(_tail)


## Called every frame with the current contact point. The last stretch always reaches the ski.
func add(p: Vector3, up: Vector3, width: float) -> void:
	if _pts.size() and p.distance_to(_pts[-1]) > 4.0: cut()
	if _pts.is_empty(): _put(p, Vector3.RIGHT, width, up); return
	var step := p.distance_to(_pts[-1])
	if step < 0.05: return
	var d := (p - _pts[-1]).cross(up).normalized()
	if _pts.size() == 1 and _from[0] < 0.01: _dir[0] = d
	_put(p, d, width, up)
	_tail.mesh = _build(_pts.size() - 2)
	if step < 0.55: _pop(); return
	_s += step
	_live.mesh = _build(0); _tail.mesh = null
	if _pts.size() >= SEG:
		_keep()
		_pts = [_pts[-1]]; _dir = [_dir[-1]]; _up = [_up[-1]]; _wid = [_wid[-1]]; _from = [_from[-1]]
		_live.mesh = null


func wipe() -> void:
	cut()
	for n in _done: n.queue_free()
	_done.clear()


func cut() -> void:
	if _live.mesh: _live.mesh = _build(0, true); _keep()
	_tail.mesh = null
	_pts.clear(); _dir.clear(); _up.clear(); _wid.clear(); _from.clear(); _live.mesh = null; _s = 0.0


func _put(p: Vector3, d: Vector3, w: float, up: Vector3) -> void:
	_from.append(_s + (p.distance_to(_pts[-1]) if _pts.size() else 0.0))
	_pts.append(p + up * 0.012); _dir.append(d); _wid.append(w); _up.append(up)


func _pop() -> void:
	_pts.pop_back(); _dir.pop_back(); _up.pop_back()
	_wid.resize(_wid.size() - 1); _from.resize(_from.size() - 1)


func _keep() -> void:
	var n := MeshInstance3D.new()
	n.mesh = _live.mesh; n.material_override = _mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n); _done.append(n)
	if _done.size() > KEEP: _done.pop_front().queue_free()


func _build(first: int, ends := false) -> ArrayMesh:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var t := PackedFloat32Array()
	for i in range(first, _pts.size()):
		var h := _wid[i] + 0.075; var w := _dir[i] * h
		var col := Color(_wid[i] * 5.0, 0, lamp.call(_pts[i]) if lamp.is_valid() else 0.0, clampf(_from[i] * 0.8, 0.0, 1.0))
		if ends: col.a *= clampf((_from[-1] - _from[i]) * 0.5, 0.0, 1.0)
		for sg: float in [-1.0, 1.0]:
			v.append(_pts[i] + w * sg); u.append(Vector2(h * sg, _from[i])); n.append(_up[i]); c.append(col)
			t.append_array([_dir[i].x, _dir[i].y, _dir[i].z, 1.0])
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TANGENT] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, a)
	return m
