extends SceneTree
## ถ่ายภาพหน้าจอเกม (ใช้ใน GitHub Actions เพื่อดูหน้าตาโดยไม่ต้องเปิด Godot)
## godot --path godot --resolution 1280x720 --script res://tests/screenshots.gd -- <โฟลเดอร์> <ชื่อนำหน้า>

var main
var out_dir := ""
var prefix := "shot"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else ProjectSettings.globalize_path("res://build/shots")
	prefix = args[1] if args.size() > 1 else "shot"
	DirAccess.make_dir_recursive_absolute(out_dir)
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


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join("%s_%s.png" % [prefix, name]))
	print("saved ", name)


func _run() -> void:
	await _wait(1.5)
	await _shot("1_menu")
	main.open_shop()
	await _wait(0.6)
	await _shot("2_shop")
	main.ui._close(main.ui._shop)
	main.begin_game(0)
	await _wait(0.8)
	await _shot("3_banner")
	await _wait(2.0)
	main.held = true
	await _aim_for(Vector3(0.05, 0.3, 0.5), 1.4)
	await _shot("4_pouring")
	main.held = false
	await _wait(1.0)
	main.serve(false)
	for i in 40:
		await _wait(0.5)
		if main.state == "result":
			break
	await _wait(1.8)
	await _shot("5_result")
	main.go_home()
	main.begin_game(5)
	await _wait(3.5)
	main.held = true
	await _aim_for(Vector3(0.4, 0.3, 0.5), 1.0)
	await _shot("6_wind")
	main.held = false
	main.scratch_screen()
	await _wait(4.0)
	await _shot("7_scratch")
	main.open_letter()
	await _wait(6.0)
	await _shot("8_letter")
	quit(0)
