extends SceneTree
const MainScript = preload("res://scripts/main.gd")
## Robi zrzuty ekranu sceny (podgląd bez otwierania edytora).
## godot --path . -s res://tests/screenshot.gd -- <sekundy_symulacji> <zoom> <plik.png>

var main: Node
var frame := 0
var sim_seconds := 20.0
var zoom := 14.0
var out_path := "user://shot.png"
var follow := false
var build := false
var build_seconds := 0.0
var village := false
var cam_pos := Vector3(6.5, 0, 19.0)
var args_cam := Vector3.ZERO


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		sim_seconds = float(args[0])
	if args.size() > 1:
		zoom = float(args[1])
	if args.size() > 2:
		out_path = args[2]
	if args.size() > 3:
		follow = args[3] == "follow"
		build = args[3] == "build" or args[3] == "village"
		village = args[3] == "village"
	if args.size() > 4:
		build_seconds = float(args[4])
	if args.size() > 6:
		args_cam = Vector3(float(args[5]), 0, float(args[6]))
	MainScript.show_menu = OS.get_cmdline_user_args().has("menu")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		var t := 0.0
		while t < sim_seconds:
			main.simulate(0.05)
			t += 0.05
		if build:
			while main.storage.count < 10:
				main.simulate(0.1)
			main.place_building(0, Vector3(4.5, 0, 22.5))
			var mill = main.place_building(1, Vector3(4.6, 0, 16.0))
			if village:
				main.logistics.build_road(mill.flag.pos, main.storage_flag.pos)
				var h = main.place_building(2, Vector3(9.5, 0, 26.0))
				var w = main.place_building(3, Vector3(14.0, 0, 25.0))
				main.logistics.build_road(main.storage_flag.pos, h.flag.pos)
				main.logistics.build_road(Vector3(16.5, 0, 26.2), w.flag.pos)
				cam_pos = Vector3(11.0, 0, 21.5)
			var tb := 0.0
			while tb < build_seconds:
				main.simulate(0.05)
				tb += 0.05
		if OS.get_cmdline_user_args().has("ludzie"):
			main._city_tick(3.1)
			main.ui.toggle_people()
		if OS.get_cmdline_user_args().has("odkryj"):
			main.territory.reveal(Vector3(32, 0, 32), 60.0)
			main.territory.flush()
		if OS.get_cmdline_user_args().has("zmierzch"):
			main.day_time = 0.79
			main._apply_daylight()
		if OS.get_cmdline_user_args().has("ui"):
			main.ui.show_info(main.storage)
			main.notify("Ukończono: Tartak", Color(0.75, 0.95, 0.65))
			main.notify("Granice królestwa się poszerzyły!", Color(0.95, 0.85, 0.40))
			main.ui.refresh()
		if OS.get_cmdline_user_args().has("e2"):
			var B2 = main.BuildingScript
			var kinds := [B2.Kind.CHAPEL, B2.Kind.TAVERN, B2.Kind.MARKET, B2.Kind.MINT, B2.Kind.CHURCH, B2.Kind.TOWN_HALL, B2.Kind.STABLE, B2.Kind.SCHOOL]
			for i in kinds.size():
				var bd2 = B2.new()
				bd2.main = main
				bd2.position = Vector3(3.5 + (i % 4) * 4.6, 0, 31.0 + (i / 4) * 5.5)
				for tr in main.trees.duplicate():
					if tr.position.distance_to(bd2.position) < 3.0:
						main.trees.erase(tr)
						tr.queue_free()
				bd2.setup(kinds[i], main.building_meshes[kinds[i]], main.construction_mat, main.building_meshes[kinds[i]]["scaffold"])
				main.add_child(bd2)
				main.buildings.append(bd2)
				bd2.progress = 1.0
				bd2._finish()
			main.hero.set_mounted(true)
			main.hero.position = Vector3(12.0, 0, 28.6)
			main.hero.rotation.y = PI * 0.75
			main.territory.reveal(Vector3(11, 0, 34), 12.0)
			main.territory.flush()
		if OS.get_cmdline_user_args().has("swiat") or OS.get_cmdline_user_args().has("oboz"):
			var W = main.world
			var want: int = W.Owner.VILLAGE if OS.get_cmdline_user_args().has("swiat") else W.Owner.BANDITS
			var best = null
			for pr in W.provinces:
				if pr["owner"] == want and (best == null or (pr["anchor"] as Vector2).length() < (best["anchor"] as Vector2).length()):
					best = pr
			var a: Vector2 = best["anchor"]
			main.hero.position = Vector3(a.x + 6, 0, a.y + 16)
			main.hero.rotation.y = PI * 0.75
			var t0 := Time.get_ticks_msec()
			W.generate_sync(main.hero.position, 60.0)
			print("kawałki: %d w %d ms" % [W.chunks.size(), Time.get_ticks_msec() - t0])
			main.territory.reveal(main.hero.position, 70.0)
			main.territory.flush()
			args_cam = main.hero.position + Vector3(-2, 0, -10)
		if OS.get_cmdline_user_args().has("kraina"):
			main.hero.position = args_cam + Vector3(0, 0, 4)
			main.hero.position.y = main.ground_y(main.hero.position)
			main.world.generate_sync(args_cam, 60.0)
			main.territory.reveal(args_cam, 70.0)
			main.territory.flush()
		if OS.get_cmdline_user_args().has("zdaleka"):
			var t1 := Time.get_ticks_msec()
			main.world.generate_sync(Vector3(32, 0, 40), 110.0)
			print("kawałki: %d w %d ms" % [main.world.chunks.size(), Time.get_ticks_msec() - t1])
			main.territory.reveal(Vector3(32, 0, 40), 120.0)
			main.territory.flush()
		if OS.get_cmdline_user_args().has("jaskinia"):
			main.hero.position = main.caves.caves[0]["pos"] + Vector3(0, 0, 1.5)
			main.interact()
			var r2: Rect2 = main.caves.rooms[1]
			main.hero.position = main.caves.ORIGIN + Vector3(r2.get_center().x - 2.0, 0, r2.get_center().y + 2.0)
			for f in main.caves.followers:
				f.position = main.hero.position + Vector3(1.0, 0, 1.0)
			main.caves.tick(0.1)
			main.ui.refresh()
			args_cam = main.hero.position
		if OS.get_cmdline_user_args().has("wejscie"):
			main.hero.position = main.caves.caves[0]["pos"] + Vector3(0, 0, 2.5)
			main.world.generate_sync(main.hero.position, 30.0)
			main.territory.reveal(main.hero.position, 30.0)
			main.territory.flush()
			main.ui.refresh()
			args_cam = main.hero.position
		if OS.get_cmdline_user_args().has("dyplomacja"):
			var S = main.sim
			for i in S.villages().slice(0, 3):
				S.village(i)["known"] = true
				S._offer_quest(i)
			S.village(S.villages()[0])["rel"] = 45
			S.village(S.villages()[1])["rel"] = -20
			main.renown = 90
			main.ui.toggle_diplomacy()
		if OS.get_cmdline_user_args().has("wydarzenie"):
			main.sim.trigger("brawl")
		if OS.get_cmdline_user_args().has("mury"):
			main.range_limit = false
			for i in 120:
				main.storage.receive("stone")
			for i in 20:
				main.storage.receive("plank")
			var pts := [Vector3(3, 0, 23), Vector3(5, 0, 31), Vector3(16.5, 0, 33.5)]
			for i in pts.size() - 1:
				var sg2: Dictionary = main.walls.build(pts[i], pts[i + 1], 3 if i == 1 else 2)
				print("mur ", i, " ", main.walls.can_build(pts[i], pts[i + 1]), " ", not sg2.is_empty())
			for i in 300:
				main.walls.tick(0.2)
			main.walls.make_gate(Vector3(10.5, 0, 32.3))
			main.walls.add_tower(Vector3(5, 0, 31))
			var S = main.combat.SoldierScript
			for ut in 4:
				for k in 2:
					var so = S.new()
					so.combat = main.combat
					so.main = main
					so.set_type(ut)
					so.position = Vector3(8 + ut * 1.6, 0, 27.5 + k * 1.2)
					so.rotation.y = PI * 0.75
					main.combat.add_child(so)
			main.territory.reveal(Vector3(16, 0, 40), 25.0)
			main.territory.flush()
		if OS.get_cmdline_user_args().has("rod"):
			var D = main.dynasty
			D.marry_local()
			D.rng.seed = 11
			for y in 8:
				D.new_year()
				main.day += 4
			var kids: Array = D.children()
			if kids.size() > 0:
				kids[0]["age"] = 17
				D.ruler_dies("ze starości")
				D.marry_local()
				for y in 3:
					D.new_year()
					main.day += 4
			if D.children().size() > 0:
				D.set_education(D.children()[0]["id"], "szkoła")
			main.ui.toggle_dynasty()
		if OS.get_cmdline_user_args().has("e8"):
			var B3 = main.BuildingScript
			var spots := [[B3.Kind.CATHEDRAL, Vector3(6.0, 0, 33.0)], [B3.Kind.CASTLE, Vector3(14.0, 0, 34.0)]]
			for e in spots:
				var bd3 = B3.new()
				bd3.main = main
				bd3.position = e[1]
				for tr in main.trees.duplicate():
					if tr.position.distance_to(bd3.position) < 4.0:
						main.trees.erase(tr)
						tr.queue_free()
				bd3.setup(e[0], main.building_meshes[e[0]], main.construction_mat, main.building_meshes[e[0]]["scaffold"])
				main.add_child(bd3)
				main.buildings.append(bd3)
				bd3.progress = 1.0
				bd3._finish()
			main.territory.reveal(Vector3(10, 0, 33), 14.0)
			main.territory.flush()
		if OS.get_cmdline_user_args().has("bohater"):
			main.hero.rotation.y = PI * 0.75
			args_cam = main.hero.position + Vector3(0, 0, 0.0)
		if OS.get_cmdline_user_args().has("wladca"):
			main.start_placing(2)
		if OS.get_cmdline_user_args().has("samouczek"):
			main.quests.index = 14
			main.ui.refresh()
		if OS.get_cmdline_user_args().has("ulepszenie"):
			var Bs = main.BuildingScript
			for i in 2:
				var bd = Bs.new()
				bd.main = main
				bd.position = Vector3(7.0 + i * 7.5, 0, 30.0)
				for tr in main.trees.duplicate():
					if tr.position.distance_to(bd.position) < 4.0:
						main.trees.erase(tr)
						tr.queue_free()
				bd.setup(Bs.Kind.SAWMILL, main.building_meshes[Bs.Kind.SAWMILL], main.construction_mat, main.building_meshes[Bs.Kind.SAWMILL]["scaffold"])
				main.add_child(bd)
				main.buildings.append(bd)
				bd.progress = 1.0
				bd._finish()
				if i == 1:
					bd.set_level(3, main.building_meshes[Bs.Kind.SAWMILL])
			main.territory.reveal(Vector3(9, 0, 28), 12.0)
			main.territory.flush()
			args_cam = Vector3(11.0, 0, 22.0)
		if OS.get_cmdline_user_args().has("jedzenie") or OS.get_cmdline_user_args().has("glod"):
			main.city_mode = true
			while main.storage.take("bread"):
				pass
			if OS.get_cmdline_user_args().has("jedzenie"):
				for i in main.population() * 4:
					main.storage.receive("bread")
				for i in 6:
					main.storage.receive("meat")
				main.hunger_days = 0
				main._serve_meal()
			else:
				main.hunger_days = 3
				main._city_tick(3.1)
			main.ui.refresh()
			args_cam = main.STORAGE_POS
		if OS.get_cmdline_user_args().has("domy"):
			for i in 3:
				var B = main.BuildingScript
				var bd = B.new()
				bd.main = main
				bd.position = Vector3(6.5 + i * 3.6, 0, 30.5)
				bd.setup(B.Kind.HOUSE, main.building_meshes[B.Kind.HOUSE], main.construction_mat, main.building_meshes[B.Kind.HOUSE]["scaffold"])
				main.add_child(bd)
				main.buildings.append(bd)
				bd.progress = 1.0
				bd._finish()
				if i > 0:
					bd.set_level(i + 1, main.building_meshes[B.Kind.HOUSE])
			main.territory.reveal(Vector3(10, 0, 30), 8.0)
			main.territory.flush()
		main.set_process(false)
		for c in main.get_children():
			if c.get_script() == main.CameraRig:
				c.zoom = zoom
				c.cam.size = zoom
				c.set_process(false)
				if follow:
					c.position = main.woodcutters[0].position
				if build:
					c.position = cam_pos
				if args_cam != Vector3.ZERO:
					c.position = args_cam
	if frame == 12:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(out_path)
		print("zapisano ", out_path)
		return true
	return false
