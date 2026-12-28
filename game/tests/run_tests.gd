extends SceneTree
## godot --headless --path game -s tests/run_tests.gd

var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: ", what)

func fresh(run_seed: int) -> GameState:
	var g := GameState.new()
	g.saver.path = "user://test_save.json"
	ok(g.new_game(run_seed), "new game saves")
	return g

func _init() -> void:
	generation(); buying(); inspecting(); trading(); saving(); balance()
	for f: String in ["user://test_save.json", "user://test_save.json.bak", "user://test_save.json.tmp"]:
		DirAccess.remove_absolute(f)
	print("%d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)

func generation() -> void:
	ok(GameData.customers.appearances.size() == 6, "exactly six customer looks")
	var pairs := {}
	var repeat := false
	for sd in 400:
		var d := Generator.make_day(sd + 1, 1)
		ok(d == Generator.make_day(sd + 1, 1), "same seed gives same day")
		ok(d.customers.size() >= 3 and d.customers.size() <= 5 and d.supply.size() == 4, "day sizes")
		for h: Dictionary in d.supply:
			ok(h.price >= 80 and h.price <= 150, "purchase price range")
			ok(h.public.age >= 21, "humans are adults")
			for a: String in h.traits:
				for b: String in h.traits:
					ok(not GameData.conflicts(a, b), "no conflicting traits")
			ok(h.known.all(func(t: String) -> bool: return t in h.traits), "public traits are real")
		for c: Dictionary in d.customers:
			ok(c.initial_offer < c.max_budget, "offer under budget")
			var k: String = c.appearance_id + str(c.wants[0])
			repeat = repeat or pairs.has(k)
			pairs[k] = true
	ok(pairs.size() == 36, "every look meets every request")
	ok(repeat, "same combination may repeat")

func buying() -> void:
	var g := fresh(11)
	var sup: Array = g.today().supply
	ok(g.buy(sup[0].id) == "", "buy works")
	ok(g.gold() == 500 - sup[0].price, "gold paid")
	ok(g.buy(sup[0].id) != "", "no double buy")
	ok(g.buy(sup[1].id) == "" and g.buy(sup[2].id) != "", "purchase limit")
	ok(g.buy_upgrade("purchase_limit") == "" and g.buy_upgrade("purchase_limit") != "", "upgrade once")
	g.s.shop.gold = 10
	ok(g.buy(sup[2].id) != "" and g.gold() == 10, "not enough gold")
	g.s.shop.gold = 900
	ok(g.buy(sup[2].id) == "", "limit raised by upgrade")
	g.s.shop.purchase_limit = 9
	ok(g.buy(sup[3].id).contains("수용"), "capacity limit")
	var p := fresh(12)
	p.s.shop.gold = 0
	ok(p.is_stuck() and p.open_shop() == "", "stuck is detected and the day can still go on")

func inspecting() -> void:
	var g := fresh(21)
	var id: String = g.today().supply[0].id
	ok(g.inspect(id, "observe") != "", "must own to inspect")
	g.buy(id)
	var before := g.gold()
	ok(g.inspect(id, "observe") == "" and g.gold() == before - 10, "inspection cost")
	ok(g.inspect(id, "observe") != "" and g.gold() == before - 10, "no repeated charge")
	g.inspect(id, "test")
	var h := g.human(id)
	ok(h.known.size() == h.traits.size(), "all traits confirmed")

func trading() -> void:
	var h := {"id": "x", "traits": ["gentle", "musical"], "known": [], "tests": [], "price": 100, "status": "owned"}
	var c := {"wants": ["gentle", "musical"], "max_budget": 200, "offer_rate": 0.8}
	var blind := TradeRules.offer_price(h, c)
	h.known = ["gentle"]
	var half := TradeRules.offer_price(h, c)
	h.known = ["gentle", "musical"]
	var full := TradeRules.offer_price(h, c)
	ok(blind < half and half < full, "confirmed evidence raises the offer")
	ok(TradeRules.willing_price(h, c) == 200, "full evidence reaches the budget")
	ok(TradeRules.respond(h, c, 200).result == "accept", "accept in budget")
	ok(TradeRules.respond(h, c, 220).result == "counter", "counter slightly above")
	ok(TradeRules.respond(h, c, 300).result == "refuse", "refuse far above")
	var g := fresh(31)
	var id: String = g.today().supply[0].id
	g.buy(id)
	ok(g.recommend(id) != "", "no trade before a customer")
	g.open_shop()
	ok(g.buy(g.today().supply[1].id) != "", "no buying after opening")
	g.next_customer()
	ok(g.next_customer() != "", "finish the current customer first")
	g.recommend(id)
	var gold := g.gold()
	ok(g.cancel_recommend() == "" and g.gold() == gold and g.owned().size() == 1, "cancel keeps gold and stock")
	g.recommend(id)
	var price: int = g.deal.price
	ok(g.accept_offer() == "" and g.gold() == gold + price and g.owned().is_empty(), "sale")
	ok(g.accept_offer() != "" and g.recommend(id) != "" and g.gold() == gold + price, "no double sale")
	ok(g.s.transactions.size() == 1, "one transaction")
	ok(g.close_shop() != "", "cannot close with customers left")
	while g.remaining_customers() > 0:
		g.next_customer()
		g.dismiss_customer()
	ok(g.close_shop() == "" and g.gold() == gold + price, "close after everyone")

func saving() -> void:
	var g := fresh(41)
	var start: Dictionary = g.s.duplicate(true)
	g.buy(g.today().supply[0].id)
	var again := GameState.new()
	again.saver.path = g.saver.path
	ok(again.continue_game() and again.s == start, "quitting mid-day restores the same opening")
	var id: String = g.today().supply[0].id
	g.inspect(id, "observe")
	g.buy_upgrade("purchase_limit")
	var known: Array = g.human(id).known.duplicate()
	for day in 3:
		g.open_shop()
		while g.remaining_customers() > 0:
			g.next_customer()
			g.dismiss_customer()
		g.close_shop()
		ok(g.finish_day() == "" and g.finish_day() != "", "day settles once")
		again.continue_game()
		ok(again.s == g.s, "saved state equals live state")
		ok(again.human(id).known == known and again.human(id).tests == ["observe"], "confirmed info persists")
		ok(again.s.shop.purchase_limit == 3, "upgrade persists")
	ok(again.s.finished, "finished state is saved")
	# damaged main file -> backup; unwritable path -> old state kept
	var f := FileAccess.open(g.saver.path, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	ok(again.continue_game(), "backup used when the save is damaged")
	var bad := fresh(42)
	bad.open_shop()
	while bad.remaining_customers() > 0:
		bad.next_customer()
		bad.dismiss_customer()
	bad.close_shop()
	bad.saver.path = "user://no_such_dir/save.json"
	ok(bad.finish_day() != "" and bad.today().day == 1 and bad.today().phase == "settle", "failed save keeps the day")

## Plays many runs with two simple policies to see that inspection is worth its cost.
func balance() -> void:
	var avg := {}
	for inspects: bool in [false, true]:
		var total := 0
		for run in 150:
			var g := GameState.new()
			g.saver.path = "user://test_save.json"
			g.new_game(1000 + run)
			while not g.s.finished:
				for h: Dictionary in g.today().supply:
					if h.price <= 130:
						g.buy(h.id)
				g.open_shop()
				while g.remaining_customers() > 0:
					g.next_customer()
					if inspects:
						# Check only what this customer asks about, one human at a time.
						for want: String in g.customer().wants:
							for h: Dictionary in g.owned():
								var tool_id := "observe" if GameData.trait_kind(want) == "personality" else "test"
								if g.owned().any(func(o: Dictionary) -> bool: return want in o.known):
									break
								if tool_id not in h.tests and not TradeRules.is_ruled_out(h, want):
									g.inspect(h.id, tool_id)
					var best := {}
					for h: Dictionary in g.owned():
						if best.is_empty() or TradeRules.offer_price(h, g.customer()) > TradeRules.offer_price(best, g.customer()):
							best = h
					if best.is_empty() or TradeRules.offer_price(best, g.customer()) < best.price * 0.95:
						g.dismiss_customer()
					else:
						g.recommend(best.id)
						if g.propose(GameData.step(g.deal.price * 1.15)).result == "counter":
							g.accept_offer()
				g.close_shop()
				g.finish_day()
			total += g.gold()
		avg[inspects] = total / 150
	print("average final gold  no inspection: %d G, with inspection: %d G" % [avg[false], avg[true]])
	ok(avg[true] > avg[false], "inspection pays off on average")
	ok(avg[false] > 400, "selling without inspection is viable")
