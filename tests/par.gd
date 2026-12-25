extends SceneTree
## Skis every story event (one thread each) and prints the result. `--write` stores the bot's marks as medal pars.
func _init() -> void:
	var out := {}
	var only := ""
	for a in OS.get_cmdline_user_args(): if not a.begins_with("--"): only = a
	var jobs := {}
	for e in Catalog.EVENTS:
		if only and not e.id.begins_with(only): continue
		jobs[e.id] = Thread.new()
		jobs[e.id].start(BotRun.run.bind(Catalog.full(e)))
	for id in jobs:
		var r: Dictionary = jobs[id].wait_to_finish()
		var type: String = Catalog.event(id).type
		print("%-7s %-10s ok=%s t=%.1f crash=%d miss=%d/%d ring=%d/%d score=%d top=%.0fmph air=%.1f drop=%.0f trees=%d k=%d sunk=%.2f %s" % [id, type, r.ok, r.t, r.get("crashes", -1), r.get("missed", -1), r.get("gates", 0), r.get("rings", 0), r.get("ring_total", 0), r.get("score", 0), r.get("top", 0), r.get("air", 0), r.get("drop", 0), r.get("trees", 0), r.get("kickers", 0), r.get("sunk", 0), r.get("tricks", {})])
		out[id] = snappedf(r.t, 0.01) if Catalog.TYPES[type].kind == "time" else float(r.get("score", 0) + r.get("rings", 0) * 250)
	if "--write" in OS.get_cmdline_user_args():
		FileAccess.open("res://assets/data/par.json", FileAccess.WRITE).store_string(JSON.stringify(out, "\t"))
	quit()
