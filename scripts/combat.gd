extends Node3D
## Zagrożenia i walka: wilki, napady bandytów, łucznicy na wieżach, dzwon alarmowy,
## żołnierze, obóz bandytów i katapulty (runda 4).

const WolfScript = preload("res://scripts/wolf.gd")
const BanditScript = preload("res://scripts/bandit.gd")
const BuildingScript = preload("res://scripts/building.gd")
const SoldierScript = preload("res://scripts/soldier.gd")
const CatapultScript = preload("res://scripts/catapult.gd")
const DestructibleScript = preload("res://scripts/destructible.gd")
const BuildingsGen = preload("res://scripts/buildings_gen.gd")
const CATAPULT_COST := {"plank": 4, "stone": 2}

const WOLF_DENS := [[Vector3(40.0, 0, 34.0), 120.0], [Vector3(10.0, 0, 44.0), 420.0], [Vector3(57.0, 0, 30.0), 700.0]]
const FIRST_RAID := 420.0
const RAID_EVERY := 360.0
const ARROW_RANGE := 9.5
const ALARM_TIME := 35.0
const SAFE_RADIUS := 5.5

var main: Node
var enabled := true
var t := 0.0
var wolves: Array = []
var bandits: Array = []
var arrows: Array = []           # [węzeł, start, cel(węzeł), t]
var tower_cd := {}
var dens_spawned := 0
var next_raid := FIRST_RAID
var raid_warned := false
var alarm := false
var alarm_t := 0.0
var kills := {"wolf": 0, "bandit": 0}
var stolen := 0
var arrow_mesh: BoxMesh
# runda 4 (uzupełniane w combat_army)
var soldiers: Array = []
var catapults: Array = []
var camp_pos := Vector3(41.0, 0, 22.0)
var camp_structures: Array = []
var camp_cleared := false
var rally := Vector3(14.8, 0, 26.0)
var rally_dir := Vector3(0, 0, -1)
var train_t := {}
var reveal_t := 0.0
var trained := 0


func setup(main_ref: Node) -> void:
	main = main_ref
	_spawn_camp()
	arrow_mesh = BoxMesh.new()
	arrow_mesh.size = Vector3(0.03, 0.03, 0.45)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.24, 0.14)
	arrow_mesh.material = m


func enemies() -> Array:
	return wolves + bandits


func camp_alive() -> bool:
	for s in camp_structures:
		if is_instance_valid(s) and not s.destroyed:
			return true
	return false


# ---------- wilki ----------

func spawn_wolves(den: Vector3, n: int) -> void:
	for i in n:
		var w := WolfScript.new()
		w.combat = self
		w.den = den
		w.position = den + Vector3(i * 0.6, 0, i * 0.4)
		add_child(w)
		wolves.append(w)


## Najbliższy widoczny mieszkaniec poza bezpieczną strefą (wieże, magazyn).
## Władca jako cel wrogów (nie w jaskini, nie przy magazynie / wieży).
func hero_target(from: Vector3, r: float) -> bool:
	var h = main.hero
	return h != null and not main.in_cave and h.hp > 0 and from.distance_to(h.position) < r and not _safe(h.position)


func wolf_bite_hero(_w) -> void:
	main.hero.hurt(1.4)
	if main.ambience:
		main.ambience.play_at("hit", main.hero.position, -8.0)


func find_prey(from: Vector3, r: float):
	var best = null
	var bd := r * (1.4 if main.season() == 3 else 1.0)   # zimą wilki śmielsze
	if hero_target(from, bd):
		best = main.hero
		bd = from.distance_to(main.hero.position)
	for v in main.all_villagers():
		if not v.visible:
			continue
		var d: float = from.distance_to(v.position)
		if d < bd and not _safe(v.position):
			bd = d
			best = v
	return best


func _safe(p: Vector3) -> bool:
	if p.distance_to(main.STORAGE_POS) < SAFE_RADIUS:
		return true
	for b in main.buildings:
		if b.done and b.kind == BuildingScript.Kind.TOWER and p.distance_to(b.position) < ARROW_RANGE * 0.7:
			return true
	return false


func wolf_kill(_w, v) -> void:
	main.kill_villager(v, "Wilki zagryzły: %s!" % v.get_meta("t", "mieszkańca"))


# ---------- bandyci ----------

func raid_origin() -> Vector3:
	return camp_pos if camp_alive() else Vector3(main.MAP_SIZE - 0.5, 0, 25.0)


func start_raid(n: int = 3) -> void:
	n = maxi(1, int(round(n * main.threat)))
	var origin := raid_origin()
	for i in n:
		var b := BanditScript.new()
		b.combat = self
		b.main = main
		b.home = origin
		b.position = origin + Vector3(0, 0, i * 0.7 - 0.7)
		add_child(b)
		bandits.append(b)
	main.notify("Napad bandytów! Idą po towary z magazynu.", Color(1.0, 0.45, 0.35))


## Bandyci zabierają towary z magazynu (najpierw najcenniejsze).
func steal(n: int) -> int:
	var got := 0
	for g in ["bread", "flour", "plank", "stone", "log", "wheat"]:
		while got < n and main.storage.take(g):
			got += 1
	stolen += got
	# bandyci podpalają budynek przy magazynie
	if main.combat.t > 0.0 and randf() < 0.5:
		var best = null
		var bd := 8.0
		for b in main.buildings:
			var dd: float = b.position.distance_to(main.STORAGE_POS)
			if b.done and dd < bd and not b.burning and not (b.kind in BuildingScript.FIREPROOF):
				bd = dd
				best = b
		if best and best.ignite():
			main.notify("Bandyci podpalili: %s! Studnia w pobliżu ugasi ogień." % BuildingScript.NAMES[best.kind], Color(1.0, 0.4, 0.2))
	if got > 0:
		main.notify("Bandyci ukradli %d towarów z magazynu!" % got, Color(1.0, 0.55, 0.40))
	return got


func bandit_escaped(b) -> void:
	bandits.erase(b)
	b.queue_free()


## Bandyta po drodze napada samotnych mieszkańców.
func bandit_attack(b) -> void:
	for v in main.all_villagers():
		if v.visible and v.position.distance_to(b.position) < 0.9:
			main.kill_villager(v, "Bandyci napadli: %s!" % v.get_meta("t", "mieszkańca"))
			return


# ---------- dzwon ----------

func can_ring() -> bool:
	for b in main.buildings:
		if b.done and b.kind == BuildingScript.Kind.BELL:
			return true
	return false


func ring_bell() -> bool:
	if not can_ring():
		main.notify("Najpierw zbuduj Dzwonnicę.", Color(1.0, 0.6, 0.4))
		return false
	alarm = true
	alarm_t = ALARM_TIME
	for v in main.all_villagers():
		v.visible = false
	main.notify("DZWON! Wszyscy chowają się w domach.", Color(0.95, 0.85, 0.40))
	return true


func _end_alarm() -> void:
	alarm = false
	for v in main.all_villagers():
		v.visible = true
	main.notify("Koniec alarmu – mieszkańcy wracają do pracy.")


# ---------- łucznicy na wieżach ----------

func _towers_shoot(delta: float) -> void:
	for b in main.buildings:
		if not b.done or b.kind != BuildingScript.Kind.TOWER:
			continue
		tower_cd[b] = tower_cd.get(b, 0.0) - delta
		if tower_cd[b] > 0.0:
			continue
		var best = null
		var bd := ARROW_RANGE
		for e in enemies():
			var d: float = b.position.distance_to(e.position)
			if d < bd and e.hp > 0:
				bd = d
				best = e
		if best:
			tower_cd[b] = 1.3
			_shoot(b.position + Vector3(0, 3.4, 0), best)


func _shoot(from: Vector3, target, dmg := 1) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = arrow_mesh
	mi.position = from
	add_child(mi)
	arrows.append([mi, from, target, 0.0, dmg])


func _update_arrows(delta: float) -> void:
	for i in range(arrows.size() - 1, -1, -1):
		var a: Array = arrows[i]
		a[3] += delta / 0.5
		var tgt = a[2]
		if not is_instance_valid(tgt):
			a[0].queue_free()
			arrows.remove_at(i)
			continue
		var to: Vector3 = tgt.position + Vector3(0, 0.6, 0)
		var p: Vector3 = (a[1] as Vector3).lerp(to, minf(a[3], 1.0))
		p.y += sin(minf(a[3], 1.0) * PI) * 1.2
		var dir: Vector3 = p - a[0].position
		if dir.length() > 0.001:
			a[0].basis = Basis.looking_at(dir.normalized())
		a[0].position = p
		if a[3] >= 1.0:
			tgt.hurt(a[4] if a.size() > 4 else 1)
			a[0].queue_free()
			arrows.remove_at(i)


func _remove_dead() -> void:
	for w in wolves.duplicate():
		if w.hp <= 0:
			wolves.erase(w)
			w.queue_free()
			kills["wolf"] += 1
			main.notify("Wilk ubity.", Color(0.75, 0.95, 0.65))
	for b in bandits.duplicate():
		if b.hp <= 0:
			bandits.erase(b)
			b.queue_free()
			kills["bandit"] += 1
			main.notify("Bandyta pokonany.", Color(0.75, 0.95, 0.65))


func tick(delta: float) -> void:
	if alarm:
		alarm_t -= delta
		if alarm_t <= 0.0:
			_end_alarm()
	if enabled:
		t += delta
		while dens_spawned < WOLF_DENS.size() and t >= WOLF_DENS[dens_spawned][1]:
			spawn_wolves(WOLF_DENS[dens_spawned][0], 3)
			main.notify("W lesie słychać wycie wilków. Uważaj na samotnych drwali!", Color(1.0, 0.7, 0.45))
			dens_spawned += 1
		if not raid_warned and t >= next_raid - 20.0:
			raid_warned = true
			main.notify("Zwiadowcy donoszą: bandyci szykują napad! Zadzwoń w dzwon (B).", Color(1.0, 0.45, 0.35))
		if t >= next_raid:
			start_raid(3 + int(t / 1200.0))
			next_raid = t + RAID_EVERY / main.threat
			raid_warned = false
	for w in wolves:
		w.tick(delta)
	for b in bandits:
		b.tick(delta)
		if b.state == b.State.GO_STEAL:
			bandit_attack(b)
	for e in enemies():
		e.visible = main.territory.seen(e.position) > 0.4
	_towers_shoot(delta)
	_update_arrows(delta)
	_remove_dead()
	army_tick(delta)
	_follow_tick()


# ---------- drużyna władcy (G) ----------
var follow_hero := false


func toggle_follow() -> bool:
	if soldiers.is_empty():
		main.notify("Nie masz żołnierzy. Zbuduj Koszary.", Color(1.0, 0.7, 0.4))
		follow_hero = false
		return false
	follow_hero = not follow_hero
	main.notify("Drużyna idzie za władcą." if follow_hero else "Drużyna wraca na miejsce zbiórki.", Color(0.75, 0.85, 1.0))
	if not follow_hero:
		set_rally(Vector3(14.8, 0, 26.0))
	return follow_hero


func _follow_tick() -> void:
	if not follow_hero or main.hero == null or main.in_cave:
		return
	var hp: Vector3 = main.hero.position
	var dir := hp - rally
	dir.y = 0
	if dir.length() > 2.6:
		set_rally(hp - dir.normalized() * 1.6)


# ======================= RUNDA 4: WOJSKO =======================

func _spawn_camp() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var parts := [["Palisada obozu", BuildingsGen.palisade(rng, 34.0), Vector3.ZERO],
		["Chata bandytów", BuildingsGen.bandit_hut(rng), Vector3(-1.2, 0, -0.8)],
		["Szałas bandytów", BuildingsGen.bandit_hut(rng), Vector3(1.4, 0, 0.6)]]
	for part in parts:
		var d := DestructibleScript.new()
		d.position = camp_pos + part[2]
		add_child(d)
		d.setup(part[1], part[0])
		camp_structures.append(d)
	for i in 4:
		var b := BanditScript.new()
		b.combat = self
		b.main = main
		b.home = camp_pos + Vector3(-1.5 + i, 0, 2.0)
		b.position = b.home
		b.state = b.State.GUARD
		add_child(b)
		bandits.append(b)


func nearest_soldier(from: Vector3, r: float):
	var best = null
	var bd := r
	for s in soldiers:
		var d: float = from.distance_to(s.position)
		if d < bd:
			bd = d
			best = s
	return best


func nearest_enemy(from: Vector3, r: float):
	var best = null
	var bd := r
	for e in enemies():
		var d: float = from.distance_to(e.position)
		if d < bd and e.hp > 0:
			bd = d
			best = e
	return best


## Najbliższa nierozbita budowla obozu w promieniu r.
func structure_near(from: Vector3, r: float):
	var best = null
	var bd := r
	for st in camp_structures:
		if not is_instance_valid(st) or st.destroyed:
			continue
		var d: float = Vector2(from.x - st.position.x, from.z - st.position.z).length()
		if st.title == "Palisada obozu":
			d = maxf(d - 3.4, 0.0)
		if d < bd:
			bd = d
			best = st
	return best


## Miejsce zbiórki: żołnierze ustawiają się w szyku (rzędy po 4), katapulty za nimi.
func set_rally(p: Vector3) -> void:
	var dir := p - rally
	dir.y = 0
	if dir.length() > 0.5:
		rally_dir = dir.normalized()
	rally = Vector3(p.x, 0, p.z)
	_assign_slots()


const FORMATIONS := ["Linia", "Kolumna", "Klin"]
var formation := 0


func set_formation(f: int) -> void:
	formation = f
	_assign_slots()
	main.notify("Szyk wojska: %s." % FORMATIONS[f], Color(0.75, 0.85, 1.0))


## Miejsce i-tego żołnierza w szyku (względem punktu zbiórki).
func slot_offset(i: int, n: int) -> Vector2:
	match formation:
		1:   # kolumna: po 2 w rzędzie
			return Vector2((i % 2 - 0.5) * 0.75, -(i / 2) * 0.8)
		2:   # klin: 1, 2, 3… w kolejnych rzędach
			var row := 0
			var k := i
			while k > row:
				k -= row + 1
				row += 1
			return Vector2((k - row * 0.5) * 0.8, -row * 0.75)
	var w := clampi(int(ceil(sqrt(n * 2.0))), 4, 8)   # linia: szeroki front
	return Vector2((i % w - (w - 1) * 0.5) * 0.75, -(i / w) * 0.8)


func _assign_slots() -> void:
	var right := rally_dir.cross(Vector3.UP).normalized()
	for i in soldiers.size():
		var o := slot_offset(i, soldiers.size())
		soldiers[i].slot = rally + right * o.x + rally_dir * o.y
	for i in catapults.size():
		catapults[i].slot = rally - rally_dir * (2.0 + soldiers.size() / 4 * 0.8 + 1.5) + right * (i - (catapults.size() - 1) * 0.5) * 1.8


func attack_camp() -> void:
	if camp_cleared:
		main.notify("Obóz bandytów już zniszczony.")
		return
	set_rally(camp_pos + Vector3(0, 0, 5.5))
	main.notify("Wojsko wyrusza na obóz bandytów!", Color(0.95, 0.85, 0.40))


func barracks_done() -> bool:
	for b in main.buildings:
		if b.done and b.kind == BuildingScript.Kind.BARRACKS:
			return true
	return false


## Katapulta budowana przy koszarach z desek i kamienia z magazynu.
func build_catapult() -> bool:
	if not barracks_done():
		main.notify("Katapulty buduje się przy Koszarach.", Color(1.0, 0.6, 0.4))
		return false
	for m in CATAPULT_COST:
		if main.storage.amount(m) < CATAPULT_COST[m]:
			main.notify("Na katapultę potrzeba 4 desek i 2 kamieni w magazynie.", Color(1.0, 0.6, 0.4))
			return false
	for m in CATAPULT_COST:
		for i in CATAPULT_COST[m]:
			main.storage.take(m)
	var c := CatapultScript.new()
	c.combat = self
	c.position = _barracks().door_position() + Vector3(1.5, 0, 1.0)
	add_child(c)
	catapults.append(c)
	_assign_slots()
	main.notify("Katapulta gotowa!", Color(0.75, 0.95, 0.65))
	return true


func _barracks():
	for b in main.buildings:
		if b.done and b.kind == BuildingScript.Kind.BARRACKS:
			return b
	return null


func _train(delta: float) -> void:
	for b in main.buildings:
		if not b.done or b.kind != BuildingScript.Kind.BARRACKS:
			continue
		train_t[b] = train_t.get(b, 0.0) + delta * (2.0 if main.count_done(BuildingScript.Kind.TRAINING_GROUND) > 0 else 1.0)
		if train_t[b] < 10.0:
			continue
		if b.stock.get("weapon", 0) > 0 and b.stock.get("bread", 0) > 0 and main.free_people > 0:
			train_t[b] = 0.0
			b.stock["weapon"] -= 1
			b.stock["bread"] -= 1
			main.free_people -= 1
			b.produced += 1
			trained += 1
			var s := SoldierScript.new()
			s.combat = self
			s.main = main
			var tt: int = main.train_type
			if tt == 3 and main.count_done(BuildingScript.Kind.STABLE) == 0:
				tt = 0
			if tt == 4 and not main.storage.take("iron"):
				tt = 2      # bez żelaza – zwykły łucznik
			s.set_type(tt)
			s.set_meta("t", "Żołnierz")
			s.position = b.door_position()
			add_child(s)
			soldiers.append(s)
			_assign_slots()
			main.notify("Nowy %s w koszarach (wojsko: %d)." % [s.TYPES[tt]["name"].to_lower(), soldiers.size()], Color(0.75, 0.85, 1.0))


func army_tick(delta: float) -> void:
	_train(delta)
	for s in soldiers:
		s.tick(delta)
	for c in catapults:
		c.tick(delta)
	for s in soldiers.duplicate():
		if s.hp <= 0:
			soldiers.erase(s)
			s.queue_free()
			main.notify("Poległ żołnierz.", Color(1.0, 0.5, 0.4))
			_assign_slots()
	reveal_t -= delta
	if reveal_t <= 0.0:
		reveal_t = 0.5
		for s in soldiers:
			main.territory.reveal(s.position, 4.0)
	if not camp_cleared and not camp_alive():
		var guards := 0
		for b in bandits:
			if b.position.distance_to(camp_pos) < 8.0:
				guards += 1
		if guards == 0:
			camp_cleared = true
			next_raid = INF
			main.territory.add_circle(camp_pos, 8.0)
			main.notify("ZWYCIĘSTWO! Obóz bandytów zniszczony – napady ustają, a ziemia jest Twoja.", Color(0.95, 0.85, 0.40))
