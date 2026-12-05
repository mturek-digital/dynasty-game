extends Node
## Dynastia (etap E7): władca się starzeje, żeni (z mieszkanką albo z rodem innej wioski = sojusz),
## ma dzieci, które dziedziczą cechy i uczą się; po śmierci koronę przejmuje najstarsze dorosłe dziecko.
## Dziedzictwo rodu (stałe premie) za dokonania każdego władcy. Kronika rodu zapisuje historię.
## Rok = 4 dni gry (wiosna, lato, jesień, zima) ≈ 32 minuty.

const MALE := ["Bolesław", "Mieszko", "Kazimierz", "Władysław", "Przemysł", "Ziemowit", "Leszek", "Siemowit", "Wacław", "Henryk", "Konrad", "Jarosław"]
const FEMALE := ["Dobrawa", "Bogna", "Mścisława", "Jadwiga", "Wisława", "Ludmiła", "Sława", "Zbysława", "Gniewomira", "Dobromiła", "Rada", "Świętosława"]
const EPITHETS := {"war": "Waleczny", "build": "Budowniczy", "trade": "Szczodry", "explore": "Wędrowiec", "peace": "Sprawiedliwy"}
const LEGACIES := {
	"Ród kupców": "podatki +10% dla każdego kolejnego władcy",
	"Ród wojowników": "wyprawy wojenne +20% siły",
	"Ród budowniczych": "budowa o 15% szybsza",
	"Ród odkrywców": "władca zaczyna z +1 Zręczności i Rozumu",
}

var main: Node
var rng := RandomNumberGenerator.new()
var people: Array = []               # osoby rodu (słowniki)
var ruler := 0                       # id obecnego władcy
var rulers: Array = []               # historia władców (id)
var chronicle: Array = []            # [rok, tekst]
var legacy_points := 0
var legacies: Array = []
var regent_years := 0
var ended := false
var next_id := 0


func setup(m: Node) -> void:
	main = m
	rng.seed = 1410
	var h = main.hero
	var r := _person(h.full_name.split(" ")[0], "m", 25, h.stats.duplicate(), -1)
	r["role"] = "ruler"
	ruler = r["id"]
	rulers.append(ruler)
	write("Bolesław z Kostkowa zakłada osadę w dolinie pod górami.")


func year() -> int:
	return (main.day - 1) / main.year_days + 1


func _person(name: String, sex: String, age: int, stats: Array, parent: int) -> Dictionary:
	var p := {"id": next_id, "name": name, "sex": sex, "age": age, "stats": stats, "alive": true, "spouse": -1,
		"parent": parent, "role": "child", "education": "", "village": -1, "epithet": ""}
	next_id += 1
	people.append(p)
	return p


func person(id: int) -> Dictionary:
	for p in people:
		if p["id"] == id:
			return p
	return {}


func current() -> Dictionary:
	return person(ruler)


func spouse() -> Dictionary:
	var r := current()
	return person(r["spouse"]) if r.get("spouse", -1) != -1 else {}


func children(of: int = -1) -> Array:
	var pid := ruler if of == -1 else of
	return people.filter(func(p): return p["parent"] == pid and p["alive"])


func write(text: String) -> void:
	chronicle.append([year(), text])


func _rand_stats(base: Array = []) -> Array:
	var out := []
	for i in 5:
		var b: float = base[i] if not base.is_empty() else 4.5
		out.append(clampi(int(round(rng.randfn(b, 1.6))), 1, 10))
	return out


# ======================= MAŁŻEŃSTWO =======================

## Ślub władcy z mieszkanką (bez sojuszu).
func marry_local() -> bool:
	var r := current()
	if r["spouse"] != -1:
		return false
	var s := _person(FEMALE[rng.randi_range(0, FEMALE.size() - 1)] if r["sex"] == "m" else MALE[rng.randi_range(0, MALE.size() - 1)],
		"f" if r["sex"] == "m" else "m", maxi(r["age"] - rng.randi_range(0, 5), 18), _rand_stats(), -1)
	s["role"] = "spouse"
	s["spouse"] = ruler
	r["spouse"] = s["id"]
	main.notify("Ślub! %s poślubia %s. Wesele na placu – zadowolenie rośnie." % [r["name"], s["name"]], Color(1.0, 0.86, 0.35))
	write("%s bierze ślub z %s, córką osady." % [r["name"], s["name"]])
	for v in main.all_villagers():
		v.happy = minf(v.happy + 10.0, 100.0)
	return true


## Mariaż z rodem wioski i: władca (gdy wolny) albo dorosłe dziecko. Daje sojusz i posag.
func propose(i: int) -> bool:
	var v: Dictionary = main.world.provinces[i]
	if v.get("rel", 0) < 30:
		main.notify("Stosunki z %s są za słabe na mariaż (potrzeba przyjaźni)." % v["name"], Color(1.0, 0.6, 0.4))
		return false
	if main.renown < 60:
		main.notify("Ród jest za mało znany (renoma %d/60)." % main.renown, Color(1.0, 0.6, 0.4))
		return false
	if v.get("ally", false):
		main.notify("Z %s łączy Cię już mariaż i sojusz." % v["name"], Color(1.0, 0.7, 0.4))
		return false
	var r := current()
	var who := {}
	if r["spouse"] == -1:
		who = r
	else:
		for c in children():
			if c["age"] >= 16 and c["spouse"] == -1:
				who = c
				break
	if who.is_empty():
		main.notify("Nie ma wolnego członka rodu w wieku do ślubu (władca żonaty, dzieci za młode).", Color(1.0, 0.6, 0.4))
		return false
	var other_sex := "f" if who["sex"] == "m" else "m"
	var nm: String = (FEMALE if other_sex == "f" else MALE)[rng.randi_range(0, 11)]
	var s := _person(nm, other_sex, maxi(who["age"] - rng.randi_range(-2, 4), 16), _rand_stats([5, 5, 6, 6, 5]), -1)
	s["role"] = "spouse"
	s["spouse"] = who["id"]
	s["village"] = i
	who["spouse"] = s["id"]
	v["ally"] = true
	v["rel"] = mini(v["rel"] + 25, 100)
	main.gold += 40
	main.renown += 30
	main.notify("Mariaż! %s poślubia %s z rodu %s (%s). Sojusz zawarty, posag 40 złota, renoma +30." % [who["name"], s["name"], v["ruler"], v["name"]], Color(1.0, 0.86, 0.35))
	write("%s poślubia %s z %s – sojusz z wioską %s." % [who["name"], s["name"], v["ruler"], v["name"]])
	return true


func allies() -> Array:
	var W = main.world
	return range(W.provinces.size()).filter(func(i): return W.provinces[i].get("ally", false) and W.provinces[i]["owner"] == W.Owner.VILLAGE)


# ======================= DZIECI I NAUKA =======================

## Nauka dziecka: szkoła (Rozum), koszary (Siła), kościół/kaplica (Urok), stajnia (Zręczność).
func set_education(id: int, kind: String) -> void:
	var c := person(id)
	if c.is_empty():
		return
	c["education"] = kind


func _edu_stat(kind: String) -> int:
	var K = main.BuildingScript.Kind
	match kind:
		"szkoła":
			return 2 if main.count_done(K.SCHOOL) > 0 else -1
		"koszary":
			return 0 if main.count_done(K.BARRACKS) > 0 else -1
		"kościół":
			return 3 if main.count_done(K.CHURCH) + main.count_done(K.CHAPEL) > 0 else -1
		"stajnia":
			return 1 if main.count_done(K.STABLE) > 0 else -1
	return -1


# ======================= ROK =======================

## Nowy rok: wiek, narodziny, nauka, śmierć ze starości, sukcesja.
func new_year() -> void:
	if ended:
		return
	for p in people:
		if p["alive"]:
			p["age"] += 1
	var r := current()
	main.hero.age = r["age"]
	var sp := spouse()
	# narodziny
	if not sp.is_empty() and sp["alive"] and r["age"] < 52 and children().size() < 6 and rng.randf() < 0.6:
		var sex := "m" if rng.randf() < 0.5 else "f"
		var base := []
		for i in 5:
			base.append((r["stats"][i] + sp["stats"][i]) / 2.0)
		var c := _person((MALE if sex == "m" else FEMALE)[rng.randi_range(0, 11)], sex, 0, _rand_stats(base), ruler)
		var gift := "geniusz" if rng.randf() < 0.08 else ""
		if gift != "":
			c["stats"][2] = mini(c["stats"][2] + 3, 10)
			c["epithet"] = "Mądry" if sex == "m" else "Mądra"
		main.notify("W rodzie władcy urodził%s się %s! %s" % ["" if sex == "m" else "a", c["name"], "To prawdziwy geniusz!" if gift != "" else ""], Color(1.0, 0.86, 0.35))
		write("Na świat przychodzi %s, dziecko %s." % [c["name"], r["name"]])
		main.renown += 5
	# nauka dzieci
	for c in children():
		if c["age"] < 16 and c["education"] != "":
			var st := _edu_stat(c["education"])
			if st >= 0:
				c["stats"][st] = mini(c["stats"][st] + 1, 10)
	# śmierć małżonka
	if not sp.is_empty() and sp["alive"] and sp["age"] > 55 and rng.randf() < (sp["age"] - 50) * 0.06:
		sp["alive"] = false
		main.notify("Zmarł%s %s, małżon%s władcy. Żałoba w osadzie." % ["a" if sp["sex"] == "f" else "", sp["name"], "ka" if sp["sex"] == "f" else "ek"], Color(0.85, 0.85, 0.95))
		write("Umiera %s, małżonek władcy %s." % [sp["name"], r["name"]])
		if sp["village"] != -1:
			main.world.provinces[sp["village"]]["ally"] = false
			main.notify("Sojusz z %s wygasa wraz ze śmiercią %s." % [main.world.provinces[sp["village"]]["name"], sp["name"]], Color(1.0, 0.7, 0.4))
		r["spouse"] = -1
	# regencja: czekamy, aż dziecko dorośnie
	if regent_years > 0:
		regent_years -= 1
		var heir := _heir()
		if not heir.is_empty():
			_crown(heir)
		elif regent_years == 0:
			_end_dynasty()
		return
	# śmierć ze starości
	var p_die := 0.0
	if r["age"] >= 50:
		p_die = (r["age"] - 48) * 0.07
	if r["age"] >= 72:
		p_die = 1.0
	if rng.randf() < p_die:
		ruler_dies("ze starości")


## Śmierć władcy (starość albo bitwa): korona dla dziedzica, regencja albo koniec rodu.
func ruler_dies(how: String) -> void:
	var r := current()
	r["alive"] = false
	r["epithet"] = _epithet()
	var pts: int = 20 + main.settlement_level * 10 + main.owned_provinces() * 10
	legacy_points += pts
	main.notify("Władca %s %s umarł %s w wieku %d lat. Punkty dziedzictwa rodu +%d." % [r["name"], r["epithet"], how, r["age"], pts], Color(0.85, 0.85, 0.95))
	write("Umiera %s %s (%d lat). Ród zbiera %d punktów dziedzictwa." % [r["name"], r["epithet"], r["age"], pts])
	var heir := _heir()
	if not heir.is_empty():
		_crown(heir)
		return
	if not children().is_empty() or not spouse().is_empty():
		regent_years = 16
		main.notify("Dziedzic jest jeszcze dzieckiem – rządzi regent (namiestnik) do jego pełnoletności.", Color(1.0, 0.8, 0.5))
		write("Regencja – dziedzic jest za młody na koronę.")
		return
	_end_dynasty()


func _epithet() -> String:
	if main.owned_provinces() >= 3:
		return EPITHETS["war"]
	if main.settlement_level >= 4:
		return EPITHETS["build"]
	if main.caves.caves.filter(func(c): return c["cleared"]).size() >= 3:
		return EPITHETS["explore"]
	if main.sim.contracts.size() >= 2:
		return EPITHETS["trade"]
	return EPITHETS["peace"]


func _heir() -> Dictionary:
	var kids := children().filter(func(c): return c["age"] >= 16)
	if kids.is_empty():
		return {}
	kids.sort_custom(func(a, b): return a["age"] > b["age"])
	var sons := kids.filter(func(c): return c["sex"] == "m")
	return sons[0] if not sons.is_empty() else kids[0]


func _crown(heir: Dictionary) -> void:
	var old := current()
	heir["role"] = "ruler"
	old["role"] = "ancestor"
	ruler = heir["id"]
	rulers.append(ruler)
	regent_years = 0
	var H = main.hero
	var keep_traits: Array = H.traits.slice(0, 1)
	H.full_name = "%s z Kostkowa" % heir["name"]
	H.stats = heir["stats"].duplicate()
	if legacies.has("Ród odkrywców"):
		H.stats[1] = mini(H.stats[1] + 1, 10)
		H.stats[2] = mini(H.stats[2] + 1, 10)
	H.age = heir["age"]
	H.hero_level = 1
	H.xp = 0
	H.traits = keep_traits
	H.trait_offer.clear()
	H.female = heir["sex"] == "f"
	H.rebuild()
	H.hp = H.max_hp()
	# lojalność spada, koronacja ją przywraca
	for v in main.all_villagers():
		v.happy = maxf(v.happy - 10.0, 0.0)
	main.notify("KORONACJA! Nowy władca: %s (%d lat). Ekwipunek przodka przechodzi na dziedzica." % [heir["name"], heir["age"]], Color(1.0, 0.86, 0.35))
	write("Koronacja: %s obejmuje władzę po %s." % [heir["name"], old["name"]])


func _end_dynasty() -> void:
	ended = true
	write("Ród z Kostkowa wygasa – nie ma dziedzica.")
	main.notify("KONIEC DYNASTII – ród nie ma dziedzica. Kronika rodu jest w oknie „Ród”.", Color(1.0, 0.5, 0.4))
	if main.ui:
		main.ui.show_event({"title": "Koniec dynastii", "text": "Ród z Kostkowa wygasł. Możesz grać dalej jako obcy możnowładca albo zacząć nową grę.",
			"options": [["Graj dalej (nowy ród)", "new_house"], ["Zobacz kronikę", "none"]]})


## Nowy ród po wygaśnięciu (opcja „graj dalej”).
func new_house() -> void:
	ended = false
	var r := _person(MALE[rng.randi_range(0, 11)], "m", 30, _rand_stats(), -1)
	r["role"] = "ruler"
	ruler = r["id"]
	rulers.append(ruler)
	_crown(r)


func pick_legacy(name: String) -> bool:
	if legacy_points < 100 or legacies.has(name) or not LEGACIES.has(name):
		return false
	legacy_points -= 100
	legacies.append(name)
	main.notify("Dziedzictwo rodu: %s – %s." % [name, LEGACIES[name]], Color(1.0, 0.86, 0.35))
	write("Ród zyskuje dziedzictwo: %s." % name)
	return true


func to_dict() -> Dictionary:
	return {"people": people, "ruler": ruler, "rulers": rulers, "chronicle": chronicle, "lp": legacy_points, "leg": legacies,
		"regent": regent_years, "ended": ended, "next": next_id}


func from_dict(d: Dictionary) -> void:
	people = d.get("people", people)
	for p in people:
		p["id"] = int(p["id"])
		p["age"] = int(p["age"])
		p["spouse"] = int(p["spouse"])
		p["parent"] = int(p["parent"])
		p["village"] = int(p["village"])
		p["stats"] = p["stats"].map(func(x): return int(x))
	ruler = int(d.get("ruler", ruler))
	rulers = d.get("rulers", rulers).map(func(x): return int(x))
	chronicle = d.get("chronicle", chronicle)
	legacy_points = int(d.get("lp", 0))
	legacies = d.get("leg", [])
	regent_years = int(d.get("regent", 0))
	ended = bool(d.get("ended", false))
	next_id = int(d.get("next", people.size()))
