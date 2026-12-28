extends Control
## Screen flow and panels. Reads GameState, calls its actions, redraws on every change.

var game := GameState.new()
var world: World
var ui := Control.new()
var modal := Control.new()
var selected := ""
var tool_mode := ""
var asked := 0
var screen := "boot"   # boot, title, play, result
var speech := ""
var toast_label: Label
var clock_label: Label
var ready_to_play := false

func _ready() -> void:
	theme = UiKit.theme()
	Sfx.host = self
	get_tree().auto_accept_quit = false
	var note := UiKit.label("가게 문을 여는 중…", 24, UiKit.PAPER)
	note.position = Vector2(820, 500)
	add_child(note)
	var bar := ColorRect.new()
	bar.color = UiKit.ROSE
	bar.position = Vector2(720, 550)
	bar.size = Vector2(0, 12)
	add_child(bar)
	var baker := PixelBaker.new()
	add_child(baker)
	await baker.bake(_jobs(), func(p: float) -> void: bar.size.x = snappedf(480 * p, 12))
	baker.queue_free()
	note.queue_free()
	bar.queue_free()
	world = World.new()
	add_child(world)
	world.human_clicked.connect(_on_human)
	world.tool_clicked.connect(_on_tool)
	for c: Control in [ui, modal]:
		c.set_anchors_preset(PRESET_FULL_RECT)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)
	toast_label = UiKit.label("", 24, UiKit.CREAM)
	toast_label.add_theme_stylebox_override("normal", UiKit.frame(UiKit.INK, UiKit.ROSE, UiKit.INK, 14))
	toast_label.visible = false
	toast_label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(toast_label)
	game.changed.connect(refresh)
	show_title()
	ready_to_play = true

func _jobs() -> Array:
	var out: Array = []
	for a: Dictionary in GameData.customers.appearances:
		for e: String in ["neutral", "happy", "upset"]:
			out.append({"name": "%s_%s" % [a.id, e], "path": "res://assets/flat/customers/%s_%s.png" % [a.id, e],
				"dots": Vector2i(a.canvas[0], a.canvas[1]), "taps": 5, "line_keep": 0.17})
	for a: Dictionary in GameData.humans.appearances:
		out.append({"name": a.id, "path": "res://assets/flat/humans/%s.png" % a.id, "dots": Vector2i(24, 32), "taps": 10, "line_keep": 0.42, "radius": 3,
			"eye_a": HumanSprite.eye(a, 0), "eye_b": HumanSprite.eye(a, 1)})
	for p: String in ["coin", "lens", "xylophone", "crate", "ledger", "tag", "sign", "box"]:
		out.append({"name": p, "path": "res://assets/flat/props/%s.png" % p, "dots": Vector2i(32, 32), "taps": 8, "line_keep": 0.42, "radius": 4})
	for p: String in ["shop", "city", "city_windows", "city_neon"]:
		out.append({"name": p, "path": "res://assets/flat/scene/%s.png" % p, "dots": Vector2i(640, 360), "taps": 3, "line_keep": 0.4, "radius": 5})
	out.append({"name": "counter", "path": "res://assets/flat/scene/counter.png", "dots": Vector2i(640, 108), "taps": 3, "line_keep": 0.4, "radius": 5})
	return out

# --- input and shared helpers ----------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		ask_quit()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11:
			_toggle_fullscreen()
		elif e.keycode == KEY_ESCAPE and screen == "play":
			if tool_mode != "":
				_on_tool("")
			elif modal.get_child_count() == 0:
				show_menu()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and tool_mode != "":
		_on_tool("")

func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if full:
		DisplayServer.window_set_size(Vector2i(1280, 720))

func _clear(c: Control) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()

func toast(text: String) -> void:
	if text == "":
		return
	Sfx.play("deny")
	toast_label.text = text
	toast_label.reset_size()
	toast_label.position = Vector2((1920 - toast_label.get_minimum_size().x) / 2, 690).round()
	toast_label.visible = true
	toast_label.modulate.a = 1.0
	toast_label.set_meta("n", toast_label.get_meta("n", 0) + 1)
	var n: int = toast_label.get_meta("n")
	await get_tree().create_timer(2.4).timeout
	if toast_label.get_meta("n") == n:
		toast_label.visible = false

func _at(c: Control, pos: Vector2, parent: Control = ui) -> Control:
	c.position = pos
	parent.add_child(c)
	return c

func _dim() -> void:
	_clear(modal)
	var d := ColorRect.new()
	d.color = Color(0.12, 0.1, 0.17, 0.62)
	d.size = Vector2(1920, 1080)
	modal.add_child(d)

func _modal_panel(width: int) -> VBoxContainer:
	_dim()
	var center := CenterContainer.new()
	center.size = Vector2(1920, 1080)
	modal.add_child(center)
	var p := UiKit.panel()
	p.custom_minimum_size.x = width
	center.add_child(p)
	var v := UiKit.column(16)
	p.add_child(v)
	return v

func _confirm(title: String, text: String, yes: String, action: Callable) -> void:
	var v := _modal_panel(720)
	v.add_child(UiKit.label(title, 36, UiKit.INK, true))
	v.add_child(UiKit.wrapped(text, 680))
	var r := UiKit.row()
	r.add_child(UiKit.spacer())
	r.add_child(UiKit.main_button("돌아가기", func() -> void: _clear(modal)))
	r.add_child(UiKit.button(yes, func() -> void:
		_clear(modal)
		action.call()))
	v.add_child(r)

func ask_quit() -> void:
	if screen != "play":
		get_tree().quit()
		return
	_confirm("게임을 종료할까요?", "영업 중에는 저장되지 않습니다. 지금 종료하면 %d일차의 진행은 사라지고, 이어하기는 %d일차 개점 상태에서 시작합니다." % [game.today().day, game.today().day],
		"종료하기", func() -> void: get_tree().quit())

func show_menu() -> void:
	var v := _modal_panel(560)
	v.add_child(UiKit.label("쉬는 중", 36, UiKit.INK, true))
	v.add_child(UiKit.wrapped("%d일차의 진행은 정산을 마쳐야 저장됩니다." % game.today().day, 520))
	v.add_child(UiKit.main_button("계속하기", func() -> void: _clear(modal)))
	v.add_child(UiKit.button("소리: " + ("꺼짐" if Sfx.muted else "켜짐"), func() -> void:
		Sfx.muted = not Sfx.muted
		show_menu()))
	v.add_child(UiKit.button("전체 화면 / 창 모드 (F11)", _toggle_fullscreen))
	v.add_child(UiKit.button("타이틀로 (오늘 진행은 사라짐)", func() -> void:
		_clear(modal)
		show_title()))
	v.add_child(UiKit.button("게임 종료", ask_quit))

# --- title -----------------------------------------------------------------

func show_title() -> void:
	screen = "title"
	selected = ""
	tool_mode = ""
	_clear(ui)
	_clear(modal)
	world.set_tool("")
	world.hide_customer()
	world.show_humans([], "", "")
	world.rig.go_to(1.0, 1.0)
	var p := UiKit.panel(true)
	p.custom_minimum_size = Vector2(620, 0)
	var v := UiKit.column(16)
	p.add_child(v)
	var name_label := UiKit.label("애완인간 상점", 60, UiKit.PAPER, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_label)
	var sub := UiKit.label("좋은 주인을 찾아 드립니다", 24, UiKit.LILAC)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(UiKit.line(UiKit.NIGHT_HI))
	var has_save := game.saver.exists()
	if has_save:
		v.add_child(UiKit.main_button("이어하기", func() -> void:
			if game.continue_game():
				_enter()
			else:
				toast("저장 파일을 읽을 수 없습니다.")))
	var fresh := func() -> void:
		if not game.new_game():
			toast("저장 공간에 쓸 수 없습니다. 이어하기를 사용할 수 없습니다.")
		_enter()
	v.add_child(UiKit.button("새 게임", func() -> void:
		if has_save:
			_confirm("새 게임을 시작할까요?", "기존 저장이 새 게임으로 바뀝니다.", "새로 시작", fresh)
		else:
			fresh.call()))
	v.add_child(UiKit.button("종료", func() -> void: get_tree().quit()))
	_at(p, Vector2(650, 330))

func _enter() -> void:
	selected = ""
	tool_mode = ""
	speech = ""
	screen = "result" if game.s.finished else "play"
	refresh()

# --- drawing ---------------------------------------------------------------

func refresh() -> void:
	if screen == "title" or screen == "boot":
		return
	_clear(ui)
	if game.s.finished:
		screen = "result"
	if selected != "" and selected not in game.s.shop.owned:
		selected = ""
	var deal_id: String = game.deal.get("human_id", "")
	world.show_humans(game.owned(), selected, deal_id)
	world.set_tool(tool_mode)
	if screen == "result":
		_clear(modal)
		world.hide_customer()
		world.rig.go_to(2.0)
		_draw_result()
		return
	var d := game.today()
	var c := game.customer()
	var progress := 0.0
	if d.phase == "open":
		progress = 0.15 + 1.7 * maxf(d.customer_index, 0) / maxf(d.customers.size() - 1, 1)
	elif d.phase == "settle":
		progress = 2.0
	world.rig.go_to(progress)
	if c.is_empty():
		world.hide_customer()
	elif c.status == "active":
		world.show_customer(c.visit_id, c.appearance_id)
	_draw_top()
	match d.phase:
		"prep": _draw_supply()
		"open": _draw_customer()
		"settle": _draw_settlement()
	if selected != "" and d.phase != "settle":
		_draw_detail()

func _draw_top() -> void:
	var d := game.today()
	_draw_day_panel(d.day)
	var p := UiKit.panel(true)
	p.custom_minimum_size = Vector2(1432, 90)
	var r := UiKit.row(28)
	p.add_child(r)
	r.add_child(UiKit.label({"prep": "개점 준비", "open": "영업 중", "settle": "폐점"}[d.phase], 24, UiKit.SAGE))
	if d.phase != "prep":
		r.add_child(UiKit.label("손님 %d / %d" % [d.customer_index + 1, d.customers.size()], 24, UiKit.PAPER))
	r.add_child(UiKit.spacer())
	r.add_child(UiKit.label("보유 %d / %d" % [game.owned().size(), game.s.shop.capacity], 24, UiKit.PAPER))
	var g := UiKit.row(8)
	g.add_child(_icon("coin", 1))
	g.add_child(UiKit.label("%d G" % game.gold(), 24, UiKit.GOLD, true))
	r.add_child(g)
	var up := UiKit.button("업그레이드", _show_upgrades)
	r.add_child(up)
	r.add_child(UiKit.button("메뉴", show_menu))
	_at(p, Vector2(464, 12))

## Own panel for the day and the in-game clock.
func _draw_day_panel(day: int) -> void:
	var p := UiKit.panel()
	p.custom_minimum_size = Vector2(424, 90)
	var r := UiKit.row(18)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(r)
	r.add_child(UiKit.label("%d일차" % day, 36, UiKit.INK, true))
	var bar := ColorRect.new()
	bar.color = Color("b4aa91")
	bar.custom_minimum_size = Vector2(3, 0)
	r.add_child(bar)
	clock_label = UiKit.label("", 36, Color("8a5444"), true)
	clock_label.custom_minimum_size.x = 210
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(clock_label)
	_update_clock()
	_at(p, Vector2(24, 12))

## The clock follows the light outside, so time only passes when customers are served.
func _update_clock() -> void:
	if not is_instance_valid(clock_label):
		return
	var t := world.rig.time
	var hours := lerpf(10.0, 17.5, t) if t < 1.0 else lerpf(17.5, 21.0, t - 1.0)
	var minutes := int(round(hours * 6.0)) * 10
	var h := int(minutes / 60.0)
	clock_label.text = "%s %d:%02d" % ["오전" if h < 12 else "오후", h if h <= 12 else h - 12, minutes % 60]

func _process(_delta: float) -> void:
	if screen == "play":
		_update_clock()

func _icon(id: String, dot_scale: int) -> Control:
	var i := PixelSprite.make(id, dot_scale, true)
	i.mat.set_shader_parameter("rim", 0.3)
	i.size_flags_vertical = SIZE_SHRINK_CENTER
	return i

func _trait_lines(h: Dictionary) -> Array:
	var out: Array = []
	for t: String in h.known:
		out.append(["[확인] " + GameData.trait_name(t), Color("4f6b4c")])
	for tool_id: String in GameData.traits_doc.tools:
		var kind: String = GameData.traits_doc.tools[tool_id].kind
		var kind_name := "성격" if kind == "personality" else "재능"
		if tool_id not in h.tests:
			out.append(["[ ? ] %s: 더 있을 수 있음" % kind_name, Color("7a6f78")])
		elif not h.known.any(func(t: String) -> bool: return GameData.trait_kind(t) == kind):
			out.append(["[없음] 확인된 %s 없음" % kind_name, Color("8a4f4a")])
		else:
			out.append(["%s 검사 완료" % kind_name, Color("7a6f78")])
	return out

func _draw_supply() -> void:
	var d := game.today()
	var p := UiKit.panel()
	p.custom_minimum_size = Vector2(1380, 0)
	var v := UiKit.column(14)
	p.add_child(v)
	var head := UiKit.row()
	head.add_child(UiKit.label("오늘의 공급 목록", 36, UiKit.INK, true))
	head.add_child(UiKit.spacer())
	head.add_child(UiKit.label("매입 %d / %d명" % [d.bought, game.s.shop.purchase_limit], 24))
	v.add_child(head)
	var cards := UiKit.row(12)
	v.add_child(cards)
	for h: Dictionary in d.supply:
		var card := UiKit.panel()
		card.add_theme_stylebox_override("panel", UiKit.frame(UiKit.PAPER_DIM if h.status == "supply" else Color("b0a798"), Color("7d7268"), UiKit.PAPER, 14))
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		var cv := UiKit.column(8)
		card.add_child(cv)
		var hold := CenterContainer.new()
		hold.add_child(HumanSprite.create(h, 5, true))
		cv.add_child(hold)
		cv.add_child(UiKit.label("%s · %d세" % [h.public.name, h.public.age], 24, UiKit.INK, true))
		var info := UiKit.wrapped("%s\n%s" % [GameData.human_look(h.appearance_id), h.public.origin], 290)
		info.custom_minimum_size.y = 96
		cv.add_child(info)
		cv.add_child(UiKit.label("공개 특성: " + (", ".join(h.known.map(GameData.trait_name)) if h.known else "기재 없음"), 24, Color("4f6b4c") if h.known else Color("7a6f78")))
		var b := UiKit.button("매입 %d G" % h.price if h.status == "supply" else "매입 완료", func() -> void:
			var msg := game.buy(h.id)
			if msg == "":
				Sfx.play("coin")
				selected = h.id
				refresh()
			toast(msg))
		b.disabled = h.status != "supply"
		cv.add_child(b)
		cards.add_child(card)
	var foot := UiKit.row()
	var hint := "숨은 특성은 매입한 뒤 관찰하거나 검사해서 알 수 있습니다. 매입은 개점 전에만 가능합니다."
	if game.is_stuck():
		hint = "보유한 인간이 없고 골드도 부족합니다. 하루를 넘기거나 새 게임으로 다시 시작할 수 있습니다."
		foot.add_child(UiKit.wrapped(hint, 820, 24, Color("8a4f4a")))
		foot.add_child(UiKit.spacer())
		foot.add_child(UiKit.button("새 게임으로", func() -> void:
			_confirm("새 게임을 시작할까요?", "기존 저장이 새 게임으로 바뀝니다.", "새로 시작", func() -> void:
				game.new_game()
				_enter())))
	else:
		foot.add_child(UiKit.wrapped(hint, 1080))
		foot.add_child(UiKit.spacer())
	foot.add_child(UiKit.main_button("영업 시작", func() -> void:
		Sfx.play("bell")
		game.open_shop()
		_next()))
	v.add_child(foot)
	_at(p, Vector2(36, 110))

func _next() -> void:
	speech = ""
	var msg := game.next_customer()
	if msg == "":
		Sfx.play("bell")
		speech = _request_text(game.customer())
		refresh()
	toast(msg)

func _line(key: String, c: Dictionary, price := 0) -> String:
	var pool: Array = GameData.customers.lines[key]
	return str(pool[int(c.line_seed) % pool.size()]).replace("{p}", str(price))

func _request_text(c: Dictionary) -> String:
	var w: Array = c.wants.map(func(t: String) -> String: return GameData.traits_doc.traits[t].want)
	var text := _line("ask_one" if w.size() == 1 else "ask_two", c).replace("{a}", w[0])
	if w.size() > 1:
		text = text.replace("{b}", w[1])
	var lo: float = GameData.balance.customer_max_budget[0]
	var hi: float = GameData.balance.customer_max_budget[1]
	var k: float = (c.max_budget - lo) / (hi - lo)
	return text + " " + _line("budget_low" if k < 0.34 else ("budget_mid" if k < 0.67 else "budget_high"), c)

func _draw_customer() -> void:
	var c := game.customer()
	if c.is_empty():
		_draw_bottom_next()
		return
	# request note
	var p := UiKit.panel()
	p.custom_minimum_size = Vector2(400, 0)
	var v := UiKit.column(10)
	p.add_child(v)
	v.add_child(UiKit.label("요청 메모", 24, UiKit.INK, true))
	v.add_child(UiKit.label("%s 손님" % GameData.customer_appearance(c.appearance_id).species, 24))
	v.add_child(UiKit.line())
	var h := game.human(selected) if selected != "" else {}
	for w: String in c.wants:
		var state := ""
		var col := UiKit.INK
		if not h.is_empty():
			if w in h.known:
				state = "  [확인됨]"
				col = Color("4f6b4c")
			elif TradeRules.is_ruled_out(h, w):
				state = "  [아님]"
				col = Color("8a4f4a")
			else:
				state = "  [미확인]"
		v.add_child(UiKit.label("· " + GameData.trait_name(w) + state, 24, col))
	v.add_child(UiKit.line())
	v.add_child(UiKit.label("첫 희망가 %d G" % c.initial_offer, 24))
	if not h.is_empty():
		v.add_child(UiKit.wrapped("비교 대상: %s" % h.public.name, 360, 24, Color("7a6f78")))
	_at(p, Vector2(36, 110))
	if speech != "":
		_draw_speech()
	if c.status != "active":
		_draw_bottom_next()
	elif game.deal.is_empty():
		var r := _bottom()
		r.add_child(UiKit.label("도구를 쓸 인간을 고르세요. (우클릭: 취소)" if tool_mode != "" else ("추천할 인간을 고르세요." if game.owned() else "추천할 인간이 없습니다."), 24, UiKit.PAPER))
		r.add_child(UiKit.spacer())
		r.add_child(UiKit.button("거래 거절", func() -> void:
			speech = _line("leave", c)
			world.set_mood("upset")
			game.dismiss_customer()))
		if selected != "":
			r.add_child(UiKit.main_button("%s 추천하기" % h.public.name, _recommend))
	else:
		_draw_deal(c)

func _draw_speech() -> void:
	var p := UiKit.panel()
	p.add_theme_stylebox_override("panel", UiKit.frame(UiKit.CREAM, UiKit.INK, Color.WHITE, 18))
	p.add_child(UiKit.wrapped(speech, 264))
	_at(p, Vector2(1128, 118))
	for i in 5:
		var t := ColorRect.new()
		t.color = UiKit.CREAM if i < 4 else UiKit.INK
		t.size = Vector2(6, 24 - i * 5) if i < 4 else Vector2(6, 6)
		_at(t, Vector2(1128 - i * 6, 160 + i * 2))

func _bottom() -> HBoxContainer:
	var p := UiKit.panel(true)
	p.custom_minimum_size = Vector2(1872, 96)
	var r := UiKit.row(16)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(r)
	_at(p, Vector2(24, 970))
	return r

func _draw_bottom_next() -> void:
	var r := _bottom()
	var t := game.last_transaction()
	var c := game.customer()
	if not c.is_empty() and c.status == "sold":
		var gain: int = t.price - t.cost
		r.add_child(UiKit.label("판매 완료  %d G   매입가 %d G   차익 %+d G" % [t.price, t.cost, gain], 24, UiKit.GOLD if gain >= 0 else UiKit.ROSE, true))
	else:
		r.add_child(UiKit.label("거래 없이 응대를 마쳤습니다.", 24, UiKit.PAPER))
	r.add_child(UiKit.spacer())
	if game.remaining_customers() > 0:
		r.add_child(UiKit.main_button("다음 손님", _next))
	else:
		r.add_child(UiKit.main_button("폐점하고 정산하기", func() -> void:
			selected = ""
			Sfx.play("bell")
			toast(game.close_shop())))

func _recommend() -> void:
	tool_mode = ""
	var c := game.customer()
	var msg := game.recommend(selected)
	if msg != "":
		toast(msg)
		return
	asked = game.deal.price
	var e := TradeRules.evidence(game.human(selected), c)
	var key := "offer_none"
	if e.matched.size() == c.wants.size():
		key = "offer_full"
	elif e.matched:
		key = "offer_part"
	speech = _line(key, c, game.deal.price)
	world.set_mood("happy" if key == "offer_full" else "neutral")
	refresh()

func _draw_deal(c: Dictionary) -> void:
	var r := _bottom()
	var h := game.human(game.deal.human_id)
	if game.deal.stage == "final":
		r.add_child(UiKit.label("%s · 마지막 제안 %d G  (매입가 %d G)" % [h.public.name, game.deal.price, h.price], 24, UiKit.GOLD, true))
		r.add_child(UiKit.spacer())
		r.add_child(UiKit.button("거절하기", func() -> void:
			speech = _line("refuse", c)
			world.set_mood("upset")
			game.dismiss_customer()))
		r.add_child(UiKit.main_button("%d G에 판매" % game.deal.price, _sell))
		return
	r.add_child(UiKit.label("%s · 제안 %d G  (매입가 %d G)" % [h.public.name, game.deal.price, h.price], 24, UiKit.PAPER))
	r.add_child(UiKit.main_button("수락", _sell))
	r.add_child(UiKit.spacer())
	r.add_child(UiKit.label("내 가격", 24, UiKit.PAPER))
	var value := UiKit.label("%d G" % asked, 36, UiKit.GOLD, true)
	value.custom_minimum_size.x = 130
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ask_button := UiKit.button("이 가격 제시 (1회)", _propose, "너무 높으면 손님이 바로 떠날 수 있습니다.")
	ask_button.disabled = asked <= game.deal.price
	var floor_price: int = game.deal.price
	var change := func(by: int) -> void:
		asked = clampi(asked + by, floor_price, 990)
		value.text = "%d G" % asked
		ask_button.disabled = asked <= floor_price
	r.add_child(UiKit.button("-20", change.bind(-20)))
	r.add_child(UiKit.button("-5", change.bind(-5)))
	r.add_child(value)
	r.add_child(UiKit.button("+5", change.bind(5)))
	r.add_child(UiKit.button("+20", change.bind(20)))
	r.add_child(ask_button)
	r.add_child(UiKit.button("추천 취소", func() -> void:
		speech = _request_text(c)
		world.set_mood("neutral")
		game.cancel_recommend()))

func _sell() -> void:
	_sold_line()
	game.accept_offer()

func _sold_line() -> void:
	var c := game.customer()
	var h := game.human(game.deal.human_id)
	var fit: bool = c.wants.all(func(t: String) -> bool: return t in h.traits)
	speech = _line("bought_fit" if fit else "bought_unfit", c)
	world.set_mood("happy" if fit else "neutral")
	Sfx.play("stamp")
	Sfx.play("coin")

func _propose() -> void:
	var c := game.customer()
	var expected := TradeRules.respond(game.human(game.deal.human_id), c, asked)
	match expected.result:
		"accept":
			_sold_line()
			speech = _line("accept", c) + " " + speech
		"counter":
			speech = _line("counter", c, expected.price)
			world.set_mood("neutral")
		"refuse":
			speech = _line("refuse", c)
			world.set_mood("upset")
			Sfx.play("deny")
	game.propose(asked)

func _on_human(id: String) -> void:
	if screen != "play" or game.today().phase == "settle":
		return
	Sfx.play("click")
	if tool_mode != "":
		var t := tool_mode
		tool_mode = ""
		selected = id
		_inspect(id, t)
		return
	if not game.deal.is_empty():
		return
	selected = "" if selected == id else id
	refresh()

func _on_tool(id: String) -> void:
	if screen != "play" or game.today().phase == "settle" or not game.deal.is_empty():
		return
	Sfx.play("click")
	tool_mode = "" if tool_mode == id else id
	refresh()
	if tool_mode != "" and game.owned().is_empty():
		tool_mode = ""
		refresh()
		toast("검사할 인간이 없습니다.")

func _inspect(id: String, tool_id: String) -> void:
	var msg := game.inspect(id, tool_id)
	if msg == "":
		Sfx.play("scan")
	refresh()
	toast(msg)

func _draw_detail() -> void:
	var h := game.human(selected)
	var p := UiKit.panel()
	p.custom_minimum_size = Vector2(444, 0)
	var v := UiKit.column(8)
	p.add_child(v)
	var top := UiKit.row(16)
	top.add_child(HumanSprite.create(h, 4, true))
	var tv := UiKit.column(6)
	tv.add_child(UiKit.label(h.public.name, 36, UiKit.INK, true))
	tv.add_child(UiKit.label("%d세 · %s" % [h.public.age, h.id], 24))
	tv.add_child(UiKit.label(h.public.origin, 24))
	tv.add_child(UiKit.label("매입가 %d G" % h.price, 24))
	top.add_child(tv)
	v.add_child(top)
	v.add_child(UiKit.line())
	v.add_child(UiKit.label("행동 단서", 24, UiKit.INK, true))
	v.add_child(UiKit.wrapped(h.public.clue, 400))
	v.add_child(UiKit.line())
	for l: Array in _trait_lines(h):
		v.add_child(UiKit.label(l[0], 24, l[1]))
	if game.deal.is_empty():
		for tool_id: String in GameData.traits_doc.tools:
			var tool: Dictionary = GameData.traits_doc.tools[tool_id]
			var done: bool = tool_id in h.tests
			var b := UiKit.button("%s %s" % [tool.name, "완료" if done else "%d G" % int(GameData.balance.inspection_cost)], _inspect.bind(h.id, tool_id), tool.desc)
			b.disabled = done
			v.add_child(b)
	_at(p, Vector2(1440, 110))

func _show_upgrades() -> void:
	var v := _modal_panel(760)
	v.add_child(UiKit.label("상점 업그레이드", 36, UiKit.INK, true))
	_upgrade_rows(v, func() -> void: _show_upgrades())
	v.add_child(UiKit.main_button("닫기", func() -> void: _clear(modal)))

func _upgrade_rows(v: VBoxContainer, after: Callable) -> void:
	for id: String in GameData.balance.upgrades:
		var u: Dictionary = GameData.balance.upgrades[id]
		var owned: bool = game.s.shop.upgrades.get(id, 0) >= int(u.max_level)
		var r := UiKit.row(16)
		r.add_child(_icon("crate", 2))
		var t := UiKit.column(4)
		t.add_child(UiKit.label(u.name, 24, UiKit.INK, true))
		t.add_child(UiKit.wrapped(u.desc, 400))
		r.add_child(t)
		r.add_child(UiKit.spacer())
		var b := UiKit.button("적용됨" if owned else "%d G" % int(u.cost), func() -> void:
			var msg := game.buy_upgrade(id)
			if msg == "":
				Sfx.play("coin")
			after.call()
			toast(msg))
		b.disabled = owned
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		r.add_child(b)
		v.add_child(r)

func _money_row(v: VBoxContainer, name_text: String, amount: String, color := UiKit.INK, heavy := false) -> void:
	var r := UiKit.row()
	r.add_child(UiKit.label(name_text, 24, UiKit.INK, heavy))
	r.add_child(UiKit.spacer())
	r.add_child(UiKit.label(amount, 24, color, heavy))
	v.add_child(r)

func _draw_settlement() -> void:
	var l: Dictionary = game.today().ledger
	var p := UiKit.panel()
	p.custom_minimum_size = Vector2(760, 0)
	var v := UiKit.column(12)
	p.add_child(v)
	var head := UiKit.row(16)
	head.add_child(_icon("ledger", 2))
	head.add_child(UiKit.label("%d일차 정산" % game.today().day, 36, UiKit.INK, true))
	v.add_child(head)
	v.add_child(UiKit.line())
	_money_row(v, "판매 수입", "+%d G" % l.sales, Color("4f6b4c"))
	_money_row(v, "매입비", "-%d G" % l.purchase, Color("8a4f4a"))
	_money_row(v, "검사비", "-%d G" % l.inspection, Color("8a4f4a"))
	_money_row(v, "업그레이드", "-%d G" % l.upgrade, Color("8a4f4a"))
	v.add_child(UiKit.line())
	_money_row(v, "오늘의 손익", "%+d G" % (l.sales - l.purchase - l.inspection - l.upgrade), UiKit.INK, true)
	_money_row(v, "잔액", "%d G" % game.gold(), UiKit.INK, true)
	_money_row(v, "남은 인간", "%d명" % game.owned().size())
	if not game.is_last_day():
		v.add_child(UiKit.line())
		_upgrade_rows(v, func() -> void: pass)
	v.add_child(UiKit.main_button("정산 완료 — 결과 보기" if game.is_last_day() else "정산 완료 — 저장하고 다음 날로", func() -> void:
		Sfx.play("stamp")
		speech = ""
		toast(game.finish_day())))
	_at(p, Vector2(580, 110))

func _draw_result() -> void:
	var p := UiKit.panel()
	p.custom_minimum_size = Vector2(900, 0)
	var v := UiKit.column(12)
	p.add_child(v)
	v.add_child(UiKit.label("%d일간의 영업 결과" % int(GameData.balance.total_days), 36, UiKit.INK, true))
	v.add_child(UiKit.line())
	for d: Dictionary in game.s.history:
		_money_row(v, "%d일차   손님 %d명 중 %d명과 거래" % [d.day, d.customers, d.sold], "잔액 %d G" % d.gold)
	v.add_child(UiKit.line())
	var gain := game.gold() - int(GameData.balance.start_gold)
	var margin := 0
	var fits := 0
	for t: Dictionary in game.s.transactions:
		margin += t.price - t.cost
		fits += 1 if t.fit else 0
	_money_row(v, "최종 골드", "%d G (%+d G)" % [game.gold(), gain], UiKit.INK, true)
	_money_row(v, "판매한 인간", "%d명" % game.s.transactions.size())
	_money_row(v, "판매 차익 합계", "%+d G" % margin)
	_money_row(v, "원하던 상대에게 간 인간", "%d명" % fits)
	_money_row(v, "가게에 남은 인간", "%d명" % game.owned().size())
	v.add_child(UiKit.main_button("타이틀로", show_title))
	_at(p, Vector2(510, 160))
