extends Node3D
## Sieć dróg w stylu Settlers 2: flagi, drogi między flagami, towary czekające przy flagach.
## Na każdej drodze pracuje jeden tragarz, który przenosi towar z flagi na flagę.

const VB = preload("res://scripts/voxel_builder.gd")

const MAX_ITEMS_PER_FLAG := 8
const ROAD_WIDTH := 5        # w kostkach
const SNAP_RADIUS := 0.6     # klik bliżej niż tyle od flagi = ta flaga


class Flag:
	var pos: Vector3
	var roads: Array = []
	var items: Array = []
	var owner = null           # magazyn albo budynek, który odbiera tu towary
	var node: Node3D


class Road:
	var a: Flag
	var b: Flag
	var points: PackedVector3Array
	var length := 0.0
	var carrier = null
	var node: Node3D

	func other(f: Flag) -> Flag:
		return b if f == a else a

	## Punkt na drodze w odległości s od flagi a.
	func point_at(s: float) -> Vector3:
		if points.is_empty():
			return a.pos if a else Vector3.ZERO     # droga rozebrana (np. po pożarze)
		s = clampf(s, 0.0, length)
		for i in points.size() - 1:
			var seg := points[i].distance_to(points[i + 1])
			if s <= seg or i == points.size() - 2:
				return points[i].lerp(points[i + 1], clampf(s / maxf(seg, 0.001), 0.0, 1.0))
			s -= seg
		return points[points.size() - 1]

	func s_of(f: Flag) -> float:
		return 0.0 if f == a else length


class Item:
	var kind := "plank"
	var dest: Flag
	var node: Node3D
	var claimed := false


var main: Node
var flags: Array = []
var roads: Array = []
var flag_mesh: ArrayMesh
var plank_mesh: ArrayMesh
var item_meshes := {}
var rng := RandomNumberGenerator.new()


func setup(main_ref: Node, plank: ArrayMesh) -> void:
	main = main_ref
	plank_mesh = plank
	rng.seed = 77
	var v := {}
	for y in 14:
		v[Vector3i(0, y, 0)] = Color(0.32, 0.21, 0.12)
	for x in range(1, 5):
		for y in range(9, 14):
			v[Vector3i(x, y, 0)] = Color(0.96, 0.96, 0.93) if (x + y) % 4 else Color(0.88, 0.88, 0.85)
	flag_mesh = VB.build_mesh(v)


# ---------- flagi ----------

func flag_at(pos: Vector3, radius: float = SNAP_RADIUS) -> Flag:
	var best: Flag = null
	var best_d := radius
	for f in flags:
		var d := Vector2(f.pos.x - pos.x, f.pos.z - pos.z).length()
		if d <= best_d:
			best_d = d
			best = f
	return best


func get_or_create_flag(pos: Vector3) -> Flag:
	var f := flag_at(pos)
	if f:
		return f
	f = Flag.new()
	f.pos = Vector3(snappedf(pos.x, 0.1), 0, snappedf(pos.z, 0.1))
	f.node = Node3D.new()
	f.node.position = f.pos
	var mi := MeshInstance3D.new()
	mi.mesh = flag_mesh
	f.node.add_child(mi)
	add_child(f.node)
	flags.append(f)
	return f


# ---------- drogi ----------

## Trasa drogi w kształcie litery L. Zwraca pustą tablicę, gdy obie wersje kolidują z budynkami.
func road_path(a: Vector3, b: Vector3) -> PackedVector3Array:
	a = Vector3(a.x, 0, a.z)
	b = Vector3(b.x, 0, b.z)
	var candidates := [
		PackedVector3Array([a, Vector3(b.x, 0, a.z), b]),
		PackedVector3Array([a, Vector3(a.x, 0, b.z), b]),
	]
	for c in candidates:
		var pts: PackedVector3Array = c
		if _path_free(pts, a, b):
			return _dedupe(pts)
	return PackedVector3Array()


func _dedupe(pts: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in pts:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.01:
			out.append(p)
	return out


func _path_free(pts: PackedVector3Array, a: Vector3, b: Vector3) -> bool:
	for i in pts.size() - 1:
		var seg := pts[i].distance_to(pts[i + 1])
		var n := int(seg / 0.2) + 1
		for k in n + 1:
			var p := pts[i].lerp(pts[i + 1], float(k) / float(n))
			if p.distance_to(a) < 0.9 or p.distance_to(b) < 0.9:
				continue
			if not main.is_walkable(p):
				return false
	return true


func can_build_road(a: Vector3, b: Vector3) -> bool:
	var fa := flag_at(a)
	var fb := flag_at(b)
	if fa and fb and fa == fb:
		return false
	if Vector2(a.x - b.x, a.z - b.z).length() < 1.0:
		return false
	if fa and fb:
		for r in fa.roads:
			if r.other(fa) == fb:
				return false
	return not road_path(a, b).is_empty()


func build_road(a_pos: Vector3, b_pos: Vector3) -> Road:
	if not can_build_road(a_pos, b_pos):
		return null
	var fa := get_or_create_flag(a_pos)
	var fb := get_or_create_flag(b_pos)
	var r := Road.new()
	r.a = fa
	r.b = fb
	r.points = road_path(fa.pos, fb.pos)
	for i in r.points.size() - 1:
		r.length += r.points[i].distance_to(r.points[i + 1])
	r.node = MeshInstance3D.new()
	(r.node as MeshInstance3D).mesh = road_mesh(r.points)
	r.node.position.y = 0.012
	add_child(r.node)
	fa.roads.append(r)
	fb.roads.append(r)
	roads.append(r)
	main.request_carrier(r)
	return r


## Droga z automatycznym punktem pośrednim, gdy prosta trasa w kształcie L koliduje z budynkami.
func build_road_auto(a: Vector3, b: Vector3) -> Road:
	if can_build_road(a, b):
		return build_road(a, b)
	var best := Vector3.INF
	var best_len := INF
	var lo := Vector3(minf(a.x, b.x) - 3.0, 0, minf(a.z, b.z) - 3.0)
	var hi := Vector3(maxf(a.x, b.x) + 3.0, 0, maxf(a.z, b.z) + 3.0)
	var x := lo.x
	while x <= hi.x:
		var z := lo.z
		while z <= hi.z:
			var w := Vector3(snappedf(x, 0.1), 0, snappedf(z, 0.1))
			var length := absf(w.x - a.x) + absf(w.z - a.z) + absf(w.x - b.x) + absf(w.z - b.z)
			if length < best_len and main.is_walkable(w) and can_build_road(a, w) and can_build_road(w, b):
				best = w
				best_len = length
			z += 0.5
		x += 0.5
	if best == Vector3.INF:
		return null
	build_road(a, best)
	return build_road(best, b)


## Bruk drogi jako cienka warstwa kostek (górna ściana tuż nad trawą).
func road_mesh(pts: PackedVector3Array) -> ArrayMesh:
	var v := {}
	var hw := ROAD_WIDTH / 2
	for i in pts.size() - 1:
		var p0 := pts[i] * 10.0
		var p1 := pts[i + 1] * 10.0
		var x0 := int(round(minf(p0.x, p1.x))) - hw
		var x1 := int(round(maxf(p0.x, p1.x))) + hw
		var z0 := int(round(minf(p0.z, p1.z))) - hw
		var z1 := int(round(maxf(p0.z, p1.z))) + hw
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				var row := z / 2
				var seam := z % 2 == 0 or (x + (row % 2) * 2) % 4 == 0
				var tone := float(((x + (row % 2) * 2) / 4 * 7 + row * 13) % 5) / 5.0
				var c := Color(0.56, 0.43, 0.31) if seam else Color(0.72, 0.54, 0.37).lerp(Color(0.82, 0.65, 0.46), tone)
				v[Vector3i(x, -1, z)] = c
	return VB.build_mesh(v)


## Następna droga na najkrótszej (w liczbie dróg) trasie z flagi `from` do `dest`.
func next_road(from: Flag, dest: Flag) -> Road:
	if from == dest:
		return null
	var prev := {from: null}
	var queue: Array = [from]
	while not queue.is_empty():
		var f: Flag = queue.pop_front()
		if f == dest:
			break
		for r in f.roads:
			var o: Flag = r.other(f)
			if not prev.has(o):
				prev[o] = r
				queue.append(o)
	if not prev.has(dest):
		return null
	var cur := dest
	var road: Road = prev[cur]
	while true:
		var back: Flag = road.other(cur)
		if back == from:
			return road
		cur = back
		road = prev[cur]
	return null


func connected(a: Flag, b: Flag) -> bool:
	return a == b or next_road(a, b) != null


# ---------- towary ----------

func add_item(f: Flag, kind: String, dest: Flag) -> Item:
	var it := Item.new()
	it.kind = kind
	it.dest = dest
	it.node = MeshInstance3D.new()
	(it.node as MeshInstance3D).mesh = item_meshes.get(kind, plank_mesh)
	add_child(it.node)
	f.items.append(it)
	_layout(f)
	return it


func flag_full(f: Flag) -> bool:
	return f.items.size() >= MAX_ITEMS_PER_FLAG


## Towar dotarł do flagi: oddaj właścicielowi albo zostaw na dalszą drogę.
func arrive(it: Item, f: Flag) -> void:
	if f == it.dest and f.owner != null:
		it.node.queue_free()
		f.owner.receive(it.kind)
		return
	if it.node.get_parent():
		it.node.get_parent().remove_child(it.node)
	add_child(it.node)
	it.node.rotation = Vector3.ZERO
	it.claimed = false
	f.items.append(it)
	_layout(f)


func take_item(f: Flag, it: Item) -> void:
	f.items.erase(it)
	_layout(f)


## Towary leżą w stosie obok flagi.
func _layout(f: Flag) -> void:
	for i in f.items.size():
		var it: Item = f.items[i]
		it.node.position = f.pos + Vector3(0.35 + 0.0 * i, 0.02 + 0.1 * (i / 2), -0.25 + 0.3 * (i % 2))
		it.node.rotation.y = PI * 0.5


## Towar, który tragarz z tej drogi może zabrać z tej flagi.
## Na pełną flagę wolno donieść towar, jeśli tragarz zabierze stamtąd inny w drugą stronę (wymiana jak w Settlers).
func job_for(r: Road, f: Flag) -> Item:
	var o := r.other(f)
	var can_drop := not flag_full(o) or _has_job_on(r, o)
	for it in f.items:
		if it.claimed:
			continue
		if next_road(f, it.dest) == r and (can_drop or it.dest == o):
			return it
	return null


func _has_job_on(r: Road, f: Flag) -> bool:
	for it in f.items:
		if not it.claimed and next_road(f, it.dest) == r:
			return true
	return false
