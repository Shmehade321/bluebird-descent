extends Node
## Rule and data checks. --probe=unit|rules, unit|save, unit|slide, unit|free_ski|<resort>

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("  ok    " if ok else "  FAIL  ") + what)


func begin(what: String, arg: String) -> void:
	await get_tree().process_frame
	call(what, arg)
	print("UNIT %s %s: %s" % [what, arg, "all passed" if fails == 0 else "%d FAILED" % fails])
	get_tree().quit(0 if fails == 0 else 1)


func rules(_a: String) -> void:
	check(Tricks.judge(355, 0, 0, 0, 1.0, false).name == "360", "360 is named")
	check(Tricks.judge(0, -350, 0, 0, 1.0, false).name == "Frontflip", "front flip is named")
	check(Tricks.judge(720, 360, 3, 1.0, 1.6, true).name == "Switch Cork 720 Japan", "combined trick is named")
	check(Tricks.judge(20, 5, 0, 0, 0.5, false).is_empty(), "a plain hop scores nothing")
	check(Tricks.judge(360, 0, 0, 0, 1.0, false).score < Tricks.judge(720, 0, 0, 0, 1.0, false).score, "more spin scores more")
	var m := Catalog.medals("gs", 60.0); check(m[0] < m[1] and m[1] < m[2] and m[0] > 60.0, "time marks are in order and gold is below bot pace")
	var par: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/par.json"))
	var ids := {}
	for e in Catalog.EVENTS:
		ids[e.id] = true
		if not (par.has(e.id) and par[e.id] > 0.0 or Catalog.TYPES[e.type].kind in ["place", "survive"]): check(false, "par for " + e.id)
		for l in e.before + e.after: if not Catalog.CAST.has(l[0]): check(false, "cast entry " + l[0])
		if e.type == "skicross" and e.get("rivals", []).size() != 3: check(false, "rivals for " + e.id)
	check(ids.size() == 18, "18 separate events, all with marks and cast")
	var a := BotRun.run(Catalog.event("vt_1")); var b := BotRun.run(Catalog.event("vt_1"))
	check(a.t == b.t and a.top == b.top, "same event, same inputs, same run")
	# Random mashing must never break the physics.
	var c := Course.build(Catalog.event("ut_2")); var rng := RandomNumberGenerator.new(); var bad := 0; var done := 0
	for k in 6:
		rng.seed = k; var sim := SkiSim.new(c); var i := SkiSim.Controls.new()
		for n in 60 * 60:
			if n % 9 == 0: i.steer = rng.randf_range(-1, 1); i.pitch = rng.randf_range(-1, 1); i.jump = rng.randf() < 0.4; i.tuck = rng.randf() < 0.5; i.brake = rng.randf() < 0.15; i.grab = rng.randi() % 5; i.flow = rng.randf() < 0.3
			sim.step(1.0 / 60.0, i); sim.events.clear()
			if not sim.pos.is_finite() or sim.pos.y < c.height(sim.pos.x, sim.pos.z) - 0.6 or sim.speed() > 75.0: bad += 1
		done += int(sim.s() > 100.0)
	check(bad == 0, "6 minutes of random input never breaks the physics (%d bad ticks)" % bad); check(done >= 4, "random input still gets down the hill (%d of 6)" % done)


func save(_a: String) -> void:
	Save.path = "user://unit_save.json"
	Save.data = Save.fresh(); Save.data.cash = 1234; Save.data.medals = {home_1 = 3}; Save.store(); Save.store()
	Save.data = {}; Save.load_file(); check(Save.data.cash == 1234 and Save.medal("home_1") == 3, "save round trip")
	var f := FileAccess.open(Save.path, FileAccess.WRITE); f.store_string("{ broken"); f.close()
	Save.load_file(); check(Save.data.cash == 1234, "a damaged save falls back to the backup")
	Save.data.cash = 1300; Save.store()
	check(JSON.parse_string(FileAccess.get_file_as_string(Save.path + ".bak")) is Dictionary, "saving after a recovery keeps the good backup")
	DirAccess.remove_absolute(Save.path); Save.load_file(); check(Save.data.cash == 1234, "that backup still loads"); Save.data.cash = 1300; Save.store(); Save.store()
	for p in [Save.path, Save.path + ".bak"]: f = FileAccess.open(p, FileAccess.WRITE); f.store_string("[]"); f.close()
	Save.load_file(); check(Save.data.cash == 0 and Save.data.skis == ["rental"], "two damaged files start a fresh career")
	for p in [Save.path, Save.path + ".bak"]: DirAccess.remove_absolute(p)
	Save.load_file(); Save.data.cash = 1500
	check(Save.buy("skis", Catalog.SKIS[1]) and Save.data.cash == 300, "buying skis"); check(not Save.buy("skis", Catalog.SKIS[1]) and not Save.buy("skis", Catalog.SKIS[5]), "no double purchase, no debt")
	check(not Save.buy("outfits", Catalog.OUTFITS[5]), "champion outfit cannot be bought")
	for i in 3: Save.tried(Catalog.event("home_1"))
	check(Save.unlocked(1), "three attempts open the next event")
	Settings.preset = 2; Settings.keys = {jump = KEY_X}; Settings.store(); Settings.preset = 0; Settings.keys = {}
	var cf := ConfigFile.new(); check(cf.load(Settings.path) == OK and cf.get_value("options", "preset") == 2 and cf.get_value("options", "keys").jump == KEY_X, "settings round trip")
	Settings.preset = 2; Settings.keys = {jump = KEY_X}; Settings.shake = 0.35; Settings.mph = false; Settings.fps_cap = 144; Settings.store()
	Settings.preset = 0; Settings.shake = 1.0; Settings.mph = true; Settings.fps_cap = 0; Settings.keys = {}; Settings.load_file()
	check(Settings.preset == 2 and is_equal_approx(Settings.shake, 0.35) and not Settings.mph and Settings.fps_cap == 144 and Settings.keys == {"jump": KEY_X}, "saved settings load again")
	_hostile_settings()
	for p in [Save.path, Save.path + ".bak", Settings.path]: DirAccess.remove_absolute(p)


## A settings file is only ever numbers, switches and key codes. One from a stranger must not run or load anything.
func _hostile_settings() -> void:
	var mark := "user://unit_evil_ran"; var n := 0
	for line in ['mph=Resource("%s")', 'keys={"jump": Resource("%s")}', 'other=Resource("%s")', 'mph=ExtResource("%s")']:
		n += 1; var evil := "user://unit_evil_%d.gd" % n                # a new file each time, because a loaded script is kept
		_write(evil, "extends Resource\nstatic var x := go()\nstatic func go() -> int:\n\tFileAccess.open(\"%s\", FileAccess.WRITE).store_string(\"ran\")\n\treturn 1\n" % mark)
		_write(Settings.path, "[options]\n\n%s\n" % (line % evil)); Settings.load_file()
		check(not FileAccess.file_exists(mark), "a settings file cannot run code: " + line)
		for f in [mark, evil, evil + ".uid"]: if FileAccess.file_exists(f): DirAccess.remove_absolute(f)
	Settings.shake = 1.0; Settings.mph = true; Settings.keys = {}
	_write(Settings.path, "[options]\n\npreset=99\nshake=\"loud\"\nmaster=50.0\nmusic=-3\nfps_cap=-5\ngate_palette=7\nmph=12\nkeys={\n\"jump\": 88,\n\"nonsense\": 5,\n\"flow\": \"x\"\n}\n")
	Settings.load_file()
	check(Settings.preset == 3 and Settings.shake == 1.0 and Settings.master == 1.0 and Settings.music == 0.0 and Settings.fps_cap == 0 and Settings.gate_palette == 1 and Settings.mph and Settings.keys == {"jump": KEY_X}, "out of range and wrong settings are corrected or ignored")


func _write(p: String, text: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE); f.store_string(text); f.close()


## The escape has to be winnable without perfect skiing, and lost by standing still.
func slide(_a: String) -> void:
	var c := Course.build(Catalog.event("ak_2"))
	for x in [[1.0, true, 0], [0.85, true, 0], [0.7, true, 0], [0.85, true, 1], [0.85, true, 2], [0.85, false, 5], [0.0, false, 0]]:
		var sim := SkiSim.new(c); var bot := Bot.new(x[0]); var av := Avalanche.new(); av.course = c; av.front = -70.0; av.speed = 6.0
		var t := 0.0; var close := 999.0; var none := SkiSim.Controls.new(); none.brake = true
		while sim.s() < c.length and av.front < sim.s() + 1.0 and t < 200.0:
			sim.step(1.0 / 60.0, bot.think(sim, 1.0 / 60.0) if x[0] > 0.0 else none); sim.events.clear(); t += 1.0 / 60.0
			if sim.crashes < x[2] and t > 12.0 * (sim.crashes + 1): sim.crash(9.0)
			av.advance(1.0 / 60.0, sim.s(), t); close = minf(close, sim.s() - av.front)
		var out := sim.s() >= c.length
		check(out == x[1], "skier skill %.2f: %s after %.1f s, closest %.0f m, crashes %d" % [x[0], "escaped" if out else "buried", t, close, sim.crashes]); av.free()


## Free ski has to produce a finishable course for every discipline and any seed.
func free_ski(resort: String) -> void:
	for type in ["slalom", "gs", "downhill", "skicross", "slopestyle", "freeride"]:
		var bad := []; var crashes := 0; var missed := 0; var gates := 0
		for s in 4:
			var r := BotRun.run(Catalog.custom(resort, type, 1000 + s * 977))
			if not r.ok: bad.append(1000 + s * 977)
			crashes += r.get("crashes", 0); missed += r.get("missed", 0); gates += r.get("gates", 0)
		check(bad.is_empty(), "%s %s: 4 mountains finished, crashes %d, missed %d/%d %s" % [resort, type, crashes, missed, gates, bad])
