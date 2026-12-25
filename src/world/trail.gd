class_name Trail extends Node3D
## Ski tracks. Finished stretches become static meshes; only the newest few metres are rebuilt.

const SEG := 26
const KEEP := 34
var _pts: Array[Vector3] = []
var _dir: Array[Vector3] = []
var _wid := PackedFloat32Array()
var _live := MeshInstance3D.new()
var _done: Array[MeshInstance3D] = []
var _mat := Models.shared("trail", "trail")


func _ready() -> void:
	_live.material_override = _mat
	add_child(_live)


func add(p: Vector3, up: Vector3, width: float) -> void:
	if _pts.size() and p.distance_to(_pts[-1]) < 0.55: return
	var d := (p - _pts[-1]).normalized().cross(up) if _pts.size() else Vector3.RIGHT
	if _pts.size() == 1: _dir[0] = d
	_pts.append(p + up * 0.035); _dir.append(d); _wid.append(width)
	if _pts.size() < 2: return
	_live.mesh = _build()
	if _pts.size() >= SEG:
		var n := MeshInstance3D.new()
		n.mesh = _live.mesh; n.material_override = _mat
		add_child(n); _done.append(n)
		if _done.size() > KEEP: _done.pop_front().queue_free()
		_pts = [_pts[-1]]; _dir = [_dir[-1]]; _wid = [_wid[-1]]
		_live.mesh = null


func wipe() -> void:
	cut()
	for n in _done: n.queue_free()
	_done.clear()


func cut() -> void:
	if _pts.size() > 1:
		var n := MeshInstance3D.new(); n.mesh = _live.mesh; n.material_override = _mat
		add_child(n); _done.append(n)
	_pts.clear(); _dir.clear(); _wid.clear(); _live.mesh = null


func _build() -> ArrayMesh:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var n := PackedVector3Array(); var c := PackedColorArray()
	for i in _pts.size():
		var w := _dir[i] * _wid[i]
		v.append(_pts[i] - w); v.append(_pts[i] + w)
		u.append(Vector2(0, i)); u.append(Vector2(1, i))
		n.append(Vector3.UP); n.append(Vector3.UP); c.append(Color.WHITE); c.append(Color.WHITE)
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, a)
	return m
