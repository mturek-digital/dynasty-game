extends Node3D
## Wielki świat (etap E3): mapa 2048 x 2048 m dzielona na kawałki 32 x 32 m, budowane w tle wokół kamery.
## Ręcznie zrobiona dolina startowa (0..64 m) zostaje osobnym terenem (world_gen.gd); kawałki ją omijają.
## Wszystko liczone z ziarna (seed): góry, rzeki, jeziora, lasy, prowincje, wioski i obozy bandytów.

const VB = preload("res://scripts/voxel_builder.gd")
const WorldGen = preload("res://scripts/world_gen.gd")
const BuildingsGen = preload("res://scripts/buildings_gen.gd")

const CHUNK := 32.0                  # bok kawałka w metrach
const CELL := 2                      # komórka terenu = 2 x 2 kostki (0,2 m)
const N := 160                       # komórek na bok kawałka
const WORLD := Rect2(-992, -992, 2048, 2048)
const HOME := Rect2(0, 0, 64, 64)
const HOME_C := Vector2(32, 32)
const BASE := WorldGen.BASE
const PROV_GRID := 5                 # 5 x 5 = 25 prowincji, ok. 410 m na bok

enum T { LAND, LAKE, BEACH, MOUNTAIN, RIVER, SWAMP }
enum Biome { MEADOW, SWAMP, HEATH, ROCKY }
const BIOME_NAMES := ["łąki i lasy", "bagna", "wrzosowisko", "skaliste wzgórza"]
enum Owner { FREE, PLAYER, VILLAGE, BANDITS }

const PROV_NAMES := ["Kostkowo", "Bagienna Dolina", "Kruczy Gród", "Wilcze Wzgórza", "Złoty Bród", "Sosnowa Kraina",
	"Jelenie Pole", "Mglista Grań", "Miodowe Łąki", "Kamienna Brama", "Lisi Jar", "Srebrny Potok", "Dębowy Kąt",
	"Sokola Turnia", "Wrzosowisko", "Rybne Stawy", "Borowa Puszcza", "Zielony Kopiec", "Szara Przełęcz", "Słoneczny Dół",
	"Orla Skała", "Cicha Zatoka", "Ruda Dolina", "Trzy Dęby", "Bursztynowe Wzgórza"]
const VILLAGE_COLORS := [Color(0.75, 0.15, 0.15), Color(0.20, 0.55, 0.25), Color(0.50, 0.25, 0.65), Color(0.90, 0.50, 0.10),
	Color(0.15, 0.55, 0.65), Color(0.85, 0.80, 0.20)]
const VILLAGE_KINDS := ["kupiecka", "wojownicza", "pobożna", "rybacka", "górnicza", "rolnicza"]

var main: Node
var seed_value := 2026
var n_mount := FastNoiseLite.new()
var n_detail := FastNoiseLite.new()
var n_forest := FastNoiseLite.new()
var n_lake := FastNoiseLite.new()
var n_river := FastNoiseLite.new()
var n_warp := FastNoiseLite.new()
var n_hill := FastNoiseLite.new()
var n_biome := FastNoiseLite.new()
var n_biome2 := FastNoiseLite.new()
var n_band: FastNoiseLite
var cave_sites: Array = []           # wejścia do jaskiń (Vector3) – za każdym wzgórze
var chunks := {}                     # Vector2i -> Node3D
var tasks := {}                      # Vector2i -> id zadania w WorkerThreadPool
var results := {}                    # Vector2i -> wynik z wątku
var mutex := Mutex.new()
var thumbs := {}                     # Vector2i -> Image 16 x 16 (minimapa)
var provinces: Array = []            # słowniki: name, seed, anchor, owner, color, kind, village
var oak_meshes: Array = []
var pine_meshes: Array = []
var village_nodes := {}              # indeks prowincji -> Node3D
var map_img: Image                   # mapa świata 256 x 256 (8 m / piksel)
var streaming := true


func setup(m: Node, s: int) -> void:
	main = m
	seed_value = s
	for nz in [n_mount, n_detail, n_forest, n_lake, n_river, n_warp]:
		(nz as FastNoiseLite).seed = s
	n_mount.seed = s + 1
	n_mount.frequency = 0.0042
	n_mount.fractal_octaves = 4
	n_detail.seed = s + 2
	n_detail.frequency = 0.05
	n_forest.seed = s + 3
	n_forest.frequency = 0.011
	n_lake.seed = s + 4
	n_lake.frequency = 0.0065
	n_river.seed = s + 5
	n_river.frequency = 0.0026
	n_river.fractal_octaves = 2
	n_warp.seed = s + 6
	n_warp.frequency = 0.01
	n_hill.seed = s + 7
	n_hill.frequency = 0.011
	n_hill.fractal_octaves = 3
	n_biome.seed = s + 11
	n_biome.frequency = 0.0035
	n_biome.fractal_octaves = 2
	n_biome2.seed = s + 12
	n_biome2.frequency = 0.0035
	n_biome2.fractal_octaves = 2
	WorldGen.world_seed = s
	n_band = WorldGen.band_noise()
	_make_provinces()


# ======================= TEREN =======================

## Pagórki na północ od doliny (kostki, przed tarasem). x = trawiaste wzgórze, y = wychodnia.
## Przy brzegu doliny (z ≥ 0) wysokość schodzi do zera – ten sam poziom co łąka w world_gen, bez szwu.
## Wygasa przed dalekimi górami i przed wejściem do jaskini, żeby nie zasypać otworu.
func _north(x: float, z: float) -> Vector2:
	if z > 0.6:
		return Vector2.ZERO
	var dh := Vector2(x, z).distance_to(HOME_C)
	var near := 1.0 - smoothstep(145.0, 230.0, dh)
	if near <= 0.001:
		return Vector2.ZERO
	var apron := smoothstep(0.6, -20.0, z)
	var broad := n_hill.get_noise_2d(x, z) * 0.5 + 0.5
	var mid := n_hill.get_noise_2d(x * 2.15 + 80.0, z * 2.15 - 40.0) * 0.5 + 0.5
	# łąki zostają nisko; łagodne pagórki od średniego szumu, wyższe kopce na grzbietach
	var gentle := pow(clampf((broad - 0.32) / 0.68, 0.0, 1.0), 1.15) * 16.0
	gentle += pow(clampf((mid - 0.42) / 0.58, 0.0, 1.0), 1.25) * 12.0
	gentle *= apron * near
	var crest := clampf((broad - 0.56) / 0.30, 0.0, 1.0)
	var high := crest * crest * (38.0 + mid * 26.0) * apron * near
	var rock := 0.0
	var gate := smoothstep(-15.0, -28.0, z) * near
	if gate > 0.0:
		var rk := n_detail.get_noise_2d(x * 1.25 + 18.0, z * 1.25)
		var peak := clampf((rk - 0.38) / 0.24, 0.0, 1.0)
		rock = peak * peak * 26.0 * gate * apron
	var fade := 1.0
	for c in cave_sites:
		var cv: Vector3 = c
		var d := Vector2(x - cv.x, z - cv.z).length()
		if d < 14.0:
			fade = minf(fade, smoothstep(6.0, 14.0, d))
	return Vector2(gentle + high, rock) * fade


## Wysokość terenu ponad równiną (kostki): pogórze za doliną, góry z szumu, pagórki, wzgórza nad jaskiniami.
## Wszystko tarasami co 4 kostki – wygląda jak stopnie, a nie ściana.
func elev(x: float, z: float) -> float:
	var e := 0.0
	var dh := Vector2(x, z).distance_to(HOME_C)
	# góry z szumu (daleko od doliny); na północ od doliny ich nie ma
	var n := n_mount.get_noise_2d(x, z)
	var mv := clampf((n - 0.28) / 0.6, 0.0, 1.0) * smoothstep(110.0, 190.0, dh)
	if z < 32.0:
		mv *= smoothstep(300.0, 420.0, dh)
	if mv > 0.0:
		var n2 := n_detail.get_noise_2d(x * 0.35, z * 0.35) * 0.5 + 0.5
		e = maxf(e, pow(mv, 1.3) * 100.0 * (0.25 + 0.65 * n2) + 6.0)
	# pagórki na równinach
	var hv := clampf((n_hill.get_noise_2d(x, z) - 0.30) / 0.45, 0.0, 1.0) * smoothstep(60.0, 110.0, dh)
	if hv > 0.0:
		e = maxf(e, pow(hv, 1.2) * 30.0 + 3.0)
	# łagodne i wyższe wzgórza tuż za doliną (północ)
	var nr := _north(x, z)
	if nr.x + nr.y > 0.0:
		e = maxf(e, nr.x + nr.y)
	# wzgórze nad każdym wejściem do jaskini (otwór od południa, przed nim płasko)
	for c in cave_sites:
		var cv: Vector3 = c
		if absf(cv.x - x) < 16.0 and absf(cv.z - z) < 16.0 and z < cv.z - 0.6 - (x - cv.x) * (x - cv.x) * 0.06:
			var d := Vector2(x - cv.x, (z - (cv.z - 7.0)) * 1.15).length()
			if d < 11.0:
				e = maxf(e, (1.0 - pow(d / 11.0, 2.0)) * 48.0 + 3.0)
	# osady i obozy stoją na równinie
	if e > 0.0:
		for p in provinces:
			if p.get("settled", false):
				var a: Vector2 = p["anchor"]
				if absf(a.x - x) < 40.0 and absf(a.y - z) < 40.0:
					e *= smoothstep(22.0, 36.0, a.distance_to(Vector2(x, z)))
	return floorf(e / 4.0) * 4.0


## Wartość gór 0..1 (dla drzew i kotwic osad).
func mountain(x: float, z: float) -> float:
	return clampf(elev(x, z) / 100.0, 0.0, 1.0)


## Rodzaj terenu i wysokość (w kostkach) w punkcie poza doliną startową.
func sample(x: float, z: float) -> Vector2i:
	var e := elev(x, z)
	var nr := _north(x, z)
	# trawiaste pagórki północy da się przejść; wychodnia (y) jest skałą
	var north_hill := nr.x + nr.y > 0.5 and nr.x + nr.y + 0.5 >= e and nr.y < 8.0
	var outcrop := nr.y >= 8.0 and nr.x + nr.y + 0.5 >= e
	if e >= 4.0 and not north_hill:
		return Vector2i(T.MOUNTAIN, BASE + int(e))
	if outcrop and e >= 4.0:
		return Vector2i(T.MOUNTAIN, BASE + int(e))
	if _settled(x, z):
		return Vector2i(T.LAND, BASE)
	# strumień z doliny płynie dalej na południe i rośnie w rzekę
	# (na północy strumień ma źródło w dolinie – za doliną jest zwykły teren z lasem)
	if z > 64.0:
		var far := z - 64.0
		var cx := WorldGen.stream_center(int(z * 10.0)) / 10.0 + n_warp.get_noise_1d(z * 0.5) * far * 0.35
		var w := minf(0.45 + far * 0.006, 3.0)
		var d := absf(x - cx)
		if d <= w:
			return Vector2i(T.RIVER, BASE - 2)
		if d <= w + 0.3:
			return Vector2i(T.BEACH, BASE)
	var dh := Vector2(x, z).distance_to(HOME_C)
	# na pagórkach północy nie wycinamy jeziorek – zostałyby dziury w zboczu
	if dh > 90.0 and not north_hill:
		var rv := absf(n_river.get_noise_2d(x, z))
		if rv < 0.011:
			return Vector2i(T.RIVER, BASE - 2)
		if rv < 0.014:
			return Vector2i(T.BEACH, BASE)
		var lk := n_lake.get_noise_2d(x, z)
		if lk > 0.5:
			return Vector2i(T.LAKE, BASE - 3 if lk > 0.6 else BASE - 2)
		if lk > 0.46:
			return Vector2i(T.BEACH, BASE)
		var bi := biome(x, z)
		if bi == Biome.SWAMP and n_detail.get_noise_2d(x * 0.6, z * 0.6) > 0.12:
			return Vector2i(T.SWAMP, BASE - 1)       # mętna, płytka woda – da się brodzić
		if bi == Biome.ROCKY:
			var rk := n_detail.get_noise_2d(x * 0.35, z * 0.35)
			if rk > 0.22:
				var hh := 2 + int((rk - 0.22) * 40.0)
				if hh >= 4:
					return Vector2i(T.MOUNTAIN, BASE + hh)    # skalna turnia – nie do przejścia
				return Vector2i(T.LAND, BASE + hh)        # niski próg skalny
	if north_hill and e >= 4.0:
		return Vector2i(T.LAND, BASE + int(e))
	return Vector2i(T.LAND, BASE)


## Wysokość powierzchni w metrach (stopy władcy). Góry i jeziora nie są gruntem do stania.
func surface_y(x: float, z: float) -> float:
	var s := sample(x, z)
	if s.x == T.MOUNTAIN or s.x == T.LAKE:
		return 0.0
	return (s.y - BASE) * VB.CUBE


## Kraina poza okolicą doliny: bagna, wrzosowiska, skaliste wzgórza albo zwykłe łąki z lasami.
func biome(x: float, z: float) -> int:
	var dh := Vector2(x, z).distance_to(HOME_C)
	if dh < 130.0:
		return Biome.MEADOW
	var a := n_biome.get_noise_2d(x, z)
	var b := n_biome2.get_noise_2d(x, z)
	if a > 0.28:
		return Biome.SWAMP
	if a < -0.30:
		return Biome.HEATH
	if b > 0.30:
		return Biome.ROCKY
	return Biome.MEADOW


## Okolica wioski albo obozu (bez rzek i jezior).
func _settled(x: float, z: float) -> bool:
	for p in provinces:
		if p.get("settled", false):
			var a: Vector2 = p["anchor"]
			if absf(a.x - x) < 26.0 and absf(a.y - z) < 26.0:
				return true
	return false


func in_home(x: float, z: float) -> bool:
	return HOME.has_point(Vector2(x, z))


## Czy można tu chodzić (poza doliną): bez gór i jezior; rzeki brodem (wolniej).
## Wyższy teren (pagórki, progi skalne) jest dostępny – władca idzie po zboczu (main.ground_y),
## a zbyt wysoki stopień zatrzymuje go w hero.gd (różnica wysokości > 0,85 m).
func walkable(p: Vector3) -> bool:
	if not WORLD.grow(-1.0).has_point(Vector2(p.x, p.z)):
		return false
	var s := sample(p.x, p.z)
	if s.x == T.RIVER:
		return on_bridge(p)     # rzeka tylko mostem
	return s.x == T.LAND or s.x == T.BEACH or s.x == T.SWAMP


## Mosty na rzekach świata (Rect2 w metrach) – z kawałków, które są wczytane.
var bridges := {}            # Vector2i -> Array[Rect2]


func on_bridge(p: Vector3) -> bool:
	for r in bridges.get(key_of(p), []):
		if (r as Rect2).has_point(Vector2(p.x, p.z)):
			return true
	return false


func is_river(p: Vector3) -> bool:
	if on_bridge(p):
		return false
	var t := sample(p.x, p.z).x
	return t == T.RIVER or t == T.SWAMP     # bagno też spowalnia


func color_for(s: Vector2i, x: float, z: float, rng: RandomNumberGenerator) -> Color:
	match s.x:
		T.MOUNTAIN:
			var e := s.y - BASE
			var nr := _north(x, z)
			if nr.y >= 8.0:
				var moss := n_detail.get_noise_2d(x * 1.7, z * 1.7) > 0.15
				return WorldGen.jitter(rng, Color(0.48, 0.55, 0.30) if moss else Color(0.56, 0.55, 0.52), 0.05)
			if e < 20 and biome(x, z) == Biome.ROCKY:
				return WorldGen.jitter(rng, Color(0.56, 0.55, 0.52) if (int(x * 5.0) + int(z * 5.0) + e) % 4 else Color(0.48, 0.47, 0.45), 0.05)
			if e <= 14 and biome(x, z) == Biome.HEATH and n_detail.get_noise_2d(x * 1.3, z * 1.3) > 0.05:
				return WorldGen.jitter(rng, Color(0.56, 0.32, 0.55), 0.05)
			if e <= 14 and biome(x, z) == Biome.SWAMP:
				return WorldGen.jitter(rng, Color(0.34, 0.40, 0.15), 0.04)
			if e > 62:
				return WorldGen.jitter(rng, Color(0.93, 0.95, 0.97), 0.03)
			if e > 28:
				return WorldGen.jitter(rng, Color(0.48, 0.47, 0.46), 0.06)
			if e > 14:
				return WorldGen.jitter(rng, Color(0.42, 0.50, 0.18), 0.04)
			var n0 := n_detail.get_noise_2d(x * 0.4, z * 0.4)
			return WorldGen.jitter(rng, Color(0.44, 0.55, 0.12), 0.03).lerp(Color(0.52, 0.62, 0.17), smoothstep(-0.1, 0.35, n0) * 0.85)
		T.LAKE:
			return WorldGen.jitter(rng, Color(0.24, 0.42, 0.68) if s.y < BASE - 2 else Color(0.38, 0.58, 0.80), 0.02)
		T.RIVER:
			var wave := 0.5 + 0.5 * sin(x * 9.0 + z * 4.0)
			return WorldGen.jitter(rng, Color(0.33, 0.52, 0.76).lerp(Color(0.52, 0.70, 0.88), wave * 0.5), 0.02)
		T.BEACH:
			return WorldGen.jitter(rng, Color(0.84, 0.77, 0.56), 0.04)
		T.SWAMP:
			if rng.randf() < 0.06:
				return Color(0.30, 0.50, 0.18)          # liście grzybieni
			return WorldGen.jitter(rng, Color(0.20, 0.31, 0.27).lerp(Color(0.28, 0.40, 0.33), rng.randf() * 0.5), 0.02)
	var n := n_detail.get_noise_2d(x * 0.4, z * 0.4)
	var c := WorldGen.jitter(rng, Color(0.44, 0.55, 0.12), 0.03).lerp(Color(0.52, 0.62, 0.17), smoothstep(-0.1, 0.35, n) * 0.85)
	match biome(x, z):
		Biome.SWAMP:
			c = WorldGen.jitter(rng, Color(0.30, 0.37, 0.12), 0.03).lerp(Color(0.38, 0.40, 0.18), smoothstep(-0.2, 0.3, n) * 0.8)
		Biome.HEATH:
			var hn := n_detail.get_noise_2d(x * 1.3, z * 1.3)
			if hn > 0.05:
				c = WorldGen.jitter(rng, Color(0.56, 0.32, 0.55), 0.05).lerp(Color(0.68, 0.42, 0.62), rng.randf() * 0.4)
			else:
				c = WorldGen.jitter(rng, Color(0.46, 0.48, 0.20), 0.04)
		Biome.ROCKY:
			var rn := n_detail.get_noise_2d(x * 0.35, z * 0.35)
			if s.y > BASE or rn > 0.15:
				c = WorldGen.jitter(rng, Color(0.52, 0.51, 0.48), 0.06)
			else:
				c = WorldGen.jitter(rng, Color(0.42, 0.48, 0.24), 0.04)
	if n_forest.get_noise_2d(x, z) > 0.22:
		c = c.darkened(0.12)
	if s.x == T.LAND and s.y >= BASE + 16:
		var ee := float(s.y - BASE)
		var stone := WorldGen.jitter(rng, Color(0.52, 0.51, 0.48), 0.05)
		c = c.lerp(stone, clampf((ee - 16.0) / 24.0, 0.0, 0.72))
	return c


## Głaz: zaokrąglona bryła z mchem na czubku. Zwraca środek w metrach świata (do kolizji).
func _pile(decor: Dictionary, o: Vector2, cx: int, cz: int, top: int, br: int, bh: int, rng: RandomNumberGenerator) -> Vector2:
	for gx in range(-br, br + 1):
		for gz in range(-br, br + 1):
			var dd := Vector2(gx, gz).length() / (br + 0.5)
			if dd > 1.0:
				continue
			var hh := int(bh * (1.0 - dd * dd * 0.55))
			for y in hh:
				var moss := y >= hh - 1 and (gx + gz + y) % 3 != 0
				decor[Vector3i(cx + gx, top + y, cz + gz)] = WorldGen.jitter(rng, Color(0.48, 0.55, 0.30) if moss else Color(0.57, 0.56, 0.53), 0.05)
	return Vector2(o.x + (cx + 0.5) * 0.1, o.y + (cz + 0.5) * 0.1)


# ======================= KAWAŁKI =======================

static func key_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / CHUNK)), int(floor(p.z / CHUNK)))


func _chunk_origin(k: Vector2i) -> Vector2:
	return Vector2(k.x * CHUNK, k.y * CHUNK)


## Liczy tablice siatki kawałka (działa w wątku pobocznym).
func _build(k: Vector2i) -> void:
	var o := _chunk_origin(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k) ^ seed_value
	var M := N + 2
	var hts := PackedInt32Array()
	hts.resize(M * M)
	var types := PackedByteArray()
	types.resize(M * M)
	var cols := PackedColorArray()
	cols.resize(N * N)
	var skip := PackedByteArray()
	skip.resize(N * N)
	for zi in M:
		for xi in M:
			var x := o.x + (xi - 1 + 0.5) * CELL * 0.1
			var z := o.y + (zi - 1 + 0.5) * CELL * 0.1
			var s := Vector2i(T.LAND, BASE)
			if not in_home(x, z):
				s = sample(x, z)
			hts[zi * M + xi] = s.y
			types[zi * M + xi] = s.x
			if xi >= 1 and zi >= 1 and xi <= N and zi <= N:
				var i := (zi - 1) * N + (xi - 1)
				skip[i] = 1 if in_home(x, z) else 0
				cols[i] = color_for(s, x, z, rng)
	var md := VB.MeshData.new()
	var side := [0, 1, 4, 5]
	# górne ściany: scalone płaty, kolor z tekstury (ten sam wygląd, dużo mniej trójkątów)
	VB.greedy_tops(md, N, N, hts, M, M + 1, skip, CELL)
	var cimg := Image.create(N, N, false, Image.FORMAT_RGB8)
	for zi in N:
		for xi in N:
			cimg.set_pixel(xi, zi, cols[zi * N + xi])
	cimg.generate_mipmaps()
	for zi in N:
		for xi in N:
			var i := zi * N + xi
			if skip[i] == 1:
				continue
			var h := hts[(zi + 1) * M + xi + 1]
			var c := cols[i]
			for f in side:
				var fi: int = f
				var dir: Vector3i = VB.FACE_DIRS[fi]
				var nh := hts[(zi + 1 + dir.z) * M + xi + 1 + dir.x]
				if nh < h:
					if h - nh > 1:
						md.quad(Vector3(xi * CELL, nh, zi * CELL), VB.FACE_CORNERS[fi], Vector3(dir), VB.slope_color(c), Vector3(CELL, h - 1 - nh, CELL))
						md.quad(Vector3(xi * CELL, h - 1, zi * CELL), VB.FACE_CORNERS[fi], Vector3(dir), c.darkened(0.12), Vector3(CELL, 1, CELL))
					else:
						md.quad(Vector3(xi * CELL, nh, zi * CELL), VB.FACE_CORNERS[fi], Vector3(dir), c.darkened(0.12), Vector3(CELL, h - nh, CELL))
	# kępki, kamyki i kwiaty jako pojedyncze kostki
	var decor := {}
	var boulders := PackedVector2Array()
	for t in 900:
		var xi := rng.randi_range(0, N - 1)
		var zi := rng.randi_range(0, N - 1)
		var i := zi * N + xi
		var ty: int = types[(zi + 1) * M + xi + 1]
		if skip[i] == 1 or (ty != T.LAND and ty != T.SWAMP):
			continue
		if ty == T.SWAMP and t % 3 != 0:
			continue
		var cx := xi * CELL + rng.randi_range(0, 1)
		var cz := zi * CELL + rng.randi_range(0, 1)
		var top := hts[(zi + 1) * M + xi + 1]
		var wx := o.x + (xi + 0.5) * CELL * 0.1
		var wz := o.y + (zi + 0.5) * CELL * 0.1
		var dh_m := Vector2(wx, wz).distance_to(HOME_C)
		var bio := biome(wx, wz)
		if bio == Biome.HEATH and t % 2 == 0:
			# kępki wrzosu
			var hc := WorldGen.jitter(rng, Color(0.62, 0.34, 0.58), 0.05)
			decor[Vector3i(cx, top, cz)] = hc
			decor[Vector3i(cx + 1, top, cz)] = hc.darkened(0.1)
			if t % 4 == 0:
				decor[Vector3i(cx, top + 1, cz)] = hc.lightened(0.1)
			continue
		if bio == Biome.SWAMP and t % 3 == 0:
			# sitowie i pałki
			for y in 3 + t % 3:
				decor[Vector3i(cx, top + y, cz)] = WorldGen.jitter(rng, Color(0.36, 0.45, 0.16), 0.04)
			if t % 2 == 0:
				decor[Vector3i(cx, top + 3 + t % 3, cz)] = Color(0.38, 0.24, 0.12)
			continue
		if bio == Biome.ROCKY and t % 25 == 0:
			# głazy: zaokrąglone bryły 4–7 kostek, 3–7 wysokości
			boulders.append(_pile(decor, o, cx, cz, top, 2 + t % 2, 3 + rng.randi_range(0, 4), rng))
			continue
		if bio == Biome.MEADOW and wz < -16.0 and dh_m < 220.0 and t % 48 == 7 and _clear_of_caves(wx, wz, 8.0):
			# głazy na pagórkach północy – rzadko, nie tarasują wyjścia z doliny
			boulders.append(_pile(decor, o, cx, cz, top, 2 + t % 3, 4 + rng.randi_range(0, 4), rng))
			continue
		if bio == Biome.MEADOW and wz < -16.0 and dh_m < 220.0 and t % 11 == 3:
			# drobne kamienie, niższe niż kolano – władca przez nie przechodzi
			var rc := WorldGen.jitter(rng, Color(0.58, 0.57, 0.54), 0.06)
			decor[Vector3i(cx, top, cz)] = rc
			if t % 2 == 0:
				decor[Vector3i(cx + 1, top, cz)] = rc.darkened(0.08)
			continue
		if bio == Biome.SWAMP and t % 40 == 1 and ty == T.LAND:
			# martwe drzewo: goły pień z gałęziami
			var th := 14 + rng.randi_range(0, 8)
			for y in th:
				decor[Vector3i(cx, top + y, cz)] = WorldGen.jitter(rng, Color(0.36, 0.30, 0.24), 0.04)
			for kb in 3:
				var by := th - 3 - kb * 3
				var dx := 1 if kb % 2 == 0 else -1
				for q in 3:
					decor[Vector3i(cx + dx * (q + 1), top + by + q, cz)] = Color(0.34, 0.28, 0.22)
			boulders.append(Vector2(o.x + (cx + 0.5) * 0.1, o.y + (cz + 0.5) * 0.1))
			continue
		if t < 120:
			decor[Vector3i(cx, top, cz)] = WorldGen.jitter(rng, Color(0.25, 0.5, 0.18), 0.03)
			decor[Vector3i(cx, top + 1, cz)] = [Color(0.95, 0.85, 0.2), Color(0.96, 0.96, 0.96), Color(0.65, 0.45, 0.85), Color(0.9, 0.35, 0.3)][t % 4]
		elif t < 190:
			decor[Vector3i(cx, top, cz)] = WorldGen.jitter(rng, Color(0.55, 0.55, 0.53), 0.06)
		else:
			# kępki trawy, część wyższa (2 kostki)
			var gc := WorldGen.jitter(rng, Color(0.28, 0.40, 0.09), 0.04)
			decor[Vector3i(cx, top, cz)] = gc
			if t % 3 == 0:
				decor[Vector3i(cx, top + 1, cz)] = gc.lightened(0.08)
	# drzewa: lasy z szumu, świerki bliżej gór
	var trees: Array = []
	var step := 2.6
	var gz := 0.0
	while gz < CHUNK:
		var gx := 0.0
		while gx < CHUNK:
			var x := o.x + gx + rng.randf_range(0.2, step - 0.2)
			var z := o.y + gz + rng.randf_range(0.2, step - 0.2)
			gx += step
			if in_home(x, z):
				continue
			# las tam, gdzie szum lasu jest wysoki; poza nim zagajniki i pojedyncze drzewa na łąkach
			var fv := n_forest.get_noise_2d(x, z)
			var dens := 0.75 if fv > 0.22 else (0.30 if fv > 0.05 else (0.12 if fv > -0.15 else 0.05))
			# północ za doliną: wyraźniejsze lasy i zagajniki, otwarte łąki między nimi
			if z < 1.0 and Vector2(x, z).distance_to(HOME_C) < 230.0:
				dens = 0.92 if fv > 0.22 else (0.58 if fv > -0.02 else (0.20 if fv > -0.28 else 0.04))
			match biome(x, z):
				Biome.SWAMP:
					dens *= 0.35
				Biome.HEATH:
					dens *= 0.12
				Biome.ROCKY:
					dens *= 0.25
			if rng.randf() > dens:
				continue
			var s := sample(x, z)
			if s.x != T.LAND or _near_settlement(x, z, 24.0) or not _clear_of_caves(x, z, 6.0):
				continue
			var pine := s.y - BASE >= 24 or biome(x, z) == Biome.ROCKY
			trees.append([Vector3(x - o.x, (s.y - BASE) * VB.CUBE, z - o.y), 1 if pine else 0, rng.randf() * TAU, rng.randf_range(0.85, 1.15)])
		gz += step
	# miniaturka 16 x 16 do minimapy (2 m / piksel)
	var thumb := Image.create(16, 16, false, Image.FORMAT_RGB8)
	for tz in 16:
		for tx in 16:
			var i := (tz * 10 + 5) * N + tx * 10 + 5
			thumb.set_pixel(tx, tz, cols[i])
	mutex.lock()
	var brs := _make_bridges(k, o, types, hts, M, decor)
	results[k] = {"verts": md.verts, "norms": md.norms, "cols": md.cols, "idx": md.idx, "decor": decor, "trees": trees, "thumb": thumb, "boulders": boulders, "bridges": brs, "cimg": cimg}
	mutex.unlock()


func _clear_of_caves(x: float, z: float, r: float) -> bool:
	for c in cave_sites:
		var cv: Vector3 = c
		if Vector2(x - cv.x, z - cv.z).length() < r:
			return false
	return true


func _near_settlement(x: float, z: float, r: float) -> bool:
	for p in provinces:
		if p.get("settled", false) and (p["anchor"] as Vector2).distance_to(Vector2(x, z)) < r:
			return true
	return false


## Z wyniku wątku robi węzły sceny (wątek główny).
func _attach(k: Vector2i, r: Dictionary) -> void:
	var node := Node3D.new()
	var o := _chunk_origin(k)
	node.position = Vector3(o.x, -BASE * VB.CUBE, o.y)
	var mi := MeshInstance3D.new()
	var m := ArrayMesh.new()
	if not r["verts"].is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = r["verts"]
		arrays[Mesh.ARRAY_NORMAL] = r["norms"]
		arrays[Mesh.ARRAY_COLOR] = r["cols"]
		arrays[Mesh.ARRAY_INDEX] = r["idx"]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if r.has("cimg"):
			m.surface_set_material(0, VB.cell_material(ImageTexture.create_from_image(r["cimg"]), Rect2(o, Vector2(CHUNK, CHUNK))))
		else:
			m.surface_set_material(0, VB.material())
	mi.mesh = m
	node.add_child(mi)
	if not r["decor"].is_empty():
		var dm := MeshInstance3D.new()
		dm.mesh = VB.build_mesh(r["decor"])
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(dm)
	# drzewa: jeden MultiMesh na odmianę
	var groups := {}
	bridges[k] = r.get("bridges", [])
	if main:
		main.begin_chunk_solids(k)
		for bp in r.get("boulders", PackedVector2Array()):
			main.add_solid_point(bp.x, bp.y)   # głazy blokują władcę
	for t in r["trees"]:
		var tp: Vector3 = t[0]
		if main:
			main.add_solid_point(o.x + tp.x, o.y + tp.z)   # pień drzewa = przeszkoda dla władcy
		var kind: int = t[1]
		var lst: Array = oak_meshes if kind == 0 else pine_meshes
		var vi := int(absf(t[2]) * 100.0) % lst.size()
		var gk := Vector2i(kind, vi)
		if not groups.has(gk):
			groups[gk] = []
		groups[gk].append(t)
	for gk in groups:
		var lst2: Array = oak_meshes if gk.x == 0 else pine_meshes
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = lst2[gk.y]
		mm.instance_count = groups[gk].size()
		for i in groups[gk].size():
			var t: Array = groups[gk][i]
			var sc: float = t[3]
			var tr := Transform3D(Basis(Vector3.UP, t[2]).scaled(Vector3(sc, sc, sc)), t[0] + Vector3(0, BASE * VB.CUBE, 0))
			mm.set_instance_transform(i, tr)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		node.add_child(mmi)
		if VB.proxies.has(mm.mesh):
			# cień drzew z uproszczonych brył – ta sama rozstawa, dużo mniej trójkątów w przebiegu cieni
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sm := MultiMesh.new()
			sm.transform_format = MultiMesh.TRANSFORM_3D
			sm.mesh = VB.proxies[mm.mesh]
			sm.instance_count = mm.instance_count
			for i in mm.instance_count:
				sm.set_instance_transform(i, mm.get_instance_transform(i))
			var smi := MultiMeshInstance3D.new()
			smi.multimesh = sm
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			node.add_child(smi)
	add_child(node)
	chunks[k] = node
	thumbs[k] = r["thumb"]
	_spawn_settlements(k)
	if main:
		main.end_chunk_solids()


## Mosty: co drugi kawałek szuka rzeki przecinającej jego środkową linię (wzdłuż x i wzdłuż z)
## i kładzie nad nią drewniany most z barierkami. Zwraca prostokąty pomostów (metry).
func _make_bridges(k: Vector2i, o: Vector2, types: PackedByteArray, hts: PackedInt32Array, M: int, decor: Dictionary) -> Array:
	var out := []
	if (k.x + k.y) % 2 != 0:
		return out
	var mid := N / 2
	for along_x in [true, false]:
		var start := -1
		for i in N:
			var xi: int = i if along_x else mid
			var zi: int = mid if along_x else i
			var t: int = types[(zi + 1) * M + xi + 1]
			if t == T.RIVER:
				if start < 0:
					start = i
			elif start >= 0:
				var end := i - 1
				var length := end - start + 1
				var ok: bool = start > 2 and length >= 2 and length <= 60 and (t == T.LAND or t == T.BEACH)
				if ok:
					var xi0: int = start if along_x else mid
					var zi0: int = mid if along_x else start
					var before: int = types[(zi0 + 1 - (0 if along_x else 1)) * M + xi0 + 1 - (1 if along_x else 0)]
					ok = before == T.LAND or before == T.BEACH
				if ok:
					out.append(_bridge_voxels(o, along_x, start - 2, end + 2, mid, decor))
					break
				start = -1
	return out


func _bridge_voxels(o: Vector2, along_x: bool, a: int, b: int, mid: int, decor: Dictionary) -> Rect2:
	var plank := Color(0.55, 0.38, 0.22)
	var dark := Color(0.40, 0.27, 0.15)
	var w0 := (mid - 2) * CELL
	var w1 := (mid + 3) * CELL - 1
	for u in range(a * CELL, (b + 1) * CELL):
		for w in range(w0, w1 + 1):
			var c := plank if (u / 2) % 2 == 0 else plank.darkened(0.08)
			var key := Vector3i(u, BASE, w) if along_x else Vector3i(w, BASE, u)
			decor[key] = c
			if w == w0 or w == w1:
				var post := (u % 6 == 0)
				for y in range(BASE + 1, BASE + (5 if post else 1) + 1):
					var kk := Vector3i(u, y, w) if along_x else Vector3i(w, y, u)
					decor[kk] = dark if post else plank
				var rk := Vector3i(u, BASE + 4, w) if along_x else Vector3i(w, BASE + 4, u)
				decor[rk] = dark
	var p0 := Vector2(a * CELL * 0.1, (mid - 2) * CELL * 0.1)
	var sz := Vector2((b - a + 1) * CELL * 0.1, 5 * CELL * 0.1)
	if along_x:
		return Rect2(o + p0 + Vector2(0, 0.15), sz - Vector2(0, 0.3))
	return Rect2(o + Vector2(p0.y + 0.15, p0.x), Vector2(sz.y - 0.3, sz.x))


func _wanted(center: Vector3, radius: float) -> Array:
	var out := []
	var kc := key_of(center)
	var rc := int(ceil(radius / CHUNK)) + 1
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var k := kc + Vector2i(dx, dz)
			var o := _chunk_origin(k)
			if not WORLD.intersects(Rect2(o, Vector2(CHUNK, CHUNK))):
				continue
			if HOME.encloses(Rect2(o, Vector2(CHUNK, CHUNK))):
				continue
			var cc := o + Vector2(CHUNK, CHUNK) * 0.5
			var d := cc.distance_to(Vector2(center.x, center.z))
			if d <= radius + CHUNK * 0.71:
				out.append([d, k])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(a): return a[1])


## Buduje od razu (bez wątków) kawałki w promieniu – start gry, zrzuty ekranu.
func generate_sync(center: Vector3, radius: float) -> void:
	for k in _wanted(center, radius):
		if chunks.has(k):
			continue
		_build(k)
		_attach(k, results[k])
		results.erase(k)


## Co klatkę: zleca budowę brakujących kawałków w tle, dołącza gotowe, usuwa dalekie.
func update(center: Vector3, radius: float) -> void:
	if not streaming:
		return
	mutex.lock()
	var ready := results.keys()
	mutex.unlock()
	var attached := 0
	for k in ready:
		if attached >= 2:
			break
		mutex.lock()
		var r: Dictionary = results[k]
		results.erase(k)
		mutex.unlock()
		if tasks.has(k):
			WorkerThreadPool.wait_for_task_completion(tasks[k])
			tasks.erase(k)
		if not chunks.has(k):
			_attach(k, r)
			attached += 1
	for k in _wanted(center, radius):
		if tasks.size() >= 3:
			break
		if chunks.has(k) or tasks.has(k):
			continue
		tasks[k] = WorkerThreadPool.add_task(_build.bind(k))
	# usuwanie dalekich
	for k in chunks.keys():
		var cc := _chunk_origin(k) + Vector2(CHUNK, CHUNK) * 0.5
		if cc.distance_to(Vector2(center.x, center.z)) > radius + CHUNK * 1.5:
			if main:
				main.clear_chunk_solids(k)
			bridges.erase(k)
			chunks[k].queue_free()
			chunks.erase(k)
			for pi in village_nodes.keys():
				var vn: Node3D = village_nodes[pi]
				if key_of(vn.position) == k:
					vn.queue_free()
					village_nodes.erase(pi)


func wait_all() -> void:
	for k in tasks.keys():
		WorkerThreadPool.wait_for_task_completion(tasks[k])
	tasks.clear()


# ======================= PROWINCJE =======================

func _make_provinces() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + 7
	var span := WORLD.size.x / PROV_GRID
	var home_i := -1
	var best := INF
	for gz in PROV_GRID:
		for gx in PROV_GRID:
			var c := WORLD.position + Vector2((gx + 0.5) * span, (gz + 0.5) * span)
			c += Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40))
			provinces.append({"seed": c, "anchor": c, "owner": Owner.FREE, "name": "", "color": Color(0.6, 0.6, 0.6), "kind": "", "village": "", "relation": 0})
			var d := c.distance_to(HOME_C)
			if d < best:
				best = d
				home_i = provinces.size() - 1
	provinces[home_i]["seed"] = HOME_C
	provinces[home_i]["anchor"] = HOME_C
	provinces[home_i]["owner"] = Owner.PLAYER
	# nazwy i właściciele: 6 wiosek, 6 obozów bandytów, reszta wolna
	var names := PROV_NAMES.duplicate()
	var order := []
	for i in provinces.size():
		if i != home_i:
			order.append(i)
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	provinces[home_i]["name"] = names[0]
	var ni := 1
	for idx in order.size():
		var pi: int = order[idx]
		provinces[pi]["name"] = names[ni % names.size()]
		ni += 1
		if idx < 12:
			provinces[pi]["settled"] = true
		if idx < 6:
			provinces[pi]["owner"] = Owner.VILLAGE
			provinces[pi]["color"] = VILLAGE_COLORS[idx]
			provinces[pi]["kind"] = VILLAGE_KINDS[idx]
			provinces[pi]["village"] = provinces[pi]["name"].split(" ")[-1]
		elif idx < 12:
			provinces[pi]["owner"] = Owner.BANDITS
			provinces[pi]["color"] = Color(0.25, 0.20, 0.18)
	# kotwice osad: najbliższy płaski teren od nasionka
	var placed: Array = [HOME_C]
	for p in provinces:
		if p["owner"] == Owner.PLAYER:
			continue
		var a: Vector2 = p["seed"]
		var found := a
		for r in [0.0, 30.0, 60.0, 90.0, 120.0]:
			var ok := false
			for ang in 8:
				var c2: Vector2 = a + Vector2(cos(ang * TAU / 8.0), sin(ang * TAU / 8.0)) * r
				if not WORLD.grow(-60).has_point(c2):
					continue
				if p["owner"] != Owner.FREE and placed.any(func(q): return (q as Vector2).distance_to(c2) < 320.0):
					continue
				var mv := n_mount.get_noise_2d(c2.x, c2.y)
				if mv < 0.1 and n_lake.get_noise_2d(c2.x, c2.y) < 0.3:
					found = c2
					ok = true
					break
			if ok:
				break
		p["anchor"] = found
		if p["owner"] != Owner.FREE:
			placed.append(found)


## Indeks prowincji w punkcie (najbliższe nasionko, granice lekko pofalowane).
func province_at(p: Vector3) -> int:
	var v := Vector2(p.x, p.z) + Vector2(n_warp.get_noise_2d(p.x, p.z), n_warp.get_noise_2d(p.z + 500.0, p.x)) * 40.0
	var bi := 0
	var bd := INF
	for i in provinces.size():
		var d: float = v.distance_squared_to(provinces[i]["seed"])
		if d < bd:
			bd = d
			bi = i
	return bi


func home_province() -> int:
	return province_at(Vector3(32, 0, 32))


func owner_name(o: int) -> String:
	return ["wolna", "Twoja", "wioska", "bandyci"][o]


## Osady (wioski i obozy) pojawiają się, gdy ich kawałek się wczyta.
func _spawn_settlements(k: Vector2i) -> void:
	for i in provinces.size():
		var p: Dictionary = provinces[i]
		if not p.get("settled", false) or p.get("destroyed", false):
			continue
		if village_nodes.has(i):
			continue
		var a: Vector2 = p["anchor"]
		if key_of(Vector3(a.x, 0, a.y)) != k:
			continue
		village_nodes[i] = _make_village(i) if p.get("kind", "") != "" else _make_camp(i)


func _make_village(i: int) -> Node3D:
	var p: Dictionary = provinces[i]
	var a: Vector2 = p["anchor"]
	var root := Node3D.new()
	root.position = Vector3(a.x, 0, a.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + i * 101
	var K = main.BuildingScript.Kind
	var plan := [[K.HOUSE, 1], [K.HOUSE, 2], [K.TAVERN, 0], [K.HOUSE, 1], [K.CHAPEL, 0], [K.HOUSE, 3], [K.MARKET, 0], [K.HOUSE, 2], [K.WELL, 0]]
	for j in plan.size():
		var ang := TAU * j / (plan.size() - 1) + rng.randf_range(-0.1, 0.1)
		var rad := 11.0 + rng.randf_range(-1.0, 2.0)
		var pos := Vector3(cos(ang), 0, sin(ang)) * rad
		if plan[j][0] == K.WELL:
			pos = Vector3.ZERO
		var bm: Dictionary = main.building_meshes[plan[j][0]]
		var body: Mesh = bm["body"]
		var glow: Mesh = bm["glow"]
		if plan[j][0] == K.HOUSE and plan[j][1] > 1:
			body = bm["levels"][plan[j][1] - 1]["body"]
			glow = bm["levels"][plan[j][1] - 1]["glow"]
		var b := Node3D.new()
		b.position = pos
		b.rotation.y = atan2(-pos.x, -pos.z) + PI if pos != Vector3.ZERO else 0.0
		main.add_rect_obstacle(root.transform * b.transform, bm["info"]["size"])
		var mi := MeshInstance3D.new()
		mi.mesh = body
		b.add_child(mi)
		var gi := MeshInstance3D.new()
		gi.mesh = glow
		b.add_child(gi)
		root.add_child(b)
	# sztandar w kolorze rodu
	var v := {}
	for y in 40:
		v[Vector3i(0, y, 0)] = Color(0.40, 0.26, 0.14)
	for y in range(26, 40):
		for x in range(1, 11):
			v[Vector3i(x, y, 0)] = p["color"] if (y < 38 and y > 27) or x % 3 else p["color"].darkened(0.3)
	var ban := MeshInstance3D.new()
	ban.mesh = VB.build_mesh(v)
	ban.position = Vector3(2.5, 0, 2.5)
	root.add_child(ban)
	for j in 4:
		var vil = main.VillagerScript.new()
		vil.main = main
		vil.shirt = p["color"].lightened(0.35)
		vil.apron = p["color"].darkened(0.1)
		vil.set_meta("t", "mieszkaniec wsi %s" % p["name"])
		vil.position = Vector3(cos(j * 1.7) * 4.0, 0, sin(j * 1.7) * 4.0)
		root.add_child(vil)
	add_child(root)
	return root


func _make_camp(i: int) -> Node3D:
	var a: Vector2 = provinces[i]["anchor"]
	var root := Node3D.new()
	root.position = Vector3(a.x, 0, a.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + i * 77
	var pal := MeshInstance3D.new()
	var pvox: Dictionary = BuildingsGen.palisade(rng, 60.0)
	pal.mesh = VB.build_mesh(pvox)
	root.add_child(pal)
	main.add_voxel_obstacles(pvox, root.transform)
	for j in 2:
		var hut := MeshInstance3D.new()
		var hvox: Dictionary = BuildingsGen.bandit_hut(rng)
		hut.mesh = VB.build_mesh(hvox)
		hut.position = Vector3(-2.5 + j * 5.0, 0, -2.0)
		root.add_child(hut)
		main.add_voxel_obstacles(hvox, root.transform * hut.transform)
	var fire := MeshInstance3D.new()
	var fvox: Dictionary = BuildingsGen.campfire_voxels(rng, false)
	fire.mesh = VB.build_mesh(fvox)
	fire.position = Vector3(0, 0, 2.0)
	root.add_child(fire)
	main.add_voxel_obstacles(fvox, root.transform * fire.transform, 1)
	var fl := MeshInstance3D.new()
	fl.mesh = VB.build_mesh(BuildingsGen.campfire_flames(), VB.glow_material())
	fl.position = fire.position
	root.add_child(fl)
	for j in 3:
		var b = main.VillagerScript.new()
		b.main = main
		b.shirt = Color(0.30, 0.12, 0.10)
		b.apron = Color(0.18, 0.16, 0.15)
		b.hat_color = Color(0.20, 0.18, 0.17)
		b.trousers = Color(0.22, 0.20, 0.18)
		b.set_meta("t", "bandyta")
		b.position = Vector3(cos(j * 2.1) * 2.2, 0, 2.0 + sin(j * 2.1) * 2.2)
		root.add_child(b)
	add_child(root)
	return root


# ======================= MAPA ŚWIATA =======================

## Mapa świata 256 x 256 (8 m / piksel). Teren liczy się raz, na kopii szumu i prowincji
## (osobny węzeł, nie ten świat) – wątek mapy nie wchodzi w ten sam skrypt co budowa kawałków.
## Kolory właścicieli nakładamy od nowa przy każdym otwarciu mapy.
var map_task := -1
var map_calc: Node = null
var map_base: Image = null
var map_pid := PackedInt32Array()


## Kopia danych terenu do wątku mapy. Nie dzieli FastNoiseLite ani słownika prowincji ze światem.
func _make_map_calc() -> Node:
	var calc = get_script().new()
	calc.seed_value = seed_value
	calc.n_mount = n_mount.duplicate()
	calc.n_detail = n_detail.duplicate()
	calc.n_forest = n_forest.duplicate()
	calc.n_lake = n_lake.duplicate()
	calc.n_river = n_river.duplicate()
	calc.n_warp = n_warp.duplicate()
	calc.n_hill = n_hill.duplicate()
	calc.n_biome = n_biome.duplicate()
	calc.n_biome2 = n_biome2.duplicate()
	calc.cave_sites = cave_sites.duplicate()
	var prov := []
	for p in provinces:
		prov.append({
			"seed": p["seed"], "anchor": p["anchor"], "settled": p.get("settled", false),
			"owner": int(p.get("owner", 0)), "color": p.get("color", Color(0.6, 0.6, 0.6)),
		})
	calc.provinces = prov
	return calc


## Mapę świata liczymy w tle (wątek), żeby klawisz M nie zamrażał gry.
func request_world_map() -> void:
	if map_task != -1 or map_base != null:
		return
	map_calc = _make_map_calc()
	map_task = WorkerThreadPool.add_task(Callable(map_calc, "_compute_map_data"))


## true, gdy teren mapy jest gotowy (kolory właścicieli i tak odświeża rebake).
func poll_world_map() -> bool:
	if map_task != -1 and WorkerThreadPool.is_task_completed(map_task):
		WorkerThreadPool.wait_for_task_completion(map_task)
		map_task = -1
		var d: Dictionary = map_calc.map_result if map_calc else {}
		map_base = d.get("base", null)
		map_pid = d.get("pid", PackedInt32Array())
		rebake_map_owners()
		if is_instance_valid(map_calc):
			map_calc.map_result.clear()
			map_calc.free()
		map_calc = null
	return map_base != null and map_task == -1


func build_world_map() -> Image:
	if map_base != null:
		return rebake_map_owners()
	if map_task != -1:
		while not poll_world_map():
			OS.delay_msec(1)
		return map_img
	var calc := _make_map_calc()
	var d: Dictionary = calc._compute_map_body()
	calc.free()
	map_base = d["base"]
	map_pid = d["pid"]
	return rebake_map_owners()


## Nakłada aktualnych właścicieli prowincji na gotowy teren mapy (wątek główny).
func rebake_map_owners() -> Image:
	if map_base == null:
		return map_img
	var img := map_base.duplicate() as Image
	var S: int = img.get_width()
	for z in S:
		for x in S:
			var pi: int = map_pid[z * S + x]
			var c: Color = img.get_pixel(x, z)
			var o: int = provinces[pi]["owner"]
			if o == Owner.PLAYER:
				c = c.lerp(Color(0.95, 0.80, 0.30), 0.25)
			elif o == Owner.VILLAGE:
				c = c.lerp(provinces[pi]["color"], 0.22)
			elif o == Owner.BANDITS:
				c = c.lerp(Color(0.15, 0.10, 0.08), 0.30)
			img.set_pixel(x, z, c)
	for z in range(1, S):
		for x in range(1, S):
			var a: int = map_pid[z * S + x]
			if a != map_pid[z * S + x - 1] or a != map_pid[(z - 1) * S + x]:
				img.set_pixel(x, z, Color(0.12, 0.09, 0.06))
	map_img = img
	return img


## Po zmianie właściciela: odśwież kolory, jeśli teren mapy już jest policzony.
func refresh_map_owners() -> void:
	if map_base == null:
		map_img = null
		return
	rebake_map_owners()


var map_result: Dictionary = {}


## Wątek zapisuje wynik na kopii świata; główny wątek czyta go po wait_for_task_completion.
func _compute_map_data() -> void:
	map_result = _compute_map_body()


## Teren mapy bez kolorów właścicieli. Wołane na kopii świata, w wątku.
func _compute_map_body() -> Dictionary:
	var S := 256
	var base := Image.create(S, S, false, Image.FORMAT_RGB8)
	var pid := PackedInt32Array()
	pid.resize(S * S)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for z in S:
		for x in S:
			var wx := WORLD.position.x + (x + 0.5) * 8.0
			var wz := WORLD.position.y + (z + 0.5) * 8.0
			var s := Vector2i(T.LAND, BASE)
			if not in_home(wx, wz):
				s = sample(wx, wz)
			var c := color_for(s, wx, wz, rng)
			if s.x == T.LAND and n_forest.get_noise_2d(wx, wz) > 0.22 and Vector2(wx, wz).distance_to(HOME_C) > 40.0:
				c = Color(0.20, 0.36, 0.12)
			pid[z * S + x] = province_at(Vector3(wx, 0, wz))
			base.set_pixel(x, z, c)
	return {"base": base, "pid": pid}


## Przed usunięciem świata (wyjście z gry, przeładowanie): poczekaj na wątki budujące kawałki.
func _exit_tree() -> void:
	streaming = false
	wait_all()
	if map_task != -1:
		WorkerThreadPool.wait_for_task_completion(map_task)
		map_task = -1
	if is_instance_valid(map_calc):
		map_calc.free()
		map_calc = null
