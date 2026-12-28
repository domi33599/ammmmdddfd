class_name Generator
extends RefCounted
## Seeded creation of a day's supply and customers. Same seed + day => same result.

static func day_seed(run_seed: int, day: int) -> int:
	return (run_seed * 31 + day * 7919) % 2147483647

static func make_day(run_seed: int, day: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed(run_seed, day)
	var b := GameData.balance
	var supply: Array = []
	var looks := _shuffled(rng, GameData.humans.appearances)
	var names := _shuffled(rng, GameData.humans.names)
	for i in int(b.supply_per_day):
		supply.append(_make_human(rng, "H%d-%d" % [day, i + 1], looks[i % looks.size()].id, names[i % names.size()]))
	var visitors: Array = []
	for i in rng.randi_range(int(b.customers_per_day[0]), int(b.customers_per_day[1])):
		visitors.append(_make_customer(rng, day, i + 1))
	return {"day": day, "seed": rng.seed, "supply": supply, "customers": visitors,
		"phase": "prep", "customer_index": -1, "bought": 0,
		"ledger": {"purchase": 0, "inspection": 0, "sales": 0, "upgrade": 0}}

static func _make_human(rng: RandomNumberGenerator, id: String, look: String, nick: String) -> Dictionary:
	var b := GameData.balance
	var personality := GameData.traits_of_kind("personality")
	var traits: Array = [_pick(rng, personality)]
	if rng.randf() < b.human_second_personality_chance:
		var rest := personality.filter(func(t: String) -> bool: return t != traits[0] and not GameData.conflicts(t, traits[0]))
		traits.append(_pick(rng, rest))
	if rng.randf() < b.human_talent_chance:
		traits.append(_pick(rng, GameData.traits_of_kind("talent")))
	var known: Array = []
	if rng.randf() < b.human_public_trait_chance:
		known.append(_pick(rng, traits))
	# The clue is honest but ambiguous: it fits two traits, at least one of them real.
	var hidden := traits.filter(func(t: String) -> bool: return t not in known)
	var pool: Array = GameData.traits_doc.clues.filter(func(c: Dictionary) -> bool:
		return c.traits.any(func(t: String) -> bool: return t in (hidden if hidden else traits)))
	return {"id": id, "appearance_id": look,
		"public": {"name": nick, "age": rng.randi_range(int(GameData.humans.ages[0]), int(GameData.humans.ages[1])),
			"origin": _pick(rng, GameData.humans.origins), "clue": _pick(rng, pool).text},
		"traits": traits, "known": known, "tests": [],
		"price": GameData.step(rng.randf_range(b.purchase_price[0], b.purchase_price[1])),
		"status": "supply"}

static func _make_customer(rng: RandomNumberGenerator, day: int, n: int) -> Dictionary:
	var b := GameData.balance
	# Appearance and wants are independent draws; neither influences the other.
	var look: String = _pick(rng, GameData.customers.appearances).id
	var all: Array = GameData.traits_doc.traits.keys()
	var wants: Array = [_pick(rng, all)]
	if rng.randf() < b.customer_two_wants_chance:
		wants.append(_pick(rng, all.filter(func(t: String) -> bool: return t != wants[0] and not GameData.conflicts(t, wants[0]))))
	var budget := GameData.step(rng.randf_range(b.customer_max_budget[0], b.customer_max_budget[1]))
	var rate := rng.randf_range(b.initial_offer_rate[0], b.initial_offer_rate[1])
	return {"customer_id": "C%d-%d" % [day, n], "visit_id": "V%d-%d-%d" % [day, n, rng.randi_range(1000, 9999)],
		"appearance_id": look, "wants": wants, "max_budget": budget, "offer_rate": rate,
		"initial_offer": GameData.step(budget * b.willing_base * rate),
		"line_seed": rng.randi_range(0, 9999), "status": "waiting"}

static func _pick(rng: RandomNumberGenerator, a: Array) -> Variant:
	return a[rng.randi_range(0, a.size() - 1)]

static func _shuffled(rng: RandomNumberGenerator, src: Array) -> Array:
	var a := src.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t
	return a
