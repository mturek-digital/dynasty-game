extends Node
## Życie miasta (rozbudowa 6.12, mechaniki w stylu Fallout Shelter):
## - sąsiedztwo: takie same budynki obok siebie pracują szybciej (+15% za każdego sąsiada, maks. +30%),
## - incydenty w budynkach (szczury, bójka, choroba) – rozwiązuje władca na miejscu albo złoto,
## - plac ćwiczeń: trening Siły i Wytrwałości,
## - wyprawy mieszkańców poza osadę z raportem po powrocie.

const BuildingScript = preload("res://scripts/building.gd")
const NEIGHBOR_R := 7.0
const INCIDENTS := {
	"rats": {"name": "Szczury w magazynie", "text": "Szczury dobrały się do zapasów! Co chwilę znika zboże, mąka albo chleb.", "cost": 6},
	"brawl": {"name": "Bójka", "text": "Mieszkańcy pobili się o miejsce przy stole. Zadowolenie w mieście spada.", "cost": 4},
	"sick": {"name": "Choroba", "text": "Pracownik zachorował i nie może pracować.", "cost": 5},
}
const EXP_TIME := 150.0

var main: Node
var rng := RandomNumberGenerator.new()
var incidents: Array = []        # {"kind", "b", "t", "mark"}
var next_incident := 240.0
var inc_id := 0
var train_t := 0.0
var expeditions: Array = []      # {"n", "t", "node"}
var expedition_log: Array = []   # ostatnie raporty (tekst)


func setup(m: Node) -> void:
	main = m
	rng.seed = int(main.world_seed) + 4242
	_init_prices()


# ======================= SĄSIEDZTWO =======================

## Mnożnik pracy budynku za takich samych sąsiadów w promieniu 7 m.
func neighbor_bonus(b) -> float:
	if b == null or not is_instance_valid(b) or not (b is Node3D) or not b.get("done"):
		return 1.0
	var n := 0
	for o in main.buildings:
		if o != b and o.done and o.kind == b.kind and o.position.distance_to(b.position) < NEIGHBOR_R:
			n += 1
	return 1.0 + 0.15 * mini(n, 2)


## Budynek, w którym pracuje mieszkaniec (albo null).
func workplace(v) -> Variant:
	if v.get("mill") is Node3D:
		return v.mill
	if v.has_meta("b"):
		return v.get_meta("b")
	var h = v.get("home")
	return h if h is Node3D else null


func incident_at(b) -> Variant:
	for inc in incidents:
		if inc["b"] == b:
			return inc
	return null


## Mnożnik pracy mieszkańca: sąsiedztwo budynku, choroba.
func work_mult(v) -> float:
	if v.has_meta("sick"):
		return 0.0
	return neighbor_bonus(workplace(v))


# ======================= INCYDENTY =======================

# ======================= TARG: ZMIENNE CENY =======================
const BASE_PRICE := {"log": 1.5, "plank": 2.5, "stone": 2.5, "wheat": 1.5, "flour": 2.5, "bread": 3.5, "weapon": 7.0,
	"ore": 3.0, "coal": 2.0, "iron": 6.0, "meat": 3.5, "fish": 3.0}
var prices := {}
var trend := {}
var price_t := 0.0


func _init_prices() -> void:
	for g in BASE_PRICE:
		prices[g] = BASE_PRICE[g]
		trend[g] = 0


## Ceny wędrują co minutę (±15%), w granicach 50–180% ceny bazowej.
func price_tick(delta: float) -> void:
	price_t += delta
	if price_t < 60.0:
		return
	price_t = 0.0
	for g in prices:
		var old: float = prices[g]
		var np := clampf(old * rng.randf_range(0.85, 1.15), BASE_PRICE[g] * 0.5, BASE_PRICE[g] * 1.8)
		trend[g] = 1 if np > old + 0.05 else (-1 if np < old - 0.05 else 0)
		prices[g] = np


func sell_price(g: String) -> int:
	return maxi(1, int(round(prices[g])))


func buy_price(g: String) -> int:
	return maxi(2, int(round(prices[g] * 1.4)))


## Handel na placu targowym: sprzedaj albo kup jedną sztukę.
func trade(g: String, sell: bool) -> bool:
	if main.count_done(BuildingScript.Kind.MARKET) == 0:
		return false
	if sell:
		if not main.storage.take(g):
			return false
		main.gold += sell_price(g)
		prices[g] = maxf(prices[g] * 0.97, BASE_PRICE[g] * 0.5)   # dużo towaru – cena spada
		return true
	if main.gold < buy_price(g):
		return false
	main.gold -= buy_price(g)
	main.storage.receive(g)
	prices[g] = minf(prices[g] * 1.03, BASE_PRICE[g] * 1.8)
	return true


func tick(delta: float) -> void:
	price_tick(delta)
	_incident_tick(delta)
	_train_tick(delta)
	_expedition_tick(delta)


func _incident_tick(delta: float) -> void:
	next_incident -= delta
	if next_incident <= 0.0:
		next_incident = rng.randf_range(220.0, 420.0)
		start_random_incident()
	for inc in incidents.duplicate():
		inc["t"] += delta
		var b = inc["b"]
		if b != null and not is_instance_valid(b):
			_clear(inc)
			continue
		var pos: Vector3 = main.STORAGE_POS if b == null else b.position
		# rozwiązanie „na miejscu” tylko gdy władca WEJDZIE w promień (nie gdy już tam stał przy starcie dialogu)
		var near := _hero_near(pos)
		if near and not bool(inc.get("near", false)):
			resolve(inc, true)
			continue
		inc["near"] = near
		match inc["kind"]:
			"rats":
				inc["tick"] = inc.get("tick", 0.0) + delta
				if inc["tick"] >= 15.0:
					inc["tick"] = 0.0
					for g in ["wheat", "flour", "bread", "meat", "fish"]:
						if main.storage.take(g):
							break
			"sick":
				if inc["t"] > 180.0:
					main.notify("%s wyzdrowiał." % inc.get("who", "Chory"), Color(0.75, 0.95, 0.65))
					_clear(inc)


func start_random_incident() -> bool:
	var opts := []
	if _food() > 0:
		opts.append("rats")
	var social: Array = main.buildings.filter(func(b): return b.done and b.kind in [BuildingScript.Kind.TAVERN, BuildingScript.Kind.HOUSE])
	if not social.is_empty():
		opts.append("brawl")
	var sickable: Array = main.workers.filter(func(w): return not w.has_meta("sick")) + main.sawyers.filter(func(w): return not w.has_meta("sick"))
	if not sickable.is_empty():
		opts.append("sick")
	if opts.is_empty():
		return false
	var k: String = opts[rng.randi_range(0, opts.size() - 1)]
	match k:
		"rats":
			return start_incident("rats", null)
		"brawl":
			return start_incident("brawl", social[rng.randi_range(0, social.size() - 1)])
		_:
			var w = sickable[rng.randi_range(0, sickable.size() - 1)]
			return start_incident("sick", workplace(w), w)


func start_incident(kind: String, b, who = null) -> bool:
	for inc in incidents:
		if inc["kind"] == kind and inc["b"] == b:
			return false
	inc_id += 1
	var inc := {"kind": kind, "b": b, "t": 0.0, "id": inc_id}
	var mark := Label3D.new()
	mark.text = "!"
	mark.font_size = 120
	mark.outline_size = 24
	mark.modulate = Color(1.0, 0.35, 0.2)
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.pixel_size = 0.01
	var pos: Vector3 = main.STORAGE_POS if b == null else b.position
	mark.position = pos + Vector3(0, 4.2, 0)
	main.add_child(mark)
	inc["mark"] = mark
	if kind == "sick" and who:
		who.set_meta("sick", true)
		inc["who_node"] = who
		inc["who"] = who.full_name
	if kind == "brawl":
		main.sim._happy_all(-8.0)
	inc["near"] = _hero_near(pos)
	incidents.append(inc)
	var d: Dictionary = INCIDENTS[kind]
	var where: String = "Magazyn" if b == null else BuildingScript.NAMES[b.kind]
	var txt: String = d["text"]
	if kind == "sick":
		txt = "%s (%s) zachorował i nie może pracować." % [inc["who"], where]
	main.sim.ask("%s – %s" % [d["name"], where],
		txt + "\nWładca może sam to rozwiązać na miejscu (podejdź do budynku z „!”) albo zapłać %d złota." % d["cost"],
		[["Zapłać %d złota" % d["cost"], "inc:%d" % inc_id], ["Władca się tym zajmie", "none"]])
	return true


func resolve(inc: Dictionary, by_hero: bool) -> bool:
	if not by_hero:
		var cost: int = INCIDENTS[inc["kind"]]["cost"]
		if main.gold < cost:
			main.notify("Za mało złota – niech władca zajmie się tym osobiście.", Color(1.0, 0.6, 0.4))
			return false
		main.gold -= cost
	if inc["kind"] == "brawl":
		main.sim._happy_all(6.0 if by_hero else 2.0)
	if by_hero:
		main.renown += 2
		main.hero.gain_xp(5)
	main.notify("%s – rozwiązane%s." % [INCIDENTS[inc["kind"]]["name"], " przez władcę (+2 renomy)" if by_hero else ""], Color(0.75, 0.95, 0.65))
	_clear(inc)
	return true


func _clear(inc: Dictionary) -> void:
	if inc.has("who_node") and is_instance_valid(inc["who_node"]):
		inc["who_node"].remove_meta("sick")
	if is_instance_valid(inc.get("mark")):
		inc["mark"].queue_free()
	incidents.erase(inc)


func choose(code: String) -> void:
	if code.begins_with("inc:"):
		var id := int(code.split(":")[1])
		for inc in incidents:
			if inc["id"] == id:
				resolve(inc, false)
				break
	elif code == "exp:go":
		start_expedition()


func _hero_near(pos: Vector3) -> bool:
	return main.hero != null and not main.in_cave and main.hero.position.distance_to(pos) < 3.5


func to_dict() -> Dictionary:
	var incs := []
	for inc in incidents:
		var bi := -1
		if inc["b"] != null and is_instance_valid(inc["b"]):
			bi = main.buildings.find(inc["b"])
		incs.append({
			"kind": inc["kind"], "b": bi, "t": inc["t"], "id": inc["id"],
			"tick": inc.get("tick", 0.0), "who": str(inc.get("who", "")),
			"near": bool(inc.get("near", false)),
		})
	var exps := []
	for e in expeditions:
		exps.append({"n": int(e["n"]), "t": float(e["t"])})
	return {
		"incidents": incs, "next_incident": next_incident, "inc_id": inc_id, "train_t": train_t,
		"expeditions": exps, "log": expedition_log.duplicate(),
		"prices": prices.duplicate(), "trend": trend.duplicate(), "price_t": price_t,
	}


## Odtwarza incydenty, wyprawy i ceny. Ludzi z wyprawy nie odejmuje drugi raz – free_people jest już pomniejszone.
func from_dict(d: Dictionary) -> void:
	for inc in incidents.duplicate():
		_clear(inc)
	expeditions.clear()
	if d.has("prices"):
		for g in d["prices"]:
			if prices.has(g):
				prices[g] = float(d["prices"][g])
	if d.has("trend"):
		for g in d["trend"]:
			if trend.has(g):
				trend[g] = int(d["trend"][g])
	price_t = float(d.get("price_t", price_t))
	next_incident = float(d.get("next_incident", next_incident))
	inc_id = int(d.get("inc_id", inc_id))
	train_t = float(d.get("train_t", train_t))
	expedition_log.clear()
	for line in d.get("log", []):
		expedition_log.append(str(line))
	for e in d.get("expeditions", []):
		expeditions.append({"n": int(e["n"]), "t": float(e["t"])})
	for raw in d.get("incidents", []):
		var b = null
		var bi := int(raw.get("b", -1))
		if bi >= 0 and bi < main.buildings.size():
			b = main.buildings[bi]
		var who = null
		var who_name := str(raw.get("who", ""))
		if who_name != "":
			for v in main.all_villagers():
				if v.full_name == who_name:
					who = v
					break
		_restore_incident(raw, b, who)


func _restore_incident(raw: Dictionary, b, who) -> void:
	var kind := str(raw["kind"])
	var inc := {"kind": kind, "b": b, "t": float(raw.get("t", 0.0)), "id": int(raw.get("id", 0)),
		"tick": float(raw.get("tick", 0.0)), "near": bool(raw.get("near", false))}
	var pos: Vector3 = main.STORAGE_POS if b == null else b.position
	var mark := Label3D.new()
	mark.text = "!"
	mark.font_size = 120
	mark.outline_size = 24
	mark.modulate = Color(1.0, 0.35, 0.2)
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.pixel_size = 0.01
	mark.position = pos + Vector3(0, 4.2, 0)
	main.add_child(mark)
	inc["mark"] = mark
	if kind == "sick" and who != null and is_instance_valid(who):
		who.set_meta("sick", true)
		inc["who_node"] = who
		inc["who"] = who.full_name
	elif str(raw.get("who", "")) != "":
		inc["who"] = str(raw["who"])
	incidents.append(inc)


func _food() -> int:
	var n := 0
	for g in ["wheat", "flour", "bread", "meat", "fish"]:
		n += main.storage.amount(g)
	return n


# ======================= PLAC ĆWICZEŃ =======================

func _train_tick(delta: float) -> void:
	if main.count_done(BuildingScript.Kind.TRAINING_GROUND) == 0:
		return
	train_t += delta
	if train_t < 45.0:
		return
	train_t = 0.0
	var vs: Array = main.all_villagers().filter(func(v): return v.stats.size() == 5 and (v.stats[0] < 10 or v.stats[4] < 10))
	if vs.is_empty():
		return
	var v = vs[rng.randi_range(0, vs.size() - 1)]
	var si := 0 if v.stats[0] <= v.stats[4] else 4
	v.stats[si] = mini(v.stats[si] + 1, 10)


# ======================= WYPRAWY =======================

func can_expedition() -> bool:
	return main.free_people >= 2 and expeditions.size() < 2


func start_expedition() -> bool:
	if not can_expedition():
		main.notify("Na wyprawę potrzeba 2 wolnych mieszkańców (najwyżej 2 wyprawy naraz).", Color(1.0, 0.6, 0.4))
		return false
	main.free_people -= 2
	var e := {"n": 2, "t": EXP_TIME}
	expeditions.append(e)
	main.notify("Wyprawa wyrusza w nieznane (wróci za ok. %d s)." % int(EXP_TIME), Color(0.75, 0.85, 1.0))
	return true


func _expedition_tick(delta: float) -> void:
	for e in expeditions.duplicate():
		e["t"] -= delta
		if e["t"] <= 0.0:
			expeditions.erase(e)
			_return(e)


func _return(e: Dictionary) -> void:
	var roll := rng.randf()
	var lines := []
	var back: int = e["n"]
	if roll < 0.12:
		back -= 1
		lines.append("Jeden z wędrowców nie wrócił – zaginął w bagnach.")
	elif roll < 0.35:
		var g := rng.randi_range(8, 20)
		main.gold += g
		lines.append("Znaleźli zakopaną skrzynkę: +%d złota." % g)
	elif roll < 0.6:
		var goods := ["ore", "stone", "log", "meat"]
		var what: String = goods[rng.randi_range(0, goods.size() - 1)]
		var n := rng.randi_range(3, 6)
		for i in n:
			main.storage.receive(what)
		lines.append("Przynieśli %d × %s." % [n, main.GOOD_NAMES[what]])
	elif roll < 0.75 and main.caves:
		var common: Array = main.caves.COMMON
		var it: String = common[rng.randi_range(0, common.size() - 1)]
		main.hero.add_item(it)
		lines.append("Znaleźli przedmiot dla władcy: %s." % main.caves.ITEMS[it]["name"])
	elif roll < 0.9:
		main.free_people += 1
		lines.append("Spotkali wędrowca, który dołączył do osady (+1 mieszkaniec).")
	else:
		main.renown += 8
		lines.append("Opowieści z wyprawy rozeszły się po okolicy: +8 renomy.")
	main.free_people += back
	var txt := " ".join(lines)
	expedition_log.push_front(txt)
	main.sim.ask("Raport z wyprawy", txt, [["Dobrze", "none"]])
