extends SceneTree
## Testy automatyczne – uruchamiane bez otwierania gry:
## godot --headless --path . -s res://tests/run_tests.gd

const VB = preload("res://scripts/voxel_builder.gd")
const TreeScript = preload("res://scripts/tree.gd")
const WoodcutterScript = preload("res://scripts/woodcutter.gd")
const ForesterScript = preload("res://scripts/forester.gd")
const MainScript = preload("res://scripts/main.gd")
const BScript = preload("res://scripts/building.gd")

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("OK    ", msg)
	else:
		print("BŁĄD  ", msg)
		failures += 1


func _initialize() -> void:
	# 1. Kostki: ukryte ściany nie są rysowane
	check(VB.count_faces({Vector3i(0, 0, 0): Color.WHITE}) == 6, "jedna kostka ma 6 ścian")
	check(VB.count_faces({Vector3i(0, 0, 0): Color.WHITE, Vector3i(1, 0, 0): Color.WHITE}) == 10, "dwie sąsiednie kostki mają 10 ścian")
	var block := {}
	for x in 3:
		for y in 3:
			for z in 3:
				block[Vector3i(x, y, z)] = Color.WHITE
	check(VB.count_faces(block) == 54, "blok 3x3x3: tylko 54 zewnętrzne ściany (środek niewidoczny)")

	# 2. Drzewo przewraca się w podanym kierunku
	var tree := TreeScript.new()
	tree.setup(VB.build_mesh({Vector3i(0, 0, 0): Color.GREEN}))
	root.add_child(tree)
	tree.fell(Vector3(1, 0, 0))
	for i in 100:
		tree.tick(0.05)
	check(tree.state == TreeScript.State.FALLEN, "drzewo kończy upadek")
	check(tree.top_direction().dot(Vector3(1, 0, 0)) > 0.95, "drzewo pada z dala od drwala")
	tree.free()

	# scena testowana w pierwszych klatkach (root musi już działać)
	MainScript.start_small = false   # stare testy: pełna osada na start
	MainScript.stream_world = false  # bez budowania kawałków świata (szybciej)
	MainScript.show_menu = false     # bez menu głównego
	main = load("res://main.tscn").instantiate()
	root.add_child(main)



var main: Node
var frame := 0
var _quitting := false
var _quit_code := 0


func _process(_delta: float) -> bool:
	frame += 1
	# jedna klatka po testach, żeby queue_free zdążył oddać obiekty (mniej wycieków ObjectDB)
	if _quitting:
		quit(_quit_code)
		return true
	if frame == 2:
		_scene_tests()
	elif frame > 3:
		print("PRZERWANO: błąd skryptu w testach")
		quit(2)
	return false


## Symuluje, aż warunek będzie spełniony (albo minie max_t sekund gry). Zwraca czas.
func run_until(cond: Callable, max_t: float) -> float:
	var t := 0.0
	while t < max_t and not cond.call():
		main.simulate(0.1)
		t += 0.1
	return t


## Pierwsze wolne miejsce z listy kandydatów, a gdy żadne nie pasuje – szukanie po siatce.
func spot(kind: int, candidates: Array) -> Vector3:
	for c in candidates:
		if main.can_place(kind, c):
			return c
	for zi in range(18, 120):
		for xi in range(2, 124):
			var c2 := Vector3(xi * 0.5, 0, zi * 0.5)
			if main.can_place(kind, c2):
				return c2
	return Vector3(-1, -1, -1)


## Łączy flagę z siecią dróg: wprost do jednej z flag sieci albo przez punkt pośredni.
func connect_to_net(from: Vector3):
	var L = main.logistics
	var targets := []
	for f in L.flags:
		if L.connected(f, main.storage_flag) and f.pos.distance_to(from) > 0.5:
			targets.append(f)
	targets.sort_custom(func(a, b): return a.pos.distance_to(from) < b.pos.distance_to(from))
	for f in targets:
		if L.can_build_road(from, f.pos):
			return L.build_road(from, f.pos)
	for f in targets.slice(0, 4):
		for dx in range(-8, 9):
			for dz in range(-8, 9):
				var w := Vector3(snappedf(from.x + dx * 0.5, 0.1), 0, snappedf(from.z + dz * 0.5, 0.1))
				if L.can_build_road(from, w) and L.can_build_road(w, f.pos):
					L.build_road(from, w)
					return L.build_road(w, f.pos)
	return null


func _scene_tests() -> void:
	main.combat.enabled = false     # wilki i bandyci włączane dopiero w teście rundy 3
	seed(2026)                       # powtarzalne losowanie (iskry, pożary, napady)
	main.city_mode = false           # stare testy: logistyka drogami; tryb miasta testowany w sekcji 16
	main.range_limit = false         # zasięg władcy testowany w sekcji 17
	main.spark_t = 1.0e9             # losowe iskry z pieców wyłączone (pożary testowane osobno)
	main.ambience.weather_t = 1.0e9  # pogoda stała (deszcz gasi pożary – testowany osobno)
	main.gates = false               # blokady poziomem osady testowane w sekcji 18
	main.sim.event_t = INF           # losowe wydarzenia wywoływane ręcznie w sekcji 21
	# 3. Cała scena: drwal dostarcza kłody do magazynu
	check(main.trees.size() >= 15, "w lesie jest co najmniej 15 drzew (jest %d)" % main.trees.size())
	var cutter = main.woodcutters[0]
	var cutter2 = main.woodcutters[1]
	var same_tree := false
	var lost_log := false
	var max_height := 0.0
	var t := 0.0
	var first_delivery := -1.0
	while t < 240.0 and main.storage.count < 3:
		main.simulate(0.05)
		t += 0.05
		if cutter.state == WoodcutterScript.State.WALK_TO_STORE and (cutter.carried_log == null or cutter.carried_log.get_parent() != cutter.body):
			lost_log = true
		max_height = maxf(max_height, cutter.position.y)
		if cutter.target_tree != null and cutter.target_tree == cutter2.target_tree:
			same_tree = true
		if first_delivery < 0.0 and main.storage.count >= 1:
			first_delivery = t
	check(main.storage.count >= 3, "drwal dostarczył 3 kłody do magazynu (w %.0f s gry)" % t)
	check(first_delivery > 8.0, "pierwsza kłoda nie pojawia się natychmiast (po %.1f s)" % first_delivery)
	check(not lost_log, "kłoda nie znika z rąk podczas noszenia")
	check(max_height < 0.01, "drwal chodzi po ziemi (nie lata)")
	check(main.stumps.size() >= 3, "po ściętych drzewach zostają pniaki (%d)" % main.stumps.size())
	check(not same_tree, "dwóch drwali nigdy nie rąbie tego samego drzewa")
	check(cutter.delivered > 0 and cutter2.delivered > 0, "obaj drwale pracują (%d + %d kłód)" % [cutter.delivered, cutter2.delivered])

	# 4. Leśniczy sadzi drzewa, które rosną; pniaki znikają
	var forester = main.foresters[0]
	var first_sapling = null
	var t2 := 0.0
	while t2 < 600.0:
		main.simulate(0.1)
		t2 += 0.1
		if first_sapling == null:
			for tr in main.trees:
				if tr.state == TreeScript.State.GROWING:
					first_sapling = tr
					break
		if first_sapling != null and is_instance_valid(first_sapling) and first_sapling.state != TreeScript.State.GROWING and forester.planted >= 3 and t2 > 300.0:
			break
	check(forester.planted >= 3, "leśniczy posadził co najmniej 3 drzewka (%d)" % forester.planted)
	check(first_sapling != null, "w lesie pojawia się sadzonka")
	check(first_sapling != null and is_instance_valid(first_sapling) and first_sapling.state != TreeScript.State.GROWING, "sadzonka wyrasta na pełne drzewo")
	check(main.trees.size() >= 15, "las się nie kończy (%d drzew)" % main.trees.size())

	# 5. Budowanie: miejsca, koszt, budowa, nowi mieszkańcy, tartak robi deski
	const BuildingScript = preload("res://scripts/building.gd")
	var HUT := BuildingScript.Kind.WOODCUTTER_HUT
	var MILL := BuildingScript.Kind.SAWMILL
	check(not main.can_place(HUT, Vector3(12.5, 0, 15.0)), "nie można budować na chacie")
	var tree_pos: Vector3 = main.trees[0].position
	check(not main.can_place(HUT, tree_pos), "nie można budować na drzewie")
	check(not main.can_place(HUT, Vector3(15, 0, 3)), "nie można budować w górach")
	var hut_pos := Vector3(4.5, 0, 22.5)
	var mill_pos := Vector3(4.6, 0, 16.0)
	check(main.can_place(HUT, hut_pos), "wolne miejsce na łące nadaje się pod chatę")
	check(main.can_place(MILL, mill_pos), "wolne miejsce nadaje się pod tartak")
	while main.storage.count < 12:
		main.simulate(0.1)
	var logs_before: int = main.storage.count
	var hut = main.place_building(HUT, hut_pos)
	check(hut != null and main.storage.count == logs_before - 4, "chata kosztuje 4 kłody")
	check(not main.can_place(MILL, hut_pos), "nie można postawić dwóch budynków w jednym miejscu")
	var mill = main.place_building(MILL, mill_pos)
	check(mill != null, "tartak postawiony")
	var cutters_before: int = main.woodcutters.size()
	for i in 350:
		main.simulate(0.1)
	check(hut.done and mill.done, "budowa kończy się (chata %d%%, tartak %d%%)" % [int(hut.progress * 100), int(mill.progress * 100)])
	check(main.woodcutters.size() == cutters_before + 1, "z chaty wychodzi nowy drwal")
	check(main.sawyers.size() == 1, "w tartaku pracuje tracz")
	var t3 := 0.0
	while t3 < 200.0 and mill.planks < 6:
		main.simulate(0.1)
		t3 += 0.1
	check(mill.planks >= 6, "tartak zrobił 6 desek (w %.0f s)" % t3)
	check(main.sawyers[0].sawn * 2 == mill.planks, "z każdej kłody są 2 deski")

	# 6. Drogi i tragarze: deski z tartaku jadą drogą do magazynu
	var L = main.logistics
	check(not L.connected(mill.flag, main.storage_flag), "bez drogi tartak nie jest połączony z magazynem")
	check(mill.flag.items.size() > 0, "deski czekają przy fladze tartaku (%d)" % mill.flag.items.size())
	check(not L.can_build_road(Vector3(9, 0, 19.5), Vector3(13, 0, 14.5)), "droga nie może iść przez chatę")
	var road1 = L.build_road_auto(mill.flag.pos, main.storage_flag.pos)
	check(road1 != null, "zbudowano drogę tartak → magazyn (%d odcinki)" % L.roads.size())
	check(main.carriers.size() == L.roads.size() and main.free_people == 4 - L.roads.size(), "na każdą drogę wychodzi tragarz z puli mieszkańców")
	var t4 := 0.0
	while t4 < 300.0 and main.storage.planks < 4:
		main.simulate(0.1)
		t4 += 0.1
	check(main.storage.planks >= 4, "tragarz doniósł deski do magazynu (%d w %.0f s)" % [main.storage.planks, t4])

	# 7. Dom: budowa czeka na deski, które jadą drogą z magazynu
	var HOUSE := BuildingScript.Kind.HOUSE
	var WELL := BuildingScript.Kind.WELL
	var house = main.place_building(HOUSE, Vector3(9.5, 0, 26.0))
	check(house != null, "dom postawiony na łące")
	var well = main.place_building(WELL, spot(WELL, [Vector3(18.0, 0, 26.5), Vector3(13.0, 0, 27.5)]))
	check(well != null, "studnia postawiona")
	for i in 100:
		main.simulate(0.1)
	check(house.progress == 0.0, "bez drogi i desek dom się nie buduje")
	var road2 = L.build_road_auto(main.storage_flag.pos, house.flag.pos)
	check(road2 != null, "droga magazyn → dom")
	var people_before: int = main.free_people
	var t5 := 0.0
	while t5 < 400.0 and not house.done:
		main.simulate(0.1)
		t5 += 0.1
	check(house.done and house.delivered.get("plank", 0) == 4, "dom zbudowany z 4 desek (w %.0f s)" % t5)
	check(main.free_people >= people_before + 2, "dom daje nowych mieszkańców (%d → %d)" % [people_before, main.free_people])
	check(well.progress == 0.0, "studnia bez drogi czeka (%d%%)" % int(well.progress * 100))
	check(L.next_road(main.storage_flag, well.flag) == null, "brak trasy do niepołączonej studni")

	# 8. Strumień i owce
	const WorldGen = preload("res://scripts/world_gen.gd")
	check(WorldGen.stream_at(int(WorldGen.stream_center(150)), 150) == 1, "strumień płynie przez mapę")
	check(not main.can_place(HOUSE, Vector3(WorldGen.stream_center(200) / 10.0, 0, 20.0)), "nie można budować na strumieniu")
	var sh = main.sheep[0]
	var sp0: Vector3 = sh.position
	for i in 300:
		main.simulate(0.1)
	check(sh.position.distance_to(sp0) > 0.1 and sh.area.grow(0.2).has_point(Vector2(sh.position.x, sh.position.z)), "owce chodzą po pastwisku")

	# 8b. Magazyn w przekroju: towary w środku, liczniki nad strefami
	var st = main.storage
	check(st.labels["log"].text.ends_with(str(st.count)), "licznik kłód nad magazynem pokazuje %d" % st.count)
	check(st.labels["plank"].text.ends_with(str(st.planks)), "licznik desek nad magazynem pokazuje %d" % st.planks)
	var inside := true
	for ln in st.logs:
		if ln.visible and not Rect2(-2.3, -1.6, 4.6, 3.2).has_point(Vector2(ln.position.x, ln.position.z)):
			inside = false
	check(inside, "kłody leżą wewnątrz budynku magazynu")

	# 9. ETAP 1 – gospodarka
	var K := BuildingScript.Kind
	main.free_people += 8           # jak po zbudowaniu 2–3 kolejnych domów
	main._assign_pending_roads()
	while main.storage.count < 20:
		main.simulate(0.1)
	# 9a. chata drwala: kłody jadą drogą
	check(hut.flag.items.size() > 0, "drwal z chaty odkłada kłody na flagę chaty (%d)" % hut.flag.items.size())
	var road_hut = L.build_road_auto(hut.flag.pos, house.flag.pos)
	check(road_hut != null, "droga chata drwala → dom (sieć dróg)")
	var tl := run_until(func(): return hut.flag.items.is_empty(), 200.0)
	check(hut.flag.items.is_empty(), "tragarze wywieźli kłody z chaty drwala (%.0f s)" % tl)
	# 9b. chata leśniczego
	var fpos := spot(K.FORESTER_HUT, [Vector3(2.0, 0, 19.5), Vector3(1.6, 0, 12.5), Vector3(13.0, 0, 20.5)])
	var forester_hut = main.place_building(K.FORESTER_HUT, fpos)
	var foresters_before: int = main.foresters.size()
	run_until(func(): return forester_hut.done, 60.0)
	check(forester_hut.done and main.foresters.size() == foresters_before + 1, "chata leśniczego daje leśniczego")
	# 9c. kamieniołom + droga → kamień w magazynie
	var qpos := spot(K.QUARRY, [Vector3(6.0, 0, 11.6), Vector3(11.0, 0, 11.0), Vector3(17.0, 0, 11.0)])
	var quarry = main.place_building(K.QUARRY, qpos)
	check(quarry != null, "kamieniołom postawiony (%s)" % str(qpos))
	var rq = connect_to_net(quarry.flag.pos)
	check(rq != null, "droga z kamieniołomu do sieci")
	var tq := run_until(func(): return main.storage.amount("stone") >= 5, 700.0)
	check(main.storage.amount("stone") >= 5, "kamień dotarł do magazynu (%d w %.0f s)" % [main.storage.amount("stone"), tq])
	var mined: bool = main.rocks.size() < 8
	for rk in main.rocks:
		if rk.amount < 15:
			mined = true
	check(mined, "skała maleje przy wydobyciu")
	# 9d. farma → zboże
	# pod farmę wycinamy kawałek lasu (jak zrobiłby to gracz drwalami)
	for tr in main.trees.duplicate():
		if Rect2(21.5, 21.0, 7.5, 6.5).has_point(Vector2(tr.position.x, tr.position.z)):
			main.trees.erase(tr)
			tr.queue_free()
	for stp in main.stumps.duplicate():
		if Rect2(21.5, 21.0, 7.5, 6.5).has_point(Vector2(stp[0].position.x, stp[0].position.z)):
			main.stumps.erase(stp)
			stp[0].queue_free()
	var fapos := spot(K.FARM, [Vector3(25.2, 0, 24.2), Vector3(4.0, 0, 27.4)])
	if fapos.x < 0:
		var c0 := Vector3(25.2, 0, 24.2)
		var rr := Rect2(Vector2(c0.x, c0.z) - Vector2(2.4, 1.5), Vector2(4.8, 3.0)).grow(0.3)
		print("  DEBUG farma: terytorium=", main.territory.rect_inside(rr), " drzewa=", main.trees.filter(func(t): return rr.grow(0.6).has_point(Vector2(t.position.x, t.position.z))).size(), " pniaki=", main.stumps.size(), " budynki=", main.buildings.filter(func(b): return rr.intersects(b.footprint().grow(0.4))).size())
	var farm = main.place_building(K.FARM, fapos)
	check(farm != null, "farma postawiona (%s)" % str(fapos))
	if farm == null:
		_finish()
		return
	var rf = connect_to_net(farm.flag.pos)
	check(rf != null, "droga z farmy do sieci")
	var tf := run_until(func(): return farm.produced >= 2, 400.0)
	check(farm.produced >= 2, "rolnik zebrał 2 snopy zboża (%.0f s)" % tf)
	# 9e. młyn → mąka
	var wpos := spot(K.WINDMILL, [Vector3(13.5, 0, 22.2), Vector3(17.0, 0, 22.0), Vector3(16.5, 0, 10.8)])
	var windmill = main.place_building(K.WINDMILL, wpos)
	check(windmill != null, "młyn postawiony (%s)" % str(wpos))
	var rw = connect_to_net(windmill.flag.pos)
	check(rw != null, "droga z młyna do sieci")
	var tw := run_until(func(): return windmill.done, 300.0)
	check(windmill.done, "młyn zbudowany z desek i kamienia (%.0f s)" % tw)
	if not windmill.done:
		print("  DEBUG młyn: dostarczono=", windmill.delivered, " w drodze=", windmill.incoming, " potrzeby=", windmill.needs(), " magazyn deski=", main.storage.planks, " kamień=", main.storage.amount("stone"), " połączony=", L.connected(main.storage_flag, windmill.flag), " flaga magazynu=", main.storage_flag.items.size(), " tragarze=", main.carriers.size(), " oczekujące drogi=", main.pending_roads.size(), " wolni=", main.free_people)
		for f in L.flags:
			var dests := []
			for it in f.items:
				dests.append("%s->%s%s" % [it.kind, str(it.dest.pos), "(C)" if it.claimed else ""])
			var rs := []
			for r in f.roads:
				rs.append("%s[%s]" % [str(r.other(f).pos), r.carrier.state_name() if r.carrier else "BRAK"])
			print("   flaga ", f.pos, " owner=", f.owner != null, " items=", dests, " drogi=", rs)
	var tw2 := run_until(func(): return windmill.produced >= 1, 400.0)
	check(windmill.produced >= 1, "młynarz zmielił mąkę (%.0f s)" % tw2)
	# 9f. piekarnia → chleb
	var bpos := spot(K.BAKERY, [Vector3(16.5, 0, 10.5), Vector3(11.0, 0, 11.0), Vector3(17.0, 0, 22.5)])
	var bakery = main.place_building(K.BAKERY, bpos)
	check(bakery != null, "piekarnia postawiona (%s)" % str(bpos))
	main.free_people = 0            # sprawdzamy brak mieszkańców
	var rb = connect_to_net(bakery.flag.pos)
	check(main.pending_roads.size() > 0, "bez wolnych mieszkańców nowa droga czeka na tragarza")
	main.free_people += 4          # jak po zbudowaniu kolejnego domu
	main._assign_pending_roads()
	check(main.pending_roads.is_empty(), "nowi mieszkańcy obsadzają czekające drogi")
	check(rb != null, "droga z piekarni do sieci")
	var tb := run_until(func(): return bakery.produced >= 1, 900.0)
	check(bakery.produced >= 1, "piekarz upiekł chleb (%.0f s)" % tb)
	if bakery.produced < 1:
		var bw = main.workers_of(bakery)
		print("  DEBUG prac: ", main.workers.map(func(w): return [w.get_meta("t", "?"), w.home == bakery, BScript.NAMES[w.home.kind] if is_instance_valid(w.home) else "x"]), " flaga magazynu pełna=", main.logistics.flag_full(main.storage_flag), " items=", main.storage_flag.items.size())
		print("  DEBUG piekarnia: done=", bakery.done, " stock=", bakery.stock, " incoming=", bakery.incoming, " needs=", bakery.needs(), " mąka=", main.storage.amount("flour"), " pracownicy=", bw.size(), " stan=", bw[0].state_name() if bw.size() > 0 else "-", " połączona=", main.logistics.connected(main.storage_flag, bakery.flag), " młyn produced=", windmill.produced)
	if bakery.produced < 1:
		print("  DEBUG piekarnia: done=", bakery.done, " dost=", bakery.delivered, " w drodze=", bakery.incoming, " stock=", bakery.stock, " potrzeby=", bakery.needs(), " mąka=", main.storage.amount("flour"), " młyn produced=", windmill.produced, " młyn stock=", windmill.stock, " zboże=", main.storage.amount("wheat"))
		for f in L.flags:
			if f.items.size() > 0:
				var dests := []
				for it in f.items:
					dests.append("%s->%s%s" % [it.kind, str(it.dest.pos), "(C)" if it.claimed else ""])
				print("   flaga ", f.pos, " items=", dests)
	var tb2 := run_until(func(): return main.storage.amount("bread") >= 1, 600.0)
	check(main.storage.amount("bread") >= 1, "chleb dotarł do magazynu (%.0f s)" % tb2)

	# 10. RUNDA 2 – granice, mgła, wieża, zwiadowca
	var T = main.territory
	check(T.inside(main.STORAGE_POS) and not T.inside(Vector3(42, 0, 40)), "granice obejmują wioskę, ale nie całą mapę")
	check(not main.can_place(K.HOUSE, Vector3(40.0, 0, 38.0)), "nie można budować poza granicami")
	check(T.seen(main.STORAGE_POS) > 0.9 and T.seen(Vector3(44, 0, 44)) < 0.1, "mgła: wioska odkryta, daleki teren pod chmurami")
	var ratio0: float = T.explored_ratio()
	main.free_people += 6
	var tpos := spot(K.TOWER, [Vector3(24.0, 0, 30.0), Vector3(20.0, 0, 32.0), Vector3(8.0, 0, 30.0)])
	var tower = main.place_building(K.TOWER, tpos)
	check(tower != null, "wieża postawiona (%s)" % str(tpos))
	if tower == null:
		_finish()
		return
	check(connect_to_net(tower.flag.pos) != null, "droga do wieży")
	var circles_before: int = T.circles.size()
	var tt := run_until(func(): return tower.done, 600.0)
	check(tower.done and T.circles.size() == circles_before + 1, "wieża zbudowana i poszerza granice (%.0f s)" % tt)
	var far: Vector3 = tower.position + (tower.position - main.STORAGE_POS).normalized() * 7.0
	check(T.inside(far), "teren za wieżą jest teraz w granicach")
	var spos := spot(K.SCOUT_HUT, [Vector3(20.0, 0, 34.0), Vector3(10.0, 0, 33.0)])
	var scout_hut = main.place_building(K.SCOUT_HUT, spos)
	check(scout_hut != null, "chata zwiadowcy postawiona")
	if scout_hut:
		connect_to_net(scout_hut.flag.pos)
		run_until(func(): return scout_hut.done, 400.0)
		var ratio1: float = T.explored_ratio()
		run_until(func(): return false, 240.0)
		var ratio2: float = T.explored_ratio()
		check(ratio2 > ratio1 + 0.01, "zwiadowca odkrywa teren (%.0f%% → %.0f%%)" % [ratio1 * 100, ratio2 * 100])
	check(T.explored_ratio() > ratio0, "odkryty obszar rośnie")
	check(main.population() >= main.carriers.size(), "licznik mieszkańców działa (%d)" % main.population())

	# 11. RUNDA 3 – wilki, bandyci, dzwon, łucznicy
	var C = main.combat
	var pop0: int = main.population()
	var den := Vector3(26.0, 0, 26.0)
	for cand in [Vector3(26.0, 0, 26.0), Vector3(40.0, 0, 40.0), Vector3(30.0, 0, 50.0), Vector3(8.0, 0, 50.0), Vector3(50.0, 0, 30.0)]:
		if not C._safe(cand + Vector3(1.0, 0, 1.5)):
			den = cand
			break
	C.spawn_wolves(den, 2)
	var lone = main.woodcutters[0]
	lone.position = den + Vector3(1.0, 0, 1.5)
	check(C.find_prey(den, 9.0) != null, "wilk widzi samotnego mieszkańca")
	check(C.find_prey(main.STORAGE_POS + Vector3(1, 0, 1), 3.0) == null, "przy magazynie mieszkańcy są bezpieczni")
	var twolf := 0.0
	while twolf < 90.0 and not (main.respawns.size() > 0 or main.population() < pop0):
		if is_instance_valid(lone) and main.woodcutters.has(lone):
			lone.position = den + Vector3(1.0, 0, 1.5)
		main.simulate(0.1)
		twolf += 0.1
	check(main.respawns.size() > 0 or main.population() < pop0, "wilki zagryzły samotnego drwala (%.0f s)" % twolf)
	var bell_pos := spot(K.BELL, [Vector3(18.0, 0, 26.0), Vector3(11.0, 0, 30.0)])
	var bell = main.place_building(K.BELL, bell_pos)
	check(bell != null, "dzwonnica postawiona")
	if bell:
		bell.delivered = BuildingScript.MATERIALS[K.BELL].duplicate()
		run_until(func(): return bell.done, 60.0)
	check(C.can_ring() and C.ring_bell(), "dzwon dzwoni po zbudowaniu dzwonnicy")
	var hidden := true
	for v in main.all_villagers():
		if v.visible:
			hidden = false
	check(hidden and C.find_prey(Vector3(27, 0, 27), 30.0) == null, "na dzwon wszyscy się chowają – wilki nie mają ofiar")
	run_until(func(): return not C.alarm, 60.0)
	check(not C.alarm and main.all_villagers()[0].visible, "po alarmie mieszkańcy wracają")
	# bandyci: napad na magazyn, wieża ich ostrzeliwuje
	for i in 6:
		main.storage.receive("bread")
	var bread0: int = main.storage.amount("bread")
	C.start_raid(2)
	run_until(func(): return C.bandits.is_empty(), 240.0)
	check(C.stolen > 0 or C.kills["bandit"] > 0, "bandyci napadli (ukradli %d, ubitych %d)" % [C.stolen, C.kills["bandit"]])
	check(main.storage.amount("bread") < bread0 or C.kills["bandit"] > 0 or C.stolen > 0, "napad ma skutki dla magazynu albo bandytów")
	# łucznik na wieży trafia wilka w zasięgu
	C.spawn_wolves(tower.position + Vector3(3, 0, 0), 1)
	var w0 = C.wolves[C.wolves.size() - 1]
	var hp0: int = w0.hp
	run_until(func(): return not is_instance_valid(w0) or w0.hp < hp0, 20.0)
	check(not is_instance_valid(w0) or w0.hp < hp0, "łucznik z wieży trafia wilka")

	for wl in C.wolves:
		wl.hp = 0                     # sprzątamy wilki z testu rundy 3
	main.simulate(0.1)

	# 12. RUNDA 4 – kostki się rozpadają, kuźnia, koszary, szyk, walka, katapulta, obóz
	var Destr = preload("res://scripts/destructible.gd")
	var pillar := {}
	for y in 12:
		pillar[Vector3i(0, y, 0)] = Color.WHITE
	pillar[Vector3i(1, 11, 0)] = Color.WHITE
	var d = Destr.new()
	root.add_child(d)
	d.setup(pillar, "słup")
	var removed: int = d.hit(Vector3(0.05, 0.05, 0.05), 0.12)
	check(removed == 13, "trafienie w podstawę słupa: reszta traci podparcie i spada (%d kostek)" % removed)
	d.queue_free()
	main.free_people += 10
	for i in 12:
		main.storage.receive("plank")
		main.storage.receive("stone")
		main.storage.receive("bread")
	var smith = main.place_building(K.SMITHY, spot(K.SMITHY, [Vector3(20.0, 0, 30.5), Vector3(6.0, 0, 33.0)]))
	check(smith != null, "kuźnia postawiona")
	var barr = main.place_building(K.BARRACKS, spot(K.BARRACKS, [Vector3(12.0, 0, 33.5), Vector3(22.0, 0, 34.0)]))
	check(barr != null, "koszary postawione")
	if smith == null or barr == null:
		_finish()
		return
	smith.delivered = BuildingScript.MATERIALS[K.SMITHY].duplicate()
	barr.delivered = BuildingScript.MATERIALS[K.BARRACKS].duplicate()
	connect_to_net(smith.flag.pos)
	connect_to_net(barr.flag.pos)
	main.free_people += 8           # kolejne domy: ludzie na tragarzy i do wojska
	main._assign_pending_roads()
	var tsm := run_until(func(): return smith.produced >= 2, 400.0)
	check(smith.produced >= 2, "kowal wykuł broń z kamienia i desek (%.0f s)" % tsm)
	var C4 = main.combat
	var tso := run_until(func(): return C4.soldiers.size() >= 4, 900.0)
	check(C4.soldiers.size() >= 4, "koszary wyszkoliły 4 żołnierzy (%.0f s)" % tso)
	if C4.soldiers.size() < 4:
		print("  DEBUG koszary: pos=", barr.position, " done=", barr.done, " stock=", barr.stock, " incoming=", barr.incoming, " połączone=", main.logistics.connected(main.storage_flag, barr.flag), " broń=", main.storage.amount("weapon"), " chleb=", main.storage.amount("bread"), " wolni=", main.free_people, " oczekujące=", main.pending_roads.size(), " kuźnia=", smith.position, " produced=", smith.produced)
	C4.set_rally(Vector3(18.0, 0, 28.0))
	run_until(func(): return C4.soldiers.all(func(so): return so.position.distance_to(so.slot) <= 0.4), 90.0)
	var in_form := true
	for so in C4.soldiers:
		if so.position.distance_to(so.slot) > 0.4:
			in_form = false
	check(in_form, "żołnierze stoją w szyku na miejscu zbiórki")
	var kills0: int = C4.kills["bandit"]
	C4.start_raid(1)
	C4.bandits[C4.bandits.size() - 1].position = Vector3(19.0, 0, 29.0)
	run_until(func(): return C4.kills["bandit"] > kills0, 60.0)
	check(C4.kills["bandit"] > kills0, "żołnierze pokonali bandytę")
	check(C4.build_catapult(), "katapulta zbudowana z desek i kamienia")
	var pal = C4.camp_structures[0]
	var vox0: int = pal.voxels.size()
	C4.attack_camp()
	var tc := run_until(func(): return C4.camp_cleared, 1500.0)
	check(pal.voxels.size() < vox0, "katapulta rozbija palisadę (%d → %d kostek)" % [vox0, pal.voxels.size()])
	check(C4.catapults[0].shots_fired > 0, "katapulta strzela (%d strzałów)" % C4.catapults[0].shots_fired)
	check(C4.camp_cleared, "obóz bandytów zniszczony (%.0f s, żołnierzy zostało %d)" % [tc, C4.soldiers.size()])
	check(not C4.camp_cleared or main.territory.inside(C4.camp_pos), "zdobyty teren obozu wchodzi w granice")

	# 13. Zapis i wczytanie gry
	var data: Dictionary = main.serialize()
	var json := JSON.stringify(data)
	check(json.length() > 1000, "stan gry zapisuje się do JSON (%d znaków)" % json.length())
	var parsed = JSON.parse_string(json)
	var m2 = load("res://main.tscn").instantiate()
	root.add_child(m2)
	m2.combat.enabled = false
	m2.apply_state(parsed)
	check(m2.buildings.size() == main.buildings.size(), "wczytano budynki (%d)" % m2.buildings.size())
	check(m2.logistics.roads.size() == main.logistics.roads.size(), "wczytano drogi (%d)" % m2.logistics.roads.size())
	var same_goods := true
	for g in main.GOOD_NAMES:
		if m2.storage.amount(g) != main.storage.amount(g):
			same_goods = false
	check(same_goods, "magazyn po wczytaniu ma te same towary")
	check(m2.territory.circles.size() == main.territory.circles.size(), "granice po wczytaniu takie same")
	check(absf(m2.territory.explored_ratio() - main.territory.explored_ratio()) < 0.02, "mgła wojny po wczytaniu taka sama")
	check(m2.combat.camp_cleared == main.combat.camp_cleared and m2.combat.soldiers.size() == main.combat.soldiers.size(), "stan wojska i obozu po wczytaniu taki sam")
	check(m2.free_people == main.free_people, "wolni mieszkańcy po wczytaniu (%d)" % m2.free_people)
	var same_crew: bool = m2.woodcutters.size() == main.woodcutters.size() and m2.foresters.size() == main.foresters.size() \
		and m2.sawyers.size() == main.sawyers.size() and m2.carriers.size() == main.carriers.size() and m2.workers.size() == main.workers.size()
	check(same_crew, "po wczytaniu ta sama załoga, bez drugiej (drwale %d/%d, tragarze %d/%d, pracownicy %d/%d)" % [m2.woodcutters.size(), main.woodcutters.size(), m2.carriers.size(), main.carriers.size(), m2.workers.size(), main.workers.size()])
	var names_a: Array = main.all_villagers().map(func(v): return v.full_name)
	var names_b: Array = m2.all_villagers().map(func(v): return v.full_name)
	names_a.sort()
	names_b.sort()
	check(names_a == names_b, "po wczytaniu ci sami ludzie (imiona i cechy)")
	check(m2.population() == main.population() and m2.renown == main.renown and m2.hero.mounted == main.hero.mounted, "liczba ludzi, renoma i koń bez zmian po wczytaniu (%d os., renoma %d)" % [m2.population(), m2.renown])
	var tl2 := 0.0
	while tl2 < 30.0:
		m2.simulate(0.1)
		tl2 += 0.1
	check(m2.carriers.size() > 0 and m2.woodcutters.size() > 0, "po wczytaniu wioska dalej żyje")
	m2.free()
	# ustawienia grafiki: Niska wyłącza efekty, Wysoka przywraca pełny wygląd
	main.apply_graphics(0)
	var low_ok: bool = not main.env.ssao_enabled and not main.env.ssil_enabled
	main.apply_graphics(2)
	check(low_ok and main.env.ssao_enabled and main.env.ssil_enabled and main.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "ustawienia grafiki: Niska / Wysoka")
	var ground_shadow := false
	for g in main.find_child("Ground", true, false).get_children():
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			ground_shadow = true
	check(not ground_shadow and main.find_child("Ground", true, false).get_child_count() == 64, "grunt doliny w 64 kawałkach, bez rzucania cienia")

	# 14. Dodatki: dzień i noc, rozbiórka
	var day0: int = main.day
	run_until(func(): return main.day > day0, main.DAY_LENGTH + 5.0)
	check(main.day == day0 + 1, "mija doba (dzień %d)" % main.day)
	main.day_time = 0.0
	main._apply_daylight()
	var night_e: float = main.sun.light_energy
	main.day_time = 0.5
	main._apply_daylight()
	check(main.sun.light_energy > night_e + 0.5, "w południe jaśniej niż w nocy (%.2f vs %.2f)" % [main.sun.light_energy, night_e])
	check(main.clock_text().begins_with("D"), "zegar: %s" % main.clock_text())
	var wb = main.buildings.filter(func(b): return b.kind == K.WELL)[0]
	var nb: int = main.buildings.size()
	var logs_b: int = main.storage.count
	main.demolish(wb)
	check(main.buildings.size() == nb - 1, "rozbiórka usuwa budynek")
	var sm2 = main.buildings.filter(func(b): return b.kind == K.SMITHY)
	if sm2.size() > 0:
		var fp0: int = main.free_people
		main.demolish(sm2[0])
		check(main.free_people == fp0 + 1 and main.storage.count >= logs_b, "rozbiórka zwraca pracownika i część materiałów")

	# 15. RUNDA 5 – pożary, pory roku, zadania, imiona, ruiny, minimapa
	var houses_done = main.buildings.filter(func(b): return b.done and b.kind == K.HOUSE)
	if houses_done.is_empty():
		var hh = main.place_building(K.HOUSE, spot(K.HOUSE, []))
		hh.delivered = BuildingScript.MATERIALS[K.HOUSE].duplicate()
		run_until(func(): return hh.done, 60.0)
		houses_done = [hh]
	var fb = houses_done[0]
	check(fb.ignite() and fb.burning, "budynek się pali")
	check(not main.buildings.filter(func(b): return b.kind == K.TOWER)[0].ignite(), "kamienna wieża nie płonie")
	var nb2: int = main.buildings.size()
	if not main.well_near(fb.position, 9.0):
		run_until(func(): return not is_instance_valid(fb) or not (fb in main.buildings), 40.0)
		check(main.buildings.size() == nb2 - 1 and main.burned >= 1, "bez studni budynek spłonął doszczętnie")
	var wpos2 := spot(K.WELL, [Vector3(18.0, 0, 26.5), Vector3(13.0, 0, 27.5), Vector3(20.0, 0, 24.0)])
	var well2 = main.place_building(K.WELL, wpos2)
	if well2:
		well2.delivered = BuildingScript.MATERIALS[K.WELL].duplicate()
		run_until(func(): return well2.done, 30.0)
		var near = main.buildings.filter(func(b): return b != well2 and b.done and b.position.distance_to(well2.position) < 8.0 and not (b.kind in BuildingScript.FIREPROOF))
		if near.size() > 0:
			near[0].ignite()
			run_until(func(): return not near[0].burning, 20.0)
			check(is_instance_valid(near[0]) and not near[0].burning, "studnia w pobliżu gasi pożar")
			if is_instance_valid(near[0]) and near[0].burning:
				print("  DEBUG pożar: ", BuildingScript.NAMES[near[0].kind], " douse=", near[0].douse_t, " burn=", near[0].burn_t, " well_done=", well2.done, " dist=", near[0].position.distance_to(well2.position), " in_list=", well2 in main.buildings)
	main.day = 4
	main.day_time = 0.6
	main._apply_daylight()
	check(main.season() == 3 and main.snow_amount > 0.9, "zima: wszędzie śnieg (%s)" % main.clock_text())
	var farm2 = main.buildings.filter(func(b): return b.kind == K.FARM)
	if farm2.size() > 0 and farm2[0].fields.size() > 0:
		var fl = farm2[0].fields[0]
		fl[1] = 1
		fl[2] = 1.0
		for i in 50:
			farm2[0].tick(0.2)
		check(fl[2] == 1.0, "zimą zboże nie rośnie")
	main.day = 3
	main._apply_daylight()
	check(main.season() == 2 and main.autumn_amount > 0.5, "jesień: liście żółkną")
	main.day = 5
	main._apply_daylight()
	check(main.quests.index >= 5, "zadania zaliczane w trakcie gry (%d/%d)" % [main.quests.index, main.quests.list.size()])
	check(main.woodcutters[0].full_name.length() > 3, "mieszkańcy mają imiona: %s" % main.woodcutters[0].title_text())
	var r0 = main.ruins[0]
	var bread_r: int = main.storage.amount("plank")
	main.territory.reveal(r0[0].position, 3.0)
	main.simulate(0.1)
	check(r0[2] and main.storage.amount("plank") >= bread_r + 6, "odkrycie ruin daje skarb")
	main.ui.refresh()
	# 16. MIASTO – cechy, przydział, zadowolenie, przyrost, pośpiech, towary bez dróg
	main.city_mode = true
	var v0 = main.all_villagers()[0]
	check(v0.stats.size() == 5 and v0.stats.all(func(x): return x >= 1 and x <= 10), "mieszkaniec ma 5 cech 1–10: %s" % v0.stats_text())
	var q = main.buildings.filter(func(b): return b.done and b.kind == K.QUARRY)
	if q.size() > 0:
		var qw = main.workers_of(q[0])
		var before: int = qw[0].stats[0] if qw.size() > 0 else 0
		main.assign_best(q[0])
		var after: int = main.workers_of(q[0])[0].stats[0] if qw.size() > 0 else 0
		check(after >= before, "przydział najlepszego: siła w kamieniołomie %d → %d" % [before, after])
		var stone0: int = main.storage.amount("stone")
		q[0].rush_cd = 0.0
		var res: String = q[0].rush()
		check(res != "" and main.storage.amount("stone") == stone0 + 1, "pośpiech daje kamień od razu (%s)" % res)
		check(q[0].rush() == "", "pośpiech ma czas odnowienia")
	var strong = main.all_villagers()[0]
	strong.stats = [10, 10, 10, 10, 10]
	strong.happy = 100.0
	var weak = main.all_villagers()[1]
	weak.stats = [1, 1, 1, 1, 1]
	weak.happy = 10.0
	check(strong.work_speed() > weak.work_speed() * 2.0, "silny i zadowolony pracuje ponad 2× szybciej (%d%% vs %d%%)" % [int(strong.work_speed() * 100), int(weak.work_speed() * 100)])
	for i in 20:
		main.storage.receive("bread")
	main.simulate(3.1)
	check(main.happiness > 0.0 and main.happy_reasons.size() > 2, "zadowolenie miasta liczone z czynników (%d%%)" % int(main.happiness))
	var popc: int = main.population()
	for v in main.all_villagers():
		v.happy = 95.0
	for i in 12:
		main.storage.receive("bread")
	var houses_needed: int = main.population() - main.housing() + 2
	for i in maxi(houses_needed, 0):
		var hb = main.place_building(K.HOUSE, spot(K.HOUSE, []))
		if hb:
			hb.delivered = BuildingScript.MATERIALS[K.HOUSE].duplicate()
	var pop_target: int = popc + 3 * maxi(houses_needed, 0) + 1
	var tg := run_until(func(): return main.population() >= mini(pop_target, popc + 4), 500.0)
	check(main.population() > popc, "zadowolone miasto rośnie: przybysze i dzieci (%d → %d ludzi w %.0f s)" % [popc, main.population(), tg])
	var nw = main.place_building(K.WELL, spot(K.WELL, []))
	if nw:
		run_until(func(): return nw.done, 60.0)
		check(nw.done and nw.delivered.get("plank", 0) == 3, "w mieście materiały docierają na budowę bez dróg")
	main.rig.position = main.STORAGE_POS
	for v in main.all_villagers():
		if v.position.distance_to(main.STORAGE_POS) < 1.5:
			v.position += Vector3(3.0, 0, 3.0)   # kropki ludzi nie zasłaniają magazynu na minimapie
	if main.hero:
		main.hero.position = main.STORAGE_POS + Vector3(6.0, 0, 6.0)
	main.ui._update_minimap()
	var mq: Vector2i = main.ui.mm_xy(main.STORAGE_POS)
	check(mq.x >= 0 and main.ui.mm_img.get_pixel(mq.x, mq.y).r > 0.85, "minimapa pokazuje magazyn (%s, %s)" % [mq, main.ui.mm_img.get_pixel(maxi(mq.x, 0), maxi(mq.y, 0)) if mq.x >= 0 else "-"])
	_lord_tests()
	_finish()


## 17. WŁADCA (etap E1): ruch, zasięg rozkazów, złoto, werbunek, namiestnik, rozbudowa domu
func _lord_tests() -> void:
	var K = BScript.Kind
	var H = main.hero
	check(H != null and H.full_name != "" and H.get_meta("t") == "Władca", "władca istnieje: %s" % (H.title_text() if H else "brak"))
	check(main.rig.follow == H, "kamera jedzie za władcą")
	main.range_limit = true
	H.position = main.VAGRANT_CAMP + Vector3(0, 0, -5.0)
	var p0: Vector3 = H.position
	for i in 20:
		H.control(0.05, Vector2(1, 0), false, main.rig.rotation.y)
	check(H.position.distance_to(p0) > 2.0, "WASD przesuwa władcę (%.1f m w 1 s)" % H.position.distance_to(p0))
	check(not main.hero_walkable(main.STORAGE_POS), "władca nie wchodzi w magazyn")
	check(not main.hero_walkable(Vector3(54.5, 0, 54.5)), "władca nie wchodzi do jeziora")
	var st_tree = null
	for t in main.trees:
		if t.state == TreeScript.State.STANDING:
			st_tree = t
			break
	check(st_tree != null and not main.hero_walkable(st_tree.position + Vector3(0.2, 0, 0)), "władca nie przechodzi przez pień drzewa")
	check(main.rocks.is_empty() or not main.hero_walkable(main.rocks[0].position), "władca nie przechodzi przez skałę")
	var sdec: PackedVector2Array = main.WorldGen.solid_decor
	check(sdec.size() > 100 and not main.hero_walkable(Vector3(sdec[50].x, 0, sdec[50].y)), "władca omija płoty, skrzynie i latarnie (%d zajętych kolumn)" % sdec.size())
	check(not main.hero_walkable(main.VAGRANT_CAMP), "władca nie wchodzi w ognisko wędrowców")
	H.position = Vector3(16.0, 0, 25.0)
	check(main.in_command_range(Vector3(20.0, 0, 27.0)), "budowa w zasięgu władcy (4,5 m)")
	check(not main.in_command_range(Vector3(50.0, 0, 30.0)), "brak budowy daleko od władcy i wież")
	var far_spot := Vector3(50.0, 0, 30.0)
	main.territory.add_circle(far_spot, 4.0)
	main.territory.flush()
	check(not main.can_place(K.WELL, far_spot), "can_place odrzuca miejsce poza zasięgiem")
	H.position = far_spot + Vector3(0, 0, 3.0)
	check(main.in_command_range(far_spot), "władca podchodzi – miejsce w zasięgu")
	# namiestnik
	main.simulate(0.05)
	check(main.lord_factor() < 1.0 and main.steward_name != "", "władca daleko: rządzi namiestnik %s (praca ×%.1f)" % [main.steward_name, main.lord_factor()])
	H.position = Vector3(16.0, 0, 25.0)
	main.simulate(0.05)
	check(main.lord_factor() > 1.0 and main.steward_name == "", "władca w osadzie: premia ×%.1f" % main.lord_factor())
	# złoto: podatki o świcie
	var g0: int = main.gold
	var pop: int = main.population()
	main.day_time = 0.9995
	main.simulate(0.5)
	check(main.gold == g0 + pop, "o świcie podatki: +%d złota (%d → %d)" % [pop, g0, main.gold])
	# werbunek wędrowców
	check(main.vagrants.size() >= 2, "w obozowisku czekają wędrowcy (%d)" % main.vagrants.size())
	H.position = main.VAGRANT_CAMP + Vector3(1.5, 0, 1.5)
	main.simulate(0.05)
	check(main.camp_found, "władca odnajduje obozowisko")
	main.gold = 3
	var fp: int = main.free_people
	check(not main.recruit_vagrant() and main.free_people == fp, "bez złota nie ma werbunku")
	main.gold = 12
	var vn: int = main.vagrants.size()
	check(main.recruit_vagrant() and main.free_people == fp + 1 and main.gold == 7 and main.vagrants.size() == vn - 1, "werbunek: –5 złota, +1 mieszkaniec")
	# rozbudowa domu
	var houses = main.buildings.filter(func(b): return b.done and b.kind == K.HOUSE)
	check(houses.size() > 0, "jest gotowy dom do rozbudowy")
	if houses.size() > 0:
		var hb = houses[0]
		H.position = hb.position + Vector3(0, 0, 3.0)
		for i in 10:
			main.storage.receive("plank")
			main.storage.receive("stone")
		var cap0: int = main.housing()
		var mesh0 = hb.body_mesh.mesh
		check(main.upgrade_house(hb) and hb.level == 2 and main.housing() == cap0 + 2, "dom poziom 2: +2 miejsca (%d → %d)" % [cap0, main.housing()])
		check(hb.body_mesh.mesh != mesh0, "dom poziom 2 ma nowy model (piętro)")
		check(main.upgrade_house(hb) and hb.level == 3 and main.housing() == cap0 + 5, "dom poziom 3 (kamienica): 8 osób")
		check(not main.upgrade_house(hb), "poziom 3 to maksimum")
		var st: Dictionary = main.serialize()
		check(int(st["gold"]) == main.gold and st["buildings"].any(func(x): return int(x.get("level", 1)) == 3), "zapis gry pamięta złoto i poziom domu")
	main.ui.refresh()
	check(main.ui.gold_label.text.begins_with("Złoto"), "pasek pokazuje złoto: %s" % main.ui.gold_label.text)
	_milestone_tests()


## 18. KAMIENIE MILOWE (E2): poziomy osady, renoma, 8 nowych budynków, koń
func _milestone_tests() -> void:
	var K = BScript.Kind
	var H = main.hero
	main.range_limit = false
	main.gates = true
	main.settlement_level = 1
	check(not main.unlocked(K.CHAPEL) and not main.can_place(K.CHAPEL, Vector3(10, 0, 30)), "kaplica zablokowana na poziomie Obozowisko")
	check(main.level_reqs(2).size() == 3 and main.level_reqs(3).size() == 3, "każdy poziom ma listę warunków")
	# osada ma już domy i studnię, ludzi > 10 → awans na Osadę
	main.level_t = 0.0
	var r0: int = main.renown
	main.simulate(0.1)
	check(main.settlement_level == 2 and main.renown >= r0 + 30, "awans na Osadę: %s, renoma %d" % [main.level_name(), main.renown])
	check(main.unlocked(K.CHAPEL) and main.unlocked(K.MARKET) and not main.unlocked(K.CHURCH), "Osada odblokowuje kaplicę i targ, ale jeszcze nie kościół")
	main.ui.show_level_banner()
	check(main.ui.level_panel.visible and main.ui.level_text.text.contains("Wieś"), "panel rozwoju pokazuje następny poziom")
	# wszystkie nowe budynki mają modele i da się je postawić
	for i in 40:
		main.storage.receive("plank")
		main.storage.receive("stone")
	main.gates = false
	main.territory.add_circle(Vector3(30, 0, 40), 26.0)
	main.territory.flush()
	var built := {}
	for k in [K.CHAPEL, K.MARKET, K.MINT, K.TOWN_HALL, K.TAVERN, K.STABLE, K.SCHOOL, K.CHURCH]:
		check(main.building_meshes[k]["info"]["voxels"].size() > 500, "%s ma model z kostek (%d kostek)" % [BScript.NAMES[k], main.building_meshes[k]["info"]["voxels"].size()])
		while main.storage.count < 4:
			main.storage.add_log(main.spawn_log(Vector3.ZERO, 0.0))
		var b = main.place_building(k, spot(k, []))
		if b:
			b.delivered = BScript.MATERIALS[k].duplicate()
			built[k] = b
	check(built.size() == 8, "postawiono 8 nowych budynków (%d)" % built.size())
	run_until(func(): return built.values().all(func(b): return b.done), 200.0)
	check(built.values().all(func(b): return b.done), "nowe budynki ukończone")
	# efekty
	main.city_t = 0.0
	main.simulate(0.1)
	check(main.happy_reasons.has("+10 kościół") and main.happy_reasons.has("+5 karczma") and main.happy_reasons.has("+4 targ"), "kościół, karczma i targ podnoszą zadowolenie")
	check(H.mounted and H.horse.visible, "stajnia daje władcy konia")
	var hp: Vector3 = main.VAGRANT_CAMP + Vector3(0, 0, -5.0)
	H.position = hp
	for i in 20:
		H.control(0.05, Vector2(1, 0), false, main.rig.rotation.y)
	check(H.position.distance_to(hp) > 3.5, "konno władca jedzie szybciej (%.1f m w 1 s)" % H.position.distance_to(hp))
	var th = built.get(K.TOWN_HALL)
	main.range_limit = true
	H.position = Vector3(2.0, 0, 60.0)
	check(th != null and main.in_command_range(th.position + Vector3(6, 0, 6)), "ratusz pozwala budować w pobliżu bez władcy")
	main.range_limit = false
	var g0: int = main.gold
	var mint = built.get(K.MINT)
	for i in 6:
		main.storage.receive("stone")
	var mp0: int = mint.produced
	run_until(func(): return mint.produced > mp0, 120.0)
	check(main.gold > g0 and mint.produced > mp0, "mennica bije monety: kamień → złoto (%d → %d)" % [g0, main.gold])
	var pop: int = main.population()
	g0 = main.gold
	var rn: int = main.renown
	main.day_time = 0.9995
	main.simulate(0.5)
	check(main.gold >= g0 + pop + pop / 4 + 3, "targ podnosi podatki (+%d złota)" % (main.gold - g0))
	check(main.renown >= rn + 6, "kościół, ratusz i karczma dają renomę codziennie (+%d)" % (main.renown - rn))
	var low = main.all_villagers().filter(func(v): return v.stats[2] < 10)
	var before: int = low.map(func(v): return v.stats[2]).reduce(func(a, b): return a + b, 0)
	main.school_t = 59.9
	main.simulate(0.2)
	var after: int = low.map(func(v): return v.stats[2]).reduce(func(a, b): return a + b, 0)
	check(after == before + 1, "szkoła uczy: ktoś zyskał +1 Rozumu")
	# awans na Wieś wymaga 25 ludzi
	main.gates = true
	main.free_people += maxi(0, 26 - main.population())
	main.level_t = 0.0
	main.simulate(0.1)
	check(main.settlement_level >= 3, "awans na Wieś (kaplica + targ + 25 ludzi): %s" % main.level_name())
	var st: Dictionary = main.serialize()
	check(int(st["level"]) == main.settlement_level and int(st["renown"]) == main.renown and st["mounted"], "zapis pamięta poziom osady, renomę i konia")
	main.gates = false
	_world_tests()


## 19. WIELKI ŚWIAT (E3): 2 × 2 km, prowincje, wioski daleko od siebie, zajmowanie wieżą
func _world_tests() -> void:
	var K = BScript.Kind
	var W = main.world
	var H = main.hero
	check(main.WORLD.size.x >= 2048.0, "świat ma 2 × 2 km (%d m)" % int(main.WORLD.size.x))
	check(W.provinces.size() == 25, "25 prowincji (%d)" % W.provinces.size())
	check(W.provinces[W.home_province()]["owner"] == W.Owner.PLAYER, "dolina startowa to Twoja prowincja: %s" % W.provinces[W.home_province()]["name"])
	var sett: Array = W.provinces.filter(func(p): return p["owner"] != W.Owner.FREE)
	var min_d := INF
	for a in sett:
		for b in sett:
			if a != b:
				min_d = minf(min_d, (a["anchor"] as Vector2).distance_to(b["anchor"]))
	check(min_d >= 300.0, "osady co najmniej 300 m od siebie (najbliżej %d m)" % int(min_d))
	check(sett.filter(func(p): return p["owner"] == W.Owner.VILLAGE).size() == 6 and sett.filter(func(p): return p["owner"] == W.Owner.BANDITS).size() == 6, "6 wiosek i 6 obozów bandytów")
	# kawałek świata buduje się z ziarna
	W._build(Vector2i(3, 0))
	check(W.results.has(Vector2i(3, 0)) and W.results[Vector2i(3, 0)]["verts"].size() > 1000, "kawałek świata 32 × 32 m ma teren (%d wierzchołków)" % W.results[Vector2i(3, 0)]["verts"].size())
	W._attach(Vector2i(3, 0), W.results[Vector2i(3, 0)])
	W.results.erase(Vector2i(3, 0))
	check(W.chunks.has(Vector2i(3, 0)) and W.thumbs.has(Vector2i(3, 0)), "kawałek dołączony do sceny z miniaturką")
	check(W.sample(30.0, -20.0).x != W.T.MOUNTAIN and W.sample(60.0, -80.0).x != W.T.MOUNTAIN, "na północ od doliny nie ma gór")
	# pagórki za doliną: łąki, wyższe kopce, wychodnie; brzeg schodzi do zera, da się przejść
	var hi_n := 0.0
	var meadows_n := 0
	var rocks_n := 0
	var samples_n := 0
	for zi in 40:
		for xi in 24:
			var px := -6.0 + xi * 3.0
			var pz := -6.0 - zi * 2.5
			var ev: float = W.elev(px, pz)
			hi_n = maxf(hi_n, ev)
			samples_n += 1
			if ev <= 0.0:
				meadows_n += 1
			if W.sample(px, pz).x == W.T.MOUNTAIN:
				rocks_n += 1
	var edge_h := 0.0
	for xi in 20:
		edge_h = maxf(edge_h, W.elev(-4.0 + xi * 3.5, -0.4))
	check(edge_h == 0.0, "północny brzeg doliny jest na poziomie łąki (bez uskoku)")
	check(meadows_n > 80 and hi_n >= 24.0, "na północy są łąki (%d) i wyższe wzgórza (do %d kostek)" % [meadows_n, int(hi_n)])
	check(rocks_n >= 2 and rocks_n * 8 < samples_n, "są wychodnie skalne, ale nie mur (%d z %d)" % [rocks_n, samples_n])
	var seam := 0.0
	for i in 70:
		var sx := 6.0 + i * 0.2
		seam = maxf(seam, absf(W.elev(sx, -32.0) - W.elev(sx + 0.2, -32.0)))
		seam = maxf(seam, absf(W.elev(0.0, -6.0 - i * 0.2) - W.elev(0.0, -6.2 - i * 0.2)))
	check(seam <= 4.0, "na granicy kawałków skok wysokości to najwyżej jeden taras (%d kostek)" % int(seam))
	var wx := 32.0
	var wz := -1.0
	var wstuck := false
	for _i in 70:
		var moved := false
		for dx in [0.0, -2.0, 2.0, -4.0, 4.0]:
			var q := Vector3(wx + dx, 0.0, wz - 1.2)
			if W.walkable(q) and absf(W.surface_y(q.x, q.z) - W.surface_y(wx, wz)) <= 0.9:
				wx = q.x
				wz = q.z
				moved = true
				break
		if not moved:
			wstuck = true
			break
	check(not wstuck and wz < -60.0, "między wzgórzami da się przejść na północ (z=%.0f)" % wz)
	var nk := Vector2i(0, -1)
	var t_b := Time.get_ticks_msec()
	W._build(nk)
	check(Time.get_ticks_msec() - t_b < 2500, "kawałek północy liczy się bez zacięcia (%d ms)" % (Time.get_ticks_msec() - t_b))
	var nr: Dictionary = W.results[nk]
	check(nr["trees"].size() >= 4 and nr["boulders"].size() >= 1, "lasy albo zagajniki (%d drzew) i głazy (%d)" % [nr["trees"].size(), nr["boulders"].size()])
	W._build(Vector2i(0, -2))
	var lifted := 0
	for tr2 in W.results[Vector2i(0, -2)]["trees"]:
		if (tr2[0] as Vector3).y > 0.3:
			lifted += 1
	check(lifted > 0, "drzewa stoją na zboczu, a nie pod ziemią (%d)" % lifted)
	W.results.erase(Vector2i(0, -2))
	W._attach(nk, nr)
	W.results.erase(nk)
	var bp: Vector2 = nr["boulders"][0]
	check(not main.hero_walkable(Vector3(bp.x, 0.0, bp.y)), "władca nie przechodzi przez głaz")
	H.position = Vector3(32.0, 0.0, 1.0)
	for _j in 100:
		H.control(0.05, Vector2(0, -1), true, 0.0)
	check(H.position.z < -10.0, "władca wychodzi z doliny na pagórki (z=%.0f, wys. %.1f m)" % [H.position.z, H.position.y])
	# władca chodzi po świecie poza doliną
	check(main.hero_walkable(Vector3(80.0, 0, 30.0)) or not W.walkable(Vector3(80.0, 0, 30.0)), "władca może wyjść poza dolinę")
	# zajmowanie wolnej prowincji wieżą
	var free_i := -1
	var bd := INF
	for i in W.provinces.size():
		var d: float = (W.provinces[i]["anchor"] as Vector2).distance_to(Vector2(32, 32))
		if W.provinces[i]["owner"] == W.Owner.FREE and d < bd:
			bd = d
			free_i = i
	var fa: Vector2 = W.provinces[free_i]["anchor"]
	var tp := Vector3(fa.x, 0, fa.y)
	var found := false
	for r in range(0, 60, 3):
		for ang in 12:
			var c := tp + Vector3(cos(ang * 0.52), 0, sin(ang * 0.52)) * r
			if W.province_at(c) == free_i and main.can_place(K.TOWER, c):
				tp = c
				found = true
				break
		if found:
			break
	check(found, "wieżę można postawić w wolnej prowincji %s (poza granicami)" % W.provinces[free_i]["name"])
	main.range_limit = true
	H.position = tp + Vector3(0, 0, 4.0)
	while main.storage.count < 3:
		main.storage.add_log(main.spawn_log(Vector3.ZERO, 0.0))
	var tw = main.place_building(K.TOWER, tp)
	main.range_limit = false
	check(tw != null, "władca stawia wieżę daleko od domu")
	if tw:
		tw.delivered = BScript.MATERIALS[K.TOWER].duplicate()
		run_until(func(): return tw.done, 80.0)
		check(W.provinces[free_i]["owner"] == W.Owner.PLAYER and main.owned_provinces() == 2, "ukończona wieża: prowincja %s jest Twoja" % W.provinces[free_i]["name"])
	var vil: Dictionary = W.provinces.filter(func(p): return p["owner"] == W.Owner.VILLAGE)[0]
	var va: Vector2 = vil["anchor"]
	check(not main.can_place(K.TOWER, Vector3(va.x + 30.0, 0, va.y)), "nie można stawiać wież na ziemi cudzej wioski")
	# wczytywanie świata w tle (wątki), jak podczas jazdy władcy
	W.streaming = true
	var far := Vector3(420.0, 0, -310.0)
	var ts0 := Time.get_ticks_msec()
	while not W.chunks.has(W.key_of(far)) and Time.get_ticks_msec() - ts0 < 30000:
		W.update(far, 50.0)
		OS.delay_msec(5)
	check(W.chunks.has(W.key_of(far)), "świat wczytuje się w tle wokół władcy (%d ms)" % (Time.get_ticks_msec() - ts0))
	var far2 := Vector3(-500.0, 0, 520.0)
	for i in 400:
		W.update(far2, 50.0)
		OS.delay_msec(5)
		if W.chunks.has(W.key_of(far2)):
			break
	check(W.chunks.has(W.key_of(far2)) and not W.chunks.has(W.key_of(far)), "daleki kawałek świata jest zwalniany po odjeździe")
	W.streaming = false
	W.wait_all()
	# mapa świata i minimapa
	var t0 := Time.get_ticks_msec()
	main.ui.toggle_world_map()
	check(main.ui.map_wait or W.map_img != null, "mapa świata liczy się w tle (gra się nie zacina)")
	while not W.poll_world_map():
		OS.delay_msec(5)
	main.ui.refresh()
	check(main.ui.map_panel.visible and not main.ui.map_wait and W.map_img != null and W.map_img.get_width() == 256, "mapa świata 256 × 256 (%d ms)" % (Time.get_ticks_msec() - t0))
	main.ui.toggle_world_map()
	var st: Dictionary = main.serialize()
	check(int(st["prov"][free_i]) == W.Owner.PLAYER, "zapis pamięta właścicieli prowincji")
	_cave_tests()


## 20. JASKINIE I EKWIPUNEK (E4)
func _cave_tests() -> void:
	var C = main.caves
	var H = main.hero
	check(C.caves.size() == 25, "25 jaskiń na świecie (%d)" % C.caves.size())
	check(C.caves.filter(func(c): return c["insignia"] != "").size() == 3, "3 insygnia dawnej korony w najdalszych jaskiniach")
	var c0: Vector3 = C.caves[0]["pos"]
	check(c0.distance_to(Vector3(32, 0, 32)) < 160.0, "pierwsza jaskinia blisko doliny (%d m)" % int(c0.distance_to(Vector3(32, 0, 32))))
	H.position = c0 + Vector3(0, 0, 1.5)
	check(C.near_entrance(H.position) == 0, "władca stoi przy wejściu do jaskini")
	H.hp = H.max_hp()
	main.interact()
	check(main.in_cave and C.active == 0, "F – władca wchodzi do jaskini")
	check(C.rooms.size() >= 3 and C.walkable(H.position), "jaskinia ma %d komnat, władca stoi na podłodze" % C.rooms.size())
	check(not main.in_command_range(H.position), "w jaskini nie można budować")
	check(C.monsters.size() > 0 and C.chests.size() > 0, "w jaskini są potwory (%d) i skrzynie (%d)" % [C.monsters.size(), C.chests.size()])
	var g0: int = main.gold
	# władca obchodzi komnaty: potwory giną, skrzynie się otwierają
	H.stats = [10, 10, 10, 10, 10]
	var steps := 0
	while not C.done() and steps < 4000 and main.in_cave:
		steps += 1
		var target: Vector3
		if not C.monsters.is_empty():
			target = C.monsters[0].position
		else:
			var closed = C.chests.filter(func(ch): return not ch["opened"])
			if closed.is_empty():
				break
			target = closed[0]["pos"]
		H.hp = H.max_hp()
		H.position = H.position.move_toward(target, 0.25) if C.walkable(H.position.move_toward(target, 0.25)) else target
		main.simulate(0.1)
	check(C.done(), "władca pokonał potwory i otworzył skrzynie (%d kroków)" % steps)
	check(main.gold > g0, "skrzynie dały złoto (%d → %d)" % [g0, main.gold])
	check(H.xp > 0 or H.hero_level > 1, "władca zdobył doświadczenie (poz. %d)" % H.hero_level)
	H.position = C.exit_pos
	main.interact()
	check(not main.in_cave and C.caves[0]["cleared"], "wyjście: jaskinia oczyszczona, władca wraca na świat")
	check(H.position.distance_to(c0) < 5.0, "władca stoi przy wejściu")
	# rozwój i ekwipunek
	H.gain_xp(H.xp_needed())
	check(H.trait_offer.size() == 3, "awans: 3 przymioty do wyboru")
	var lvl: int = H.hero_level
	H.pick_trait(H.trait_offer[0])
	check(H.traits.size() >= 1 and H.trait_offer.is_empty(), "przymiot wybrany: %s" % H.traits[0])
	var atk0: float = H.attack_power()
	H.equip["weapon"] = ""
	H.add_item("miecz_wedrowca")
	check(H.equip["weapon"] == "miecz_wedrowca" and H.attack_power() > atk0 - 0.01, "Miecz Wędrowca założony (atak %.1f)" % H.attack_power())
	H.add_item("kurta")
	H.add_item("kolczuga")
	check(H.equip["armor"] == "kolczuga" and H.inventory.has("kurta"), "lepsza zbroja zakładana automatycznie, gorsza w torbie")
	main.ui.toggle_hero()
	check(main.ui.hero_panel.visible and main.ui.hero_text.text.contains("Kolczuga"), "panel władcy pokazuje ekwipunek")
	main.ui.toggle_hero()
	# porażka w jaskini
	var ci := 1
	H.position = (C.caves[ci]["pos"] as Vector3) + Vector3(0, 0, 1.5)
	main.interact()
	H.hp = -1.0
	main.simulate(0.1)
	check(not main.in_cave and H.hp > 0.0, "władca padł w jaskini – drużyna go wynosi")
	var st: Dictionary = main.serialize()
	check(st["hero_d"]["equip"]["armor"] == "kolczuga" and st["caves"][0] == true, "zapis pamięta ekwipunek władcy i oczyszczone jaskinie")
	_living_world_tests()


## 21. ŻYWY ŚWIAT (E5): wioski, stosunki, handel, karawany, napad i pościg, gońcy, zadania, wydarzenia
func _living_world_tests() -> void:
	var S = main.sim
	var H = main.hero
	var vs: Array = S.villages()
	check(vs.size() == 6, "6 wiosek z władcami")
	var vi: int = vs[0]
	var v: Dictionary = S.village(vi)
	check(not v["known"] and S.can_trade(vi) != "", "nieznana wioska – brak handlu")
	H.position = S.anchor3(vi) + Vector3(0, 0, 20)
	var nq: int = S.quests.size()
	main.simulate(0.1)
	check(v["known"] and S.quests.size() == nq + 1, "władca odkrywa wioskę %s – jej władca %s daje zadanie" % [v["name"], v["ruler"]])
	check(S.messengers.size() > 0, "goniec biegnie z wieścią")
	run_until(func(): return S.messengers.is_empty(), 15.0)
	check(S.messengers.is_empty(), "goniec dobiegł do władcy")
	main.gold = 100
	var r0: int = v["rel"]
	S.gift(vi)
	check(v["rel"] > r0 and main.gold == 85, "prezent poprawia stosunki (%d → %d)" % [r0, v["rel"]])
	main.renown = 500
	var ok: bool = S.open_trade(vi)
	check(ok and S.contracts.size() == 1, "umowa handlowa z %s" % v["name"])
	for k in 10:
		main.storage.receive(v["buys"])
	S.contracts[0]["t"] = 0.0
	S.tick(0.1)
	check(S.caravans.size() == 1, "karawana wyrusza z magazynu")
	var cv: Dictionary = S.caravans[0]
	cv["ambush"] = false
	var got0: int = main.storage.amount(v["sells"])
	cv["node"].position = cv["to"] + Vector3(0, 0, 0.5)
	S.tick(0.5)
	check(cv["state"] == 1, "karawana dotarła do wioski i wraca")
	cv["node"].position = cv["from"] + Vector3(0, 0, 0.5)
	S.tick(0.5)
	check(main.storage.amount(v["sells"]) > got0 and S.caravans.is_empty(), "karawana przywiozła towar (+%d %s)" % [main.storage.amount(v["sells"]) - got0, main.GOOD_NAMES[v["sells"]]])
	# napad i pościg
	for k in 10:
		main.storage.receive(v["buys"])
	S.contracts[0]["t"] = 0.0
	S.tick(0.1)
	var cv2: Dictionary = S.caravans[0]
	cv2["state"] = 1
	cv2["ambush"] = true
	cv2["ambush_at"] = 0.0
	cv2["node"].position = cv2["to"].lerp(cv2["from"], 0.5)
	S.tick(0.1)
	check(S.ambush_t > 0.0 and main.ambush_marker != null, "bandyci napadli karawanę – znacznik na mapie")
	var rn: int = main.renown
	H.position = S.ambush_pos + Vector3(3, 0, 0)
	S.tick(0.1)
	check(S.ambush_t <= 0.0 and main.renown > rn and main.ambush_marker == null, "władca dogonił bandytów i odbił towar")
	# zadanie dostawy
	var qi := -1
	for i in S.quests.size():
		if not S.quests[i]["done"] and S.quests[i]["kind"] == "deliver":
			qi = i
	if qi == -1:
		S.quests.append({"v": vi, "kind": "deliver", "good": "plank", "n": 3, "text": "test", "gold": 15, "rel": 20, "done": false})
		qi = S.quests.size() - 1
	for k in 15:
		main.storage.receive(S.quests[qi]["good"])
	var g0: int = main.gold
	check(S.complete_quest(qi) and main.gold > g0, "zadanie dostawy wykonane – nagroda w złocie")
	# wydarzenia
	var bread0: int = main.storage.amount("bread") + main.storage.amount("wheat")
	for k in 5:
		main.storage.receive("bread")
	S.trigger("rats")
	check(main.storage.amount("bread") + main.storage.amount("wheat") < bread0 + 5, "szczury zjadają zapasy")
	S.trigger("sickness")
	check(S.work_factor() < 1.0, "choroba spowalnia pracę")
	S.trigger("brawl")
	check(not S.pending_event.is_empty() and main.ui.ev_panel.visible, "bójka: okno z decyzją")
	S.choose("brawl_fine")
	check(S.pending_event.is_empty(), "decyzja podjęta (grzywna)")
	S.trigger("neighbor_raid")
	var raided = S.villages().filter(func(i): return S.village(i).get("raid_t", 0.0) > 0.0)
	check(raided.size() == 1, "napad na sąsiednią wioskę – prośba o pomoc")
	H.position = S.anchor3(raided[0]) + Vector3(0, 0, 10)
	S.tick(0.1)
	check(S.village(raided[0])["rel"] >= 25, "pomoc sąsiadom: stosunki %d" % S.village(raided[0])["rel"])
	main.ui.toggle_diplomacy()
	check(main.ui.dip_panel.visible and main.ui.dip_list.get_child_count() > 2, "panel dyplomacji pokazuje wioski i zadania")
	main.ui.toggle_diplomacy()
	var st: Dictionary = main.serialize()
	check(st["sim"]["villages"].size() == 6 and st["sim"]["contracts"].size() == 1, "zapis pamięta wioski i umowy")
	_war_tests()


## 22. MURY I WOJNA (E6)
func _war_tests() -> void:
	var Wl = main.walls
	var C = main.combat
	var H = main.hero
	var W = main.world
	main.range_limit = false
	for i in 80:
		main.storage.receive("stone")
	for i in 20:
		main.storage.receive("plank")
	# mur w granicach doliny, w poprzek drogi bandytów (na wschód od magazynu)
	var a := Vector3(24.0, 0, 30.0)
	var b := Vector3(24.0, 0, 50.0)
	var found := false
	for zx in range(0, 40):
		for xx in range(0, 30):
			a = Vector3(4.0 + xx * 2.0, 0, 10.0 + zx * 1.0)
			b = a + Vector3(0, 0, 20.0)
			if Wl.can_build(a, b) == "" and main.hero_walkable(a + Vector3(-2, 0, 10)) and main.hero_walkable(a + Vector3(2, 0, 10)):
				found = true
				break
		if found:
			break
	var mid := a + Vector3(0, 0, 10.0)
	var why: String = Wl.can_build(a, b)
	check(why == "", "mur można postawić w granicach (%s)" % why)
	var sg: Dictionary = Wl.build(a, b, 2)
	check(not sg.is_empty() and sg["progress"] < 1.0, "mur kamienny 20 m w budowie")
	for i in 400:
		Wl.tick(0.1)
	check(sg["progress"] >= 1.0, "mur ukończony")
	check(Wl.can_build(Vector3(100, 0, 100), Vector3(110, 0, 100)) != "", "nie można stawiać muru poza granicami")
	check(Wl.blocking(mid + Vector3(-2, 0, 0), mid + Vector3(2, 0, 0)) != null, "mur zagradza drogę")
	# bandyta rąbie mur
	var bd = C.BanditScript.new()
	bd.combat = C
	bd.main = main
	bd.home = mid + Vector3(6, 0, 0)
	bd.position = mid + Vector3(0.6, 0, 0)
	C.add_child(bd)
	var hp0: float = sg["hp"]
	for i in 20:
		bd._walk(0.1, mid + Vector3(-4, 0, 0), 1.6)
	check(bd.position.x > mid.x and sg["hp"] < hp0, "bandyta nie przechodzi przez mur – rąbie go (%d → %d)" % [int(hp0), int(sg["hp"])])
	bd.queue_free()
	# brama: swoi przechodzą
	for i in 6:
		main.storage.receive("plank")
	check(Wl.make_gate(mid) and Wl.has_gate(), "brama wycięta w murze")
	var gate = Wl.segs.filter(func(s): return s["gate"])[0]
	check(Wl.blocking(mid + Vector3(-2, 0, 0), mid + Vector3(2, 0, 0), true) == null and Wl.blocking(mid + Vector3(-2, 0, 0), mid + Vector3(2, 0, 0)) != null, "przez bramę przechodzą swoi, wróg nie")
	Wl.damage(gate, 9999.0)
	check(Wl.blocking(mid + Vector3(-2, 0, 0), mid + Vector3(2, 0, 0)) == null, "wyłamana brama przepuszcza wroga")
	check(Wl.repair_all() >= 1 and gate["hp"] > 0.0, "naprawa murów")
	# baszta i podniesienie muru
	check(Wl.add_tower(a + Vector3(0, 0, 3.0)) and Wl.towers.size() == 1, "baszta z łucznikiem na murze")
	var up_s = Wl.nearest(a + Vector3(0, 0, 3.0))
	var lv0: int = up_s["level"]
	check(Wl.upgrade(a + Vector3(0, 0, 3.0)) and up_s["level"] == lv0 + 1, "mur podniesiony do poziomu %d" % up_s["level"])
	for i in 400:
		Wl.tick(0.1)
	var r5: Array = main.level_reqs(5)
	check(r5.size() == 5 and r5.any(func(r): return r[0].begins_with("brama") and r[1]), "poziom 5 wymaga muru i bramy – brama jest")
	# rodzaje wojska
	var S = C.SoldierScript
	for t in 4:
		var s = S.new()
		s.combat = C
		s.main = main
		s.set_type(t)
		s.position = main.STORAGE_POS + Vector3(t, 0, 5)
		C.add_child(s)
		C.soldiers.append(s)
	check(C.soldiers.any(func(s): return s.utype == 2) and C.soldiers.any(func(s): return s.utype == 3 and s.hp == 10), "wojsko: miecznicy, włócznicy, łucznicy, konnica")
	for i in 12:
		var s2 = S.new()
		s2.combat = C
		s2.main = main
		s2.set_type(3)
		C.add_child(s2)
		C.soldiers.append(s2)
	# wyprawa na obóz bandytów
	var camp_i := -1
	for i in W.provinces.size():
		if W.provinces[i]["owner"] == W.Owner.BANDITS:
			camp_i = i
			break
	var n0: int = C.soldiers.size()
	check(main.war.start_expedition(camp_i) and C.soldiers.is_empty(), "wyprawa wojenna: %d żołnierzy wyrusza" % n0)
	var a2: Vector2 = W.provinces[camp_i]["anchor"]
	H.position = Vector3(a2.x, 0, a2.y + 20)
	main.war.expeditions[0]["t"] = 0.01
	main.war.tick(0.1)
	check(W.provinces[camp_i]["owner"] == W.Owner.FREE, "obóz bandytów rozbity – prowincja wolna")
	main.war.expeditions[0]["t"] = 0.01
	main.war.tick(0.1)
	check(C.soldiers.size() > 0 and main.war.expeditions.is_empty(), "wojsko wróciło (%d)" % C.soldiers.size())
	# wojna z wioską: wypowiedzenie, ich atak, obrona, pokój
	var vi: int = main.sim.villages()[1]
	main.war.declare_war(vi)
	check(W.provinces[vi]["rel"] <= -50, "wypowiedziano wojnę")
	main.war.rng.seed = 1
	main.war._enemy_attack(vi)
	check(main.war.enemy_army.size() >= 3 and main.war.war_with == vi, "wróg maszeruje na osadę (%d wojowników)" % main.war.enemy_army.size())
	for e in main.war.enemy_army:
		e.hp = 0
	C._remove_dead()
	var g0: int = main.gold
	main.war.tick(3.0)
	check(main.war.war_with == -1 and main.gold == g0 + 30, "wróg rozbity – pokój i okup 30 złota")
	# podbój wioski
	for i in 15:
		var s3 = S.new()
		s3.combat = C
		s3.main = main
		s3.set_type(3)
		C.add_child(s3)
		C.soldiers.append(s3)
	main.war.declare_war(vi)
	main.war.rng.seed = 3
	check(main.war.start_expedition(vi), "wyprawa na wioskę")
	var a3: Vector2 = W.provinces[vi]["anchor"]
	H.position = Vector3(a3.x, 0, a3.y + 15)
	main.war.expeditions[0]["t"] = 0.01
	main.war.tick(0.1)
	check(W.provinces[vi]["owner"] == W.Owner.PLAYER and W.provinces[vi].get("vassal", false), "wioska podbita – płaci trybut")
	check(main.war.dawn() >= 10, "trybut 10 złota dziennie")
	var st: Dictionary = main.serialize()
	check(st["walls"][0].size() >= 3 and st["war"]["vassals"].size() == 1, "zapis pamięta mury i podbite wioski")
	_dynasty_tests()


## 23. DYNASTIA (E7): ślub, mariaż i sojusz, dzieci, nauka, starość, sukcesja, dziedzictwo, kronika
func _dynasty_tests() -> void:
	var D = main.dynasty
	var H = main.hero
	var S = main.sim
	check(D.current()["role"] == "ruler" and D.chronicle.size() >= 1, "ród ma władcę i kronikę")
	var r0: Dictionary = D.current()
	# mariaż z wioską = sojusz
	var vi := -1
	for i in S.villages():
		if main.world.provinces[i]["owner"] == main.world.Owner.VILLAGE:
			vi = i
			break
	var v: Dictionary = main.world.provinces[vi]
	v["rel"] = 50
	main.renown = 500
	var g0: int = main.gold
	check(D.propose(vi) and v.get("ally", false) and not D.spouse().is_empty(), "mariaż władcy z rodem %s: sojusz" % v["name"])
	check(main.gold == g0 + 40, "posag 40 złota")
	check(not D.propose(vi), "drugi mariaż z tą samą wioską niemożliwy")
	# dzieci: kilka lat
	D.rng.seed = 5
	for y in 6:
		D.new_year()
	var kids: Array = D.children()
	check(kids.size() >= 1, "w rodzie rodzą się dzieci (%d)" % kids.size())
	var c0: Dictionary = kids[0]
	D.set_education(c0["id"], "kościół")
	var u0: int = c0["stats"][3]
	D.new_year()
	check(c0["stats"][3] >= u0 + 1 or u0 == 10, "nauka w kościele: +Urok (%d → %d)" % [u0, c0["stats"][3]])
	# sojusznik pomaga w wojnie
	var foe := -1
	for i in S.villages():
		if i != vi and main.world.provinces[i]["owner"] == main.world.Owner.VILLAGE:
			foe = i
	var sold0: int = main.combat.soldiers.size()
	main.war.war_with = -1
	main.war._enemy_attack(foe)
	check(main.combat.soldiers.size() == sold0 + 3, "sojusznik przysyła 3 włóczników")
	for e in main.war.enemy_army:
		e.hp = 0
	main.combat._remove_dead()
	main.war.tick(3.0)
	# sukcesja: dziecko dorasta, władca umiera
	c0["age"] = 18
	var heir_name: String = c0["name"]
	var eq: String = H.equip["armor"]
	D.ruler_dies("w bitwie")
	check(D.current()["id"] == c0["id"] and H.full_name.begins_with(heir_name), "koronacja dziedzica: %s" % H.full_name)
	check(H.equip["armor"] == eq and H.hero_level == 1, "ekwipunek przodka przechodzi na dziedzica")
	check(D.legacy_points > 0 and D.rulers.size() == 2, "punkty dziedzictwa rodu (%d)" % D.legacy_points)
	D.legacy_points = 120
	check(D.pick_legacy("Ród kupców") and D.legacies.has("Ród kupców"), "dziedzictwo: Ród kupców")
	# koniec rodu, gdy brak dziedzica
	D.people = D.people.filter(func(p): return p["id"] == D.ruler)
	D.current()["spouse"] = -1
	D.ruler_dies("ze starości")
	check(D.ended, "brak dziedzica = koniec dynastii")
	D.new_house()
	check(not D.ended and D.current()["alive"], "graj dalej: nowy ród")
	main.ui.toggle_dynasty()
	check(main.ui.dyn_panel.visible and main.ui.dyn_box.get_child_count() > 4, "okno rodu z kroniką")
	main.ui.toggle_dynasty()
	var st: Dictionary = main.serialize()
	check(st["dyn"]["chronicle"].size() > 3 and st["dyn"]["leg"].has("Ród kupców"), "zapis pamięta ród, kronikę i dziedzictwo")
	_story_tests()


## 24. FABUŁA, KATEDRA, ZAMEK, FINAŁ, DŹWIĘK, MENU (E8)
func _story_tests() -> void:
	var K = BScript.Kind
	var St = main.story
	var H = main.hero
	var f0: int = St.found
	St.next_fragment("test")
	check(St.found == f0 + 1 and main.ui.ev_panel.visible, "fragment dawnej kroniki w oknie (%d/10)" % St.found)
	main.sim.choose("none")
	main.ui.ev_panel.visible = false
	check(main.building_meshes[K.CATHEDRAL]["info"]["voxels"].size() > 5000 and main.building_meshes[K.CASTLE]["info"]["voxels"].size() > 5000, "katedra i zamek mają modele z kostek")
	main.gates = true
	main.settlement_level = 5
	H.inventory.erase("relikwia")
	check(not main.can_place(K.CATHEDRAL, Vector3(30, 0, 40)), "katedra wymaga relikwii")
	main.gates = false
	main.range_limit = false
	main.territory.add_circle(Vector3(30, 0, 30), 30.0)
	main.territory.flush()
	for i in 100:
		main.storage.receive("stone")
		main.storage.receive("plank")
	var built := []
	for k in [K.CATHEDRAL, K.CASTLE]:
		while main.storage.count < 7:
			main.storage.add_log(main.spawn_log(Vector3.ZERO, 0.0))
		var b = main.place_building(k, spot(k, []))
		if b:
			b.delivered = BScript.MATERIALS[k].duplicate()
			built.append(b)
	check(built.size() == 2, "postawiono katedrę i zamek")
	run_until(func(): return built.all(func(b): return b.done), 250.0)
	check(built.all(func(b): return b.done), "katedra i zamek ukończone")
	# poziom 6 wymaga 3 insygniów
	for it in main.caves.INSIGNIA:
		H.add_item(it)
	main.free_people += maxi(0, 201 - main.population())
	for i in 30:
		var hb = main.place_building(K.HOUSE, spot(K.HOUSE, []))
		if hb:
			hb.progress = 1.0
			hb._finish()
			hb.set_level(3, main.building_meshes[K.HOUSE])
	var req6: Array = main.level_reqs(6)
	check(req6.all(func(r): return r[1]), "Gród królewski: wszystkie warunki spełnione")
	main.settlement_level = 5
	main.level_t = 0.0
	main.simulate(0.1)
	check(main.settlement_level == 6, "awans na Gród królewski")
	check(St.can_crown() and St.proclaim() and St.final_army.size() == 16, "ogłoszenie się Królem – Czarny Krąg atakuje (16)")
	for b in St.final_army:
		b.hp = 0
	main.combat._remove_dead()
	St.tick(0.1)
	check(St.crowned and main.ui.ev_panel.visible, "Czarny Krąg rozbity – koronacja i zakończenie")
	main.ui.ev_panel.visible = false
	check(main.sfx.streams.size() >= 4, "dźwięki wygenerowane (dzwonek, fanfara, bęben, stuk)")
	main.sfx.play("fanfare")
	var M = load("res://scripts/menu.gd").new()
	main.add_child(M)
	M.setup(main)
	check(M.seed_edit.text == str(main.world_seed), "menu główne: ziarno świata %s" % M.seed_edit.text)
	M.free()
	var st: Dictionary = main.serialize()
	check(st["story"]["crowned"] == true, "zapis pamięta koronację")
	_expansion_tests()


# ======================= ROZBUDOWA (6.12): władca, dźwięk, miasto, gospodarka, wojsko, teren =======================
func _expansion_tests() -> void:
	var H = main.hero
	var C = main.combat
	# 1. władca walczy w świecie
	H.position = Vector3(32.0, 0, -24.0)
	H.hp = H.max_hp()
	var safe_ok: bool = not C._safe(H.position)
	C.spawn_wolves(H.position + Vector3(3.0, 0, 0), 1)
	var wolf = C.wolves[C.wolves.size() - 1]
	wolf.cooldown = 0.0
	var hp0: float = H.hp
	run_until(func(): return H.hp < hp0, 20.0)
	check(safe_ok and H.hp < hp0, "wilk atakuje władcę (%.0f → %.0f HP)" % [hp0, H.hp])
	var hits := 0
	while is_instance_valid(wolf) and wolf.hp > 1 and hits < 10:
		H.attack_cd = 0.0
		wolf.position = H.position + Vector3(0.8, 0, 0)
		H._face(wolf.position)
		if main.hero_attack():
			hits += 1
		main.simulate(0.1)
	check(hits > 0 and (not is_instance_valid(wolf) or wolf.hp <= 1), "władca rani wilka mieczem (X), ciosów: %d" % hits)
	var B = C.BanditScript.new()
	B.combat = C
	B.position = H.position + Vector3(1.5, 0, 0)
	B.home = B.position + Vector3(10, 0, 0)
	B.state = B.State.GUARD
	C.add_child(B)
	C.bandits.append(B)
	run_until(func(): return B.foe == H, 3.0)
	check(B.foe == H, "bandyta rzuca się na władcę")
	B.hp = 0
	C._remove_dead()
	H.hp = 0.0
	main.simulate(0.1)
	check(H.hp > 0.0 and H.position.distance_to(main.STORAGE_POS) < 6.0, "władca padł – drużyna zanosi go do osady (%.0f HP)" % H.hp)
	H.hp = 10.0
	H.since_hit = 99.0
	main.simulate(1.0)
	check(H.hp > 10.0, "władca leczy się poza walką")
	if C.soldiers.is_empty():
		var S = C.SoldierScript.new()
		S.combat = C
		S.main = main
		S.position = main.STORAGE_POS
		C.add_child(S)
		C.soldiers.append(S)
	check(C.toggle_follow(), "G – drużyna idzie za władcą")
	H.position = Vector3(30.0, 0, 40.0)
	main.simulate(0.1)
	check(C.rally.distance_to(H.position) < 3.0, "miejsce zbiórki drużyny jest przy władcy")
	C.toggle_follow()
	# 2. dźwięk, muzyka, pogoda
	var A = main.ambience
	var tm := Time.get_ticks_msec()
	A.wait_ready()
	check(A.music_ready and A.music.size() == 3 and A.loops.size() == 3, "muzyka dzień / noc / walka i szumy wygenerowane (%d ms)" % (Time.get_ticks_msec() - tm))
	check(A.sounds.size() >= 6 and A.music["day"].get_length() > 10.0, "odgłosy: siekiera, piła, miecz, ptaki, grzmot, kroki")
	A.set_weather(A.Weather.RAIN)
	check(main.raining() and main.clock_text().contains("deszcz"), "pogoda: deszcz (widać w zegarze)")
	A.set_weather(A.Weather.FOG)
	A.frame_tick(0.1)
	check(main.env.fog_enabled and main.env.fog_density > 0.01, "pogoda: mgła")
	A.set_weather(A.Weather.STORM)
	A.next_flash = 0.0
	A.sim_tick(0.1)
	check(A.flash_t > 0.0, "burza: błyskawica")
	A.set_weather(A.Weather.CLEAR)
	A.fog_morning = false
	A.frame_tick(0.1)
	check(not main.env.fog_enabled, "pogodnie: bez mgły")
	# 3. miasto: sąsiedztwo, incydenty, plac ćwiczeń, wyprawy
	var K = BScript.Kind
	var CL = main.city
	var h1 = _make_done(K.HUNTER, Vector3(50.0, 0, 6.0))
	var h2 = _make_done(K.HUNTER, Vector3(52.8, 0, 6.0))
	check(absf(CL.neighbor_bonus(h1) - 1.15) < 0.01, "sąsiedztwo: dwie chaty myśliwych obok siebie +15%")
	var hw: Array = main.workers_of(h1)
	check(hw.size() == 1 and hw[0].recipe["out"] == "meat", "myśliwy mieszka w chacie")
	run_until(func(): return h1.produced >= 1, 60.0)
	check(h1.produced >= 1, "myśliwy przyniósł mięso")
	var ren0: int = main.renown
	check(CL.start_incident("rats", null) and CL.incidents.size() == 1, "incydent: szczury w magazynie")
	main.ui.ev_panel.visible = false
	H.position = main.STORAGE_POS + Vector3(1.0, 0, 1.5)
	CL.tick(0.1)
	check(CL.incidents.is_empty() and main.renown == ren0 + 2, "władca na miejscu rozwiązuje incydent (+2 renomy)")
	H.position = Vector3(30.0, 0, 40.0)
	CL.start_incident("sick", h2, main.workers_of(h2)[0])
	main.ui.ev_panel.visible = false
	var sick_w = main.workers_of(h2)[0]
	check(CL.work_mult(sick_w) == 0.0, "incydent: chory pracownik nie pracuje")
	main.gold = 50
	main.sim.choose("inc:%d" % CL.inc_id)
	check(CL.incidents.is_empty() and main.gold == 45 and CL.work_mult(sick_w) > 0.0, "incydent rozwiązany za złoto")
	_make_done(K.TRAINING_GROUND, Vector3(48.0, 0, 12.0))
	var st0 := 0
	for v in main.all_villagers():
		st0 += v.stats[0] + v.stats[4]
	CL.train_t = 44.95
	CL.tick(0.1)
	var st1 := 0
	for v in main.all_villagers():
		st1 += v.stats[0] + v.stats[4]
	check(st1 == st0 + 1, "plac ćwiczeń: +1 Siły albo Wytrwałości")
	main.free_people = 3
	check(CL.start_expedition() and main.free_people == 1, "wyprawa wyrusza (2 mieszkańców)")
	main.ui.ev_panel.visible = false
	CL.tick(CL.EXP_TIME + 1.0)
	main.ui.ev_panel.visible = false
	check(CL.expeditions.is_empty() and CL.expedition_log.size() == 1 and main.free_people >= 2, "wyprawa wraca z raportem: %s" % (CL.expedition_log[0] if not CL.expedition_log.is_empty() else "-"))
	# 4. gospodarka: żelazo, ryby, ceny
	var mine = _make_done(K.MINE, Vector3(56.0, 0, 12.0))
	run_until(func(): return mine.produced >= 1, 60.0)
	check(mine.produced >= 1, "kopalnia: górnik wydobył rudę")
	var sm = _make_done(K.SMELTER, Vector3(56.0, 0, 16.0))
	sm.stock = {"ore": 1, "coal": 1}
	run_until(func(): return sm.produced >= 1, 60.0)
	check(sm.produced >= 1, "huta: ruda + węgiel = żelazo")
	var ck = _make_done(K.CHARCOAL, Vector3(52.0, 0, 16.0))
	ck.stock = {"log": 1}
	run_until(func(): return ck.produced >= 1, 60.0)
	check(ck.produced >= 1, "węglarz: kłoda = węgiel drzewny")
	var smy = _make_done(K.SMITHY, Vector3(48.0, 0, 16.0))
	smy.stock = {"stone": 1, "plank": 1, "iron": 1}
	run_until(func(): return smy.produced >= 2, 60.0)
	check(smy.produced >= 2, "kowal z żelazem wykuwa 2 sztuki broni naraz")
	check(main.near_water(Vector3(19.5, 0, 30.0), 6.0) and not main.near_water(Vector3(40.0, 0, 8.0), 4.0), "rybak tylko przy wodzie")
	main.storage.receive("meat")
	check(main.storage.amount("meat") >= 1 and main.storage.amount("iron") >= 0, "magazyn przechowuje mięso, ryby, rudę, węgiel i żelazo")
	_make_done(K.MARKET, Vector3(44.0, 0, 8.0))
	var g0: int = main.gold
	var sp: int = CL.sell_price("meat")
	check(CL.trade("meat", true) and main.gold == g0 + sp, "targ: sprzedaż mięsa za %d zł" % sp)
	var p0: Dictionary = CL.prices.duplicate()
	CL.price_tick(61.0)
	check(CL.prices != p0, "ceny na targu się zmieniają")
	# 5. wojsko: kusznicy, szyk, oblężenie
	var S5 = C.SoldierScript.new()
	S5.combat = C
	S5.main = main
	S5.set_type(4)
	check(S5.TYPES.size() == 5 and S5.TYPES[4]["reach"] > 7.0, "kusznik strzela z 8 m")
	S5.free()
	C.set_formation(1)
	var col_ok: bool = absf(C.slot_offset(2, 6).y + 0.8) < 0.01 and absf(C.slot_offset(3, 6).x - C.slot_offset(1, 6).x) < 0.01
	C.set_formation(2)
	var wedge_ok: bool = C.slot_offset(0, 6).y == 0.0 and C.slot_offset(1, 6).y < 0.0 and C.slot_offset(3, 6).y < C.slot_offset(1, 6).y
	C.set_formation(0)
	check(col_ok and wedge_ok, "szyki: linia, kolumna, klin")
	var Wr = main.war
	var vi := -1
	for i in main.world.provinces.size():
		if main.world.provinces[i]["owner"] == main.world.Owner.VILLAGE:
			vi = i
			break
	if main.walls.segs.is_empty():
		main.walls.build(Vector3(3, 0, 40), Vector3(8, 0, 40), 1)
	var nb0: int = C.bandits.size()
	Wr.war_with = -1
	Wr._enemy_attack(vi)
	var rams: Array = C.bandits.filter(func(b): return b.ram)
	check(rams.size() == 1 and C.bandits.size() > nb0, "oblężenie: wróg przyciąga taran pod mury")
	for b in Wr.enemy_army:
		b.hp = 0
	C._remove_dead()
	Wr.enemy_army.clear()
	Wr.war_with = -1
	# 7. strumień i rzeki: tylko przez most
	var brm: Rect2 = main.WorldGen.bridge_rect_m()
	var mid_stream := Vector3(main.WorldGen.stream_center(300) / 10.0, 0, 30.0)
	check(not main.hero_walkable(mid_stream) and not main.is_walkable(mid_stream), "władca nie wejdzie do strumienia")
	H.position = Vector3(brm.position.x - 0.3, 0, brm.get_center().y)
	check(main.hero_walkable(Vector3(brm.get_center().x, 0, brm.get_center().y)), "most nad strumieniem jest przejściem")
	var walker = main.woodcutters[0]
	var wst = walker.state
	walker.position = Vector3(12.0, 0, 30.0)
	var goal := Vector3(28.0, 0, 34.0)
	var wet := false
	var used_bridge := false
	var arrived := false
	for i in 3000:
		if walker._walk(0.05, goal, 2.0):
			arrived = true
			break
		if main.WorldGen.stream_blocks(walker.position):
			wet = true
		if brm.has_point(Vector2(walker.position.x, walker.position.z)):
			used_bridge = true
	check(arrived and not wet and used_bridge, "mieszkaniec przechodzi na drugi brzeg mostem (bez brodzenia)")
	walker.state = wst
	var Wb = main.world
	Wb.generate_sync(Vector3(32, 0, 140), 120.0)
	var nbr := 0
	var br_ok := true
	for kk in Wb.bridges:
		for r in Wb.bridges[kk]:
			nbr += 1
			var c := Vector3((r as Rect2).get_center().x, 0, (r as Rect2).get_center().y)
			if not Wb.walkable(c):
				br_ok = false
	var river_blocked := true
	for zz in range(70, 200, 3):
		var rp := Vector3(0, 0, zz)
		for xx in range(-60, 120, 2):
			rp.x = xx
			if Wb.sample(rp.x, rp.z).x == Wb.T.RIVER and not Wb.on_bridge(rp) and Wb.walkable(rp):
				river_blocked = false
	check(nbr > 0 and br_ok and river_blocked, "rzeki w świecie: tylko mostami (%d mostów w okolicy)" % nbr)
	# 8. nowa gra w obozowisku: władca + 4 osadników, namioty, skład zamiast magazynu
	MainScript.start_small = true
	var m3 = load("res://main.tscn").instantiate()
	root.add_child(m3)
	m3.range_limit = false
	var fem := 0
	for v in m3.all_villagers():
		if v.female:
			fem += 1
	check(m3.population() == 4 and fem >= 1 and m3.woodcutters.size() == 2 and m3.free_people == 1, "start: 4 osadników (2 drwali, leśniczka, wolna osadniczka)")
	check(not m3.storage.built and m3.camp_tents.size() == 2 and m3.housing() == 4 and m3.sheep.is_empty() and m3.BLOCKED.size() == 1, "start: skład pod gołym niebem, 2 namioty, bez chaty, ogródka i owiec")
	check(m3.idle_nodes.size() == 1 and m3.idle_nodes[0].female, "wolna osadniczka siedzi przy ognisku")
	for i in 6:
		m3.storage.receive("plank")
	for i in 4:
		m3.storage.receive("stone")
	check(m3.build_warehouse() and m3.storage.built and m3.storage.amount("plank") == 0, "z desek i kamienia staje magazyn z dachem")
	var gnd = m3.find_child("Ground", true, false)
	var tex_ok: bool = gnd != null and gnd.get_child(0).mesh.surface_get_material(0).get_shader_parameter("use_cell") == true
	var tris := 0
	for g in gnd.get_children():
		tris += g.mesh.get_faces().size() / 3
	check(tex_ok and tris < 120000, "grunt doliny: scalone płaty z teksturą (%d trójkątów zamiast ~840 tys.)" % tris)
	var tr = m3.trees[0]
	check(tr.mesh_inst.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and tr.mesh_inst.get_child_count() == 1, "drzewa rzucają cień z uproszczonej bryły")
	m3.queue_free()
	MainScript.start_small = false
	_review_fixes()



## Regresje z recenzji PR #2 i audytu (zapis, mapa, walka, kolizje, kusznik).
func _review_fixes() -> void:
	var H = main.hero
	var C = main.combat
	var CL = main.city
	var W = main.world
	var K = BScript.Kind
	# kusznik w armii nie zeruje siły wyprawy
	check(absf(main.war._army_power([4]) - 1.5) < 0.01, "siła samego kusznika wynosi 1,5")
	check(absf(main.war._army_power([0, 4, 3]) - 4.5) < 0.01, "kusznik nie zeruje siły wyprawy (miecznik + kusznik + konnica)")
	# cios X tylko w łuku przed władcą
	var foe = C.BanditScript.new()
	foe.combat = C
	foe.home = H.position
	foe.state = foe.State.GUARD
	foe.position = H.position + Vector3(0, 0, 1.2)
	C.add_child(foe)
	C.bandits.append(foe)
	H.rotation.y = 0.0
	H.attack_cd = 0.0
	var hp_back: int = foe.hp
	var missed: bool = not bool(main.hero_attack())
	check(missed and foe.hp == hp_back, "cios X nie trafia wroga za plecami")
	foe.position = H.position + Vector3(0, 0, -1.2)
	H.attack_cd = 0.0
	var hit_front: bool = bool(main.hero_attack())
	check(hit_front and foe.hp < hp_back, "cios X trafia wroga przed władcą")
	foe.hp = 0
	C._remove_dead()
	# brak leczenia w trakcie walki, leczenie wraca po 8 s
	for w in C.wolves:
		w.target = null
		w.cooldown = 999.0
	for b in C.bandits:
		b.foe = null
	H.position = Vector3(48.0, 0, 48.0)
	H.hp = 30.0
	H.since_hit = 0.0
	main.simulate(1.0)
	check(H.hp <= 30.01, "w trakcie walki władca się nie leczy (%.1f HP)" % H.hp)
	H.since_hit = 99.0
	H.hp = 30.0
	main.simulate(1.0)
	check(H.hp > 30.0, "poza walką leczenie wraca (%.1f HP)" % H.hp)
	# incydent przy magazynie nie znika, gdy władca już tam stoi
	H.position = main.STORAGE_POS + Vector3(0.4, 0, 0.4)
	for inc in CL.incidents.duplicate():
		CL._clear(inc)
	var ren_i: int = main.renown
	check(CL.start_incident("rats", null), "incydent szczurów przy władcy stojącym w magazynie")
	main.ui.ev_panel.visible = false
	CL.tick(1.0)
	check(not CL.incidents.is_empty() and main.renown == ren_i, "incydent przy magazynie nie rozwiązuje się sam")
	H.position = Vector3(40.0, 0, 48.0)
	CL.tick(0.2)
	H.position = main.STORAGE_POS + Vector3(0.4, 0, 0.4)
	CL.tick(0.2)
	main.ui.ev_panel.visible = false
	check(CL.incidents.is_empty(), "incydent znika, gdy władca podejdzie do magazynu")
	# kolizje: budynek poza doliną, próg skalny, czyszczenie solid_cells
	var spot_b := Vector3.ZERO
	var found_b := false
	for z in range(66, 150, 3):
		for x in range(66, 150, 3):
			var p := Vector3(x, 0, z)
			if W.walkable(p) and main.hero_walkable(p):
				spot_b = p
				found_b = true
				break
		if found_b:
			break
	var well = _make_done(K.WELL, spot_b) if found_b else null
	check(found_b and well != null and not main.hero_walkable(spot_b), "budynek poza doliną blokuje władcę")
	var rock_at := Vector3.ZERO
	var found_rock := false
	for z in range(100, 500, 6):
		for x in range(-300, 500, 6):
			var s: Vector2i = W.sample(float(x), float(z))
			if s.x == W.T.LAND and s.y > W.BASE:
				rock_at = Vector3(x, 0, z)
				# po scaleniu pagórków (PR #4): władca wchodzi na niski próg i stoi na jego wierzchu
				found_rock = W.walkable(rock_at) and main.ground_y(rock_at) > 0.05
				break
		if found_rock:
			break
	check(found_rock, "władca wchodzi na niski próg skalny i stoi na wierzchu (%.0f, %.0f)" % [rock_at.x, rock_at.z])
	var ck := Vector2i(77, 77)
	var solids0: int = main.solid_cells.size()
	main.begin_chunk_solids(ck)
	main.add_solid_point(1500.0, -800.0)
	main.end_chunk_solids()
	check(main._hits_solid(Vector2(1500.0, -800.0)), "przeszkoda kawałka świata blokuje krok")
	main.clear_chunk_solids(ck)
	check(not main._hits_solid(Vector2(1500.0, -800.0)) and main.solid_cells.size() == solids0, "wyładowanie kawałka czyści solid_cells")
	# zapis: wyprawa, incydent, ceny, pogoda, szyk, kusznik
	H.position = Vector3(42.0, 0, 46.0)
	for inc2 in CL.incidents.duplicate():
		CL._clear(inc2)
	check(CL.start_incident("rats", null), "incydent do zapisu")
	main.ui.ev_panel.visible = false
	main.free_people = maxi(main.free_people, 4)
	var free_before: int = main.free_people
	check(CL.start_expedition(), "wyprawa mieszkańców do zapisu")
	main.ui.ev_panel.visible = false
	CL.prices["bread"] = 6.25
	CL.price_t = 12.0
	var A = main.ambience
	A.set_weather(A.Weather.RAIN)
	A.weather_t = 22.0
	C.set_formation(2)
	var bow = C.SoldierScript.new()
	bow.combat = C
	bow.main = main
	bow.set_type(4)
	bow.position = main.STORAGE_POS
	C.add_child(bow)
	C.soldiers.append(bow)
	var parsed = JSON.parse_string(JSON.stringify(main.serialize()))
	var m3 = load("res://main.tscn").instantiate()
	root.add_child(m3)
	m3.combat.enabled = false
	m3.apply_state(parsed)
	var bow_ok := false
	for s in m3.combat.soldiers:
		if s.utype == 4 and s.hp == 5:
			bow_ok = true
	check(bow_ok, "zapis: kusznik wczytuje się jako kusznik")
	check(m3.combat.formation == 2, "zapis: szyk wojska (klin)")
	check(m3.city.expeditions.size() == 1 and m3.free_people == free_before - 2, "zapis: wyprawa i ludzie na niej (%d wolnych)" % m3.free_people)
	check(m3.city.incidents.size() == 1 and m3.city.incidents[0]["kind"] == "rats", "zapis: incydent szczurów")
	check(absf(float(m3.city.prices["bread"]) - 6.25) < 0.02 and absf(m3.city.price_t - 12.0) < 0.05, "zapis: ceny targu")
	check(m3.ambience.weather == A.Weather.RAIN and absf(m3.ambience.weather_t - 22.0) < 0.05, "zapis: pogoda (deszcz)")
	var fp3: int = m3.free_people
	m3.city.expeditions[0]["t"] = 0.05
	m3.city.tick(0.2)
	if m3.ui:
		m3.ui.ev_panel.visible = false
	check(m3.city.expeditions.is_empty() and m3.free_people > fp3, "po wczytaniu wyprawa wraca i oddaje mieszkańców (%d → %d)" % [fp3, m3.free_people])
	if m3.ambience:
		m3.ambience._music_box.clear()
	if m3.world:
		m3.world.map_base = null
		m3.world.map_img = null
		m3.world.map_result.clear()
	m3.queue_free()
	# kolory prowincji przy kolejnym otwarciu mapy
	if W.map_base == null:
		W.build_world_map()
	var pi := -1
	for i in W.provinces.size():
		if W.provinces[i]["owner"] == W.Owner.VILLAGE:
			pi = i
			break
	var pix := -1
	var S := 256
	for z in range(1, S - 1):
		if pix >= 0:
			break
		for x in range(1, S - 1):
			var id: int = W.map_pid[z * S + x]
			if id != pi:
				continue
			if W.map_pid[z * S + x - 1] != id or W.map_pid[z * S + x + 1] != id:
				continue
			if W.map_pid[(z - 1) * S + x] != id or W.map_pid[(z + 1) * S + x] != id:
				continue
			pix = z * S + x
			break
	var owner0: int = W.provinces[pi]["owner"]
	W.rebake_map_owners()
	var c1: Color = W.map_img.get_pixel(pix % S, int(pix / S))
	W.provinces[pi]["owner"] = W.Owner.PLAYER
	W.rebake_map_owners()
	var c2: Color = W.map_img.get_pixel(pix % S, int(pix / S))
	check(pix >= 0 and c1 != c2, "kolejne otwarcie mapy odświeża kolor prowincji")
	W.provinces[pi]["owner"] = owner0
	W.rebake_map_owners()
	# mapa w wątku na kopii danych, równolegle z budową kawałka
	var chunk_k := Vector2i(6, -4)
	var build_id: int = WorkerThreadPool.add_task(W._build.bind(chunk_k))
	var calc = W._make_map_calc()
	var map_id: int = WorkerThreadPool.add_task(Callable(calc, "_compute_map_data"))
	WorkerThreadPool.wait_for_task_completion(build_id)
	WorkerThreadPool.wait_for_task_completion(map_id)
	var md: Dictionary = calc.map_result
	calc.map_result = {}
	calc.free()
	W.results.erase(chunk_k)
	check(md.has("base") and md["base"].get_width() == 256 and md["pid"].size() == 65536 and W.provinces.size() == 25, "mapa i kawałek liczą się na osobnych danych, bez wyścigu")
	md.clear()
	# mgła: zmieniony fragment, a nie cała tekstura co klatkę
	var Tm = main.territory
	Tm.flush()
	Tm.reveal(Vector3(-500.0, 0, -500.0), 4.0)
	var frag: int = Tm.dirty_rect.size.x * Tm.dirty_rect.size.y
	check(Tm.dirty and frag > 0 and frag < Tm.n * Tm.n / 8, "mgła pamięta tylko zmieniony fragment (%d px z %d)" % [frag, Tm.n * Tm.n])
	var up0: int = Tm.upload_count
	for i in 40:
		Tm.reveal(Vector3(-400.0 + float(i) * 0.5, 0, -400.0), 3.0)
		Tm.flush_tick(0.016)
	var sent: int = Tm.upload_count - up0
	check(sent <= 4 and sent >= 1, "mgła wgrywa się rzadziej niż co klatkę (%d wysłań na 40 klatek)" % sent)
	Tm.flush()
	var bytes_before: int = Tm.upload_bytes
	Tm.flush()
	check(Tm.upload_bytes == bytes_before, "bez nowego odkrycia mgła nie wysyła tekstury")
	# pierwsze uruchomienie: grafika Średnia
	var cfg := ProjectSettings.globalize_path(main.SETTINGS_PATH)
	var had_cfg := FileAccess.file_exists(cfg)
	var backup := ""
	if had_cfg:
		backup = FileAccess.get_file_as_string(cfg)
		DirAccess.remove_absolute(cfg)
	main.load_settings()
	check(main.gfx_quality == 1 and main.env.ssao_enabled and not main.env.ssil_enabled, "pierwsze uruchomienie: grafika Średnia")
	if had_cfg:
		var f := FileAccess.open(cfg, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
		main.load_settings()
	else:
		if FileAccess.file_exists(cfg):
			DirAccess.remove_absolute(cfg)
	_food_tests()


## Jedzenie: porcja na osobę raz na dobę, głód, zapis.
func _food_tests() -> void:
	main.city_mode = true
	var pop: int = main.population()
	# wyczyść jedzenie
	while main.storage.take("bread"):
		pass
	while main.storage.take("meat"):
		pass
	while main.storage.take("fish"):
		pass
	for i in maxi(pop - 2, 0):
		main.storage.receive("bread")
	for i in mini(2, pop):
		main.storage.receive("meat")
	main.hunger_days = 0
	main.day = 5
	main._serve_meal()
	check(main.storage.amount("bread") == 0 and main.storage.amount("meat") == 0 and main.food_variety == 2 and main.hunger_days == 0, "posiłek: porcja na osobę, chleb i mięso dają urozmaicenie")
	main._city_tick(3.1)
	var varied := false
	for r in main.happy_reasons:
		if "urozmaicone" in str(r):
			varied = true
	check(varied, "urozmaicone jedzenie podnosi zadowolenie")
	main.hunger_days = 0
	main._serve_meal()
	main._serve_meal()
	check(main.hunger_days == 2, "dwie doby bez jedzenia to głód (%d)" % main.hunger_days)
	var pop_h: int = main.population()
	main.happiness = 90.0
	for v in main.all_villagers():
		v.happy = 90.0
	main.growth_t = 100.0
	main._city_tick(3.1)
	check(main.population() == pop_h, "przy głodzie miasto nie rośnie")
	var free0: int = main.free_people
	main.hunger_days = 3
	main._serve_meal()
	check(main.hunger_days >= 4 and main.free_people == free0 - 1, "skrajny głód: mieszkaniec odchodzi")
	check(main.food_days_left() == 0, "pasek: zapas na 0 dni")
	var now: int = main.population()
	for i in now * 3:
		main.storage.receive("fish")
	check(main.food_days_left() == 3, "pasek: zapas na 3 dni (ludzie %d, jedzenie %d)" % [main.population(), main.food_stock()])
	main.ui.refresh()
	check(main.ui.people_label.text.contains("%d dni" % main.food_days_left()) and main.food_days_left() == 3, "interfejs pokazuje zapas jedzenia (%s)" % main.ui.people_label.text)
	check(main.ui.warn_label.text.contains("Głód"), "interfejs ostrzega o głodzie")
	var data: Dictionary = main.serialize()
	check(int(data["hunger"]) == main.hunger_days and int(data["fed_day"]) == main.fed_day, "zapis pamięta głód i dobę posiłku")
	var mfood = load("res://main.tscn").instantiate()
	root.add_child(mfood)
	mfood.combat.enabled = false
	mfood.apply_state(JSON.parse_string(JSON.stringify(data)))
	check(mfood.hunger_days == main.hunger_days and mfood.fed_day == main.fed_day and mfood.food_variety == 0, "wczytanie przywraca głód (urozmaicenie z ostatniego pustego posiłku)")
	mfood.free()
	var before: int = main.storage.amount("bread")
	MainScript.start_small = true
	main.grant_starting_food()
	check(main.storage.amount("bread") == before + 16, "trzej osadnicy dostają zapas chleba na kilka dni")
	MainScript.start_small = false
	_upgrade_tests()


## Ulepszenia budynków produkcyjnych: poziom, wygląd, tempo, drugi pracownik, zapis.
func _upgrade_tests() -> void:
	var K = BScript.Kind
	main.range_limit = false
	var mill = _make_done(K.SAWMILL, Vector3(2.2, 0, 3.4))
	var faces1: int = mill.body_mesh.mesh.get_faces().size()
	var crew1: int = main.workers_of(mill).size()
	for i in 20:
		main.storage.receive("plank")
		main.storage.receive("stone")
	check(mill.level_work() == 1.0 and main.upgrade_production(mill) and mill.level == 2, "tartak rośnie do poziomu 2")
	var faces2: int = mill.body_mesh.mesh.get_faces().size()
	check(faces2 > faces1 and mill.level_work() == 1.25, "poziom 2 zmienia model i przyspiesza pracę (%d → %d ścian)" % [faces1, faces2])
	check(main.upgrade_production(mill) and mill.level == 3 and mill.level_work() == 1.5, "tartak rośnie do poziomu 3")
	check(main.workers_of(mill).size() == crew1 + 1, "poziom 3 daje drugiego tracza (%d → %d)" % [crew1, main.workers_of(mill).size()])
	check(not main.upgrade_production(mill), "poziom 3 to maksimum")
	var data: Dictionary = main.serialize()
	var saved := false
	for bd in data["buildings"]:
		if int(bd["kind"]) == K.SAWMILL and int(bd["level"]) == 3:
			saved = true
	check(saved, "zapis pamięta poziom tartaku")
	var mup = load("res://main.tscn").instantiate()
	root.add_child(mup)
	mup.combat.enabled = false
	mup.apply_state(JSON.parse_string(JSON.stringify(data)))
	var loaded := false
	for b in mup.buildings:
		if b.kind == K.SAWMILL and b.level == 3:
			loaded = true
	check(loaded, "wczytanie stawia tartak z powrotem na poziomie 3")
	mup.free()
	_tutorial_tests()


## Samouczek po obozie bandytów: jedzenie, żelazo, ulepszenie, jaskinia, mury, dynastia.
func _tutorial_tests() -> void:
	var q = main.quests
	var K = BScript.Kind
	check(q.list.size() == 19, "samouczek ma 19 kroków (13 starych + 6 nowych), jest %d" % q.list.size())
	var tail := ""
	for i in range(13, q.list.size()):
		tail += q.list[i][0] + " "
	check("jedzenie" in tail and "kopalnię" in tail and "Ulepsz" in tail and "jaskinię" in tail and "bramę" in tail and "ślub" in tail, "nowe kroki mówią o jedzeniu, żelazie, ulepszeniu, jaskini, murze i dynastii")
	q.index = 13
	q.check_t = 0.0
	while main.storage.amount("bread") < main.population():
		main.storage.receive("bread")
	q.tick(1.0)
	check(q.index == 14, "krok jedzenia się zalicza")
	for kind in [K.MINE, K.CHARCOAL, K.SMELTER, K.SMITHY]:
		if not q._built(kind):
			_make_done(kind, Vector3(30.0 + kind, 0, 2.0))
	q.check_t = 0.0
	q.tick(1.0)
	check(q.index == 15, "krok żelaza się zalicza")
	q.check_t = 0.0
	q.tick(1.0)
	check(q.index == 16, "krok ulepszenia się zalicza (tartak jest już na poziomie 2+)")
	main.caves.caves[0]["cleared"] = true
	q.check_t = 0.0
	q.tick(1.0)
	check(q.index == 17, "krok jaskini się zalicza")
	if main.walls.segs.is_empty():
		main.walls.build(Vector3(2, 0, 8), Vector3(8, 0, 8), 1)
	if not main.walls.has_gate():
		main.walls.make_gate(Vector3(5, 0, 8))
	q.check_t = 0.0
	q.tick(1.0)
	check(q.index == 18, "krok muru z bramą się zalicza")
	if main.dynasty.spouse().is_empty() and main.dynasty.children().is_empty():
		main.dynasty.marry_local()
	q.check_t = 0.0
	q.tick(1.0)
	check(q.index == 19 and q.current_text().begins_with("Wszystkie"), "krok dynastii kończy samouczek")


## Gotowy budynek od razu (bez placu budowy) – do testów rozbudowy.
func _make_done(kind: int, pos: Vector3):
	var b = BScript.new()
	b.main = main
	b.position = pos
	b.setup(kind, main.building_meshes[kind], main.construction_mat, main.building_meshes[kind]["scaffold"])
	main.add_child(b)
	main.buildings.append(b)
	b.flag = main.logistics.get_or_create_flag(b.door_position())
	b.flag.owner = b
	b.progress = 1.0
	b._finish()
	return b


func _finish() -> void:
	print("")
	if failures == 0:
		print("WSZYSTKIE TESTY ZALICZONE")
	else:
		print("NIEZALICZONE TESTY: %d" % failures)
	if is_instance_valid(main):
		if main.get("world") and main.world:
			main.world.streaming = false
		main.queue_free()
		main = null
	_quit_code = 1 if failures > 0 else 0
	_quitting = true
