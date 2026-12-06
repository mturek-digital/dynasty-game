extends RefCounted
## Generuje świat z kostek: teren, góry, ścieżkę, kałuże, kwiaty, chatę, świerki, kłody.

const VB = preload("res://scripts/voxel_builder.gd")

const W := 640            # szerokość mapy w kostkach (64 m)
const D := 640            # głębokość mapy w kostkach (64 m)
const BASE := 5           # grubość gruntu w kostkach
const MOUNTAIN_Z := 70    # pas gór na północy mapy
static var world_seed := 2026


## Szum wspólny dla doliny i świata (pogórze na północy musi się zgadzać na granicy).
static func band_noise() -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = world_seed + 2
	nz.frequency = 0.05
	return nz


## Pogórze i góry na północ od doliny (kostki ponad BASE): tarasy co 4 kostki, nieregularny brzeg,
## łagodne wzgórza przy dolinie, wyżej skały i śnieg (rosną przez ~70 m na północ).
static func band_e(xm: float, zm: float, nz: FastNoiseLite) -> float:
	var taper := smoothstep(-90.0, -50.0, xm) * (1.0 - smoothstep(114.0, 154.0, xm))
	if zm >= 7.0 or taper <= 0.0:
		return 0.0
	var edge := 7.0 - absf(nz.get_noise_2d(xm * 0.6, 900.0)) * 4.5
	if zm >= edge:
		return 0.0
	var tz := clampf((edge - zm) / 7.0, 0.0, 1.0)
	var far := clampf(-zm / 70.0, 0.0, 1.0)
	var n2 := nz.get_noise_2d(xm * 0.35, zm * 0.35) * 0.5 + 0.5
	var e := (pow(tz, 1.3) * 26.0 + pow(far, 1.2) * 74.0) * (0.55 + 0.45 * n2) * taper
	return floorf(e / 4.0) * 4.0

# Kałuże: x, promień, z (w kostkach)
const PUDDLES := [Vector3(125, 4, 181), Vector3(152, 5, 190), Vector3(228, 6, 160), Vector3(60, 5, 240)]

# Pozycja chaty w kostkach (lewy górny róg) i jej wymiary
const HOUSE_X := 100
const HOUSE_Z := 130
const HOUSE_W := 50
const HOUSE_D := 40


static func jitter(rng: RandomNumberGenerator, c: Color, amount: float = 0.06) -> Color:
	var k := rng.randf_range(-amount, amount)
	return Color(clampf(c.r + k, 0.0, 1.0), clampf(c.g + k, 0.0, 1.0), clampf(c.b + k, 0.0, 1.0))


## Bruk: cegiełki 4 x 2 kostki z ciemniejszymi spoinami.
static func cobble_color(rng: RandomNumberGenerator, x: int, z: int) -> Color:
	var row := z / 2
	var off := (row % 2) * 2
	if z % 2 == 0 or (x + off) % 4 == 0:
		return jitter(rng, Color(0.55, 0.42, 0.30), 0.02)
	var brick := (x + off) / 4 * 7 + row * 13
	var tone := float(brick % 5) / 5.0
	return jitter(rng, Color(0.70, 0.52, 0.36).lerp(Color(0.80, 0.63, 0.45), tone), 0.02)


static func is_path(x: int, z: int) -> bool:
	# od drzwi chaty na południe, potem na wschód do lasu
	var wob := int(2.0 * sin(float(x) * 0.37) + 1.5 * sin(float(z) * 0.29))
	if absi(x - 125) <= 5 + wob % 2 and z >= 170 and z <= 196:
		return true
	if absi(z - 191) <= 5 + wob and x >= 120 and x <= 215:
		return true
	return false


# Strumień: płynie z gór na południe, meandruje (w kostkach)
const STREAM_START_Z := 66
const BRIDGE := Rect2i(192, 184, 16, 14)   # x, z, szer., głęb.
const GARDEN := Rect2i(80, 204, 34, 28)
static var camp_start := false    # nowa gra w obozowisku: bez ogródka, flag, latarni i skrzyń
static var solid_decor: PackedVector2Array      # środki zajętych kolumn (m) – kolizje władcy
static var last_colors: PackedColorArray   # kolory terenu (do minimapy)


# Jezioro z plażą na południowym wschodzie (w kostkach)
const LAKE := Vector2(545, 545)
const LAKE_R := 75.0


## 0 = ląd, 1 = woda, 2 = plaża
static func lake_at(x: int, z: int) -> int:
	var p := Vector2(x, z)
	var d := p.distance_to(LAKE) - 8.0 * sin(atan2(z - LAKE.y, x - LAKE.x) * 3.0)
	if d <= LAKE_R:
		return 1
	if d <= LAKE_R + 14.0:
		return 2
	return 0


static func stream_center(z: int) -> float:
	return 195.0 + 12.0 * sin(float(z) * 0.035)


## 0 = brak, 1 = woda, 2 = kamienny brzeg
static func stream_at(x: int, z: int) -> int:
	if z < STREAM_START_Z:
		return 0
	var d := absf(float(x) - stream_center(z))
	if d <= 4.0:
		return 1
	if d <= 5.5:
		return 2
	return 0


## Czy punkt w metrach leży w strumieniu (z brzegiem).
static func is_stream_m(p: Vector3) -> bool:
	return stream_at(int(p.x * 10.0), int(p.z * 10.0)) != 0


## Pomost mostu nad strumieniem doliny (w metrach).
static func bridge_rect_m() -> Rect2:
	return Rect2(BRIDGE.position.x * 0.1, BRIDGE.position.y * 0.1 + 0.15, BRIDGE.size.x * 0.1, BRIDGE.size.y * 0.1 - 0.3)


## Strumień blokuje przejście – poza mostem (ludzie i zwierzęta nie brodzą).
static func stream_blocks(p: Vector3) -> bool:
	return is_stream_m(p) and not bridge_rect_m().has_point(Vector2(p.x, p.z))


static func is_puddle(x: int, z: int) -> bool:
	for p in PUDDLES:
		var pp: Vector3 = p
		var dx := (float(x) - pp.x) / pp.y
		var dz := (float(z) - pp.z) / (pp.y * 0.7)
		if dx * dx + dz * dz < 1.0:
			return true
	return false


static func is_reserved(x: int, z: int) -> bool:
	# chata + margines i plac magazynu
	if x >= HOUSE_X - 18 and x < HOUSE_X + HOUSE_W + 14 and z >= HOUSE_Z - 5 and z < HOUSE_Z + HOUSE_D + 14:
		return true
	if x >= 145 and x <= 190 and z >= 168 and z <= 190:
		return true
	if x >= 120 and x <= 176 and z >= 192 and z <= 242:   # magazyn i plac przed nim
		return true
	return false


static func build_terrain(rng: RandomNumberGenerator) -> Node3D:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.02
	var bnz := band_noise()

	var heights := PackedInt32Array()
	heights.resize(W * D)
	var colors := PackedColorArray()
	colors.resize(W * D)

	var grass := Color(0.44, 0.55, 0.12)
	var grass_light := Color(0.52, 0.62, 0.17)
	var dirt := Color(0.80, 0.66, 0.47)
	var water := Color(0.45, 0.62, 0.82)
	var rock := Color(0.48, 0.47, 0.46)
	var snow := Color(0.93, 0.95, 0.97)
	var slope := Color(0.42, 0.50, 0.18)

	for z in D:
		for x in W:
			var i := z * W + x
			var h := BASE
			var n := noise.get_noise_2d(float(x), float(z))
			var c := jitter(rng, grass, 0.03).lerp(grass_light, smoothstep(-0.1, 0.35, n) * 0.85)
			var be := 0.0   # dolina zostaje płaska; pagórki zaczynają się za jej północnym brzegiem (world_chunks._north schodzi tam do 0)
			if be > 0.0:
				h = BASE + int(be)
				var e := h - BASE
				if e > 62:
					c = jitter(rng, snow, 0.03)
				elif e > 28:
					c = jitter(rng, rock, 0.06)
				elif e > 10:
					c = jitter(rng, slope, 0.04)
			elif lake_at(x, z) == 1:
				var d2 := Vector2(x, z).distance_to(LAKE)
				h = BASE - 3 if d2 < LAKE_R * 0.7 else BASE - 2
				c = jitter(rng, Color(0.22, 0.40, 0.66).lerp(Color(0.40, 0.62, 0.82), clampf(d2 / LAKE_R, 0.0, 1.0)), 0.02)
			elif lake_at(x, z) == 2:
				c = jitter(rng, Color(0.88, 0.80, 0.58), 0.04)
			elif stream_at(x, z) == 1:
				h = BASE - 2
				var wave := 0.5 + 0.5 * sin(float(x) * 0.9 + float(z) * 0.4)
				c = jitter(rng, Color(0.33, 0.52, 0.76).lerp(Color(0.52, 0.70, 0.88), wave * 0.5), 0.02)
			elif stream_at(x, z) == 2:
				c = jitter(rng, Color(0.56, 0.56, 0.55), 0.07)
			elif is_puddle(x, z):
				h = BASE - 1
				c = jitter(rng, water, 0.02)
			elif is_path(x, z):
				c = cobble_color(rng, x, z)
			heights[i] = h
			colors[i] = c

	# Dekoracje: kwiaty, kępki trawy, kamyki
	var decor := {}
	var flower_cols := [Color(0.95, 0.85, 0.2), Color(0.96, 0.96, 0.96), Color(0.65, 0.45, 0.85), Color(0.9, 0.35, 0.3)]
	for k in 20000:
		var x := rng.randi_range(0, W - 1)
		var z := rng.randi_range(MOUNTAIN_Z + 5, D - 1)
		var i := z * W + x
		if heights[i] != BASE or is_path(x, z) or is_reserved(x, z) or stream_at(x, z) != 0 or lake_at(x, z) != 0 or GARDEN.grow(3).has_point(Vector2i(x, z)):
			continue
		var top := heights[i]
		if k < 500 and z > 165 and z < 270 and x > 50 and x < 210:
			var fc: Color = flower_cols[rng.randi_range(0, flower_cols.size() - 1)]
			decor[Vector3i(x, top, z)] = jitter(rng, Color(0.25, 0.5, 0.18), 0.03)
			decor[Vector3i(x, top + 1, z)] = jitter(rng, fc, 0.04)
		elif k < 1250:
			decor[Vector3i(x, top, z)] = jitter(rng, Color(0.55, 0.55, 0.53), 0.06)
		else:
			decor[Vector3i(x, top, z)] = jitter(rng, Color(0.28, 0.40, 0.09), 0.04)

	_add_props(rng, decor, heights)
	var before_stream := decor.size()
	var pre_keys := {}
	for k in decor:
		pre_keys[k] = true
	_add_stream_props(rng, decor)
	var stream_keys := {}
	if decor.size() != before_stream:
		for k in decor:
			if not pre_keys.has(k):
				stream_keys[k] = true   # sitowie i kamienie w strumieniu – władca przez nie brodzi
	if not camp_start:
		_add_garden(rng, decor)

	# kolizje władcy: kolumny dekoracji wyższe niż 20 cm (płoty, skrzynie, latarnie, krzaki, kamienie)
	solid_decor.clear()
	for k in decor:
		if k.x < 0 or k.z < 0 or k.x >= W or k.z >= D:
			continue
		var rel: int = k.y - heights[k.z * W + k.x]
		if rel >= 2 and rel <= 18 and not BRIDGE.has_point(Vector2i(k.x, k.z)) and not stream_keys.has(k):
			solid_decor.append(Vector2(k.x + 0.5, k.z + 0.5) * VB.CUBE)
	last_colors = colors
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	terrain.position.y = -BASE * VB.CUBE
	# grunt w kawałkach 8 x 8 m: karta rysuje tylko to, co widać na ekranie.
	# Grunt nie rzuca cienia (jest prawie płaski), ale cienie domów, drzew i ludzi na nim leżą.
	var ground := Node3D.new()
	ground.name = "Ground"
	terrain.add_child(ground)
	var TILE := 80
	# kolory kostek w teksturze, górne ściany jako duże płaty (ten sam wygląd, ~40× mniej trójkątów)
	var gmat := VB.cell_material(VB.cell_texture(colors, W, D), Rect2(0, 0, W * VB.CUBE, D * VB.CUBE))
	for tz in range(0, D, TILE):
		for tx in range(0, W, TILE):
			var gm := MeshInstance3D.new()
			gm.mesh = VB.build_heightmap(W, D, heights, colors, Rect2i(tx, tz, mini(TILE, W - tx), mini(TILE, D - tz)), gmat)
			gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ground.add_child(gm)
	var dm := MeshInstance3D.new()
	dm.name = "Decor"
	dm.mesh = VB.build_mesh(decor)
	dm.add_to_group("small_props")   # przy niższej jakości grafiki bez cienia
	terrain.add_child(dm)
	return terrain


## Chata z bali z dwuspadowym dachem, drzwiami, oknami i kominem.
static func build_house(rng: RandomNumberGenerator) -> Node3D:
	var v := {}
	var hw := HOUSE_W
	var hd := HOUSE_D
	var wall_h := 27
	var log_a := Color(0.55, 0.36, 0.20)
	var log_b := Color(0.48, 0.31, 0.17)
	var seam := Color(0.30, 0.20, 0.12)
	var stone := Color(0.50, 0.49, 0.47)

	# kamienny fundament
	for x in range(-1, hw + 1):
		for z in range(-1, hd + 1):
			if x <= 0 or x >= hw - 1 or z <= 0 or z >= hd - 1:
				v[Vector3i(x, 0, z)] = jitter(rng, stone, 0.07)

	# ściany z bali: bale na zmianę wystają na narożnikach
	for y in range(1, wall_h + 1):
		var row := (y - 1) / 3
		var base_c := log_a if row % 2 == 0 else log_b
		var is_seam := (y - 1) % 3 == 0
		var ext_x := 2 if row % 2 == 0 else 0
		var ext_z := 2 if row % 2 == 1 else 0
		for x in range(-ext_x, hw + ext_x):
			for z in [0, hd - 1]:
				v[Vector3i(x, y, z)] = jitter(rng, seam, 0.03) if is_seam else jitter(rng, base_c, 0.04)
		for z in range(-ext_z, hd + ext_z):
			for x in [0, hw - 1]:
				v[Vector3i(x, y, z)] = jitter(rng, seam, 0.03) if is_seam else jitter(rng, base_c, 0.04)

	# drzwi (front = południe, z = hd-1), cofnięte o jedną kostkę
	for x in range(21, 30):
		for y in range(1, 21):
			v.erase(Vector3i(x, y, hd - 1))
			var plank := Color(0.36, 0.22, 0.12) if x % 3 == 0 else Color(0.42, 0.27, 0.15)
			v[Vector3i(x, y, hd - 2)] = jitter(rng, plank, 0.02)
	v[Vector3i(27, 10, hd - 1)] = Color(0.2, 0.2, 0.2) # klamka

	var glow := {}
	# okna z okiennicami: świecą ciepłym światłem, krzyż ramy w środku
	var glass := Color(1.0, 0.78, 0.40)
	var frame := Color(0.30, 0.19, 0.10)
	var shutter := Color(0.62, 0.45, 0.25)
	for wx in [6, 36]:
		var wxi: int = wx
		for x in range(wxi, wxi + 8):
			for y in range(10, 18):
				v.erase(Vector3i(x, y, hd - 1))
				if x == wxi + 3 or x == wxi + 4 or y == 13:
					v[Vector3i(x, y, hd - 2)] = frame
				else:
					glow[Vector3i(x, y, hd - 2)] = jitter(rng, glass, 0.03)
		# skrzynka z kwiatami pod oknem
		for x in range(wxi - 1, wxi + 9):
			for z in range(hd, hd + 2):
				v[Vector3i(x, 8, z)] = jitter(rng, Color(0.45, 0.28, 0.15), 0.03)
				v[Vector3i(x, 9, z)] = jitter(rng, Color(0.30, 0.48, 0.14), 0.05)
				if (x + z) % 3 == 0:
					v[Vector3i(x, 10, z)] = Color(0.97, 0.97, 0.94) if x % 2 == 0 else Color(0.98, 0.85, 0.30)
		for y in range(10, 18):
			for sx in [wxi - 2, wxi - 1, wxi + 8, wxi + 9]:
				v[Vector3i(sx, y, hd)] = jitter(rng, shutter, 0.03)
	for z in range(16, 24):
		for y in range(10, 18):
			v.erase(Vector3i(0, y, z))
			if z == 19 or z == 20 or y == 13:
				v[Vector3i(1, y, z)] = frame
			else:
				glow[Vector3i(1, y, z)] = jitter(rng, glass, 0.03)

	# dach dwuspadowy (kalenica wzdłuż osi X) z okapem
	var roof_a := Color(0.40, 0.42, 0.42)
	var roof_b := Color(0.33, 0.35, 0.36)
	var moss := Color(0.45, 0.50, 0.22)
	var gable := Color(0.60, 0.42, 0.25)
	var k := 0
	while true:
		var y := wall_h + 1 + k
		var z1 := -3 + k
		var z2 := hd + 2 - k
		if z1 > z2:
			break
		var rc := roof_a if (k / 2) % 2 == 0 else roof_b
		for x in range(-3, hw + 3):
			for z in [z1, z1 + 1, z2, z2 - 1]:
				var zi: int = z
				if zi >= z1 and zi <= z2:
					var rcol := rc
					if rng.randf() < 0.18:
						rcol = moss
					v[Vector3i(x, y, zi)] = jitter(rng, rcol, 0.04)
		# szczyty (trójkątne ściany)
		for z in range(z1 + 2, z2 - 1):
			for x in [0, hw - 1]:
				v[Vector3i(x, y, z)] = jitter(rng, gable.darkened(0.15) if z % 3 == 0 else gable, 0.03)
		k += 1
	var roof_top := wall_h + 1 + k

	# kamienny komin
	for x in range(36, 40):
		for z in range(6, 10):
			for y in range(wall_h - 2, roof_top + 3):
				v[Vector3i(x, y, z)] = jitter(rng, stone, 0.08)

	# kamienne schody do drzwi
	for x in range(19, 32):
		for z in range(hd, hd + 4):
			v[Vector3i(x, 0, z)] = jitter(rng, stone, 0.06)
		for z in range(hd, hd + 2):
			v[Vector3i(x, 1, z)] = jitter(rng, stone.lightened(0.08), 0.06)

	# zadaszenie z boku chaty (zachód) i stos drewna pod nim
	var post := Color(0.55, 0.36, 0.20)
	for pz in [3, 35]:
		for y in range(0, 25):
			for px in [-14, -13]:
				for dz in 2:
					v[Vector3i(px, y, pz + dz)] = jitter(rng, post, 0.03)
		for px in [-14, -13]:
			for dz in 2:
				v[Vector3i(px, 0, pz + dz)] = jitter(rng, stone, 0.06)
	for x in range(-16, 0):
		for z in range(1, 39):
			var yy := 25 + int((x + 16) / 5)
			v[Vector3i(x, yy, z)] = jitter(rng, Color(0.66, 0.46, 0.26) if (z / 3) % 2 == 0 else Color(0.58, 0.40, 0.22), 0.03)
	for x in range(-12, -1):
		for z in range(6, 34):
			for y in range(0, 16):
				var end_face := x == -12
				var lseam := (z - 6) % 4 == 0 or y % 4 == 0
				var c: Color
				if end_face and not lseam:
					var ring := ((z - 6) % 4 == 2 and y % 4 == 2)
					c = jitter(rng, Color(0.62, 0.45, 0.26) if ring else Color(0.85, 0.66, 0.42), 0.03)
				else:
					c = jitter(rng, Color(0.42, 0.27, 0.15), 0.04)
				v[Vector3i(x, y, z)] = c

	# pieniek do rąbania z wbitą siekierą, wióry, skrzynka z drewnem, beczka
	var bx := hw + 6
	var bz := hd + 7
	for x in range(bx, bx + 5):
		for z in range(bz, bz + 5):
			for y in 5:
				v[Vector3i(x, y, z)] = jitter(rng, Color(0.48, 0.31, 0.17), 0.04)
			v[Vector3i(x, 5, z)] = jitter(rng, Color(0.82, 0.64, 0.40), 0.03)
	for i in 4:
		v[Vector3i(bx + 2 + i, 6 + i, bz + 2)] = Color(0.45, 0.28, 0.16)
	for y in range(5, 8):
		for z in range(bz + 1, bz + 4):
			v[Vector3i(bx + 1, y, z)] = Color(0.62, 0.63, 0.68)
	for i in 10:
		v[Vector3i(bx + rng.randi_range(-4, 8), 0, bz + rng.randi_range(-3, 8))] = Color(0.85, 0.68, 0.45)
	for x in range(bx - 9, bx - 3):
		for z in range(bz, bz + 5):
			for y in 5:
				var edge := x == bx - 9 or x == bx - 4 or z == bz or z == bz + 4 or y == 0
				if edge:
					v[Vector3i(x, y, z)] = jitter(rng, Color(0.50, 0.32, 0.17), 0.03)
			v[Vector3i(x, 5, z)] = jitter(rng, Color(0.80, 0.62, 0.38), 0.05)
	var rc0 := Vector2(14.0, hd + 3.0)
	for x in range(10, 19):
		for z in range(hd, hd + 8):
			if Vector2(x + 0.5, z + 0.5).distance_to(rc0) <= 3.6:
				for y in 9:
					var hoop := y == 1 or y == 7
					v[Vector3i(x, y, z)] = Color(0.25, 0.22, 0.20) if hoop else jitter(rng, Color(0.52, 0.33, 0.18), 0.03)

	# latarnia na szczycie (wschód)
	var lant := Vector3i(hw + 1, wall_h + 8, hd / 2 - 1)
	for dx in 2:
		for dz in 3:
			v[lant + Vector3i(dx, -1, dz)] = Color(0.2, 0.15, 0.1)
			v[lant + Vector3i(dx, 3, dz)] = Color(0.2, 0.15, 0.1)
			for dy in 3:
				glow[lant + Vector3i(dx, dy, dz)] = Color(1.0, 0.82, 0.40)

	var house := Node3D.new()
	house.name = "House"
	var mi := MeshInstance3D.new()
	mi.mesh = VB.build_mesh(v)
	house.add_child(mi)
	var gi := MeshInstance3D.new()
	gi.mesh = VB.build_mesh(glow, VB.glow_material())
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	house.add_child(gi)
	# ciepłe światło z latarni i okien
	for lp in [Vector3(hw + 3, wall_h + 9, hd / 2), Vector3(10, 13, hd + 3), Vector3(40, 13, hd + 3)]:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.70, 0.35)
		light.light_energy = 1.2
		light.omni_range = 2.5
		light.position = lp * VB.CUBE
		house.add_child(light)
	# dym z komina
	var smoke := CPUParticles3D.new()
	smoke.amount = 10
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.direction = Vector3(0.3, 1, 0)
	smoke.spread = 12.0
	smoke.gravity = Vector3(0.15, 0.25, 0)
	smoke.initial_velocity_min = 0.15
	smoke.initial_velocity_max = 0.3
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.4
	var grad := Gradient.new()
	grad.set_color(0, Color(0.95, 0.93, 0.90, 0.9))
	grad.set_color(1, Color(0.95, 0.93, 0.90, 0.0))
	smoke.color_ramp = grad
	var puff := BoxMesh.new()
	puff.size = Vector3(0.18, 0.18, 0.18)
	var pm := StandardMaterial3D.new()
	pm.vertex_color_use_as_albedo = true
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = pm
	smoke.mesh = puff
	smoke.position = Vector3(38, roof_top + 4, 8) * VB.CUBE
	house.add_child(smoke)
	house.position = Vector3(HOUSE_X, 0, HOUSE_Z) * VB.CUBE
	return house


## Świerk: pień 2x2 i piętrowa, stożkowa korona.
static func spruce_voxels(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var height := rng.randi_range(45, 68)
	var trunk_h := int(height * 0.22)
	var max_r := rng.randf_range(9.0, 12.5)
	var trunk_c := Color(0.35, 0.23, 0.14)
	var needle_dark := Color(0.11, 0.27, 0.15)
	var needle_light := Color(0.20, 0.38, 0.20)
	for y in height - 4:
		for x in range(-1, 1):
			for z in range(-1, 1):
				v[Vector3i(x, y, z)] = jitter(rng, trunk_c, 0.04)
	for y in range(trunk_h, height):
		var t := float(y - trunk_h) / float(height - trunk_h)
		var tier := fmod(float(y - trunk_h), 9.0) / 9.0
		var r := max_r * (1.0 - t) * (1.0 - 0.38 * tier) + 1.0
		var ri := int(ceil(r))
		for x in range(-ri - 1, ri + 1):
			for z in range(-ri - 1, ri + 1):
				var dd := Vector2(float(x) + 0.5, float(z) + 0.5).length()
				if dd <= r + rng.randf_range(-0.7, 0.3):
					var c := needle_dark.lerp(needle_light, clampf(dd / maxf(r, 1.0) * (1.0 - tier) + rng.randf_range(-0.15, 0.15), 0.0, 1.0))
					v[Vector3i(x, y, z)] = c
	return v


## Kłoda 1,2 m długości (wzdłuż osi Z), zaokrąglony przekrój 4x4.
static func log_voxels(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var bark := Color(0.40, 0.27, 0.16)
	var wood := Color(0.82, 0.66, 0.42)
	for z in range(-6, 6):
		for x in range(-2, 2):
			for y in 4:
				var corner := (x == -2 or x == 1) and (y == 0 or y == 3)
				if corner:
					continue
				var edge := x == -2 or x == 1 or y == 0 or y == 3
				var c: Color
				if (z == -6 or z == 5) and not edge:
					c = jitter(rng, wood, 0.03)
				else:
					c = jitter(rng, bark, 0.05)
				v[Vector3i(x, y, z)] = c
	return v


## Drewniana paleta magazynu 3 m x 1,2 m.
static func pallet_voxels(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for x in range(-15, 15):
		for z in range(-6, 6):
			v[Vector3i(x, 0, z)] = jitter(rng, Color(0.45, 0.33, 0.20), 0.03)
			if (x / 5) % 2 == 0 or x == 14:
				v[Vector3i(x, 1, z)] = jitter(rng, Color(0.62, 0.47, 0.30), 0.03)
	return v


## Elementy w stylu Settlers: flagi przy drodze, skrzynie, krzaki, stos drewna przy chacie.
static func _add_props(rng: RandomNumberGenerator, decor: Dictionary, heights: PackedInt32Array) -> void:
	var pole := Color(0.30, 0.20, 0.12)
	var flag := Color(0.95, 0.95, 0.93)
	var crate := Color(0.55, 0.38, 0.22)
	var crate_edge := Color(0.35, 0.23, 0.13)
	# flagi co ok. 3 m wzdłuż drogi
	var flag_spots := [Vector2i(132, 176), Vector2i(118, 185), Vector2i(140, 199), Vector2i(146, 183), Vector2i(178, 199), Vector2i(196, 183), Vector2i(212, 199)]
	if camp_start:
		flag_spots = []      # w obozowisku nie ma jeszcze flag ani latarni
	for fs in flag_spots:
		var f: Vector2i = fs
		var top := BASE
		for y in 14:
			decor[Vector3i(f.x, top + y, f.y)] = jitter(rng, pole, 0.03)
		for fx in range(1, 5):
			for fy in range(9, 14):
				decor[Vector3i(f.x + fx, top + fy, f.y)] = jitter(rng, flag, 0.02)
	# latarnie na co drugim słupie
	for li in range(0, flag_spots.size(), 2):
		var lf: Vector2i = flag_spots[li]
		for y in range(14, 17):
			decor[Vector3i(lf.x, BASE + y, lf.y)] = jitter(rng, pole, 0.03)
		for lx in range(-1, 2):
			for lz in range(-1, 2):
				decor[Vector3i(lf.x + lx, BASE + 16, lf.y + lz)] = Color(0.22, 0.16, 0.10)
				for y in range(17, 19):
					decor[Vector3i(lf.x + lx, BASE + y, lf.y + lz)] = Color(1.0, 0.80, 0.38)
				decor[Vector3i(lf.x + lx, BASE + 19, lf.y + lz)] = Color(0.22, 0.16, 0.10)
	# kamienie
	for k in 60:
		var rx := rng.randi_range(20, W - 20)
		var rz := rng.randi_range(MOUNTAIN_Z + 10, D - 10)
		if is_path(rx, rz) or is_reserved(rx, rz) or is_puddle(rx, rz) or stream_at(rx, rz) != 0 or lake_at(rx, rz) != 0 or heights[rz * W + rx] != BASE:
			continue
		var rs := rng.randi_range(2, 4)
		for x in rs + 1:
			for z in rs:
				for y in rs - absi(x - rs / 2):
					decor[Vector3i(rx + x, BASE + y, rz + z)] = jitter(rng, Color(0.58, 0.58, 0.57), 0.07)
	# skrzynie z towarem przy flagach
	for cs in ([] if camp_start else [Vector2i(135, 200), Vector2i(139, 175), Vector2i(199, 178)]):
		var c: Vector2i = cs
		for x in 6:
			for y in 5:
				for z in 6:
					var edge := (x == 0 or x == 5) or (y == 4)
					decor[Vector3i(c.x + x, BASE + y, c.y + z)] = jitter(rng, crate_edge if edge else crate, 0.03)
	# krzaki (z czerwonymi owocami)
	var placed := 0
	var tries := 0
	while placed < 100 and tries < 2000:
		tries += 1
		var bx := rng.randi_range(20, W - 20)
		var bz := rng.randi_range(MOUNTAIN_Z + 15, D - 10)
		if is_path(bx, bz) or is_reserved(bx, bz) or is_puddle(bx, bz) or stream_at(bx, bz) != 0 or lake_at(bx, bz) != 0 or GARDEN.grow(8).has_point(Vector2i(bx, bz)):
			continue
		if heights[bz * W + bx] != BASE:
			continue
		placed += 1
		var r := rng.randf_range(3.0, 5.5)
		var ri := int(ceil(r))
		for x in range(-ri, ri + 1):
			for y in range(0, ri * 2):
				for z in range(-ri, ri + 1):
					var d := Vector3(x, float(y) - r * 0.8, z).length()
					if d <= r + rng.randf_range(-0.5, 0.2):
						var col := Color(0.18, 0.38, 0.10).lerp(Color(0.32, 0.55, 0.15), clampf(float(y) / (r * 1.8), 0.0, 1.0))
						if rng.randf() < 0.03:
							col = Color(0.75, 0.15, 0.12)
						decor[Vector3i(bx + x, BASE + y, bz + z)] = jitter(rng, col, 0.03)


## Drzewo liściaste: krótki pień i korona z kilku nachodzących kul.
static func oak_voxels(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var trunk_h := rng.randi_range(14, 20)
	var trunk_c := Color(0.36, 0.24, 0.14)
	for y in trunk_h + 8:
		for x in range(-1, 2):
			for z in range(-1, 2):
				v[Vector3i(x, y, z)] = jitter(rng, trunk_c, 0.04)
	var blobs := []
	var main_r := rng.randf_range(10.0, 12.5)
	blobs.append([Vector3(0, trunk_h + main_r * 0.9, 0), main_r])
	for i in rng.randi_range(4, 6):
		var ang := rng.randf_range(0, TAU)
		var dist := rng.randf_range(5.0, 9.0)
		var r := rng.randf_range(6.0, 9.0)
		blobs.append([Vector3(cos(ang) * dist, trunk_h + rng.randf_range(3.0, main_r * 1.3), sin(ang) * dist), r])
	var leaf_dark := Color(0.13, 0.30, 0.08)
	var leaf_light := Color(0.36, 0.58, 0.16)
	for b in blobs:
		var center: Vector3 = b[0]
		var r: float = b[1]
		var ri := int(ceil(r)) + 1
		for x in range(int(center.x) - ri, int(center.x) + ri + 1):
			for y in range(int(center.y) - ri, int(center.y) + ri + 1):
				for z in range(int(center.z) - ri, int(center.z) + ri + 1):
					var p := Vector3(x, y, z)
					if p.distance_to(center) <= r + rng.randf_range(-0.6, 0.2):
						var key := Vector3i(x, y, z)
						# jaśniej u góry i od strony słońca
						var lightness := clampf((float(y) - center.y) / r * 0.5 + 0.5 + (float(x) - center.x) / r * 0.15 + rng.randf_range(-0.12, 0.12), 0.0, 1.0)
						v[key] = leaf_dark.lerp(leaf_light, lightness)
						if lightness > 0.45 and rng.randf() < 0.012:
							v[key] = Color(0.82, 0.13, 0.10) # jabłko
	return v


## Pniak po ściętym drzewie: 3x3 kostki, jasny przekrój na górze.
static func stump_voxels(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for x in range(-1, 2):
		for z in range(-1, 2):
			for y in 3:
				v[Vector3i(x, y, z)] = jitter(rng, Color(0.36, 0.24, 0.14), 0.04)
			v[Vector3i(x, 3, z)] = jitter(rng, Color(0.80, 0.65, 0.42), 0.03)
	return v



## Mostek nad strumieniem w miejscu ścieżki, sitowie i kamienie przy brzegu, źródło pod górami.
static func _add_stream_props(rng: RandomNumberGenerator, decor: Dictionary) -> void:
	var plank := Color(0.70, 0.48, 0.26)
	var rail := Color(0.52, 0.33, 0.17)
	for x in range(BRIDGE.position.x, BRIDGE.end.x):
		for z in range(BRIDGE.position.y + 2, BRIDGE.end.y - 2):
			var c := plank if (x / 2) % 2 == 0 else plank.darkened(0.1)
			decor[Vector3i(x, BASE, z)] = jitter(rng, c, 0.03)
		for z in [BRIDGE.position.y + 1, BRIDGE.end.y - 2]:
			if x % 5 == 0 or x == BRIDGE.end.x - 1:
				for y in range(BASE, BASE + 7):
					decor[Vector3i(x, y, z)] = jitter(rng, rail, 0.03)
			decor[Vector3i(x, BASE + 6, z)] = jitter(rng, rail, 0.03)
	# sitowie i kwiaty przy brzegu
	for k in 260:
		var z := rng.randi_range(STREAM_START_Z + 4, D - 2)
		var side := -1 if rng.randf() < 0.5 else 1
		var x := int(stream_center(z) + side * rng.randf_range(5.8, 8.0))
		if BRIDGE.grow(2).has_point(Vector2i(x, z)) or is_reserved(x, z):
			continue
		var hgt := rng.randi_range(2, 5)
		for y in hgt:
			decor[Vector3i(x, BASE + y, z)] = jitter(rng, Color(0.40, 0.55, 0.16), 0.05)
		if rng.randf() < 0.3:
			decor[Vector3i(x, BASE + hgt, z)] = Color(0.98, 0.85, 0.30)
	# trzciny i pomost nad jeziorem
	for k in 160:
		var a := rng.randf() * TAU
		var rr := LAKE_R + rng.randf_range(-4.0, 3.0)
		var x := int(LAKE.x + cos(a) * rr)
		var z := int(LAKE.y + sin(a) * rr)
		for y in rng.randi_range(2, 6):
			decor[Vector3i(x, BASE + y - 1, z)] = jitter(rng, Color(0.42, 0.55, 0.18), 0.05)
	for x in range(int(LAKE.x) - 4, int(LAKE.x) + 4):
		for z in range(int(LAKE.y - LAKE_R) - 14, int(LAKE.y - LAKE_R) + 24):
			decor[Vector3i(x, BASE, z)] = jitter(rng, Color(0.66, 0.46, 0.25) if (z / 2) % 2 else Color(0.58, 0.40, 0.21), 0.03)
	# kamienie przy źródle
	for k in 40:
		var z := rng.randi_range(STREAM_START_Z - 4, STREAM_START_Z + 6)
		var x := int(stream_center(z)) + rng.randi_range(-8, 8)
		for y in rng.randi_range(1, 4):
			decor[Vector3i(x, BASE + y + 2, z)] = jitter(rng, Color(0.55, 0.55, 0.54), 0.07)


## Ogródek z płotem: grządki z marchewką i kapustą.
static func _add_garden(rng: RandomNumberGenerator, decor: Dictionary) -> void:
	var g := GARDEN
	var fence := Color(0.55, 0.36, 0.19)
	for x in range(g.position.x, g.end.x):
		for z in range(g.position.y, g.end.y):
			var edge := x == g.position.x or x == g.end.x - 1 or z == g.position.y or z == g.end.y - 1
			if edge:
				var gate := z == g.end.y - 1 and x >= g.position.x + 14 and x <= g.position.x + 18
				if gate:
					continue
				var post := (x - g.position.x) % 6 == 0 or (z - g.position.y) % 6 == 0 and (x == g.position.x or x == g.end.x - 1)
				var hgt := 7 if post else 0
				for y in range(BASE, BASE + hgt):
					decor[Vector3i(x, y, z)] = jitter(rng, fence, 0.03)
				decor[Vector3i(x, BASE + 3, z)] = jitter(rng, fence, 0.03)
				decor[Vector3i(x, BASE + 5, z)] = jitter(rng, fence, 0.03)
			else:
				var bed := (z - g.position.y - 2) % 6
				if bed < 4 and x > g.position.x + 1 and x < g.end.x - 2 and z > g.position.y + 1 and z < g.end.y - 2:
					decor[Vector3i(x, BASE - 1, z)] = jitter(rng, Color(0.40, 0.27, 0.16), 0.04)
					if bed == 1 or bed == 2:
						var plant := (x - g.position.x) % 4
						var row_kind := ((z - g.position.y) / 6) % 2
						if plant == 0:
							if row_kind == 0:
								decor[Vector3i(x, BASE, z)] = Color(0.93, 0.52, 0.16)
								decor[Vector3i(x, BASE + 1, z)] = jitter(rng, Color(0.35, 0.62, 0.20), 0.04)
							else:
								for dx in 2:
									for dz in 2:
										decor[Vector3i(x + dx, BASE, z + dz - 1)] = jitter(rng, Color(0.42, 0.66, 0.30), 0.05)
								decor[Vector3i(x, BASE + 1, z)] = jitter(rng, Color(0.52, 0.74, 0.38), 0.04)



## Ruiny z dawnych czasów: połamane kamienne mury porośnięte mchem i skrzynia.
static func ruin_voxels(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for x in range(-10, 10):
		for z in range(-10, 10):
			var wall := x == -10 or x == 9 or z == -10 or z == 9
			if not wall:
				if rng.randf() < 0.15:
					v[Vector3i(x, 0, z)] = jitter(rng, Color(0.55, 0.54, 0.52), 0.06)
				continue
			var h := int(3 + 9 * absf(sin(x * 0.7 + z * 0.4))) if rng.randf() > 0.2 else 0
			for y in h:
				v[Vector3i(x, y, z)] = jitter(rng, Color(0.45, 0.55, 0.25) if rng.randf() < 0.2 else Color(0.58, 0.57, 0.55), 0.06)
	for x in range(-2, 2):
		for z in range(-1, 2):
			for y in 3:
				v[Vector3i(x, y, z)] = Color(0.50, 0.32, 0.16) if y < 2 else Color(0.62, 0.42, 0.20)
	v[Vector3i(0, 2, 2)] = Color(0.95, 0.80, 0.30)
	return v


## Zgliszcza po spalonym budynku.
static func charred_voxels(rng: RandomNumberGenerator, size: Vector2) -> Dictionary:
	var v := {}
	var hx := int(size.x * 5.0)
	var hz := int(size.y * 5.0)
	for x in range(-hx, hx):
		for z in range(-hz, hz):
			if rng.randf() < 0.55:
				var h := rng.randi_range(1, 3) if rng.randf() < 0.3 else 1
				for y in h:
					v[Vector3i(x, y, z)] = jitter(rng, Color(0.16, 0.14, 0.13) if rng.randf() < 0.8 else Color(0.45, 0.20, 0.10), 0.03)
	return v
