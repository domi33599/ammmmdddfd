class_name TradeRules
extends RefCounted
## Pure pricing rules. Only confirmed information can raise a price.

## matched: wanted traits confirmed present; absent: wanted traits confirmed missing.
static func evidence(human: Dictionary, customer: Dictionary) -> Dictionary:
	var matched: Array = []
	var absent: Array = []
	for want: String in customer.wants:
		if want in human.known:
			matched.append(want)
		elif is_ruled_out(human, want):
			absent.append(want)
	return {"matched": matched, "absent": absent}

static func is_ruled_out(human: Dictionary, trait_id: String) -> bool:
	if trait_id in human.known:
		return false
	for tool_id: String in human.tests:
		if GameData.traits_doc.tools[tool_id].kind == GameData.trait_kind(trait_id):
			return true
	return human.known.any(func(k: String) -> bool: return GameData.conflicts(k, trait_id))

static func willing_price(human: Dictionary, customer: Dictionary) -> int:
	var b := GameData.balance
	var e := evidence(human, customer)
	var rate: float = b.willing_base + b.willing_evidence_bonus * e.matched.size() / float(customer.wants.size()) \
		- b.willing_absent_penalty * e.absent.size()
	return mini(GameData.step(customer.max_budget * rate), int(customer.max_budget))

static func offer_price(human: Dictionary, customer: Dictionary) -> int:
	return GameData.step(willing_price(human, customer) * customer.offer_rate)

## Answer to the player's single price proposal: accept / counter / refuse.
static func respond(human: Dictionary, customer: Dictionary, asked: int) -> Dictionary:
	var willing := willing_price(human, customer)
	var offer := offer_price(human, customer)
	if asked <= willing:
		return {"result": "accept", "price": asked}
	if asked <= willing * GameData.balance.haggle_tolerance:
		return {"result": "counter", "price": GameData.step((offer + willing) / 2.0)}
	return {"result": "refuse", "price": 0}
