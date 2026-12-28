extends SceneTree
## Drives the real main scene through one day and saves screenshots.
## xvfb-run godot --path game -s tests/screenshots.gd -- OUT_DIR
var out := ""
var main: Control

func _init() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func shot(n: String, wait := 1.0) -> void:
	# Software rendering is slow, so frames are only drawn right before a capture.
	RenderingServer.render_loop_enabled = false
	await create_timer(wait).timeout
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	main = load("res://scenes/main.tscn").instantiate()
	main.game.saver.path = "user://shot_save.json"
	root.add_child(main)
	while not main.ready_to_play:
		await process_frame
	print("boot ms ", Time.get_ticks_msec())
	await shot("1_title", 1.4)
	var g: GameState = main.game
	g.new_game(77)
	for i in g.today().customers.size():
		g.today().customers[i].appearance_id = ["cat", "bear", "deer", "fox", "rabbit", "dog"][i]
	main._enter()
	g.buy(g.today().supply[0].id)
	g.buy(g.today().supply[1].id)
	main.selected = g.today().supply[1].id
	main.refresh()
	await shot("2_supply", 2.8)
	g.open_shop()
	main._next()
	await shot("3_customer_day", 2.8)
	main._inspect(main.selected, "observe")
	main._recommend()
	await shot("4_deal", 0.8)
	main.asked = g.deal.price + 200
	main._propose()
	await shot("5_refused", 0.8)
	main._next()
	await shot("6_customer_dusk", 2.8)
	main.selected = g.owned()[0].id
	main._recommend()
	main._sell()
	await shot("7_sold", 0.8)
	while g.remaining_customers() > 0:
		main._next()
		await shot("8_customer_%d" % g.today().customer_index, 2.8)
		g.dismiss_customer()
	g.close_shop()
	await shot("9_settle", 2.8)
	while not g.s.finished:
		if g.today().phase == "settle":
			g.finish_day()
			continue
		g.open_shop()
		while g.remaining_customers() > 0:
			g.next_customer()
			g.dismiss_customer()
		g.close_shop()
	await shot("10_result", 2.8)
	for f: String in ["", ".bak"]:
		DirAccess.remove_absolute("user://shot_save.json" + f)
	quit()
