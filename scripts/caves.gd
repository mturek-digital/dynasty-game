extends Node3D
## Jaskinie (etap E4): wejścia rozsiane po świecie, wnętrze generowane z ziarna (3–8 komnat).
## Komnaty: wejście, skarbiec, gniazdo potworów, pułapki, żyła rudy, legowisko bossa.
## Wnętrze stoi poza światem (x = 6000 m), w ciemności – władca niesie pochodnię, drużyna idzie za nim.

const VB = preload("res://scripts/voxel_builder.gd")
const WorldGen = preload("res://scripts/world_gen.gd")
const ORIGIN := Vector3(6000, 0, 6000)
const RES := 0.4                     # komórka podłogi (m)
const GRID := 190                    # komórek na bok (76 m)
const BASE := WorldGen.BASE

## Przedmioty władcy (nie do wyprodukowania w osadzie).
const ITEMS := {
	"miecz_krotki": {"name": "Krótki miecz", "slot": "weapon", "atk": 2, "rar": 0},
	"topor_bojowy": {"name": "Topór bojowy", "slot": "weapon", "atk": 3, "rar": 0},
	"kurta": {"name": "Skórzana kurta", "slot": "armor", "def": 1, "hp": 10, "rar": 0},
	"amulet_dzika": {"name": "Amulet z kła dzika", "slot": "amulet", "stat": [0, 1], "rar": 0},
	"miecz_wedrowca": {"name": "Miecz Wędrowca", "slot": "weapon", "atk": 4, "stat": [0, 1], "rar": 1},
	"kolczuga": {"name": "Kolczuga", "slot": "armor", "def": 3, "hp": 20, "rar": 1},
	"amulet_lisa": {"name": "Amulet Lisa", "slot": "amulet", "stat": [1, 2], "rar": 1},
	"amulet_sowy": {"name": "Amulet Sowy", "slot": "amulet", "stat": [2, 2], "rar": 1},
	"pierscien_kupca": {"name": "Pierścień Kupca", "slot": "amulet", "stat": [3, 2], "rar": 1},
	"zbroja_plytowa": {"name": "Zbroja płytowa", "slot": "armor", "def": 5, "hp": 35, "rar": 2},
	"relikwia": {"name": "Relikwia św. Kostka", "slot": "relic", "rar": 2},
	"miecz_zalozyciela": {"name": "Miecz Założyciela (insygnium)", "slot": "weapon", "atk": 7, "stat": [3, 1], "rar": 3},
	"berlo_kostki": {"name": "Berło Kostki (insygnium)", "slot": "relic", "rar": 3},
	"korona_przodkow": {"name": "Korona Przodków (insygnium)", "slot": "relic", "rar": 3},
}
const INSIGNIA := ["miecz_zalozyciela", "berlo_kostki", "korona_przodkow"]
const COMMON := ["miecz_krotki", "topor_bojowy", "kurta", "amulet_dzika"]
const RARE := ["miecz_wedrowca", "kolczuga", "amulet_lisa", "amulet_sowy", "pierscien_kupca"]
const MONSTERS := {
	"spider": {"name": "Pająk", "hp": 6, "dmg": 3, "speed": 2.6},
	"bat": {"name": "Nietoperz", "hp": 4, "dmg": 2, "speed": 3.4},
	"wolf": {"name": "Wilk jaskiniowy", "hp": 10, "dmg": 5, "speed": 2.4},
	"bear": {"name": "Niedźwiedź jaskiniowy", "hp": 40, "dmg": 9, "speed": 1.9},
}


## Potwór w jaskini: idzie do władcy, gryzie co sekundę.
class Monster extends Node3D:
	var kind := "spider"
	var hp := 6.0
	var max_hp := 6.0
	var dmg := 3.0
	var speed := 2.5
	var home := Vector3.ZERO
	var cd := 0.0
	var phase := 0.0
	var legs: Array = []
	var wings: Array = []
	var hurt_t := 0.0
	var body: Node3D

	func box(parent: Node3D, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		bm.material = m
		mi.mesh = bm
		mi.position = pos
		parent.add_child(mi)
		return mi

	func build() -> void:
		body = Node3D.new()
		add_child(body)
		match kind:
			"spider":
				box(body, Vector3(0.36, 0.22, 0.42), Vector3(0, 0.3, 0.08), Color(0.16, 0.12, 0.10))
				box(body, Vector3(0.22, 0.16, 0.2), Vector3(0, 0.28, -0.2), Color(0.22, 0.16, 0.12))
				for ex in [-0.05, 0.05]:
					box(body, Vector3(0.04, 0.04, 0.02), Vector3(ex, 0.32, -0.31), Color(0.95, 0.25, 0.15))
				for sx in [-1, 1]:
					for lz in [-0.12, 0.0, 0.12, 0.24]:
						legs.append(box(body, Vector3(0.34, 0.04, 0.04), Vector3(sx * 0.3, 0.24, lz), Color(0.12, 0.09, 0.08)))
			"bat":
				box(body, Vector3(0.16, 0.16, 0.2), Vector3(0, 1.3, 0), Color(0.25, 0.20, 0.22))
				for ex in [-0.04, 0.04]:
					box(body, Vector3(0.03, 0.03, 0.02), Vector3(ex, 1.34, -0.1), Color(0.95, 0.8, 0.2))
				for sx in [-1, 1]:
					wings.append(box(body, Vector3(0.36, 0.03, 0.2), Vector3(sx * 0.24, 1.32, 0), Color(0.18, 0.14, 0.16)))
			"wolf", "bear":
				var fur := Color(0.40, 0.40, 0.42) if kind == "wolf" else Color(0.38, 0.24, 0.14)
				box(body, Vector3(0.32, 0.32, 0.78), Vector3(0, 0.46, 0), fur)
				box(body, Vector3(0.26, 0.24, 0.3), Vector3(0, 0.6, -0.48), fur)
				box(body, Vector3(0.15, 0.11, 0.16), Vector3(0, 0.54, -0.68), fur.darkened(0.4))
				for ex in [-0.07, 0.07]:
					box(body, Vector3(0.04, 0.04, 0.02), Vector3(ex, 0.66, -0.64), Color(0.95, 0.6, 0.2))
				for lx in [-0.11, 0.11]:
					for lz in [-0.25, 0.25]:
						legs.append(box(body, Vector3(0.09, 0.32, 0.09), Vector3(lx, 0.16, lz), fur.darkened(0.3)))
				if kind == "bear":
					body.scale = Vector3(1.9, 1.9, 1.9)

	func animate(delta: float, moving: bool) -> void:
		phase += delta * (10.0 if moving else 2.0)
		for i in legs.size():
			(legs[i] as Node3D).rotation.x = sin(phase + i) * (0.5 if moving else 0.05)
		for i in wings.size():
			(wings[i] as Node3D).rotation.z = sin(phase * 2.0) * 0.8 * (1 if i == 0 else -1)
		if wings.size() > 0:
			body.position.y = sin(phase * 0.5) * 0.15
		hurt_t = maxf(hurt_t - delta, 0.0)
		body.scale = (Vector3.ONE * (1.9 if kind == "bear" else 1.0)) * (1.15 if hurt_t > 0.0 else 1.0)


var main: Node
var caves: Array = []                # {pos, seed, level, cleared, name, insignia}
var active := -1
var level_node: Node3D
var floor_mask := PackedByteArray()  # 1 = podłoga
var rooms: Array = []                # Rect2 (m, lokalnie)
var monsters: Array = []
var chests: Array = []               # {node, pos, opened, loot}
var traps: Array = []                # {pos, armed, node}
var veins: Array = []                # {node, pos, left}
var followers: Array = []
var exit_pos := Vector3.ZERO
var return_pos := Vector3.ZERO
var found_gold := 0
var found_items: Array = []
var torch: OmniLight3D
var atk_cd := 0.0
var follow_cd := 0.0
var rng := RandomNumberGenerator.new()


func setup(m: Node) -> void:
	main = m
	var W = main.world
	var r := RandomNumberGenerator.new()
	r.seed = W.seed_value * 13 + 5
	# jaskinia blisko doliny na start
	var near := _land_near(Vector2(100, 28), r)
	caves.append({"pos": near, "seed": r.randi(), "level": 1, "cleared": false, "name": "Jaskinia pod Kostkowem", "insignia": ""})
	for i in W.provinces.size():
		var p: Dictionary = W.provinces[i]
		if p["owner"] == W.Owner.PLAYER:
			continue
		var a: Vector2 = p["anchor"]
		var ang := r.randf() * TAU
		var c := _land_near(a + Vector2(cos(ang), sin(ang)) * r.randf_range(90.0, 150.0), r)
		var lvl := 1 + int(Vector2(c.x, c.z).distance_to(Vector2(32, 32)) / 350.0)
		caves.append({"pos": c, "seed": r.randi(), "level": lvl, "cleared": false, "name": "Jaskinia: %s" % p["name"], "insignia": ""})
	# trzy insygnia dawnej korony w najdalszych jaskiniach
	var far := range(caves.size())
	far.sort_custom(func(a, b): return (caves[a]["pos"] as Vector3).length() > (caves[b]["pos"] as Vector3).length())
	for k in 3:
		caves[far[k]]["insignia"] = INSIGNIA[k]
	W.cave_sites = caves.map(func(c): return c["pos"])
	for i in caves.size():
		var en := MeshInstance3D.new()
		en.mesh = VB.build_mesh(_entrance_voxels(r))
		en.position = caves[i]["pos"]
		add_child(en)
		caves[i]["node"] = en


func _land_near(v: Vector2, r: RandomNumberGenerator) -> Vector3:
	var W = main.world
	for rad in [0.0, 10.0, 20.0, 35.0, 50.0, 70.0]:
		for k in 10:
			var c: Vector2 = v + Vector2(cos(k * 0.63), sin(k * 0.63)) * rad
			if W.in_home(c.x, c.y) or Vector2(c.x, c.y).distance_to(Vector2(32, 32)) < 50.0:
				continue
			var ok := true
			for dx in [-3.0, 0.0, 3.0]:
				for dz in [-3.0, 0.0, 3.0]:
					if W.sample(c.x + dx, c.y + dz).x != W.T.LAND:
						ok = false
			if ok and not W._near_settlement(c.x, c.y, 30.0):
				return Vector3(c.x, 0, c.y)
	return Vector3(v.x, 0, v.y)


## Wejście: skalny portal w ścianie wzgórza (od południa) z ciemnym otworem, mchem i głazami.
func _entrance_voxels(r: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for x in range(-9, 10):
		for y in range(0, 26):
			var top := 25 - int(absf(x) * 0.9) + r.randi_range(-1, 1)
			if y > top:
				continue
			var hole := absi(x) <= 4 and y <= 15 - absi(x) / 2
			for z in range(-8, -3):
				if hole and z > -8:
					continue
				var c := Color(0.50, 0.49, 0.47) if (x + y * 3 + z) % 5 else Color(0.42, 0.41, 0.40)
				if hole:
					c = Color(0.04, 0.03, 0.03)
				elif y >= top - 1 and r.randf() < 0.5:
					c = Color(0.36, 0.50, 0.16)
				v[Vector3i(x, y, z)] = WorldGen.jitter(r, c, 0.05)
	# głazy i ścieżka z kamieni przed wejściem
	for g in [Vector3i(-8, 0, -1), Vector3i(7, 0, -2), Vector3i(-5, 0, 2)]:
		for x in range(-2, 2):
			for z in range(-2, 2):
				for y in range(0, 3 - (absi(x) + absi(z)) / 2):
					v[g + Vector3i(x, y, z)] = WorldGen.jitter(r, Color(0.52, 0.51, 0.49), 0.06)
	for z in range(-3, 6):
		for x in range(-3, 3):
			if (x + z) % 3 != 0:
				v[Vector3i(x, 0, z)] = WorldGen.jitter(r, Color(0.58, 0.55, 0.50), 0.05)
	return v


func near_entrance(p: Vector3) -> int:
	for i in caves.size():
		if (caves[i]["pos"] as Vector3).distance_to(p) < 3.2:
			return i
	return -1


# ======================= WNĘTRZE =======================

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(int((p.x - ORIGIN.x) / RES), int((p.z - ORIGIN.z) / RES))


func walkable(p: Vector3) -> bool:
	var c := _cell(p)
	if c.x < 0 or c.y < 0 or c.x >= GRID or c.y >= GRID:
		return false
	return floor_mask[c.y * GRID + c.x] == 1


func _carve(r: Rect2) -> void:
	for z in range(int(r.position.y / RES), int(r.end.y / RES)):
		for x in range(int(r.position.x / RES), int(r.end.x / RES)):
			if x > 0 and z > 0 and x < GRID - 1 and z < GRID - 1:
				floor_mask[z * GRID + x] = 1


func _generate(cave: Dictionary) -> void:
	rng.seed = cave["seed"]
	floor_mask.resize(GRID * GRID)
	floor_mask.fill(0)
	rooms.clear()
	var n := clampi(3 + cave["level"] + rng.randi_range(0, 2), 3, 8)
	# komnaty w siatce 3 x 3 (komórki 24 m), połączone kolejno
	var cell := Vector2i(rng.randi_range(0, 2), 2)
	var used := {cell: true}
	var order := [cell]
	var tries := 0
	while order.size() < n and tries < 200:
		tries += 1
		var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		var d: Vector2i = dirs[rng.randi_range(0, 3)]
		var nc: Vector2i = order[rng.randi_range(maxi(0, order.size() - 2), order.size() - 1)] + d
		if nc.x < 0 or nc.y < 0 or nc.x > 2 or nc.y > 2 or used.has(nc):
			continue
		used[nc] = true
		order.append(nc)
	for c in order:
		var w := rng.randf_range(9.0, 15.0)
		var h := rng.randf_range(8.0, 13.0)
		var o := Vector2(c.x * 24.0 + 2.0 + rng.randf_range(0, 22.0 - w), c.y * 24.0 + 2.0 + rng.randf_range(0, 22.0 - h))
		var r := Rect2(o, Vector2(w, h))
		rooms.append(r)
		_carve(r)
	for i in range(1, rooms.size()):
		var a: Vector2 = rooms[i - 1].get_center()
		var b: Vector2 = rooms[i].get_center()
		_carve(Rect2(Vector2(minf(a.x, b.x) - 1.2, a.y - 1.2), Vector2(absf(b.x - a.x) + 2.4, 2.4)))
		_carve(Rect2(Vector2(b.x - 1.2, minf(a.y, b.y) - 1.2), Vector2(2.4, absf(b.y - a.y) + 2.4)))


func _build_mesh() -> ArrayMesh:
	var md := VB.MeshData.new()
	var s := int(RES / VB.CUBE)
	var wall_h := BASE + 22
	var side := [0, 1, 4, 5]
	for z in GRID:
		for x in GRID:
			var f := floor_mask[z * GRID + x] == 1
			var near_floor := false
			if not f:
				for dz in [-3, -2, -1, 0, 1, 2, 3]:
					for dx in [-3, -2, -1, 0, 1, 2, 3]:
						var xx: int = x + dx
						var zz: int = z + dz
						if xx >= 0 and zz >= 0 and xx < GRID and zz < GRID and floor_mask[zz * GRID + xx] == 1:
							near_floor = true
				if not near_floor:
					continue
			var h := BASE if f else wall_h + rng.randi_range(-2, 3)
			var c: Color
			if f:
				c = WorldGen.jitter(rng, Color(0.30, 0.27, 0.25) if (x * 7 + z * 3) % 9 else Color(0.36, 0.32, 0.28), 0.03)
			else:
				c = WorldGen.jitter(rng, Color(0.30, 0.26, 0.22) if (x + z) % 4 else Color(0.36, 0.31, 0.26), 0.04)
			md.quad(Vector3(x * s, h - 1, z * s), VB.FACE_CORNERS[2], Vector3.UP, c, Vector3(s, 1, s))
			if not f:
				for fi in side:
					var dir: Vector3i = VB.FACE_DIRS[fi]
					var nx: int = x + dir.x
					var nz: int = z + dir.z
					if nx >= 0 and nz >= 0 and nx < GRID and nz < GRID and floor_mask[nz * GRID + nx] == 1:
						md.quad(Vector3(x * s, BASE, z * s), VB.FACE_CORNERS[fi], Vector3(dir), c.darkened(0.25), Vector3(s, h - BASE, s))
	return md.to_mesh(VB.material())


func _chest_voxels(open: bool) -> Dictionary:
	var v := {}
	for x in range(-4, 4):
		for z in range(-3, 3):
			for y in range(0, 5):
				v[Vector3i(x, y, z)] = Color(0.50, 0.30, 0.14) if (x + y) % 3 else Color(0.40, 0.24, 0.11)
			if not open:
				v[Vector3i(x, 5, z)] = Color(0.55, 0.34, 0.16)
	for x in [-4, 3]:
		for y in range(0, 6 if not open else 5):
			v[Vector3i(x, y, -3)] = Color(0.85, 0.66, 0.24)
	v[Vector3i(0, 4, -4)] = Color(0.85, 0.66, 0.24)
	if open:
		for x in range(-3, 3):
			for z in range(-2, 2):
				v[Vector3i(x, 4, z)] = Color(0.95, 0.80, 0.25)
	return v


## Władca wchodzi do jaskini i.
func enter(i: int) -> void:
	if active != -1:
		return
	var cave: Dictionary = caves[i]
	active = i
	found_gold = 0
	found_items.clear()
	return_pos = (cave["pos"] as Vector3) + Vector3(0, 0, 3.4)
	_generate(cave)
	level_node = Node3D.new()
	level_node.position = ORIGIN + Vector3(0, -BASE * VB.CUBE, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = _build_mesh()
	level_node.add_child(mi)
	add_child(level_node)
	monsters.clear()
	chests.clear()
	traps.clear()
	veins.clear()
	var L: int = cave["level"]
	var types := ["skarbiec", "gniazdo", "pułapki", "żyła", "gniazdo", "skarbiec"]
	for ri in rooms.size():
		var r: Rect2 = rooms[ri]
		var c := ORIGIN + Vector3(r.get_center().x, 0, r.get_center().y)
		if ri == 0:
			exit_pos = c
			_brazier(c + Vector3(1.5, 0, 0))
			continue
		if ri == rooms.size() - 1:
			_spawn_monster("bear", c, L)
			_chest(c + Vector3(0, 0, -2.0), "boss", L, cave)
			continue
		if cave["cleared"]:
			continue
		var t: String = types[(ri + int(cave["seed"]) % 3) % types.size()]
		match t:
			"skarbiec":
				_chest(c, "chest", L, cave)
				_spawn_monster("bat", c + Vector3(2, 0, 1), L)
			"gniazdo":
				for k in 2 + L:
					var kind: String = ["spider", "wolf", "bat"][(k + ri) % 3]
					_spawn_monster(kind, c + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), L)
			"pułapki":
				for k in 4:
					_trap(c + Vector3(rng.randf_range(-3.5, 3.5), 0, rng.randf_range(-2.5, 2.5)))
				_chest(c + Vector3(0, 0, -r.size.y * 0.3), "chest", L, cave)
			"żyła":
				for k in 3:
					_vein(c + Vector3(-r.size.x * 0.35 + k * 1.2, 0, -r.size.y * 0.4))
		_brazier(c + Vector3(r.size.x * 0.4, 0, r.size.y * 0.4))
	if cave["cleared"]:
		for m in monsters.duplicate():
			m.queue_free()
		monsters.clear()
		for ch in chests:
			ch["opened"] = true
	# władca i drużyna
	main.hero.position = exit_pos + Vector3(0, 0, 1.0)
	main.rig.position = main.hero.position
	main.rig.free_look = false
	torch = OmniLight3D.new()
	torch.light_color = Color(1.0, 0.70, 0.38)
	torch.light_energy = 3.5
	torch.omni_range = 12.0
	torch.shadow_enabled = true
	torch.position = Vector3(0.3, 1.9, 0)
	main.hero.add_child(torch)
	var n_party: int = mini(main.combat.soldiers.size(), 4)
	for k in n_party:
		var f = main.VillagerScript.new()
		f.main = main
		f.tool = f.Tool.SWORD
		f.shirt = Color(0.25, 0.32, 0.55)
		f.apron = Color(0.55, 0.56, 0.60)
		f.set_meta("t", "wojownik")
		f.position = main.hero.position + Vector3(k - 1.5, 0, 1.5)
		add_child(f)
		followers.append(f)
	main.set_cave_mode(true)
	main.notify("%s (poziom %d): %d komnat. Szukaj skrzyń, uważaj na pułapki. F przy wyjściu – wyjście." % [cave["name"], L, rooms.size()], Color(0.95, 0.85, 0.40))


func _brazier(at: Vector3) -> void:
	var v := {}
	for y in 6:
		v[Vector3i(0, y, 0)] = Color(0.25, 0.22, 0.20)
	for x in range(-2, 3):
		for z in range(-2, 3):
			v[Vector3i(x, 6, z)] = Color(0.25, 0.22, 0.20)
	var mi := MeshInstance3D.new()
	mi.mesh = VB.build_mesh(v)
	mi.position = at
	level_node.add_child(mi)
	mi.global_position = at
	var g := MeshInstance3D.new()
	g.mesh = VB.build_mesh({Vector3i(0, 7, 0): Color(1, 0.7, 0.3), Vector3i(1, 7, 0): Color(1, 0.8, 0.4), Vector3i(0, 8, 0): Color(1, 0.9, 0.5), Vector3i(-1, 7, 1): Color(1, 0.6, 0.2)}, VB.glow_material())
	add_child(g)
	g.global_position = at
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.30)
	l.light_energy = 1.4
	l.omni_range = 6.0
	add_child(l)
	l.global_position = at + Vector3(0, 1.0, 0)
	followers_extra.append(g)
	followers_extra.append(l)


var followers_extra: Array = []


func _spawn_monster(kind: String, at: Vector3, L: int) -> void:
	var m := Monster.new()
	m.kind = kind
	var d: Dictionary = MONSTERS[kind]
	m.max_hp = d["hp"] * (1.0 + (L - 1) * 0.5)
	m.hp = m.max_hp
	m.dmg = d["dmg"] + (L - 1) * 1.5
	m.speed = d["speed"]
	m.home = at
	m.position = at
	m.build()
	add_child(m)
	monsters.append(m)


func _chest(at: Vector3, kind: String, L: int, cave: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VB.build_mesh(_chest_voxels(false))
	add_child(mi)
	mi.global_position = at
	chests.append({"node": mi, "pos": at, "opened": false, "kind": kind, "L": L, "insignia": cave["insignia"] if kind == "boss" else ""})


func _trap(at: Vector3) -> void:
	var v := {}
	for x in range(-3, 3):
		for z in range(-3, 3):
			v[Vector3i(x, 0, z)] = Color(0.33, 0.30, 0.27) if (x + z) % 2 else Color(0.28, 0.26, 0.24)
	var mi := MeshInstance3D.new()
	mi.mesh = VB.build_mesh(v)
	add_child(mi)
	mi.global_position = at + Vector3(0, 0.005, 0)
	traps.append({"pos": at, "armed": true, "node": mi})


func _vein(at: Vector3) -> void:
	var v := {}
	for x in range(-4, 4):
		for z in range(-3, 3):
			for y in range(0, 8 - absi(x)):
				var gold := (x * 5 + y * 3 + z) % 7 == 0
				v[Vector3i(x, y, z)] = Color(0.95, 0.78, 0.25) if gold else (Color(0.45, 0.42, 0.40) if (x + y) % 2 else Color(0.38, 0.36, 0.35))
	var mi := MeshInstance3D.new()
	mi.mesh = VB.build_mesh(v)
	add_child(mi)
	mi.global_position = at
	veins.append({"node": mi, "pos": at, "left": 3})


## Łup ze skrzyni: złoto + szansa na przedmiot; boss: rzadki/legendarny (albo insygnium).
func _loot(ch: Dictionary) -> String:
	var L: int = ch["L"]
	var g := rng.randi_range(10, 30) * L
	if ch["kind"] == "boss":
		g *= 2
	found_gold += g
	main.gold += g
	var item := ""
	if ch["kind"] == "boss":
		if ch["insignia"] != "":
			item = ch["insignia"]
		elif rng.randf() < 0.25:
			item = "relikwia" if not main.hero.has_item("relikwia") else "zbroja_plytowa"
		else:
			item = RARE[rng.randi_range(0, RARE.size() - 1)]
	else:
		var roll := rng.randf()
		if roll < 0.12 * L:
			item = RARE[rng.randi_range(0, RARE.size() - 1)]
		elif roll < 0.5:
			item = COMMON[rng.randi_range(0, COMMON.size() - 1)]
	var txt := "%d złota" % g
	if item != "":
		main.hero.add_item(item)
		if INSIGNIA.has(item) or item == "relikwia":
			main.renown += 50
			if main.dynasty:
				main.dynasty.write("W %s władca odnajduje: %s." % [caves[active]["name"], ITEMS[item]["name"]])
		found_items.append(item)
		txt += " i %s" % ITEMS[item]["name"]
	main.hero.gain_xp(10 * L)
	return txt


func tick(delta: float) -> void:
	if active == -1:
		return
	var H = main.hero
	var hp3: Vector3 = H.position
	# potwory
	for m in monsters.duplicate():
		var mm: Monster = m
		var to := hp3 - mm.position
		to.y = 0
		var d := to.length()
		var moving := false
		if d < 9.0 and d > 0.9:
			var step := to / d * mm.speed * delta
			var np := mm.position + step
			if walkable(np):
				mm.position = np
				moving = true
			mm.rotation.y = atan2(-to.x, -to.z)
		mm.cd -= delta
		if d <= 1.1 and mm.cd <= 0.0:
			mm.cd = 1.0
			H.take_damage(mm.dmg)
		mm.animate(delta, moving)
	# władca bije najbliższego
	atk_cd -= delta
	if atk_cd <= 0.0:
		var t = _nearest_monster(hp3, 1.4)
		if t:
			atk_cd = 0.7
			_hit(t, H.attack_power())
			H.arm_r.rotation.x = -1.6
	follow_cd -= delta
	for i in followers.size():
		var f = followers[i]
		var tgt = _nearest_monster(f.position, 6.0)
		var goal: Vector3 = tgt.position if tgt else hp3 + Vector3(cos(i * 1.6) * 1.4, 0, sin(i * 1.6) * 1.4 + 1.0)
		if f.position.distance_to(goal) > (1.0 if tgt else 0.4):
			var dd: Vector3 = goal - f.position
			var np2: Vector3 = f.position + dd.normalized() * minf(3.2 * delta, dd.length())
			if walkable(np2):
				f._face(goal)
				f.position = np2
				f.walk_phase += delta * 18.0
				f._animate_walk(false)
		else:
			f._animate_rest()
		if tgt and f.position.distance_to(tgt.position) < 1.3 and follow_cd <= 0.0:
			_hit(tgt, 3.0)
	if follow_cd <= 0.0:
		follow_cd = 1.0
	# skrzynie i żyły
	for ch in chests:
		if not ch["opened"] and hp3.distance_to(ch["pos"]) < 1.3:
			ch["opened"] = true
			ch["node"].mesh = VB.build_mesh(_chest_voxels(true))
			main.notify("Skrzynia: %s!" % _loot(ch), Color(1.0, 0.86, 0.35))
	# pułapki
	for tr in traps:
		if tr["armed"] and hp3.distance_to(tr["pos"]) < 0.45:
			tr["armed"] = false
			tr["node"].position.y -= 0.05
			var dex: int = H.total_stat(1)
			if rng.randf() < dex * 0.08:
				main.notify("Pułapka! Władca zręcznie odskoczył (Zręczność %d)." % dex, Color(0.75, 0.95, 0.65))
				H.gain_xp(3)
			else:
				H.take_damage(8 + 3 * caves[active]["level"])
				main.notify("Pułapka! Spadające kamienie ranią władcę.", Color(1.0, 0.5, 0.4))
	if H.hp <= 0.0:
		_defeat()


func _nearest_monster(p: Vector3, r: float):
	var best = null
	var bd := r
	for m in monsters:
		var d: float = m.position.distance_to(p)
		if d < bd:
			bd = d
			best = m
	return best


func _hit(m: Monster, dmg: float) -> void:
	m.hp -= dmg
	m.hurt_t = 0.15
	if m.hp <= 0.0:
		monsters.erase(m)
		var L: int = caves[active]["level"]
		main.hero.gain_xp((40 if m.kind == "bear" else 5) * L)
		if m.kind == "bear":
			main.notify("%s pokonany!" % MONSTERS["bear"]["name"], Color(1.0, 0.86, 0.35))
		m.queue_free()


## Kopanie żyły (F): kamień i samorodki złota.
func mine() -> bool:
	if active == -1:
		return false
	for v in veins:
		if v["left"] > 0 and main.hero.position.distance_to(v["pos"]) < 1.8:
			v["left"] -= 1
			for k in 2:
				main.storage.receive("stone")
			main.gold += 5
			found_gold += 5
			main.notify("Żyła: +2 kamienia, +5 złota (zostało %d)." % v["left"], Color(0.95, 0.85, 0.40))
			if v["left"] == 0:
				v["node"].queue_free()
			return true
	return false


func at_exit() -> bool:
	return active != -1 and main.hero.position.distance_to(exit_pos) < 2.5


func done() -> bool:
	return monsters.is_empty() and chests.all(func(c): return c["opened"])


## Wyjście z jaskini (albo ucieczka po porażce).
func leave() -> void:
	if active == -1:
		return
	var cave: Dictionary = caves[active]
	if done() and not cave["cleared"]:
		cave["cleared"] = true
		main.renown += 15
		main.hero.gain_xp(30 * cave["level"])
		main.notify("%s oczyszczona! Renoma +15." % cave["name"], Color(1.0, 0.86, 0.35))
		if main.story:
			main.story.next_fragment("jaskinia")
	var summary := "Wyjście z jaskini: %d złota" % found_gold
	if not found_items.is_empty():
		summary += ", przedmioty: " + ", ".join(found_items.map(func(i): return ITEMS[i]["name"]))
	main.notify(summary + ".", Color(0.95, 0.85, 0.40))
	_clear_level()
	main.hero.position = return_pos
	main.rig.position = return_pos
	main.set_cave_mode(false)


func _defeat() -> void:
	var lost := found_gold / 2
	main.gold = maxi(main.gold - lost, 0)
	main.hero.hp = main.hero.max_hp() * 0.3
	main.notify("Władca padł z ran! Drużyna wynosi go z jaskini (stracono %d złota)." % lost, Color(1.0, 0.5, 0.4))
	found_gold -= lost
	_clear_level()
	main.hero.position = return_pos
	main.rig.position = return_pos
	main.set_cave_mode(false)


func _clear_level() -> void:
	for m in monsters:
		m.queue_free()
	monsters.clear()
	for c in chests:
		c["node"].queue_free()
	for t in traps:
		t["node"].queue_free()
	for v in veins:
		if is_instance_valid(v["node"]):
			v["node"].queue_free()
	for f in followers:
		f.queue_free()
	followers.clear()
	for e in followers_extra:
		e.queue_free()
	followers_extra.clear()
	chests.clear()
	traps.clear()
	veins.clear()
	if level_node:
		level_node.queue_free()
		level_node = null
	if torch:
		torch.queue_free()
		torch = null
	active = -1
