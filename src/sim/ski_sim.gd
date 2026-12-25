class_name SkiSim extends RefCounted
## Ski physics for one racer. Deterministic: same course and inputs, same run.

enum State { GROUND, AIR, RAIL, CRASH, DONE }
const G := 9.81
const STEP := 1.0 / 120.0
const SNOW_GRIP := {ice = 12.0, groomed = 15.5, powder = 13.0}
const SNOW_DRAG := {ice = 0.030, groomed = 0.042, powder = 0.062}

class Controls:
	var steer := 0.0        # -1 left, 1 right; spins in the air
	var pitch := 0.0        # -1 front flip, 1 back flip, air only
	var tuck := false
	var brake := false
	var jump := false       # hold to load the skis, release to pop
	var grab := 0
	var flow := false

var course: Course
var stats := {grip = 1.0, glide = 1.0, air = 1.0, powder = 1.0}
var assist := true          # helps square up landings
var state := State.GROUND
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0              # direction of travel the skis point at; 0 is straight down the run
var normal := Vector3.UP
var switched := false       # skiing backwards
var spin := 0.0             # degrees turned since take-off
var flip := 0.0
var lean := 0.0             # -1..1 edge angle, for animation and spray
var skid := 0.0
var load := 0.0             # jump charge 0..1
var flow := 0.35            # 0..1 meter, spent for a burst of speed
var flowing := false
var grab := 0
var airtime := 0.0
var top_speed := 0.0
var crash_time := 0.0
var safe_time := 0.0
var crashes := 0
var score := 0
var combo := 0
var combo_time := 0.0
var events: Array[Dictionary] = []   # drained by whoever owns this racer
var _spin_v := 0.0
var _flip_v := 0.0
var _grab_time := 0.0
var _grab_best := 0
var _switch_in := false
var _was_jump := false
var _rail: Dictionary
var _rail_t := 0.0
var _seen := {}
var _miss_id := -1


func _init(p_course: Course, x := 0.0, s := 0.0) -> void:
	course = p_course
	pos = course.point(x, s)
	normal = course.normal(pos.x, pos.z)


static func dir(a: float) -> Vector3: return Vector3(sin(a), 0.0, -cos(a))
func s() -> float: return -pos.z
func speed() -> float: return vel.length()
func on_snow() -> bool: return state == State.GROUND or state == State.CRASH


func step(dt: float, c: Controls) -> void:
	var n := maxi(1, roundi(dt / STEP))
	for i in n: _sub(dt / n, c)
	top_speed = maxf(top_speed, speed())
	if combo_time > 0.0:
		combo_time -= dt
		if combo_time <= 0.0: combo = 0
	safe_time = maxf(0.0, safe_time - dt)


func _sub(dt: float, c: Controls) -> void:
	match state:
		State.GROUND: _ground(dt, c)
		State.AIR: _air(dt, c)
		State.RAIL: _on_rail(dt, c)
		State.CRASH: _tumble(dt)
		State.DONE: _ground(dt, c)
	if state != State.CRASH: _hit_obstacles()
	pos.x = clampf(pos.x, -Course.HALF + 4.0, Course.HALF - 4.0)
	pos.z = clampf(pos.z, -(course.length + Course.RUNOUT - 6.0), -Course.S0 - 6.0)


func _ground(dt: float, c: Controls) -> void:
	var v := vel.length()
	var snow: String = course.spec.get("snow", "groomed")
	var off := course.off_piste(pos.x, s())
	if off > 1.0 and snow != "powder": snow = "powder"
	var grip: float = SNOW_GRIP[snow] * stats.grip
	var steer := clampf(c.steer, -1.0, 1.0)

	# Edges: the skis turn first, then the skier's path follows as far as the snow will hold.
	var turn_g := 14.0 * (0.55 if c.tuck else 1.0) * (1.3 if c.brake else 1.0)
	var rate := steer * minf(2.5, turn_g / maxf(v, 4.0))
	yaw = wrapf(yaw + rate * dt, -PI, PI)
	var travel := yaw
	if v > 0.4: travel = atan2(vel.x, -vel.z)
	var slip := wrapf(yaw - travel, -PI, PI)
	var follow := clampf(slip * 9.0, -grip / maxf(v, 3.0), grip / maxf(v, 3.0))
	if absf(slip) > 2.2: slip = signf(slip) * 2.2
	travel += follow * dt
	skid = clampf(absf(sin(slip)) * 2.2, 0.0, 1.0)
	lean = lerpf(lean, clampf(follow * v / 14.0, -1.0, 1.0), 1.0 - exp(-10.0 * dt))

	# Forces along the slope.
	var fwd := dir(travel)
	fwd.y = -(fwd.x * normal.x + fwd.z * normal.z) / normal.y      # stay on the slope without turning sideways
	fwd = fwd.normalized()
	var drag: float = SNOW_DRAG[snow] / stats.glide
	if snow == "powder": drag /= stats.powder
	var air := 0.0021 if c.tuck else 0.0040
	var a := -G * fwd.y - G * normal.y * drag - air * v * v
	a -= 8.5 * absf(sin(slip)) + 0.045 * absf(follow * v)
	if off > 1.0: a -= 0.035 * v / stats.powder
	if c.brake: a -= 8.0
	if state == State.DONE: a -= 7.0
	flowing = c.flow and flow > 0.0 and state == State.GROUND
	if flowing:
		flow = maxf(0.0, flow - dt * 0.28); a += 4.2
	if v < 5.5 and not c.brake and state == State.GROUND: a += 3.4
	v = maxf(0.0, v + a * dt)
	vel = fwd * v

	# Loading and popping the skis.
	if c.jump: load = minf(1.0, load + dt * 1.9)
	var pop := 0.0
	if _was_jump and not c.jump: pop = 2.6 + 3.2 * load; load = 0.0
	_was_jump = c.jump

	var before := pos
	pos += vel * dt
	var ground := course.height(pos.x, pos.z)
	var ahead := course.height(pos.x + vel.x * 0.12, pos.z + vel.z * 0.12)
	var behind := course.height(before.x - vel.x * 0.12, before.z - vel.z * 0.12)
	var fall := (behind - 2.0 * ground + ahead) / 0.0144          # how hard the snow drops away, m/s2
	if pop > 0.0 and state == State.GROUND:
		vel += Vector3.UP * pop; _take_off(c); return
	if state == State.GROUND and (pos.y - ground > 0.22 or (fall < -G * 1.9 and v > 9.0 and ahead < pos.y + vel.y * 0.12 - 0.25)):
		if pos.y < ground: pos.y = ground
		_take_off(c); return
	pos.y = ground
	normal = normal.lerp(course.normal(pos.x, pos.z), 1.0 - exp(-30.0 * dt)).normalized()


func _take_off(c: Controls) -> void:
	state = State.AIR
	airtime = 0.0; spin = 0.0; flip = 0.0; grab = 0; _grab_time = 0.0; _grab_best = 0
	_spin_v = c.steer * 150.0; _flip_v = 0.0
	_switch_in = switched; _was_jump = false; load = 0.0
	events.append({type = "jump"})


func _air(dt: float, c: Controls) -> void:
	airtime += dt
	vel.y -= G * 1.15 * dt
	vel -= vel * (0.0016 * vel.length() * dt)
	pos += vel * dt
	var ground := course.height(pos.x, pos.z)
	var gap := pos.y - ground
	var eta := gap / maxf(3.0, -vel.y + 0.3 * vel.length())
	var spin_to: float = c.steer * 430.0 * stats.air
	var flip_to: float = c.pitch * 390.0 * stats.air
	if assist and eta < 0.45:                                     # settle to the nearest clean landing
		if absf(c.steer) < 0.3: spin_to = clampf((snappedf(spin, 180.0) - spin) / maxf(eta, 0.08), -430.0, 430.0)
		if absf(c.pitch) < 0.3: flip_to = clampf((snappedf(flip, 360.0) - flip) / maxf(eta, 0.08), -430.0, 430.0)
	var k := 1.0 - exp(-9.0 * dt)
	_spin_v = lerpf(_spin_v, spin_to, k); _flip_v = lerpf(_flip_v, flip_to, k)
	if airtime > 0.22 or absf(c.pitch) + absf(c.steer) > 0.5:
		spin += _spin_v * dt; flip += _flip_v * dt
	grab = c.grab if airtime > 0.15 and gap > 0.4 else 0
	if grab: _grab_time += dt; _grab_best = grab
	lean = lerpf(lean, 0.0, k)
	if vel.y < 2.0 and _try_rail(): return
	if gap <= 0.0: _land(ground)


func _land(ground: float) -> void:
	pos.y = ground
	normal = course.normal(pos.x, pos.z)
	var impact := -vel.dot(normal)
	var off_spin := absf(wrapf(spin, -90.0, 90.0))
	var off_flip := absf(wrapf(flip, -180.0, 180.0))
	if airtime < 0.25: off_spin = 0.0; off_flip = 0.0
	var soft := 4.0 if course.off_piste(pos.x, s()) > 1.0 or course.spec.get("snow") == "powder" else 0.0
	vel -= normal * vel.dot(normal)
	if state != State.DONE and (off_spin > 58.0 or off_flip > 62.0 or impact > 20.0 + soft):
		crash(impact); return
	var clean := off_spin < 30.0 and off_flip < 32.0 and impact < 14.0 + soft
	if not clean: vel *= 0.82
	if airtime >= 0.25 and roundi(spin / 180.0) % 2 != 0: switched = not switched
	yaw = atan2(vel.x, -vel.z)
	state = State.GROUND
	events.append({type = "land", impact = impact, clean = clean, air = airtime})
	_bank_trick(Tricks.judge(spin, flip, _grab_best, _grab_time, airtime, _switch_in), clean)
	spin = 0.0; flip = 0.0; grab = 0


func _bank_trick(t: Dictionary, clean: bool) -> void:
	if t.is_empty(): return
	var pts: float = t.score * (1.0 if clean else 0.5)
	var seen: int = _seen.get(t.name, 0)
	_seen[t.name] = seen + 1
	pts *= [1.0, 0.7, 0.5, 0.35][mini(seen, 3)]                   # judges reward variety
	combo = mini(combo + 1, 5); combo_time = 5.0
	pts *= 1.0 + 0.25 * (combo - 1)
	var got := roundi(pts / 10.0) * 10
	score += got
	flow = minf(1.0, flow + got / 3600.0)
	events.append({type = "trick", name = t.name, score = got, clean = clean, combo = combo})


func _try_rail() -> bool:
	for r in course.rails:
		var a: Vector3 = r.a; var b: Vector3 = r.b
		var ab := b - a
		var t := (pos - a).dot(ab) / ab.length_squared()
		if t < -0.02 or t > 0.93: continue
		var q := a + ab * t
		if Vector2(pos.x - q.x, pos.z - q.z).length() < 1.0 and pos.y - q.y < 0.3 and pos.y - q.y > -0.55:
			_rail = r; _rail_t = t; state = State.RAIL
			vel = ab.normalized() * maxf(vel.dot(ab.normalized()), 5.0)
			events.append({type = "rail"})
			_bank_trick(Tricks.judge(spin, flip, _grab_best, _grab_time, airtime, _switch_in), true)
			airtime = 0.0; spin = 0.0; flip = 0.0; grab = 0
			return true
	return false


func _on_rail(dt: float, c: Controls) -> void:
	var a: Vector3 = _rail.a; var ab: Vector3 = _rail.b - a
	airtime += dt
	vel += ab.normalized() * (-G * ab.normalized().y - 0.6) * dt
	_rail_t += vel.dot(ab.normalized()) * dt / ab.length()
	pos = a + ab * _rail_t
	yaw = atan2(ab.x, -ab.z)
	var pop := _was_jump and not c.jump
	_was_jump = c.jump
	if _rail_t >= 1.0 or pop:
		var rode := airtime
		if rode > 0.12: _bank_trick({name = "Rail Slide" if rode < 0.8 else "Long Rail Slide", score = roundi(20.0 + rode * 34.0) * 10}, true)
		if pop: vel.y += 4.2
		_take_off(c)


func _hit_obstacles() -> void:
	if state == State.DONE: return
	var id := course.obstacle_near(pos.x, s(), 1.9)
	if id < 0:
		_miss_id = -1; return
	var o := course.o_pos[id]
	var flat := Vector3(pos.x - o.x, 0.0, pos.z - o.z)
	var tall := 9.0 if course.o_kind[id] < Course.Kind.ROCK_A or course.o_kind[id] == Course.Kind.HOODOO else 1.0
	if pos.y - o.y > tall * course.o_scale[id]: return
	var gap := flat.length() - course.o_rad[id]
	if gap < 0.38:
		var out := flat.normalized() if flat.length() > 0.01 else Vector3.RIGHT
		pos += out * (0.42 - gap)
		var hit := -vel.dot(out)
		if hit > 5.0 and safe_time <= 0.0: crash(hit)
		elif hit > 0.0: vel -= out * vel.dot(out)
	elif speed() > 13.0 and _miss_id != id and safe_time <= 0.0:
		_miss_id = id
		score += 50; flow = minf(1.0, flow + 0.05)
		events.append({type = "near"})


func crash(impact: float) -> void:
	if safe_time > 0.0 and state != State.AIR: return
	state = State.CRASH
	crash_time = 1.9; crashes += 1; combo = 0; combo_time = 0.0
	flow = maxf(0.0, flow - 0.2); flowing = false; load = 0.0
	vel *= 0.55
	events.append({type = "crash", impact = impact})


func _tumble(dt: float) -> void:
	crash_time -= dt
	vel.y -= G * dt
	pos += vel * dt
	var ground := course.height(pos.x, pos.z)
	if pos.y <= ground:
		pos.y = ground
		normal = course.normal(pos.x, pos.z)
		vel -= normal * vel.dot(normal)
		vel = vel.move_toward(Vector3.ZERO, 8.0 * dt)
	if crash_time <= 0.0: recover()


## Puts the skier back on their feet, pointed at the racing line.
func recover() -> void:
	var to := course.sample(course.line, s() + 16.0)
	yaw = clampf(atan2(to - pos.x, 16.0), -0.9, 0.9)
	pos.y = course.height(pos.x, pos.z)
	normal = course.normal(pos.x, pos.z)
	vel = dir(yaw) * 4.0
	state = State.GROUND
	switched = false; spin = 0.0; flip = 0.0; grab = 0; lean = 0.0; _was_jump = false
	safe_time = 1.6


func place(x: float, at_s: float) -> void:
	pos = course.point(x, at_s)
	recover()


func add_flow(v: float) -> void: flow = clampf(flow + v, 0.0, 1.0)
