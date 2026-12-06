extends Node3D
## Granice królestwa (koła wokół magazynu, chaty i wież) oraz mgła wojny (odkryty teren).
## Mgła to tekstura (1 m/piksel na całym świecie 2048 x 2048 m), czytana przez shader kostek (globalny parametr fog_tex).

const VB = preload("res://scripts/voxel_builder.gd")
var RES := 1.0                  # metrów na piksel mgły
var origin := Vector2.ZERO      # róg świata (m)
var map_size := 48.0
var circles: Array = []         # [Vector2 środek, promień]
var img: Image
var tex: ImageTexture
var n := 96
var border: MeshInstance3D
var dirty := false
var dirty_rect := Rect2i()
var upload_count := 0          # ile razy tekstura mgły poszła na kartę
var upload_bytes := 0          # piksele wysłane (do testu regresji)
var _flush_cd := 0.0
const FLUSH_EVERY := 0.25      # nie częściej niż 4 razy na sekundę gry


func setup(size_m: float, world: Rect2 = Rect2(), res: float = 0.5) -> void:
	map_size = size_m
	RES = res
	if world.size == Vector2.ZERO:
		world = Rect2(0, 0, size_m, size_m)
	origin = world.position
	map_size = world.size.x
	n = int(map_size / RES)
	img = Image.create(n, n, false, Image.FORMAT_L8)
	img.fill(Color(0, 0, 0))
	tex = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("fog_tex", tex)
	RenderingServer.global_shader_parameter_set("fog_rect", Vector4(origin.x, origin.y, map_size, map_size))
	border = MeshInstance3D.new()
	add_child(border)


func add_circle(center: Vector3, r: float) -> void:
	circles.append([Vector2(center.x, center.z), r])
	reveal(center, r + 3.0)
	_rebuild_border()


func inside(p: Vector3) -> bool:
	var v := Vector2(p.x, p.z)
	for c in circles:
		if v.distance_to(c[0]) <= c[1]:
			return true
	return false


## Cały prostokąt w granicach (sprawdzane rogi i środek).
func rect_inside(r: Rect2) -> bool:
	for p in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), r.get_center()]:
		if not inside(Vector3(p.x, 0, p.y)):
			return false
	return true


## Odkrywa teren w promieniu r (miękka krawędź). Zapisuje prostokąt zmienionych pikseli.
func reveal(center: Vector3, r: float) -> void:
	var cx := (center.x - origin.x) / RES
	var cz := (center.z - origin.y) / RES
	var rp := r / RES
	var x0 := n
	var z0 := n
	var x1 := 0
	var z1 := 0
	var changed := false
	for z in range(maxi(0, int(cz - rp - 2)), mini(n, int(cz + rp + 3))):
		for x in range(maxi(0, int(cx - rp - 2)), mini(n, int(cx + rp + 3))):
			var d := Vector2(x + 0.5 - cx, z + 0.5 - cz).length()
			var v := clampf((rp - d) / 3.0, 0.0, 1.0)
			if v > img.get_pixel(x, z).r + 0.01:
				img.set_pixel(x, z, Color(v, v, v))
				changed = true
				x0 = mini(x0, x)
				z0 = mini(z0, z)
				x1 = maxi(x1, x + 1)
				z1 = maxi(z1, z + 1)
	if changed:
		_grow_dirty(Rect2i(x0, z0, x1 - x0, z1 - z0))


func _grow_dirty(r: Rect2i) -> void:
	if not dirty:
		dirty_rect = r
		dirty = true
		return
	var ax := mini(dirty_rect.position.x, r.position.x)
	var ay := mini(dirty_rect.position.y, r.position.y)
	var bx := maxi(dirty_rect.position.x + dirty_rect.size.x, r.position.x + r.size.x)
	var by := maxi(dirty_rect.position.y + dirty_rect.size.y, r.position.y + r.size.y)
	dirty_rect = Rect2i(ax, ay, bx - ax, by - ay)


func seen(p: Vector3) -> float:
	var x := int((p.x - origin.x) / RES)
	var z := int((p.z - origin.y) / RES)
	if x < 0 or z < 0 or x >= n or z >= n:
		return 0.0
	return img.get_pixel(x, z).r


## Udział odkrytej doliny startowej 64 x 64 m (0–1).
func explored_ratio() -> float:
	var s := 0.0
	var cnt := 0
	var z := 0.0
	while z < 64.0:
		var x := 0.0
		while x < 64.0:
			s += seen(Vector3(x, 0, z))
			cnt += 1
			x += 1.0
		z += 1.0
	return s / float(cnt)


## Od razu (zapis, zrzut). W grze używaj flush_tick, żeby nie wgrywać 2048² co klatkę.
func flush() -> void:
	_upload()


## Zbija odkrycia z kilku klatek w jedno wysłanie, najwyżej co 0,25 s.
func flush_tick(delta: float) -> void:
	if not dirty:
		return
	_flush_cd -= delta
	if _flush_cd > 0.0:
		return
	_upload()
	_flush_cd = FLUSH_EVERY


func _upload() -> void:
	if not dirty or tex == null:
		return
	var rect := dirty_rect.intersection(Rect2i(0, 0, n, n))
	dirty = false
	dirty_rect = Rect2i()
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	# Godot 4.7 podmienia całą teksturę naraz. Żeby nie robić tego co klatkę, gra zbija
	# odkrycia (flush_tick) i trzyma prostokąt zmian – wysyłka najwyżej 4 razy na sekundę.
	tex.update(img)
	upload_bytes += n * n
	upload_count += 1


## Słupki graniczne co ~0,9 m na obwodzie (tylko tam, gdzie nie zachodzi inne koło).
func _rebuild_border() -> void:
	var v := {}
	for c in circles:
		var center: Vector2 = c[0]
		var r: float = c[1]
		var steps := int(TAU * r / 0.9)
		for i in steps:
			var a := TAU * i / steps
			var p := center + Vector2(cos(a), sin(a)) * r
			if p.x < origin.x + 0.3 or p.y < origin.y + 0.3 or p.x > origin.x + map_size - 0.3 or p.y > origin.y + map_size - 0.3:
				continue
			var covered := false
			for o in circles:
				if o != c and p.distance_to(o[0]) < o[1] - 0.05:
					covered = true
					break
			if covered:
				continue
			var bx := int(p.x * 10.0)
			var bz := int(p.y * 10.0)
			for y in 4:
				v[Vector3i(bx, y, bz)] = Color(0.55, 0.55, 0.56)
			v[Vector3i(bx, 4, bz)] = Color(0.20, 0.35, 0.75)
			v[Vector3i(bx, 5, bz)] = Color(0.95, 0.85, 0.30)
	border.mesh = VB.build_mesh(v)
