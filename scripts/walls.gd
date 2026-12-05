extends Node3D
## Mury (etap E6): gracz sam rysuje mur jak drogę – dowolny kształt, ale tylko w swoich granicach.
## Odcinki: palisada (drewno) → mur kamienny → mur z blankami. Brama (przejście dla swoich), baszta (łucznik).
## Wrogowie (wilki, bandyci, wojska) nie przejdą – muszą wyłamać odcinek albo bramę.

const VB = preload("res://scripts/voxel_builder.gd")
const ConstructionShader = preload("res://scripts/construction.gdshader")

const LEVELS := {1: {"name": "Palisada", "hp": 60.0, "h": 18, "cost": {"log": 1}, "per": 1.5},
	2: {"name": "Mur kamienny", "hp": 160.0, "h": 22, "cost": {"stone": 2}, "per": 1.0},
	3: {"name": "Mur z blankami", "hp": 260.0, "h": 26, "cost": {"stone": 3}, "per": 1.0}}
const MAX_LEN := 30.0
const GATE_W := 2.4

var main: Node
var segs: Array = []                 # {a, b, level, hp, node, progress, gate}
var towers: Array = []               # {pos, node, cd}
var mat: ShaderMaterial


func setup(m: Node) -> void:
	main = m
	mat = ShaderMaterial.new()
	mat.shader = ConstructionShader


func length_of(s: Dictionary) -> float:
	return (s["a"] as Vector3).distance_to(s["b"])


## Koszt odcinka (towar -> ilość).
func cost(level: int, a: Vector3, b: Vector3) -> Dictionary:
	var L: Dictionary = LEVELS[level]
	var n := int(ceil(a.distance_to(b) / L["per"]))
	var out := {}
	for g in L["cost"]:
		out[g] = n * L["cost"][g]
	return out


func cost_text(c: Dictionary) -> String:
	var parts := []
	for g in c:
		parts.append("%d %s" % [c[g], "kłód" if g == "log" else main.GOOD_NAMES[g]])
	return ", ".join(parts)


func _afford(c: Dictionary) -> bool:
	for g in c:
		var have: int = main.storage.count if g == "log" else main.storage.amount(g)
		if have < c[g]:
			return false
	return true


func _pay(c: Dictionary) -> void:
	for g in c:
		for i in c[g]:
			if g == "log":
				main.storage.take_log().queue_free()
			else:
				main.storage.take(g)


## Czy odcinek można postawić: w granicach, na płaskim, bez budynków, w zasięgu władcy.
func can_build(a: Vector3, b: Vector3) -> String:
	var len := a.distance_to(b)
	if len < 1.0:
		return "za krótki odcinek"
	if len > MAX_LEN:
		return "odcinek najwyżej %d m" % int(MAX_LEN)
	if not main.in_command_range(a) and not main.in_command_range(b):
		return "za daleko od władcy"
	var steps := int(len / 0.5) + 1
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		if not main.territory.inside(p):
			return "mur tylko w granicach Twoich ziem"
		for blk in main.BLOCKED:
			if blk.has_point(Vector2(p.x, p.z)):
				return "na drodze stoi budynek"
		for bd in main.buildings:
			if bd.footprint().grow(0.2).has_point(Vector2(p.x, p.z)):
				return "na drodze stoi budynek"
		if main.WorldGen.is_stream_m(p) and Rect2(0, 0, 64, 64).has_point(Vector2(p.x, p.z)):
			return "mur nie stanie w strumieniu"
	return ""


## Stawia odcinek muru (materiały od razu z magazynu, budowa trwa).
func build(a: Vector3, b: Vector3, level: int) -> Dictionary:
	var why := can_build(a, b)
	if why != "":
		main.notify("Nie można postawić muru: %s." % why, Color(1.0, 0.6, 0.4))
		return {}
	var c := cost(level, a, b)
	if not _afford(c):
		main.notify("Za mało materiałów na mur: potrzeba %s." % cost_text(c), Color(1.0, 0.6, 0.4))
		return {}
	_pay(c)
	var s := {"a": a, "b": b, "level": level, "hp": LEVELS[level]["hp"] * length_of({"a": a, "b": b}) / 5.0, "progress": 0.0, "gate": false, "node": null}
	s["max_hp"] = s["hp"]
	segs.append(s)
	_mesh(s)
	return s


func _voxels(s: Dictionary) -> Dictionary:
	var v := {}
	var a: Vector3 = s["a"]
	var b: Vector3 = s["b"]
	var dir := (b - a).normalized()
	var perp := Vector3(-dir.z, 0, dir.x)
	var len := a.distance_to(b)
	var h: int = LEVELS[s["level"]]["h"]
	var lvl: int = s["level"]
	var t := 0.0
	var k := 0
	while t <= len:
		for w in range(-2, 2):
			var p := dir * t + perp * (w * 0.1 + 0.05)
			var x := int(round(p.x * 10.0))
			var z := int(round(p.z * 10.0))
			if s["gate"]:
				# brama: dwa słupy, belka i drewniane wrota
				var edge := t < 0.35 or t > len - 0.35
				for y in range(0, 26):
					if edge or y >= 22:
						v[Vector3i(x, y, z)] = Color(0.50, 0.48, 0.45) if (y / 3 + k) % 2 else Color(0.44, 0.42, 0.40)
					elif w == -1:
						v[Vector3i(x, y, z)] = Color(0.48, 0.30, 0.14) if (k / 2) % 2 else Color(0.40, 0.24, 0.11)
				continue
			var top := h
			if lvl == 1:
				top = h - (2 if k % 3 == 0 else 0)
			elif lvl == 3 and (k / 4) % 2 == 0:
				top = h - 4
			for y in range(0, top):
				var c: Color
				if lvl == 1:
					c = Color(0.48, 0.32, 0.17) if (k % 3) else Color(0.40, 0.26, 0.13)
					if y >= top - 2:
						c = Color(0.62, 0.45, 0.26)
				else:
					var seam := y % 3 == 0 or (k + (y / 3) * 2) % 5 == 0
					c = Color(0.58, 0.56, 0.53) if not seam else Color(0.48, 0.46, 0.44)
				v[Vector3i(x, y, z)] = c
		t += 0.05
		k += 1
	return v


func _mesh(s: Dictionary) -> void:
	if s["node"]:
		s["node"].queue_free()
	var mi := MeshInstance3D.new()
	mi.mesh = VB.build_mesh(_voxels(s))
	mi.position = s["a"]
	if s["progress"] < 1.0:
		mi.material_override = mat
		mi.set_instance_shader_parameter("clip_height", 0.0)
	add_child(mi)
	s["node"] = mi


func tick(delta: float) -> void:
	for s in segs:
		if s["progress"] < 1.0:
			s["progress"] = minf(s["progress"] + delta / (length_of(s) * 1.5 + 4.0), 1.0)
			s["node"].set_instance_shader_parameter("clip_height", s["progress"] * 2.8)
			if s["progress"] >= 1.0:
				s["node"].material_override = null
	for tw in towers:
		tw["cd"] -= delta
		if tw["cd"] > 0.0:
			continue
		var best = null
		var bd := 11.0
		for e in main.combat.enemies():
			var d: float = (tw["pos"] as Vector3).distance_to(e.position)
			if d < bd and e.hp > 0:
				bd = d
				best = e
		if best:
			tw["cd"] = 1.2
			main.combat._shoot(tw["pos"] + Vector3(0, 3.0, 0), best)


## Odcinek, który przecina ruch from → to (dla wrogów: także brama). null = droga wolna.
func blocking(from: Vector3, to: Vector3, friendly: bool = false):
	var p1 := Vector2(from.x, from.z)
	var p2 := Vector2(to.x, to.z)
	for s in segs:
		if s["hp"] <= 0.0 or s["progress"] < 0.5:
			continue
		if friendly and s["gate"]:
			continue
		var a := Vector2(s["a"].x, s["a"].z)
		var b := Vector2(s["b"].x, s["b"].z)
		if Geometry2D.segment_intersects_segment(p1, p2, a, b) != null:
			return s
		# stoi tuż przy murze i chce przejść
		if Geometry2D.get_closest_point_to_segment(p2, a, b).distance_to(p2) < 0.25 and Geometry2D.get_closest_point_to_segment(p1, a, b).distance_to(p1) >= 0.25:
			return s
	return null


func damage(s: Dictionary, d: float) -> void:
	s["hp"] -= d
	if s["hp"] <= 0.0:
		s["hp"] = 0.0
		if s["node"]:
			s["node"].queue_free()
			s["node"] = null
		main.notify("Wróg wyłamał %s!" % ("bramę" if s["gate"] else LEVELS[s["level"]]["name"].to_lower()), Color(1.0, 0.45, 0.35))


## Naprawa wszystkich wyłamanych i uszkodzonych odcinków (połowa kosztu).
func repair_all() -> int:
	var n := 0
	for s in segs:
		if s["hp"] < s["max_hp"]:
			var c := cost(s["level"], s["a"], s["b"])
			for g in c:
				c[g] = maxi(c[g] / 2, 1)
			if not _afford(c):
				continue
			_pay(c)
			s["hp"] = s["max_hp"]
			if s["node"] == null:
				_mesh(s)
			n += 1
	return n


## Najbliższy odcinek (do bramy, baszty, podniesienia muru).
func nearest(p: Vector3, r: float = 1.5):
	var best = null
	var bd := r
	for s in segs:
		var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(s["a"].x, s["a"].z), Vector2(s["b"].x, s["b"].z))
		var d := q.distance_to(Vector2(p.x, p.z))
		if d < bd:
			bd = d
			best = s
	return best


## Brama: wycina 2,4 m odcinka w miejscu kliknięcia (koszt: 4 deski).
func make_gate(p: Vector3) -> bool:
	var s = nearest(p)
	if s == null or s["gate"] or length_of(s) < GATE_W + 0.5:
		main.notify("Bramę stawia się na murze (odcinek dłuższy niż 3 m).", Color(1.0, 0.6, 0.4))
		return false
	if main.storage.amount("plank") < 4:
		main.notify("Brama kosztuje 4 deski.", Color(1.0, 0.6, 0.4))
		return false
	for i in 4:
		main.storage.take("plank")
	var a: Vector3 = s["a"]
	var b: Vector3 = s["b"]
	var dir := (b - a).normalized()
	var t := clampf((p - a).dot(dir), GATE_W * 0.5, length_of(s) - GATE_W * 0.5)
	var g1 := a + dir * (t - GATE_W * 0.5)
	var g2 := a + dir * (t + GATE_W * 0.5)
	segs.erase(s)
	s["node"].queue_free()
	for part in [[a, g1, false], [g1, g2, true], [g2, b, false]]:
		if (part[0] as Vector3).distance_to(part[1]) < 0.2:
			continue
		var ns := {"a": part[0], "b": part[1], "level": s["level"], "progress": 1.0, "gate": part[2], "node": null}
		ns["hp"] = (LEVELS[s["level"]]["hp"] * 1.5) if part[2] else s["max_hp"] * (part[0] as Vector3).distance_to(part[1]) / maxf(length_of(s), 0.1)
		ns["max_hp"] = ns["hp"]
		segs.append(ns)
		_mesh(ns)
	main.notify("Brama gotowa: swoi przechodzą, wróg musi ją wyłamać.", Color(0.75, 0.95, 0.65))
	return true


## Podniesienie odcinka: palisada → mur kamienny → mur z blankami.
func upgrade(p: Vector3) -> bool:
	var s = nearest(p)
	if s == null or s["gate"] or s["level"] >= 3:
		return false
	var c := cost(s["level"] + 1, s["a"], s["b"])
	if not _afford(c):
		main.notify("Za mało materiałów: potrzeba %s." % cost_text(c), Color(1.0, 0.6, 0.4))
		return false
	_pay(c)
	s["level"] += 1
	s["max_hp"] = LEVELS[s["level"]]["hp"] * length_of(s) / 5.0
	s["hp"] = s["max_hp"]
	s["progress"] = 0.0
	_mesh(s)
	main.notify("%s w budowie." % LEVELS[s["level"]]["name"], Color(0.75, 0.95, 0.65))
	return true


## Baszta na murze: kamienna wieżyczka z łucznikiem (6 kamienia, 2 deski).
func add_tower(p: Vector3, free: bool = false) -> bool:
	var s = nearest(p, 2.0)
	if s == null:
		main.notify("Basztę stawia się na murze.", Color(1.0, 0.6, 0.4))
		return false
	if not free:
		if main.storage.amount("stone") < 6 or main.storage.amount("plank") < 2:
			main.notify("Baszta kosztuje 6 kamienia i 2 deski.", Color(1.0, 0.6, 0.4))
			return false
		for i in 6:
			main.storage.take("stone")
		for i in 2:
			main.storage.take("plank")
	var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(s["a"].x, s["a"].z), Vector2(s["b"].x, s["b"].z))
	var v := {}
	for x in range(-7, 7):
		for z in range(-7, 7):
			for y in range(0, 34):
				if absi(x) >= 6 or absi(z) >= 6 or y < 1:
					v[Vector3i(x, y, z)] = Color(0.58, 0.56, 0.53) if (y % 3 and (x + z + y / 3) % 4) else Color(0.48, 0.46, 0.44)
			if (absi(x) >= 6 or absi(z) >= 6) and (x + z) % 3 != 0:
				for y in range(34, 38):
					v[Vector3i(x, y, z)] = Color(0.55, 0.53, 0.50)
	var mi := MeshInstance3D.new()
	mi.mesh = VB.build_mesh(v)
	mi.position = Vector3(q.x, 0, q.y)
	add_child(mi)
	towers.append({"pos": Vector3(q.x, 0, q.y), "node": mi, "cd": 0.0})
	main.notify("Baszta z łucznikiem strzeże muru.", Color(0.75, 0.95, 0.65))
	return true


func stone_length() -> float:
	var n := 0.0
	for s in segs:
		if s["level"] >= 2 and s["progress"] >= 1.0 and s["hp"] > 0.0:
			n += length_of(s)
	return n


func has_gate() -> bool:
	return segs.any(func(s): return s["gate"] and s["hp"] > 0.0)


func to_dict() -> Array:
	var out := []
	for s in segs:
		out.append([s["a"].x, s["a"].z, s["b"].x, s["b"].z, s["level"], s["hp"], s["gate"], s["progress"]])
	var tw := []
	for t in towers:
		tw.append([t["pos"].x, t["pos"].z])
	return [out, tw]


func from_dict(d: Array) -> void:
	for e in d[0]:
		var s := {"a": Vector3(e[0], 0, e[1]), "b": Vector3(e[2], 0, e[3]), "level": int(e[4]), "hp": float(e[5]), "gate": bool(e[6]), "progress": float(e[7]), "node": null}
		s["max_hp"] = (LEVELS[s["level"]]["hp"] * 1.5) if s["gate"] else LEVELS[s["level"]]["hp"] * length_of(s) / 5.0
		segs.append(s)
		if s["hp"] > 0.0:
			_mesh(s)
	for t in d[1]:
		add_tower(Vector3(t[0], 0, t[1]), true)
