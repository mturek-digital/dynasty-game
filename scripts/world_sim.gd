extends Node3D
## Żywy świat (etap E5): inne wioski (renoma, stosunki, handel), karawany jeżdżące po mapie,
## napady na karawany i pościg, gońcy z wieściami, zadania od innych władców,
## reżyser losowych wydarzeń (pożary, szczury, choroba, bójka, święto, wędrowiec, kupiec…).

const VB = preload("res://scripts/voxel_builder.gd")

const SELLS := {"kupiecka": "plank", "wojownicza": "weapon", "pobożna": "bread", "rybacka": "bread", "górnicza": "stone", "rolnicza": "wheat"}
const BUYS := {"kupiecka": "bread", "wojownicza": "bread", "pobożna": "stone", "rybacka": "plank", "górnicza": "bread", "rolnicza": "weapon"}
const RENOWN_NEED := {"kupiecka": 0, "rolnicza": 0, "rybacka": 40, "pobożna": 80, "górnicza": 120, "wojownicza": 200}
const RULERS := ["Mszczuj", "Dobrogost", "Wszebor", "Radzim", "Bogumił", "Ziemomysł", "Sulisław", "Częstobor"]
const MERCHANT_ITEMS := ["amulet_lisa", "kolczuga", "miecz_wedrowca", "amulet_sowy", "pierscien_kupca", "topor_bojowy"]

var main: Node
var rng := RandomNumberGenerator.new()
var caravans: Array = []             # słowniki: node, route, state, t, cargo, ambush
var contracts: Array = []            # {v, give, give_n, get, get_n, every, t}
var messengers: Array = []           # {node, text, kind}
var quests: Array = []               # {v, kind, good, n, cave, reward_gold, reward_rel, text, done}
var event_t := 150.0
var tension := 0.0
var pending_event: Dictionary = {}   # wydarzenie czekające na decyzję gracza
var ambush_pos := Vector3.ZERO
var ambush_t := 0.0
var ambush_cargo := {}
var ambush_v := -1
var wagon_mesh: ArrayMesh
var sick_t := 0.0
var festival_t := 0.0


func setup(m: Node) -> void:
	main = m
	rng.seed = 4242
	wagon_mesh = VB.build_mesh(_wagon_voxels())
	var W = main.world
	var ri := 0
	for p in W.provinces:
		if p["owner"] == W.Owner.VILLAGE:
			p["rel"] = 0
			p["known"] = false
			p["ruler"] = RULERS[ri % RULERS.size()]
			p["pop"] = 20 + (ri * 7) % 30
			p["sells"] = SELLS[p["kind"]]
			p["buys"] = BUYS[p["kind"]]
			ri += 1


func villages() -> Array:
	var W = main.world
	return range(W.provinces.size()).filter(func(i): return W.provinces[i]["owner"] == W.Owner.VILLAGE)


func village(i: int) -> Dictionary:
	return main.world.provinces[i]


func anchor3(i: int) -> Vector3:
	var a: Vector2 = village(i)["anchor"]
	return Vector3(a.x, 0, a.y)


func rel_name(r: int) -> String:
	if r <= -50:
		return "wrogość"
	if r < -10:
		return "chłód"
	if r < 30:
		return "neutralność"
	if r < 70:
		return "przyjaźń"
	return "sojusz"


func can_trade(i: int) -> String:
	var v := village(i)
	if not v["known"]:
		return "nieznana wioska – odnajdź ją władcą"
	if main.renown < RENOWN_NEED[v["kind"]]:
		return "za mała renoma (%d/%d)" % [main.renown, RENOWN_NEED[v["kind"]]]
	if v["rel"] < -10:
		return "zbyt złe stosunki"
	if main.count_done(main.BuildingScript.Kind.MARKET) == 0:
		return "potrzebny plac targowy"
	return ""


# ======================= DYPLOMACJA =======================

func gift(i: int) -> bool:
	if main.gold < 15:
		main.notify("Prezent kosztuje 15 złota.", Color(1.0, 0.6, 0.4))
		return false
	main.gold -= 15
	var v := village(i)
	v["rel"] = mini(v["rel"] + 8 + main.hero.total_stat(3), 100)
	main.notify("%s przyjmuje prezent. Stosunki: %d (%s)." % [v["ruler"], v["rel"], rel_name(v["rel"])], Color(0.75, 0.95, 0.65))
	return true


## Umowa handlowa: co 3 minuty karawana wiezie ich potrzebny towar i przywozi to, czego mają w nadmiarze.
func open_trade(i: int) -> bool:
	var why := can_trade(i)
	if why != "":
		main.notify("Handel niemożliwy: %s." % why, Color(1.0, 0.6, 0.4))
		return false
	for c in contracts:
		if c["v"] == i:
			main.notify("Szlak handlowy z tą wioską już działa.", Color(1.0, 0.7, 0.4))
			return false
	var v := village(i)
	var get_n: int = 4 + main.hero.total_stat(2) / 3
	contracts.append({"v": i, "give": v["buys"], "give_n": 4, "get": v["sells"], "get_n": get_n, "every": 180.0, "t": 5.0})
	main.notify("Umowa z %s: co 3 min karawana wiezie 4 %s, wraca z %d %s." % [v["name"], main.GOOD_NAMES[v["buys"]], get_n, main.GOOD_NAMES[v["sells"]]], Color(0.75, 0.95, 0.65))
	v["rel"] = mini(v["rel"] + 5, 100)
	return true


func _discover_tick() -> void:
	var H = main.hero
	for i in villages():
		var v := village(i)
		if not v["known"] and H.position.distance_to(anchor3(i)) < 30.0:
			v["known"] = true
			main.renown += 5
			main.notify("Odkryto wioskę %s (%s)! Władca %s wita Cię. Otwórz Dyplomację (K)." % [v["name"], v["kind"], v["ruler"]], Color(1.0, 0.86, 0.35))
			_offer_quest(i)


# ======================= KARAWANY =======================

func _wagon_voxels() -> Dictionary:
	var v := {}
	var wood := Color(0.55, 0.36, 0.18)
	for x in range(-6, 7):
		for z in range(-9, 10):
			v[Vector3i(x, 4, z)] = wood if (z % 3) else wood.darkened(0.2)
	for x in [-6, 6]:
		for z in range(-9, 10):
			for y in range(5, 8):
				v[Vector3i(x, y, z)] = wood.darkened(0.1)
	# plandeka
	for z in range(-8, 9):
		for x in range(-6, 7):
			var y := 13 - absi(x) / 2
			v[Vector3i(x, y, z)] = Color(0.92, 0.88, 0.78) if z % 4 else Color(0.82, 0.78, 0.68)
	for wz in [-6, 6]:
		for sx in [-7, 7]:
			for y in range(0, 5):
				for zz in range(wz - 2, wz + 3):
					if Vector2(y - 2, zz - wz).length() <= 2.4:
						v[Vector3i(sx, y, zz)] = Color(0.30, 0.20, 0.10)
	# koń z przodu
	for x in range(-2, 3):
		for z in range(-17, -11):
			for y in range(5, 10):
				v[Vector3i(x, y, z)] = Color(0.50, 0.30, 0.16)
	for y in range(9, 14):
		for z in range(-19, -16):
			for x in range(-1, 2):
				v[Vector3i(x, y, z)] = Color(0.50, 0.30, 0.16)
	for lx in [-2, 2]:
		for lz in [-16, -12]:
			for y in range(0, 5):
				v[Vector3i(lx, y, lz)] = Color(0.35, 0.20, 0.10)
	return v


func _send_caravan(c: Dictionary) -> void:
	for k in c["give_n"]:
		if not main.storage.take(c["give"]):
			main.notify("Karawana nie wyrusza: brak %s w magazynie." % main.GOOD_NAMES[c["give"]], Color(1.0, 0.7, 0.4))
			for j in k:
				main.storage.receive(c["give"])
			return
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = wagon_mesh
	n.add_child(mi)
	n.position = main.STORAGE_POS + Vector3(0, 0, 3)
	add_child(n)
	var dest := anchor3(c["v"]) + Vector3(0, 0, 14)
	var ambush := false
	var W = main.world
	for p in W.provinces:
		if p["owner"] == W.Owner.BANDITS:
			var a: Vector2 = p["anchor"]
			if _dist_to_segment(Vector2(a.x, a.y), Vector2(n.position.x, n.position.z), Vector2(dest.x, dest.z)) < 260.0:
				ambush = true
	if rng.randf() < 0.15:
		ambush = true
	caravans.append({"node": n, "from": n.position, "to": dest, "state": 0, "c": c, "ambush": ambush and rng.randf() < 0.6, "ambush_at": rng.randf_range(0.3, 0.7)})


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _caravan_tick(delta: float) -> void:
	for c in contracts:
		c["t"] -= delta
		if c["t"] <= 0.0:
			c["t"] = c["every"]
			_send_caravan(c)
	for cv in caravans.duplicate():
		var n: Node3D = cv["node"]
		var goal: Vector3 = cv["to"] if cv["state"] == 0 else cv["from"]
		var start: Vector3 = cv["from"] if cv["state"] == 0 else cv["to"]
		var to := goal - n.position
		var d := to.length()
		if d < 1.0:
			if cv["state"] == 0:
				cv["state"] = 1
				var v := village(cv["c"]["v"])
				v["rel"] = mini(v["rel"] + 2, 100)
			else:
				for k in cv["c"]["get_n"]:
					main.storage.receive(cv["c"]["get"])
				main.notify("Karawana wróciła: +%d %s." % [cv["c"]["get_n"], main.GOOD_NAMES[cv["c"]["get"]]], Color(0.75, 0.95, 0.65))
				n.queue_free()
				caravans.erase(cv)
			continue
		n.position += to / d * minf(2.6 * delta, d)
		n.rotation.y = atan2(-to.x, -to.z)
		# napad w połowie drogi powrotnej (z towarem)
		if cv["state"] == 1 and cv["ambush"]:
			var prog := 1.0 - d / maxf(start.distance_to(goal), 1.0)
			if prog >= cv["ambush_at"]:
				_ambush(cv)


func _ambush(cv: Dictionary) -> void:
	var n: Node3D = cv["node"]
	ambush_pos = n.position
	ambush_t = 120.0
	ambush_cargo = {cv["c"]["get"]: cv["c"]["get_n"]}
	ambush_v = cv["c"]["v"]
	caravans.erase(cv)
	n.rotation.z = 0.5
	main.add_ambush_marker(n)
	send_messenger("Panie! Bandyci rozbili naszą karawanę %d m stąd i uciekają z towarem (%d %s)! Masz 2 minuty na pościg – jedź na znacznik na mapie." % [
		int(main.hero.position.distance_to(ambush_pos)), cv["c"]["get_n"], main.GOOD_NAMES[cv["c"]["get"]]], "ambush")
	tension += 0.3


func _ambush_tick(delta: float) -> void:
	if ambush_t <= 0.0:
		return
	ambush_t -= delta
	if main.hero.position.distance_to(ambush_pos) < 8.0:
		for g in ambush_cargo:
			for k in ambush_cargo[g]:
				main.storage.receive(g)
		ambush_t = 0.0
		main.renown += 10
		var v := village(ambush_v)
		v["rel"] = mini(v["rel"] + 5, 100)
		main.hero.gain_xp(25)
		main.notify("Władca dopadł bandytów i odbił towar! Renoma +10, %s ufa Ci bardziej." % v["name"], Color(1.0, 0.86, 0.35))
		main.remove_ambush_marker()
	elif ambush_t <= 0.0:
		var v2 := village(ambush_v)
		v2["rel"] = maxi(v2["rel"] - 3, -100)
		main.notify("Bandyci uciekli z towarem. Kupcy z %s tracą zaufanie." % v2["name"], Color(1.0, 0.5, 0.4))
		main.remove_ambush_marker()


# ======================= GOŃCY =======================

## Goniec biegnie do władcy i przekazuje wieść.
func send_messenger(text: String, kind: String = "news") -> void:
	var m = main.VillagerScript.new()
	m.main = main
	m.shirt = Color(0.20, 0.35, 0.75)
	m.hat_color = Color(0.85, 0.20, 0.20)
	m.set_meta("t", "goniec")
	var H = main.hero
	var ang := rng.randf() * TAU
	m.position = H.position + Vector3(cos(ang), 0, sin(ang)) * 14.0
	add_child(m)
	messengers.append({"node": m, "text": text, "kind": kind, "t": 12.0})


func _messenger_tick(delta: float) -> void:
	for ms in messengers.duplicate():
		var m = ms["node"]
		ms["t"] -= delta
		var H = main.hero
		var to: Vector3 = H.position - m.position
		if to.length() < 1.6 or ms["t"] <= 0.0 or main.in_cave:
			main.notify("GONIEC: " + ms["text"], Color(0.80, 0.88, 1.0))
			if main.sfx:
				main.sfx.play("drum" if ms["kind"] == "war" else "bell")
			m.queue_free()
			messengers.erase(ms)
			continue
		m._face(H.position)
		m.position += to.normalized() * 4.5 * delta
		m.walk_phase += delta * 27.0
		m._animate_walk(false)


# ======================= ZADANIA OD WŁADCÓW =======================

func _offer_quest(i: int) -> void:
	var v := village(i)
	var kinds := ["deliver", "deliver", "cave"]
	var k: String = kinds[rng.randi_range(0, kinds.size() - 1)]
	var q := {"v": i, "kind": k, "done": false}
	if k == "deliver":
		var g: String = v["buys"]
		var n := 5 + rng.randi_range(0, 5)
		q["good"] = g
		q["n"] = n
		q["text"] = "%s z wioski %s prosi o %d %s." % [v["ruler"], v["name"], n, main.GOOD_NAMES[g]]
		q["gold"] = 10 * n / 2
	else:
		var C = main.caves
		var best := -1
		var bd := INF
		for ci in C.caves.size():
			var d: float = (C.caves[ci]["pos"] as Vector3).distance_to(anchor3(i))
			if not C.caves[ci]["cleared"] and d < bd:
				bd = d
				best = ci
		q["cave"] = best
		q["text"] = "%s z wioski %s prosi: oczyść %s – potwory nękają jego ludzi." % [v["ruler"], v["name"], C.caves[best]["name"]]
		q["gold"] = 60
	q["rel"] = 20
	quests.append(q)
	send_messenger("Wieść od %s: %s Nagroda: %d złota i przyjaźń." % [v["ruler"], q["text"], q["gold"]], "quest")


## Oddaj zadanie dostawy (z magazynu) albo sprawdź jaskinię.
func complete_quest(qi: int) -> bool:
	var q: Dictionary = quests[qi]
	if q["done"]:
		return false
	if q["kind"] == "deliver":
		if main.storage.amount(q["good"]) < q["n"]:
			main.notify("Za mało towaru: potrzeba %d %s." % [q["n"], main.GOOD_NAMES[q["good"]]], Color(1.0, 0.6, 0.4))
			return false
		for k in q["n"]:
			main.storage.take(q["good"])
	else:
		if not main.caves.caves[q["cave"]]["cleared"]:
			main.notify("Jaskinia nie jest jeszcze oczyszczona.", Color(1.0, 0.6, 0.4))
			return false
	q["done"] = true
	var v := village(q["v"])
	v["rel"] = mini(v["rel"] + q["rel"], 100)
	main.gold += q["gold"]
	main.renown += 15
	main.notify("Zadanie wykonane! %s dziękuje: +%d złota, stosunki %d (%s), renoma +15." % [v["ruler"], q["gold"], v["rel"], rel_name(v["rel"])], Color(1.0, 0.86, 0.35))
	return true


# ======================= REŻYSER WYDARZEŃ =======================

## Wybiera wydarzenie z uwzględnieniem napięcia: po ciężkim okresie daje oddech.
func _director_tick(delta: float) -> void:
	tension = maxf(tension - delta / 600.0, 0.0)
	sick_t = maxf(sick_t - delta, 0.0)
	festival_t = maxf(festival_t - delta, 0.0)
	event_t -= delta
	if event_t > 0.0 or not pending_event.is_empty() or main.in_cave:
		return
	event_t = rng.randf_range(160.0, 260.0) / maxf(main.threat, 0.5)
	var good := ["harvest", "wanderer", "merchant", "festival"]
	var bad := ["rats", "sickness", "brawl", "neighbor_raid", "fire"]
	var pick: String
	if tension > 0.5:
		pick = good[rng.randi_range(0, good.size() - 1)]
	else:
		pick = (bad if rng.randf() < 0.55 else good)[rng.randi_range(0, 3)]
	trigger(pick)


func trigger(kind: String) -> void:
	match kind:
		"rats":
			var lost := 0
			for g in ["wheat", "bread"]:
				for k in mini(main.storage.amount(g), 3):
					main.storage.take(g)
					lost += 1
			main.notify("Szczury w magazynie! Zjadły %d zboża i chleba. (Kamienny magazyn i koty w przyszłości.)" % lost, Color(1.0, 0.6, 0.4))
			tension += 0.25
		"sickness":
			sick_t = 90.0
			main.notify("Choroba w osadzie: przez półtorej minuty wszyscy pracują wolniej. Studnia i chleb pomagają.", Color(1.0, 0.6, 0.4))
			tension += 0.3
		"fire":
			var cands: Array = main.buildings.filter(func(b): return b.done and not b.burning and not main.BuildingScript.FIREPROOF.has(b.kind))
			if not cands.is_empty():
				cands[rng.randi_range(0, cands.size() - 1)].ignite()
				main.notify("Pożar! Iskra z komina podpaliła budynek.", Color(1.0, 0.5, 0.3))
				tension += 0.35
		"brawl":
			ask("Bójka w osadzie", "Dwóch mieszkańców pobiło się o miedzę. Jak rozsądzasz?", [
				["Kara (dyscyplina: –5 zadowolenia, +5 renomy)", "brawl_punish"],
				["Grzywna (+10 złota, –8 zadowolenia)", "brawl_fine"],
				["Przebaczenie (+5 zadowolenia)", "brawl_forgive"]])
			tension += 0.15
		"neighbor_raid":
			var vs := villages().filter(func(i): return village(i)["known"])
			if vs.is_empty():
				vs = villages()
			var vi: int = vs[rng.randi_range(0, vs.size() - 1)]
			var v := village(vi)
			v["raid_t"] = 180.0
			send_messenger("Wioska %s jest napadana przez bandytów! %s prosi o pomoc – jeśli władca zjawi się tam w ciągu 3 minut, zyskasz sojusznika." % [v["name"], v["ruler"]], "raid")
		"harvest":
			for k in 8:
				main.storage.receive("wheat")
			main.notify("Dobry urodzaj! +8 zboża.", Color(0.75, 0.95, 0.65))
			tension = maxf(tension - 0.2, 0.0)
		"wanderer":
			ask("Wędrowiec u bram", "Silny i bystry wędrowiec chce osiąść w osadzie. Może to szpieg?", [
				["Przyjąć (+1 mieszkaniec, ryzyko kradzieży)", "wanderer_yes"],
				["Odprawić", "wanderer_no"]])
		"merchant":
			if main.count_done(main.BuildingScript.Kind.MARKET) == 0:
				return
			var it: String = MERCHANT_ITEMS[rng.randi_range(0, MERCHANT_ITEMS.size() - 1)]
			var price: int = 40 + main.caves.ITEMS[it]["rar"] * 40
			ask("Kupiec wędrowny", "Na targ przybył kupiec z dalekich stron. Oferuje: %s za %d złota." % [main.caves.ITEMS[it]["name"], price], [
				["Kupić (%d złota)" % price, "buy:%s:%d" % [it, price]],
				["Podziękować", "none"]])
		"festival":
			ask("Święto plonów", "Mieszkańcy chcą świętować. Wyprawić święto za 20 złota?", [
				["Tak (–20 złota, +15 zadowolenia na 3 min, +5 renomy)", "festival_yes"],
				["Nie teraz", "none"]])


## Wydarzenie z decyzją: okno z przyciskami (ui.show_event).
func ask(title: String, text: String, options: Array) -> void:
	pending_event = {"title": title, "text": text, "options": options}
	if main.ui:
		main.ui.show_event(pending_event)


func choose(code: String) -> void:
	pending_event = {}
	if code.begins_with("inc:") or code.begins_with("exp:"):
		main.city.choose(code)
		return
	match code:
		"brawl_punish":
			_happy_all(-5.0)
			main.renown += 5
		"brawl_fine":
			main.gold += 10
			_happy_all(-8.0)
		"brawl_forgive":
			_happy_all(5.0)
		"wanderer_yes":
			main.free_people += 1
			if rng.randf() < 0.25:
				for k in mini(main.gold, 15):
					main.gold -= 1
				main.notify("Wędrowiec okazał się złodziejem i zniknął z 15 złotymi!", Color(1.0, 0.5, 0.4))
			else:
				main.notify("Wędrowiec osiadł w osadzie i od razu wziął się do pracy.", Color(0.75, 0.95, 0.65))
		"festival_yes":
			if main.gold >= 20:
				main.gold -= 20
				festival_t = 180.0
				main.renown += 5
				main.notify("Święto! Muzyka i tańce na placu – zadowolenie +15.", Color(1.0, 0.86, 0.35))
	if code == "chronicle":
		main.ui.toggle_dynasty()
	if code == "new_house":
		main.dynasty.new_house()
	if code.begins_with("buy:"):
		var parts := code.split(":")
		var price := int(parts[2])
		if main.gold >= price:
			main.gold -= price
			main.hero.add_item(parts[1])
			main.notify("Kupiono: %s." % main.caves.ITEMS[parts[1]]["name"], Color(0.75, 0.95, 0.65))
		else:
			main.notify("Za mało złota.", Color(1.0, 0.6, 0.4))


func _happy_all(d: float) -> void:
	for v in main.all_villagers():
		v.happy = clampf(v.happy + d, 0.0, 100.0)


func _raid_tick(delta: float) -> void:
	for i in villages():
		var v := village(i)
		if v.get("raid_t", 0.0) > 0.0:
			v["raid_t"] -= delta
			if main.hero.position.distance_to(anchor3(i)) < 25.0:
				v["raid_t"] = 0.0
				v["rel"] = mini(v["rel"] + 25, 100)
				v["known"] = true
				main.renown += 20
				main.hero.gain_xp(30)
				main.notify("Władca przegonił bandytów spod %s! %s nie zapomni tej pomocy (stosunki %d)." % [v["name"], v["ruler"], v["rel"]], Color(1.0, 0.86, 0.35))
			elif v["raid_t"] <= 0.0:
				v["rel"] = maxi(v["rel"] - 5, -100)
				v["pop"] = maxi(v["pop"] - 3, 5)
				main.notify("Bandyci złupili %s. Nikt nie przyszedł z pomocą…" % v["name"], Color(1.0, 0.5, 0.4))


## Mnożnik pracy (choroba, święto).
func work_factor() -> float:
	return 0.75 if sick_t > 0.0 else 1.0


func happy_bonus() -> float:
	return 15.0 if festival_t > 0.0 else 0.0


func tick(delta: float) -> void:
	_discover_tick()
	_caravan_tick(delta)
	_ambush_tick(delta)
	_messenger_tick(delta)
	_director_tick(delta)
	_raid_tick(delta)


func to_dict() -> Dictionary:
	var vs := {}
	for i in villages():
		var v := village(i)
		vs[str(i)] = {"rel": v["rel"], "known": v["known"], "pop": v["pop"]}
	return {"villages": vs, "contracts": contracts, "quests": quests}


func from_dict(d: Dictionary) -> void:
	var vs: Dictionary = d.get("villages", {})
	for k in vs:
		var v := village(int(k))
		v["rel"] = int(vs[k]["rel"])
		v["known"] = bool(vs[k]["known"])
		v["pop"] = int(vs[k]["pop"])
	contracts = d.get("contracts", [])
	for c in contracts:
		c["v"] = int(c["v"])
		c["give_n"] = int(c["give_n"])
		c["get_n"] = int(c["get_n"])
	quests = d.get("quests", [])
	for q in quests:
		q["v"] = int(q["v"])
		if q.has("n"):
			q["n"] = int(q["n"])
		if q.has("cave"):
			q["cave"] = int(q["cave"])
