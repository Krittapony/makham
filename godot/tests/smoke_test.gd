extends SceneTree
## ทดสอบแบบไม่มีจอ: เปิดเกม → เล่นด่าน 1 → เทอาหาร → เสิร์ฟ → ต้องเห็นหน้าผลลัพธ์
## godot --headless --path godot --script res://tests/smoke_test.gd

var main


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func _wait(s: float) -> void:
	await create_timer(s).timeout


## เล็งที่จุด p เหมือนเอาเมาส์ชี้ (อัปเดตทุกเฟรมเพราะกล้องขยับ)
func _aim_for(p: Vector3, s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < end:
		main._ptr = main.camera.unproject_position(p)
		main.set_aim(main._ptr)
		await process_frame


func _fail(msg: String) -> void:
	printerr("SMOKE FAIL: " + msg)
	quit(1)


func _run() -> void:
	await _wait(0.5)
	main.open_shop()
	main.shop_tab = "cos"
	main.render_shop()
	main.shop_tab = "up"
	main.render_shop()
	main.begin_game(0)
	await _wait(2.6)
	if main.state != "pour":
		_fail("state after start = %s" % main.state)
		return
	main._ptr_mouse = false
	main.held = true
	await _aim_for(Vector3(0, 0.3, 0.5), 1.5)
	main.held = false
	print("poured=", main.poured, " kibs=", main.food.kibs.size())
	if main.poured == 0:
		_fail("nothing poured")
		return
	await _wait(1.0)
	main.serve(false)
	for i in 40:
		await _wait(0.5)
		if main.state == "result":
			break
	print("state=", main.state, " final=", main.final, " coins=", main.save.coins)
	if main.state != "result":
		_fail("never reached result, state = %s" % main.state)
		return
	if main.final.in_bowl < 5:
		_fail("kibble poured straight into the bowl should stay there, in_bowl = %d" % main.final.in_bowl)
		return
	main.scratch_screen()
	await _wait(0.3)
	main.go_home()
	main.begin_game(2)
	await _wait(3.0)
	main.spawn_mouse()
	await _wait(1.0)
	main.go_home()
	await _wait(0.3)
	print("SMOKE OK")
	quit(0)
