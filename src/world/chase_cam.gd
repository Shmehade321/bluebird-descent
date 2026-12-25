class_name ChaseCam extends Camera3D
## Follows the skier. Pulls back and widens with speed, and stays out of the snow and the trees.

enum View { CHASE, FAR, HELMET }
var view := View.CHASE
var course: Course
var shake := 0.0
var back := false                   # look up the hill while held
var _dir := Vector3.FORWARD
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _roll := 0.0
var _t := 0.0
var _h := 0.0


func snap(sim: SkiSim, at: Vector3) -> void:
	_dir = SkiSim.dir(sim.yaw); _look = at + Vector3.UP * 1.1
	_pos = at - _dir * 5.4 + Vector3.UP * 2.1; _h = _pos.y
	global_position = _pos; look_at(_look + _dir * 5.0)


func follow(sim: SkiSim, at: Vector3, dt: float) -> void:
	_t += dt
	var v := sim.speed()
	var fast := clampf(v / 36.0, 0.0, 1.0)
	var flat := Vector3(sim.vel.x, 0, sim.vel.z)
	var want := flat.normalized() if flat.length() > 2.0 else SkiSim.dir(sim.yaw)
	_dir = _dir.slerp(want, 1.0 - exp(-4.2 * dt)).normalized() if _dir.dot(want) > -0.98 else want
	fov = lerpf(fov, 58.0 + 20.0 * fast * Settings.fov_scale + (5.0 if sim.flowing else 0.0), 1.0 - exp(-4.0 * dt))
	shake = maxf(0.0, shake - dt * 1.7)
	var amp := (shake * shake * 0.35 + fast * fast * 0.018) * Settings.shake
	var j := Vector3(sin(_t * 47.0), sin(_t * 61.0 + 2.0), 0) * amp
	if back:
		global_position = at + _dir * 5.5 + Vector3.UP * 1.3; global_position.y = maxf(global_position.y, course.height(global_position.x, global_position.z) + 0.9)
		look_at(at - _dir * 6.0 + Vector3.UP * (1.2 - 6.0 * sim.vel.y / maxf(v, 6.0))); return
	if view == View.HELMET:
		var head := at + Vector3.UP * lerpf(1.55, 1.12, 1.0 if sim.state == SkiSim.State.CRASH else 0.35)
		_roll = lerpf(_roll, sim.lean * 0.30, 1.0 - exp(-8.0 * dt))
		global_position = head + _dir * 0.32 + j * 0.4
		look_at(head + _dir * 10.0 + Vector3.UP * (sim.vel.y * 0.16 - 0.6))
		rotate_object_local(Vector3.FORWARD, _roll)
		return
	var far := 1.55 if view == View.FAR else 1.0
	var dist := lerpf(3.8, 5.3, fast) * far + (1.6 if sim.state == SkiSim.State.AIR else 0.0)
	var up := lerpf(1.60, 1.80, fast) * far
	var fall := clampf(-sim.vel.y / maxf(v, 4.0), -0.2, 0.75)
	var goal := at - _dir * dist + Vector3.UP * (up + fall * dist * 0.72)
	goal.y = maxf(goal.y, course.height(goal.x, goal.z) + 1.15)
	_h = lerpf(_h, goal.y - at.y, 1.0 - exp(-6.0 * dt))
	goal.y = maxf(at.y + _h, course.height(goal.x, goal.z) + 0.8)
	var id := course.obstacle_near(goal.x, -goal.z, 0.9)
	if id >= 0:
		var o := course.o_pos[id]
		var away := Vector3(goal.x - o.x, 0, goal.z - o.z).normalized()
		goal += away * 0.7
	_pos.x = goal.x; _pos.z = goal.z
	_pos.y = lerpf(_pos.y, goal.y, 1.0 - exp(-14.0 * dt)) if absf(_pos.y - goal.y) < 6.0 else goal.y
	_look = at + Vector3.UP * 1.05 + _dir * (3.0 + 3.0 * fast) + Vector3.UP * (-fall * 2.6)
	_roll = lerpf(_roll, sim.lean * 0.085, 1.0 - exp(-4.0 * dt))
	global_position = _pos + basis * j
	look_at(_look)
	rotate_object_local(Vector3.FORWARD, _roll)
