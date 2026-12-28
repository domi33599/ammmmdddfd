class_name GameState
extends RefCounted
## All rules that change the shop. The UI calls these methods and never edits data itself.
## Action methods return "" on success or a Korean message explaining the refusal.

signal changed

var saver := SaveService.new()
var s: Dictionary = {}
## Current negotiation; never saved. {human_id, offer, stage: "offer"|"final", price}
var deal: Dictionary = {}

func new_game(run_seed: int = 0) -> bool:
	if run_seed == 0:
		run_seed = randi_range(1, 2000000000)
	var b := GameData.balance
	s = {"run_seed": run_seed, "finished": false, "humans": {}, "transactions": [], "history": [],
		"shop": {"gold": int(b.start_gold), "owned": [], "purchase_limit": int(b.purchase_limit),
			"capacity": int(b.capacity), "upgrades": {}},
		"today": Generator.make_day(run_seed, 1)}
	deal = {}
	var ok := saver.write(s)
	changed.emit()
	return ok

func continue_game() -> bool:
	var loaded := saver.read()
	if loaded.is_empty():
		return false
	s = loaded
	deal = {}
	changed.emit()
	return true

func today() -> Dictionary: return s.today
func gold() -> int: return s.shop.gold
func human(id: String) -> Dictionary: return s.humans.get(id, {})
func owned() -> Array: return s.shop.owned.map(func(id: String) -> Dictionary: return s.humans[id])

func customer() -> Dictionary:
	var i: int = s.today.customer_index
	if s.today.phase != "open" or i < 0 or i >= s.today.customers.size():
		return {}
	return s.today.customers[i]

func customer_active() -> bool:
	var c := customer()
	return not c.is_empty() and c.status == "active"

func remaining_customers() -> int:
	return s.today.customers.size() - s.today.customer_index - 1

# --- buying ---------------------------------------------------------------

func buy(id: String) -> String:
	if s.today.phase != "prep":
		return "매입은 영업 시작 전에만 할 수 있습니다."
	var found: Array = s.today.supply.filter(func(h: Dictionary) -> bool: return h.id == id)
	if found.is_empty() or found[0].status != "supply":
		return "이미 매입한 인간입니다."
	var h: Dictionary = found[0]
	if s.today.bought >= s.shop.purchase_limit:
		return "오늘의 매입 한도를 모두 썼습니다."
	if s.shop.owned.size() >= s.shop.capacity:
		return "수용 공간이 없습니다."
	if s.shop.gold < h.price:
		return "골드가 부족합니다."
	s.shop.gold -= h.price
	s.today.ledger.purchase += h.price
	s.today.bought += 1
	h.status = "owned"
	s.humans[id] = h.duplicate(true)
	s.shop.owned.append(id)
	changed.emit()
	return ""

## True when nothing can be bought or sold any more without another sale.
func is_stuck() -> bool:
	if s.today.phase != "prep" or not s.shop.owned.is_empty():
		return false
	return s.today.supply.all(func(h: Dictionary) -> bool: return h.price > s.shop.gold)

# --- inspection -----------------------------------------------------------

func inspect(id: String, tool_id: String) -> String:
	if id not in s.shop.owned:
		return "보유한 인간만 검사할 수 있습니다."
	if s.today.phase == "settle":
		return "영업이 끝났습니다."
	if not deal.is_empty():
		return "가격 협상 중에는 검사할 수 없습니다."
	var h := human(id)
	if tool_id in h.tests:
		return "이미 확인한 검사입니다. 비용은 다시 들지 않습니다."
	var cost := int(GameData.balance.inspection_cost)
	if s.shop.gold < cost:
		return "골드가 부족합니다."
	s.shop.gold -= cost
	s.today.ledger.inspection += cost
	h.tests.append(tool_id)
	for t: String in h.traits:
		if GameData.trait_kind(t) == GameData.traits_doc.tools[tool_id].kind and t not in h.known:
			h.known.append(t)
	changed.emit()
	return ""

# --- customers and trading ------------------------------------------------

func open_shop() -> String:
	if s.today.phase != "prep":
		return "이미 영업 중입니다."
	s.today.phase = "open"
	changed.emit()
	return ""

func next_customer() -> String:
	if s.today.phase != "open":
		return "영업 중이 아닙니다."
	if customer_active():
		return "지금 손님의 응대를 먼저 끝내 주세요."
	if remaining_customers() <= 0:
		return "오늘 예정된 손님이 모두 다녀갔습니다."
	s.today.customer_index += 1
	customer().status = "active"
	deal = {}
	changed.emit()
	return ""

func recommend(id: String) -> String:
	if not customer_active():
		return "응대 중인 손님이 없습니다."
	if not deal.is_empty():
		return "이미 가격을 이야기하고 있습니다."
	if id not in s.shop.owned:
		return "보유한 인간이 아닙니다."
	var p := TradeRules.offer_price(human(id), customer())
	deal = {"human_id": id, "stage": "offer", "price": p}
	changed.emit()
	return ""

## Take the recommendation back. Not possible once the customer named a final price.
func cancel_recommend() -> String:
	if deal.is_empty() or deal.stage != "offer":
		return "취소할 수 없습니다."
	deal = {}
	changed.emit()
	return ""

func propose(price: int) -> Dictionary:
	if deal.is_empty() or deal.stage != "offer":
		return {"result": "invalid", "price": 0}
	var r := TradeRules.respond(human(deal.human_id), customer(), price)
	match r.result:
		"accept":
			deal.price = r.price
			_complete_sale()
		"counter":
			deal.stage = "final"
			deal.price = r.price
			changed.emit()
		"refuse":
			_end_visit("refused")
	return r

func accept_offer() -> String:
	if deal.is_empty():
		return "진행 중인 거래가 없습니다."
	_complete_sale()
	return ""

func dismiss_customer() -> String:
	if not customer_active():
		return "응대 중인 손님이 없습니다."
	_end_visit("declined")
	return ""

func last_transaction() -> Dictionary:
	return {} if s.transactions.is_empty() else s.transactions[-1]

func _complete_sale() -> void:
	var h := human(deal.human_id)
	var c := customer()
	if h.is_empty() or h.status != "owned" or c.is_empty() or c.status != "active":
		return
	var price: int = deal.price
	h.status = "sold"
	s.shop.owned.erase(h.id)
	s.shop.gold += price
	s.today.ledger.sales += price
	s.transactions.append({"id": "T%03d" % (s.transactions.size() + 1), "human_id": h.id, "customer_id": c.customer_id,
		"visit_id": c.visit_id, "price": price, "cost": h.price, "day": s.today.day,
		"fit": c.wants.all(func(t: String) -> bool: return t in h.traits)})
	_end_visit("sold")

func _end_visit(status: String) -> void:
	customer().status = status
	deal = {}
	changed.emit()

# --- upgrades and day end -------------------------------------------------

func buy_upgrade(id: String) -> String:
	var u: Dictionary = GameData.balance.upgrades[id]
	var level: int = s.shop.upgrades.get(id, 0)
	if s.finished:
		return "테스트가 끝났습니다."
	if level >= int(u.max_level):
		return "이미 구매한 업그레이드입니다."
	if s.shop.gold < int(u.cost):
		return "골드가 부족합니다."
	s.shop.gold -= int(u.cost)
	s.today.ledger.upgrade += int(u.cost)
	s.shop.upgrades[id] = level + 1
	if id == "purchase_limit":
		s.shop.purchase_limit += int(u.amount)
	changed.emit()
	return ""

func close_shop() -> String:
	if s.today.phase != "open":
		return "영업 중이 아닙니다."
	if customer_active() or remaining_customers() > 0:
		return "아직 응대하지 않은 손님이 있습니다."
	s.today.phase = "settle"
	changed.emit()
	return ""

func is_last_day() -> bool:
	return s.today.day >= int(GameData.balance.total_days)

## Builds the next checkpoint, saves it, and only then makes it current.
func finish_day() -> String:
	if s.today.phase != "settle" or s.finished:
		return "이미 정산했습니다."
	var next: Dictionary = s.duplicate(true)
	next.history.append({"day": s.today.day, "ledger": s.today.ledger.duplicate(), "gold": s.shop.gold,
		"customers": s.today.customers.size(), "sold": s.today.customers.filter(func(c: Dictionary) -> bool: return c.status == "sold").size()})
	if is_last_day():
		next.finished = true
	else:
		next.today = Generator.make_day(s.run_seed, s.today.day + 1)
	if not saver.write(next):
		return "저장하지 못했습니다. 이전 저장은 그대로 남아 있습니다. 다시 시도해 주세요."
	s = next
	changed.emit()
	return ""
