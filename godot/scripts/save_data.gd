class_name SaveData
extends RefCounted
## เซฟความคืบหน้าไว้ในเครื่อง (เหรียญ ด่าน อัปเกรด ของแต่งตัว)
## บนเว็บ Godot เก็บ user:// ไว้ใน IndexedDB ของเบราว์เซอร์

const PATH := "user://makham_save.json"

var coins := 0
var unlocked := 0
var up := {}     # id -> tier
var own := {}    # id -> true
var wear := {}   # id -> bool
var best := []   # level -> stars


func load_file() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		coins = int(d.get("coins", 0))
		unlocked = int(d.get("unlocked", 0))
		up = d.get("up", {})
		own = d.get("own", {})
		wear = d.get("wear", {})
		best = d.get("best", [])


func persist() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"coins": coins, "unlocked": unlocked, "up": up, "own": own, "wear": wear, "best": best}))


func tier(id: String) -> int:
	return int(up.get(id, 0))


func best_of(i: int) -> int:
	return int(best[i]) if i < best.size() and best[i] != null else 0


func set_best(i: int, stars: int) -> void:
	while best.size() <= i:
		best.append(0)
	best[i] = maxi(best_of(i), stars)
