extends Node
## Career progress. Written to a temporary file first, so a crash cannot destroy a save.

const FILE := "user://career.json"
var data := {}
var path := FILE


func _ready() -> void: load_file()


static func fresh() -> Dictionary:
	return {version = 1, cash = 0, medals = {}, best = {}, skis = ["rental"], outfits = ["home"], ski = "rental", outfit = "home", tries = {}, seen = {}, stats = {runs = 0, crashes = 0, top = 0.0, air = 0.0, distance = 0.0}}


func load_file() -> void:
	data = fresh()
	for p in [path, path + ".bak"]:
		var d := _read(p)
		if d:
			for k in data: if d.has(k) and typeof(d[k]) == typeof(data[k]) or (data[k] is int and d.get(k) is float): data[k] = d[k]
			data.cash = int(data.cash)
			return


## The career in a file, or nothing if the file is missing, damaged or from another version.
static func _read(p: String) -> Dictionary:
	if not FileAccess.file_exists(p): return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary and d.get("version") == 1 else {}


## Only a readable save may replace the backup, and only a readable new file may replace the save.
func store() -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: push_warning("Could not write the save file"); return
	f.store_string(JSON.stringify(data, "\t")); f.close()
	if _read(tmp).is_empty(): push_warning("Could not write the save file"); return
	var dir := DirAccess.open("user://")
	if _read(path): dir.copy(path, path + ".bak")
	dir.rename(tmp, path)


func reset() -> void: data = fresh(); store()


## 3 gold, 2 silver, 1 bronze, 0 finished without a medal, -1 not raced.
func medal(id: String) -> int: return int(data.medals.get(id, -1))


func unlocked(i: int) -> bool:
	return i == 0 or medal(Catalog.EVENTS[i - 1].id) >= 1 or int(data.tries.get(Catalog.EVENTS[i - 1].id, 0)) >= 3


func next_event() -> int:
	for i in Catalog.EVENTS.size(): if medal(Catalog.EVENTS[i].id) < 1 and int(data.tries.get(Catalog.EVENTS[i].id, 0)) < 3: return i
	for i in Catalog.EVENTS.size(): if medal(Catalog.EVENTS[i].id) < 1: return i
	return Catalog.EVENTS.size() - 1


func points() -> int:
	var n := 0
	for id in data.medals: n += [10, 50, 80, 100][clampi(int(data.medals[id]), 0, 3)]
	return n


## Counts an attempt, so three of them open the next event even without a medal.
func tried(spec: Dictionary) -> void:
	if spec.get("custom", false): return
	data.tries[spec.id] = int(data.tries.get(spec.id, 0)) + 1; store()


## Records a finished run and returns the cash earned and whether it is a new best.
func record(spec: Dictionary, medal_won: int, value: float, higher_wins: bool, sim: SkiSim) -> Dictionary:
	var id: String = spec.id
	var had := medal(id)
	data.stats.runs = int(data.stats.runs) + 1; data.stats.crashes = int(data.stats.crashes) + sim.crashes
	data.stats.top = maxf(data.stats.top, sim.top_speed); data.stats.distance = float(data.stats.distance) + sim.course.length
	var cash := 0
	if spec.get("custom", false): cash = 40 + 40 * maxi(medal_won, 0)
	else:
		data.tries[id] = int(data.tries.get(id, 0)) + 1
		for m in range(maxi(had, 0) + 1, medal_won + 1): cash += int(spec.cash * [0.0, 0.5, 0.25, 0.25][m])
		cash += 50
		if medal_won > had: data.medals[id] = medal_won
	var best: Variant = data.best.get(id)
	var is_best: bool = best == null or (value > best if higher_wins else value < best)
	if is_best: data.best[id] = value
	var free: Array = data.best.keys().filter(func(k: String) -> bool: return k.begins_with("free_"))
	if free.size() > 40: data.best.erase(free[0])
	data.cash = int(data.cash) + cash
	if medal_won >= 1 and id == "fin_2" and not "stars" in data.outfits: data.outfits.append("stars")
	store()
	return {cash = cash, best = is_best, previous = best}


func buy(kind: String, item: Dictionary) -> bool:
	if item.id in data[kind] or item.has("locked") or data.cash < item.cost: return false
	data.cash -= item.cost; data[kind].append(item.id); store()
	return true
