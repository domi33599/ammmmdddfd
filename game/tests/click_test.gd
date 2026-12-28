extends SceneTree
## Plays day 1 only through real mouse clicks on the running main scene.
var main: Control
var fails := 0

func _init() -> void:
	_run.call_deferred()

func click(p: Vector2) -> void:
	for down: bool in [true, false]:
		var m := InputEventMouseMotion.new()
		m.position = p
		m.global_position = p
		root.push_input(m)
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e)
		await process_frame
	for i in 3:
		await process_frame

func find_button(n: Node, text: String) -> Button:
	for c in n.get_children():
		if c is Button and c.text.contains(text) and not c.disabled and c.is_visible_in_tree():
			return c
		var f := find_button(c, text)
		if f:
			return f
	return null

func press(text: String) -> void:
	var b := find_button(main.modal, text)
	if b == null:
		b = find_button(main.ui, text)
	if b == null:
		fails += 1
		printerr("no button: ", text)
		return
	await click(b.get_global_rect().get_center())

func check(c: bool, what: String) -> void:
	if not c:
		fails += 1
		printerr("FAIL: ", what)

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	main = load("res://scenes/main.tscn").instantiate()
	main.game.saver.path = "user://click_save.json"
	root.add_child(main)
	while not main.ready_to_play:
		await process_frame
	RenderingServer.render_loop_enabled = false
	var g: GameState = main.game
	await press("새 게임")
	check(main.screen == "play", "new game starts")
	await press("매입 ")
	await press("매입 ")
	check(g.owned().size() == 2, "two humans bought by click")
	await press("영업 시작")
	check(g.customer_active(), "first customer arrives")
	# tool on the counter, then a human on the counter
	await click(main.world.tool_layer.get_child(0).get_global_rect().get_center())
	check(main.tool_mode == "observe", "tool picked up")
	await click(main.world.human_layer.get_child(1).get_global_rect().get_center())
	check("observe" in g.owned()[0].tests, "tool used on the clicked human")
	await press("추천하기")
	check(not g.deal.is_empty(), "recommended")
	await press("+5")
	await press("이 가격 제시")
	if not g.deal.is_empty():
		await press("G에 판매")
	check(g.s.transactions.size() == 1, "sold by haggling")
	while g.remaining_customers() > 0:
		await press("다음 손님")
		await press("거래 거절")
	await press("폐점하고")
	check(g.today().phase == "settle", "closed")
	await press("100 G")
	check(g.s.shop.purchase_limit == 3, "upgrade by click")
	await press("정산 완료")
	check(g.today().day == 2 and g.today().phase == "prep", "day 2 begins")
	await press("메뉴")
	await press("타이틀로")
	await press("이어하기")
	check(g.today().day == 2 and main.screen == "play", "continue from day 2")
	for f: String in ["", ".bak"]:
		DirAccess.remove_absolute("user://click_save.json" + f)
	print("click test done, %d failures" % fails)
	quit(1 if fails else 0)
