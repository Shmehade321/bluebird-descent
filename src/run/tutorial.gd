class_name Tutorial extends Node
## Teaches one control at a time on the first run, and waits until each has been used.

var run: Run
var _i := 0
var _hold := 0.0
var _steps: Array[Dictionary] = []


func setup(r: Run) -> void:
	run = r
	var k := Settings.key_name
	_steps = [
		{text = "Steer with %s and %s. Lean early and let the skis come round." % [k.call("left"), k.call("right")], done = func() -> bool: return absf(run.me.sim.lean) > 0.3},
		{text = "Hold %s to tuck. You go faster but turn wider." % k.call("tuck"), done = func() -> bool: return run.me.c.tuck},
		{text = "Hold %s to brake." % k.call("brake"), done = func() -> bool: return run.me.c.brake},
		{text = "Hold %s to load your skis, then let go at the blue line to jump." % k.call("jump"), done = func() -> bool: return run.me.sim.state == SkiSim.State.AIR},
		{text = "In the air: %s and %s spin, %s and %s flip, %s, %s, %s and %s grab." % [k.call("left"), k.call("right"), k.call("tuck"), k.call("brake"), k.call("grab_1"), k.call("grab_2"), k.call("grab_3"), k.call("grab_4")], done = func() -> bool: return run.me.sim.score > 60},
		{text = "Tricks, gates and rings fill Flow. Hold %s to spend it on speed." % k.call("flow"), done = func() -> bool: return run.me.sim.flowing},
	]
	if Ui.touch and not Game.pad:
		var words := ["Steer with your left thumb. Lean early and let the skis come round.", "Push up and hold to tuck. You go faster but turn wider.", "Pull down and hold to brake.", "Hold JUMP to load your skis, then let go at the blue line.", "In the air: left and right spin, up and down flip, and the four small buttons grab.", "Tricks, gates and rings fill Flow. Hold FLOW to spend it on speed."]
		for i in words.size(): _steps[i].text = words[i]


func _process(dt: float) -> void:
	if run.phase != Run.Phase.RACE or _i >= _steps.size():
		run.hud.hint(""); return
	run.hud.hint(_steps[_i].text)
	_hold += dt
	if _hold > 1.4 and _steps[_i].done.call(): _i += 1; _hold = 0.0; Sfx.play("split_good", 0.35)
