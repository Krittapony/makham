class_name Sfx
extends Node
## เสียงทั้งหมดของเกม (ไฟล์ WAV สร้างจาก tools/gen_assets.py)

var on := true
var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _last_click := 0.0


func _ready() -> void:
	for n in ["crunch", "meow_0", "meow_1", "meow_2", "purr", "squeak", "boing", "combo", "chime", "collect", "scratch",
			"tick_bowl_0", "tick_bowl_1", "tick_bowl_2", "tick_bowl_3",
			"tick_kib_0", "tick_kib_1", "tick_kib_2", "tick_floor_0", "tick_floor_1", "tick_floor_2"]:
		_streams[n] = load("res://assets/sounds/%s.wav" % n)
	for i in 20:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func play(snd: String, pitch := 1.0, vol := 1.0, delay := 0.0) -> void:
	if not on or not _streams.has(snd):
		return
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		if not on:
			return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[snd]
	p.pitch_scale = clampf(pitch, 0.05, 8.0)
	p.volume_db = linear_to_db(maxf(vol, 0.0001))
	p.play()


## เสียงเม็ดกระทบ: kind = bowl / kib / floor
func click(kind: String, strength: float) -> void:
	var t := now()
	if t - _last_click < 0.022:
		return
	_last_click = t
	var v := clampf(strength / 10.0, 0.04, 0.45) / 0.3
	match kind:
		"bowl": play("tick_bowl_%d" % randi_range(0, 3), randf_range(0.9, 1.1), v)
		"kib": play("tick_kib_%d" % randi_range(0, 2), randf_range(0.9, 1.1), v * 0.8)
		_: play("tick_floor_%d" % randi_range(0, 2), randf_range(0.9, 1.1), v * 0.9)


func crunch() -> void:
	play("crunch", randf_range(0.85, 1.2), 1.0)


## เมี้ยวมี 3 แบบ สุ่มเล่นจะได้ไม่ซ้ำ
func meow(pitch := 1.0) -> void:
	play("meow_%d" % randi_range(0, 2), pitch * randf_range(0.95, 1.05), 1.0)


func purr() -> void:
	play("purr", 1.0, 1.0)


func squeak() -> void:
	play("squeak")


func boing(v: float) -> void:
	play("boing", 1.0, clampf(v / 12.0, 0.05, 0.25) / 0.25)


func combo(m: int) -> void:
	play("combo", (520.0 + m * 110.0) / 520.0)


func chime() -> void:
	play("chime")


func collect() -> void:
	play("collect")


func scratch() -> void:
	play("scratch")
