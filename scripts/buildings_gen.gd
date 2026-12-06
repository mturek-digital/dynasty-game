extends RefCounted
## Modele budynków z kostek wg konceptów:
## concept/budynek_chata_drwala.png i concept/budynek_tartak.png
## Każdy model: środek podstawy w (0,0,0), przód budynku = +Z.

const VB = preload("res://scripts/voxel_builder.gd")

const STONE := Color(0.52, 0.51, 0.50)
const LOG_A := Color(0.62, 0.40, 0.21)
const LOG_B := Color(0.55, 0.35, 0.18)
const SEAM := Color(0.33, 0.21, 0.11)
const LOG_END := Color(0.86, 0.66, 0.40)
const BEAM := Color(0.72, 0.46, 0.22)
const SLATE_A := Color(0.44, 0.43, 0.46)
const SLATE_B := Color(0.37, 0.36, 0.40)
const MOSS := Color(0.55, 0.62, 0.20)
const GLASS := Color(1.0, 0.80, 0.42)
const FRAME := Color(0.30, 0.19, 0.10)
const PLANK := Color(0.88, 0.66, 0.38)


static func j(rng: RandomNumberGenerator, c: Color, a: float = 0.04) -> Color:
	var k := rng.randf_range(-a, a)
	return Color(clampf(c.r + k, 0, 1), clampf(c.g + k, 0, 1), clampf(c.b + k, 0, 1))


static func box(v: Dictionary, rng: RandomNumberGenerator, from: Vector3i, to: Vector3i, c: Color, a: float = 0.04) -> void:
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for z in range(from.z, to.z + 1):
				v[Vector3i(x, y, z)] = j(rng, c, a)


## Ściany z bali: co 3 rzędy kolejny bal, na narożnikach bale wystają z jasnymi końcami.
static func log_walls(v: Dictionary, rng: RandomNumberGenerator, x0: int, x1: int, z0: int, z1: int, y0: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		var row := (y - y0) / 3
		var c := LOG_A if row % 2 == 0 else LOG_B
		var seam := (y - y0) % 3 == 0
		var ext_x := 2 if row % 2 == 0 else 0
		var ext_z := 2 if row % 2 == 1 else 0
		for x in range(x0 - ext_x, x1 + ext_x + 1):
			for z in [z0, z1]:
				var end := x < x0 or x > x1
				v[Vector3i(x, y, z)] = j(rng, LOG_END if end and not seam else (SEAM if seam else c), 0.03)
		for z in range(z0 - ext_z, z1 + ext_z + 1):
			for x in [x0, x1]:
				var end := z < z0 or z > z1
				v[Vector3i(x, y, z)] = j(rng, LOG_END if end and not seam else (SEAM if seam else c), 0.03)


## Dach z łupków z mchem. ridge_x = kalenica wzdłuż osi X (szczyty z boku), inaczej wzdłuż Z (szczyt z przodu).
static func slate_roof(v: Dictionary, rng: RandomNumberGenerator, x0: int, x1: int, z0: int, z1: int, y0: int, ridge_x: bool, ca: Color = SLATE_A, cb: Color = SLATE_B, moss: float = 0.07) -> int:
	var k := 0
	while true:
		var y := y0 + k
		if ridge_x:
			var a := z0 + k
			var b := z1 - k
			if a > b:
				break
			for x in range(x0, x1 + 1):
				for z in [a, a + 1, b, b - 1]:
					var zi: int = z
					if zi >= a and zi <= b:
						var c := ca if (k / 2) % 2 == 0 else cb
						v[Vector3i(x, y, zi)] = j(rng, MOSS if rng.randf() < moss else c, 0.04)
			# belki szczytowe
			for z in [a, b]:
				v[Vector3i(x0, y, z)] = j(rng, BEAM, 0.03)
				v[Vector3i(x1, y, z)] = j(rng, BEAM, 0.03)
		else:
			var a := x0 + k
			var b := x1 - k
			if a > b:
				break
			for z in range(z0, z1 + 1):
				for x in [a, a + 1, b, b - 1]:
					var xi: int = x
					if xi >= a and xi <= b:
						var c := ca if (k / 2) % 2 == 0 else cb
						v[Vector3i(xi, y, z)] = j(rng, MOSS if rng.randf() < moss else c, 0.04)
			for x in [a, b]:
				v[Vector3i(x, y, z0)] = j(rng, BEAM, 0.03)
				v[Vector3i(x, y, z1)] = j(rng, BEAM, 0.03)
		k += 1
	return y0 + k


static func lantern(v: Dictionary, glow: Dictionary, at: Vector3i) -> void:
	for dx in 2:
		for dz in 2:
			v[at + Vector3i(dx, -1, dz)] = FRAME
			v[at + Vector3i(dx, 3, dz)] = FRAME
			for dy in 3:
				glow[at + Vector3i(dx, dy, dz)] = Color(1.0, 0.84, 0.42)
	v[at + Vector3i(0, 4, 0)] = FRAME


static func window(v: Dictionary, glow: Dictionary, rng: RandomNumberGenerator, x0: int, y0: int, z: int, w: int, h: int, flower_box: bool) -> void:
	for x in range(x0, x0 + w):
		for y in range(y0, y0 + h):
			v.erase(Vector3i(x, y, z))
			if x == x0 + w / 2 or y == y0 + h / 2:
				v[Vector3i(x, y, z - 1)] = FRAME
			else:
				glow[Vector3i(x, y, z - 1)] = j(rng, GLASS, 0.03)
	if flower_box:
		for x in range(x0 - 1, x0 + w + 1):
			v[Vector3i(x, y0 - 2, z + 1)] = j(rng, Color(0.45, 0.28, 0.15))
			v[Vector3i(x, y0 - 1, z + 1)] = j(rng, Color(0.30, 0.50, 0.15), 0.05)
			if x % 2 == 0:
				v[Vector3i(x, y0, z + 1)] = Color(0.97, 0.97, 0.94) if x % 4 == 0 else Color(0.98, 0.85, 0.30)


## Chata drwala (3,2 x 2,8 m): szczyt z przodu, latarnia, okno ze skrzynką, zadaszony stos drewna, pieniek z siekierą.
static func woodcutter_hut(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -12
	var x1 := 11
	var z0 := -13
	var z1 := 12
	var wall_h := 20
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 1, 0, z1 + 1), STONE, 0.07)
	log_walls(v, rng, x0, x1, z0, z1, 1, wall_h)
	# drzwi z okuciami
	for x in range(-7, -1):
		for y in range(1, 16):
			v.erase(Vector3i(x, y, z1))
			var hinge := (y == 4 or y == 12) and x < -4
			v[Vector3i(x, y, z1 - 1)] = Color(0.25, 0.25, 0.27) if hinge else j(rng, Color(0.50, 0.31, 0.16) if x % 2 == 0 else Color(0.45, 0.28, 0.14), 0.02)
	# schodki
	box(v, rng, Vector3i(-9, 0, z1 + 1), Vector3i(0, 0, z1 + 4), STONE, 0.06)
	box(v, rng, Vector3i(-9, 1, z1 + 1), Vector3i(0, 1, z1 + 2), STONE.lightened(0.08), 0.06)
	window(v, glow, rng, 2, 8, z1, 7, 7, true)
	# dach: kalenica wzdłuż Z, szczyt z przodu
	var top := slate_roof(v, rng, x0 - 3, x1 + 3, z0 - 3, z1 + 3, wall_h + 1, false)
	# szczyt z przodu: deski + belki w kształcie litery A
	for y in range(wall_h + 1, top):
		var k := y - wall_h - 1
		for x in range(x0 + k, x1 - k + 1):
			v[Vector3i(x, y, z1)] = j(rng, Color(0.66, 0.43, 0.22) if x % 3 else Color(0.58, 0.37, 0.19), 0.02)
			v[Vector3i(x, y, z0)] = j(rng, Color(0.62, 0.40, 0.20), 0.02)
		v[Vector3i(x0 + k, y, z1 + 1)] = j(rng, BEAM, 0.02)
		v[Vector3i(x1 - k, y, z1 + 1)] = j(rng, BEAM, 0.02)
	lantern(v, glow, Vector3i(-1, wall_h + 3, z1 + 1))
	# komin z tyłu
	box(v, rng, Vector3i(4, wall_h - 2, z0 + 2), Vector3i(7, top + 3, z0 + 5), STONE, 0.08)
	# zadaszenie z boku (wschód) i stos drewna z jasnymi końcami
	for pz in [z0 + 1, z1 - 2]:
		box(v, rng, Vector3i(x1 + 9, 0, pz), Vector3i(x1 + 10, 0, pz + 1), STONE, 0.06)
		box(v, rng, Vector3i(x1 + 9, 1, pz), Vector3i(x1 + 10, wall_h - 3, pz + 1), BEAM, 0.03)
	for x in range(x1 + 1, x1 + 12):
		var yy := wall_h - 2 - (x - x1 - 1) / 4
		for z in range(z0 - 1, z1 + 2):
			v[Vector3i(x, yy, z)] = j(rng, Color(0.76, 0.52, 0.28) if (z / 3) % 2 == 0 else Color(0.68, 0.46, 0.24), 0.03)
	for x in range(x1 + 1, x1 + 8):
		for z in range(z0 + 3, z1 - 3):
			for y in range(1, 12):
				var seam := (z - z0) % 3 == 0 or y % 3 == 0
				var end := x == x1 + 7
				v[Vector3i(x, y, z)] = j(rng, LOG_END if end and not seam else Color(0.45, 0.29, 0.15), 0.03)
	# pieniek z siekierą i wióry
	box(v, rng, Vector3i(4, 0, z1 + 6), Vector3i(8, 4, z1 + 10), Color(0.50, 0.32, 0.17))
	box(v, rng, Vector3i(4, 5, z1 + 6), Vector3i(8, 5, z1 + 10), LOG_END, 0.03)
	for i in 4:
		v[Vector3i(6 + i, 6 + i, z1 + 8)] = Color(0.45, 0.28, 0.16)
	box(v, rng, Vector3i(5, 6, z1 + 7), Vector3i(5, 8, z1 + 9), Color(0.62, 0.63, 0.68), 0.0)
	for i in 8:
		v[Vector3i(rng.randi_range(0, 12), 0, z1 + rng.randi_range(5, 13))] = LOG_END
	return {
		"voxels": v, "glow": glow, "height": float(top + 4) * VB.CUBE,
		"size": Vector2(2.6, 2.6), "door": Vector3(-0.45, 0, (z1 + 6) * VB.CUBE),
	}


## Tartak (4,4 x 3,6 m): otwarta konstrukcja z belek, piła tarczowa, koło wodne, izba z oknem, stos desek.
static func sawmill(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -22
	var x1 := 21
	var z0 := -16
	var z1 := 15
	var post_h := 24
	# podłoga z desek/bruku w części otwartej
	for x in range(x0, 3):
		for z in range(z0, z1 + 1):
			v[Vector3i(x, 0, z)] = j(rng, Color(0.76, 0.56, 0.36) if (x + z * 2) % 4 else Color(0.68, 0.49, 0.31), 0.02)
	# słupy na kamiennych stopach
	for px in [x0, -10, 2, x1 - 1]:
		for pz in [z0, z1 - 1]:
			box(v, rng, Vector3i(px - 1, 0, pz - 1), Vector3i(px + 2, 2, pz + 2), STONE, 0.07)
			box(v, rng, Vector3i(px, 3, pz), Vector3i(px + 1, post_h, pz + 1), BEAM, 0.03)
	# belki poziome i zastrzały
	for pz in [z0, z1 - 1]:
		box(v, rng, Vector3i(x0, post_h + 1, pz), Vector3i(x1, post_h + 2, pz + 1), BEAM, 0.03)
		for i in 6:
			v[Vector3i(x0 + 2 + i, post_h - i, pz)] = j(rng, BEAM.darkened(0.08), 0.02)
			v[Vector3i(-12 - i, post_h - i, pz)] = j(rng, BEAM.darkened(0.08), 0.02)
	for px in [x0, -10, 2, x1 - 1]:
		box(v, rng, Vector3i(px, post_h + 1, z0), Vector3i(px + 1, post_h + 2, z1), BEAM, 0.03)
	# izba (wschód): ściany z desek pionowych, drzwi, okno, komin
	for x in range(4, x1):
		for z in [z0 + 1, z1 - 2]:
			for y in range(1, post_h + 1):
				v[Vector3i(x, y, z)] = j(rng, Color(0.62, 0.38, 0.19) if x % 3 else Color(0.52, 0.31, 0.15), 0.02)
	for z in range(z0 + 1, z1 - 1):
		for x in [3, x1 - 1]:
			for y in range(1, post_h + 1):
				v[Vector3i(x, y, z)] = j(rng, Color(0.62, 0.38, 0.19) if z % 3 else Color(0.52, 0.31, 0.15), 0.02)
	for x in range(6, 11):
		for y in range(1, 15):
			v[Vector3i(x, y, z1 - 2)] = j(rng, Color(0.45, 0.27, 0.13), 0.02)
	window(v, glow, rng, 13, 9, z1 - 2, 6, 6, true)
	# dach z łupków, kalenica wzdłuż X
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 3, z1 + 2, post_h + 3, true)
	box(v, rng, Vector3i(12, post_h, -6), Vector3i(15, top + 3, -3), STONE, 0.08)
	# stos kłód w części otwartej
	for x in range(x0 + 2, x0 + 8):
		for z in range(z0 + 3, z0 + 12):
			for y in range(1, 9):
				var seam := (z - z0) % 3 == 0 or y % 3 == 0
				v[Vector3i(x, y, z)] = j(rng, LOG_END if x == x0 + 2 and not seam else Color(0.45, 0.29, 0.15), 0.03)
	# stół piły z kłodą
	for lx in [-15, -5]:
		for lz in [-2, 3]:
			box(v, rng, Vector3i(lx, 1, lz), Vector3i(lx, 7, lz), Color(0.55, 0.33, 0.16))
	box(v, rng, Vector3i(-16, 8, -2), Vector3i(-4, 8, 3), Color(0.70, 0.46, 0.24), 0.03)
	box(v, rng, Vector3i(-15, 9, 1), Vector3i(-11, 11, 3), Color(0.45, 0.29, 0.15), 0.03)
	# kozioł do cięcia przed tartakiem
	box(v, rng, Vector3i(-14, 6, z1 + 4), Vector3i(-4, 6, z1 + 6), PLANK, 0.03)
	for lx in [-13, -5]:
		for i in 6:
			v[Vector3i(lx, i, z1 + 4 + (i % 2))] = Color(0.55, 0.33, 0.16)
	# lampy pod belką
	lantern(v, glow, Vector3i(-16, post_h - 6, z1))
	lantern(v, glow, Vector3i(6, post_h - 6, z1))

	# koło wodne (osobny węzeł – obraca się wokół osi Z)
	var wheel := {}
	var r := 10
	for x in range(-r - 1, r + 2):
		for y in range(-r - 1, r + 2):
			var d := Vector2(x + 0.5, y + 0.5).length()
			var ang := atan2(float(y) + 0.5, float(x) + 0.5)
			var spoke := fmod(absf(ang) * 8.0 / PI + 0.5, 2.0) < 0.35
			if (d > r - 2.0 and d <= r + 0.3) or (d <= r - 2.0 and spoke) or d < 1.6:
				for z in 2:
					wheel[Vector3i(x, y, z)] = j(rng, Color(0.55, 0.34, 0.17), 0.03)
			elif d > r + 0.3 and d <= r + 1.6 and fmod(ang * 12.0 / PI + 12.0, 2.0) < 0.6:
				for z in 2:
					wheel[Vector3i(x, y, z)] = j(rng, Color(0.48, 0.30, 0.15), 0.03)
	# tarcza piły (osobny węzeł – obraca się wokół osi Z)
	var blade := {}
	for x in range(-5, 5):
		for y in range(-5, 5):
			var d := Vector2(x + 0.5, y + 0.5).length()
			if d <= 3.6 or (d <= 4.8 and (x + y) % 2 == 0):
				blade[Vector3i(x, y, 0)] = Color(0.80, 0.80, 0.82) if d > 1.2 else Color(0.35, 0.35, 0.38)

	return {
		"voxels": v, "glow": glow, "height": float(top + 4) * VB.CUBE,
		"size": Vector2(4.6, 3.6), "door": Vector3(0.8, 0, (z1 + 3) * VB.CUBE),
		"wheel": wheel, "wheel_pos": Vector3(10, 11, z0 - 4) * VB.CUBE,
		"blade": blade, "blade_pos": Vector3(-9.5, 9, 0.5) * VB.CUBE,
		"planks_pos": Vector3(-2, 0, z1 + 8) * VB.CUBE,
		"work_pos": Vector3(-9.5, 0, 6) * VB.CUBE,
	}


## Dom mieszkalny (3,0 x 2,6 m) wg concept/scena_plac_wioski.png: kamienny cokół, ściany z desek,
## czerwony dach z dachówki, świecące okna, komin, beczka.
static func house(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -14
	var x1 := 13
	var z0 := -11
	var z1 := 10
	var wall_h := 18
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			if x == x0 or x == x1 or z == z0 or z == z1:
				for y in range(0, 5):
					v[Vector3i(x, y, z)] = j(rng, STONE.lightened(0.05) if (x + y + z) % 3 else STONE.darkened(0.1), 0.06)
				for y in range(5, wall_h + 1):
					var plank := Color(0.80, 0.58, 0.34) if ((x + z) / 2) % 2 == 0 else Color(0.72, 0.51, 0.29)
					var beam := x == x0 or x == x1 or z == z0 or z == z1 and (x == x0 or x == x1) or y == wall_h
					v[Vector3i(x, y, z)] = j(rng, BEAM.darkened(0.2) if beam and (x == x0 or x == x1) else plank, 0.03)
	# drzwi i okna
	for x in range(-3, 3):
		for y in range(1, 15):
			v.erase(Vector3i(x, y, z1))
			v[Vector3i(x, y, z1 - 1)] = j(rng, Color(0.46, 0.28, 0.14) if x % 2 else Color(0.40, 0.24, 0.12), 0.02)
	window(v, glow, rng, -11, 8, z1, 6, 6, true)
	window(v, glow, rng, 6, 8, z1, 6, 6, true)
	box(v, rng, Vector3i(-4, 0, z1 + 1), Vector3i(3, 0, z1 + 3), STONE, 0.06)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 3, z1 + 3, wall_h + 1, true,
		Color(0.74, 0.32, 0.22), Color(0.63, 0.26, 0.18), 0.0)
	for y in range(wall_h + 1, top):
		var k := y - wall_h - 1
		for z in range(z0 + k, z1 - k + 1):
			for x in [x0, x1]:
				v[Vector3i(x, y, z)] = j(rng, Color(0.80, 0.58, 0.34), 0.03)
	box(v, rng, Vector3i(-10, wall_h - 2, -6), Vector3i(-7, top + 3, -3), STONE, 0.08)
	# beczka przy wejściu
	for x in range(6, 12):
		for z in range(z1 + 2, z1 + 8):
			if Vector2(x - 8.5, z - z1 - 4.5).length() <= 2.7:
				for y in 7:
					v[Vector3i(x, y, z)] = Color(0.25, 0.22, 0.20) if y == 1 or y == 5 else j(rng, Color(0.52, 0.33, 0.18), 0.03)
	return {
		"voxels": v, "glow": glow, "height": float(top + 4) * VB.CUBE,
		"size": Vector2(3.0, 2.6), "door": Vector3(0, 0, (z1 + 6) * VB.CUBE),
	}


## Studnia (1,6 x 1,6 m) wg concept/scena_plac_wioski.png: kamienny krąg, woda, daszek z dachówki, wiadro.
static func well(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	for x in range(-7, 7):
		for z in range(-7, 7):
			var d := Vector2(x + 0.5, z + 0.5).length()
			if d <= 6.5 and d > 4.3:
				for y in 7:
					v[Vector3i(x, y, z)] = j(rng, STONE.lightened(0.06) if (x + y + z) % 2 else STONE.darkened(0.06), 0.06)
			elif d <= 4.3:
				v[Vector3i(x, 3, z)] = j(rng, Color(0.25, 0.42, 0.62), 0.03)
	for px in [-7, 6]:
		box(v, rng, Vector3i(px, 7, -1), Vector3i(px, 20, 0), BEAM, 0.03)
	box(v, rng, Vector3i(-7, 18, -1), Vector3i(6, 18, 0), BEAM.darkened(0.15), 0.02)
	for y in range(12, 18):
		v[Vector3i(0, y, 0)] = Color(0.75, 0.68, 0.50)
	box(v, rng, Vector3i(-1, 9, -1), Vector3i(1, 11, 1), Color(0.50, 0.32, 0.16), 0.03)
	var top := slate_roof(v, rng, -9, 8, -5, 4, 21, true, Color(0.74, 0.32, 0.22), Color(0.63, 0.26, 0.18), 0.0)
	return {
		"voxels": v, "glow": glow, "height": float(top + 2) * VB.CUBE,
		"size": Vector2(1.6, 1.6), "door": Vector3(0, 0, 1.2),
	}


## Rusztowanie wokół placu budowy.
static func scaffold(rng: RandomNumberGenerator, size: Vector2, height: float) -> Dictionary:
	var v := {}
	var hx := int(size.x * 5.0) + 1
	var hz := int(size.y * 5.0) + 1
	var h := int(height * 10.0 * 0.8)
	var pole := Color(0.70, 0.52, 0.30)
	for px in [-hx, hx]:
		for pz in [-hz, hz]:
			for y in h:
				v[Vector3i(px, y, pz)] = j(rng, pole, 0.03)
	for y in range(6, h, 8):
		for x in range(-hx, hx + 1):
			v[Vector3i(x, y, -hz)] = j(rng, pole, 0.03)
			v[Vector3i(x, y, hz)] = j(rng, pole, 0.03)
		for z in range(-hz, hz + 1):
			v[Vector3i(-hx, y, z)] = j(rng, pole, 0.03)
			v[Vector3i(hx, y, z)] = j(rng, pole, 0.03)
	return v


## Deska 1,2 m (do stosu przed tartakiem).
static func plank_voxels() -> Dictionary:
	var v := {}
	for x in range(-6, 6):
		for z in 2:
			v[Vector3i(x, 0, z)] = PLANK if (x + z) % 5 else PLANK.darkened(0.12)
	return v


# ======================= ETAP 1: GOSPODARKA =======================

## Chata leśniczego (2,4 x 2,2 m): mała chatka z bali, dach porośnięty mchem, szkółka sadzonek.
static func forester_hut(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -9
	var x1 := 6
	var z0 := -9
	var z1 := 6
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 1, 0, z1 + 1), STONE, 0.07)
	log_walls(v, rng, x0, x1, z0, z1, 1, 15)
	for x in range(-5, -1):
		for y in range(1, 12):
			v.erase(Vector3i(x, y, z1))
			v[Vector3i(x, y, z1 - 1)] = j(rng, Color(0.30, 0.45, 0.24), 0.02)
	window(v, glow, rng, 1, 7, z1, 4, 4, false)
	slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 2, 16, true, Color(0.36, 0.42, 0.30), Color(0.30, 0.36, 0.26), 0.35)
	# szkółka: grządka z sadzonkami
	for x in range(x1 + 3, x1 + 10):
		for z in range(z0 + 2, z1 - 1):
			v[Vector3i(x, 0, z)] = j(rng, Color(0.40, 0.27, 0.16), 0.03)
			if (x + z) % 3 == 0:
				v[Vector3i(x, 1, z)] = j(rng, Color(0.36, 0.58, 0.20), 0.05)
				v[Vector3i(x, 2, z)] = j(rng, Color(0.42, 0.66, 0.24), 0.05)
	return {"voxels": v, "glow": glow, "height": 2.6, "size": Vector2(2.4, 2.2), "door": Vector3(-0.35, 0, 1.2)}


## Kamieniołom (3,0 x 2,4 m): wiata na słupach, stół kamieniarski, stosy ciosów.
static func quarry(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	for x in range(-14, 14):
		for z in range(-11, 11):
			v[Vector3i(x, 0, z)] = j(rng, Color(0.62, 0.60, 0.56) if (x + z) % 3 else Color(0.55, 0.53, 0.50), 0.03)
	for px in [-13, 11]:
		for pz in [-10, 8]:
			box(v, rng, Vector3i(px, 1, pz), Vector3i(px + 1, 17, pz + 1), BEAM, 0.03)
	slate_roof(v, rng, -15, 14, -12, 11, 18, true)
	box(v, rng, Vector3i(-6, 1, -3), Vector3i(4, 6, 2), Color(0.55, 0.36, 0.20), 0.03)
	box(v, rng, Vector3i(-4, 7, -2), Vector3i(-1, 9, 1), STONE.lightened(0.1), 0.04)
	for i in 3:
		box(v, rng, Vector3i(-12 + i * 4, 1, 4), Vector3i(-10 + i * 4, 3 + (i % 2) * 3, 7), STONE.lightened(0.05), 0.06)
	return {"voxels": v, "glow": glow, "height": 2.4, "size": Vector2(3.0, 2.4), "door": Vector3(0.6, 0, 1.6)}


## Farma (4,6 x 3,0 m): stodoła z czerwonym dachem po lewej, ogrodzone poletka po prawej.
static func farm(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -23
	var x1 := -3
	var z0 := -12
	var z1 := 11
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			if x == x0 or x == x1 or z == z0 or z == z1:
				v[Vector3i(x, 0, z)] = j(rng, STONE, 0.06)
				for y in range(1, 17):
					var c := Color(0.62, 0.28, 0.18) if (x + z) % 4 else Color(0.52, 0.22, 0.14)
					if x == x0 or x == x1 or y == 16:
						c = Color(0.85, 0.80, 0.70)
					v[Vector3i(x, y, z)] = j(rng, c, 0.03)
	for x in range(-17, -8):
		for y in range(1, 13):
			v.erase(Vector3i(x, y, z1))
			var diag := (x + 17 == y) or (x + 17 == 12 - y)
			v[Vector3i(x, y, z1 - 1)] = Color(0.85, 0.80, 0.70) if diag else j(rng, Color(0.50, 0.22, 0.14), 0.02)
	slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 2, 17, true, Color(0.72, 0.32, 0.22), Color(0.62, 0.26, 0.18), 0.0)
	# płot wokół pól
	for x in range(-1, 23):
		for z in [-14, 13]:
			if x % 4 == 0:
				for y in 6:
					v[Vector3i(x, y, z)] = j(rng, Color(0.55, 0.36, 0.19), 0.03)
			v[Vector3i(x, 3, z)] = j(rng, Color(0.55, 0.36, 0.19), 0.03)
	for z in range(-14, 14):
		if z % 4 == 0:
			for y in 6:
				v[Vector3i(22, y, z)] = j(rng, Color(0.55, 0.36, 0.19), 0.03)
		v[Vector3i(22, 3, z)] = j(rng, Color(0.55, 0.36, 0.19), 0.03)
	var fields := []
	for fx in 4:
		for fz in 5:
			fields.append(Vector3(0.25 + fx * 0.52, 0, -1.2 + fz * 0.52))
	return {
		"voxels": v, "glow": glow, "height": 3.0, "size": Vector2(4.8, 3.0),
		"door": Vector3(-1.3, 0, 1.6), "fields": fields,
	}


## Poletko zboża 0,5 x 0,5 m w 4 stadiach: 0 ziemia, 1 kiełki, 2 zielone, 3 dojrzałe złote.
static func field_stage(rng: RandomNumberGenerator, stage: int) -> Dictionary:
	var v := {}
	for x in 5:
		for z in 5:
			v[Vector3i(x, -1, z)] = j(rng, Color(0.42, 0.28, 0.16) if z % 2 else Color(0.36, 0.24, 0.14), 0.03)
			if stage == 0 or z % 2 == 0:
				continue
			var h: int = [0, 1, 3, 4][stage]
			var c: Color = [Color.BLACK, Color(0.45, 0.68, 0.22), Color(0.40, 0.62, 0.18), Color(0.90, 0.75, 0.30)][stage]
			for y in h:
				v[Vector3i(x, y, z)] = j(rng, c, 0.05)
			if stage == 3:
				v[Vector3i(x, h, z)] = j(rng, Color(0.95, 0.82, 0.40), 0.04)
	return v


## Młyn (2,2 x 2,2 m): okrągła kamienna wieża, drewniana czapa, skrzydła (osobny węzeł).
static func windmill(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var r := 8.5
	for y in 32:
		var rr := r - y * 0.06
		for x in range(-10, 10):
			for z in range(-10, 10):
				var d := Vector2(x + 0.5, z + 0.5).length()
				if d <= rr and d > rr - 1.5:
					v[Vector3i(x, y, z)] = j(rng, STONE.lightened(0.12) if (x + y + z) % 3 else STONE, 0.05)
	for y in range(32, 44):
		var rr2 := (44 - y) * 0.8
		for x in range(-10, 10):
			for z in range(-10, 10):
				if Vector2(x + 0.5, z + 0.5).length() <= rr2:
					v[Vector3i(x, y, z)] = j(rng, Color(0.60, 0.38, 0.20) if y % 2 else Color(0.52, 0.32, 0.17), 0.03)
	for x in range(-2, 2):
		for y in range(0, 11):
			v.erase(Vector3i(x, y, 7))
			v.erase(Vector3i(x, y, 8))
			v[Vector3i(x, y, 6)] = j(rng, Color(0.45, 0.27, 0.13), 0.02)
	window(v, glow, rng, -2, 18, 8, 4, 4, false)
	var sails := {}
	for arm in 4:
		var ang := arm * PI * 0.5
		for t in range(2, 20):
			for w in range(0, 5):
				var px := cos(ang) * t + cos(ang + PI * 0.5) * w
				var py := sin(ang) * t + sin(ang + PI * 0.5) * w
				var frame := w == 0 or t % 4 == 0
				sails[Vector3i(int(round(px)), int(round(py)), 0)] = Color(0.50, 0.32, 0.16) if frame else Color(0.94, 0.92, 0.86)
	for x in range(-1, 2):
		for y in range(-1, 2):
			sails[Vector3i(x, y, 0)] = Color(0.30, 0.20, 0.12)
	return {
		"voxels": v, "glow": glow, "height": 4.6, "size": Vector2(2.2, 2.2),
		"door": Vector3(0, 0, 1.3), "work_pos": Vector3(0, 0, 1.0),
		"sails": sails, "sails_pos": Vector3(0, 3.0, 1.0),
	}


## Piekarnia (3,0 x 2,6 m): kamienne ściany, dach z dachówki, świecący piec chlebowy z kominem.
static func bakery(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -14
	var x1 := 7
	var z0 := -11
	var z1 := 10
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			if x == x0 or x == x1 or z == z0 or z == z1:
				for y in range(0, 17):
					v[Vector3i(x, y, z)] = j(rng, STONE.lightened(0.15) if (x * 3 + y * 7 + z) % 4 else STONE, 0.05)
	for x in range(-6, -1):
		for y in range(1, 13):
			v.erase(Vector3i(x, y, z1))
			v[Vector3i(x, y, z1 - 1)] = j(rng, Color(0.46, 0.28, 0.14), 0.02)
	window(v, glow, rng, 1, 7, z1, 5, 5, true)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 2, 17, true, Color(0.66, 0.36, 0.22), Color(0.58, 0.30, 0.18), 0.04)
	# piec chlebowy przy ścianie (wschód) – kopuła z ogniem
	for x in range(x1 + 1, x1 + 9):
		for z in range(-5, 5):
			for y in range(0, 9):
				var d := Vector3(x - (x1 + 4.5), y * 1.2, z + 0.5).length()
				if d <= 5.0:
					v[Vector3i(x, y, z)] = j(rng, Color(0.70, 0.55, 0.42), 0.05)
	for x in range(x1 + 6, x1 + 9):
		for z in range(-2, 2):
			for y in range(1, 4):
				v.erase(Vector3i(x, y, z))
				glow[Vector3i(x - 1, y, z)] = Color(1.0, 0.55, 0.20)
	box(v, rng, Vector3i(x1 + 2, 8, -2), Vector3i(x1 + 4, top + 2, 0), STONE.darkened(0.1), 0.06)
	return {
		"voxels": v, "glow": glow, "height": float(top + 3) * VB.CUBE, "size": Vector2(3.2, 2.4),
		"door": Vector3(-0.4, 0, 1.6), "work_pos": Vector3(1.4, 0, 0.9),
		"smoke_pos": Vector3(x1 + 3, top + 3, -1) * VB.CUBE,
	}


## Towary (do noszenia i składowania).
static func good_voxels(kind: String) -> Dictionary:
	var v := {}
	match kind:
		"stone":
			for x in 3:
				for y in 3:
					for z in 4:
						v[Vector3i(x - 1, y, z - 2)] = Color(0.62, 0.62, 0.60) if (x + y + z) % 2 else Color(0.55, 0.55, 0.53)
		"wheat":
			for x in 3:
				for z in 3:
					for y in 6:
						var band := y == 2
						v[Vector3i(x - 1, y, z - 1)] = Color(0.55, 0.38, 0.18) if band else (Color(0.95, 0.82, 0.40) if y > 3 else Color(0.86, 0.72, 0.32))
		"flour":
			for x in 3:
				for z in 3:
					for y in 4:
						v[Vector3i(x - 1, y, z - 1)] = Color(0.94, 0.92, 0.86) if y < 3 else Color(0.80, 0.74, 0.62)
		"bread":
			for x in 4:
				for z in 3:
					for y in 2:
						v[Vector3i(x - 2, y, z - 1)] = Color(0.72, 0.45, 0.20) if y == 0 else Color(0.82, 0.55, 0.26)
	return v


## Skała pod górami (złoże kamienia).
static func rock_voxels(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for x in range(-7, 7):
		for z in range(-7, 7):
			for y in range(0, 10):
				var d := Vector3(x + 0.5, y * 1.3, z + 0.5).length()
				if d <= 7.0 + rng.randf_range(-0.8, 0.4):
					v[Vector3i(x, y, z)] = j(rng, Color(0.60, 0.60, 0.58) if rng.randf() > 0.08 else Color(0.48, 0.56, 0.26), 0.06)
	return v


## Magazyn w przekroju (4,4 x 3,2 m): tylna ściana pełna, boczne ścięte ukośnie, przednia niska –
## widać towary w środku. Jasne kostki na krawędziach = „przecięte” bale.
static func warehouse(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -22
	var x1 := 21
	var z0 := -16
	var z1 := 15
	var wall_h := 26
	var cut := Color(0.90, 0.72, 0.46)
	# fundament i podłoga z desek
	for x in range(x0 - 1, x1 + 2):
		for z in range(z0 - 1, z1 + 2):
			v[Vector3i(x, 0, z)] = j(rng, STONE, 0.06) if x < x0 or x > x1 or z < z0 or z > z1 else j(rng, Color(0.66, 0.47, 0.28) if (x / 3) % 2 == 0 else Color(0.58, 0.41, 0.24), 0.02)
	# ściany: wysokość maleje od tyłu (z0) do przodu (z1) – przekrój
	for z in range(z0, z1 + 1):
		var t := float(z - z0) / float(z1 - z0)
		var h := int(lerpf(wall_h, 4.0, t))
		if z == z0:
			h = wall_h
		for x in range(x0, x1 + 1):
			var side := x == x0 or x == x1
			var back := z == z0
			var front := z == z1
			if not (side or back or front):
				continue
			var hh := 4 if front else h
			for y in range(1, hh + 1):
				var row := (y - 1) / 3
				var c := LOG_A if row % 2 == 0 else LOG_B
				if (y - 1) % 3 == 0:
					c = SEAM
				if y == hh and not back:
					c = cut
				v[Vector3i(x, y, z)] = j(rng, c, 0.03)
	# słupy narożne i belka stropu nad tylną ścianą
	for px in [x0, x1]:
		box(v, rng, Vector3i(px, 1, z0), Vector3i(px, wall_h + 2, z0), BEAM, 0.03)
	box(v, rng, Vector3i(x0, wall_h + 1, z0), Vector3i(x1, wall_h + 2, z0 + 1), BEAM, 0.03)
	for x in range(x0, x1 + 1, 8):
		for i in 8:
			v[Vector3i(x, wall_h + 2 - i, z0 + 1 + i)] = j(rng, BEAM.darkened(0.1), 0.02)
	# dach tylko nad tylnym pasem (reszta „odcięta”)
	for x in range(x0 - 2, x1 + 3):
		for k in 5:
			v[Vector3i(x, wall_h + 3 + k, z0 - 2 + k)] = j(rng, SLATE_A if k % 2 else SLATE_B, 0.04)
			v[Vector3i(x, wall_h + 3 + k, z0 - 1 + k)] = j(rng, cut if k == 4 else (SLATE_A if k % 2 else SLATE_B), 0.04)
	# regał przy tylnej ścianie
	for x in range(x0 + 2, x1 - 1):
		for y in [6, 12]:
			v[Vector3i(x, y, z0 + 1)] = j(rng, Color(0.55, 0.36, 0.19), 0.02)
			v[Vector3i(x, y, z0 + 2)] = j(rng, Color(0.55, 0.36, 0.19), 0.02)
	# szyld i latarnia nad wejściem (przód)
	lantern(v, glow, Vector3i(0, 6, z1 + 1))
	# przejście w przedniej ścianie
	for x in range(-3, 3):
		for y in range(1, 5):
			v.erase(Vector3i(x, y, z1))
	return {"voxels": v, "glow": glow, "size": Vector2(4.6, 3.4)}


# ======================= RUNDA 2: GRANICE =======================

## Wieża strażnicza (1,8 x 1,8 m): kamienny trzon, drewniana galeria, dach, niebieska chorągiew.
static func tower(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	for y in 30:
		for x in range(-7, 7):
			for z in range(-7, 7):
				var edge := x == -7 or x == 6 or z == -7 or z == 6
				if edge:
					v[Vector3i(x, y, z)] = j(rng, STONE.lightened(0.12) if (x + y * 3 + z) % 4 else STONE, 0.05)
	for x in range(-2, 2):
		for y in range(0, 10):
			v.erase(Vector3i(x, y, 6))
			v[Vector3i(x, y, 5)] = j(rng, Color(0.45, 0.27, 0.13), 0.02)
	window(v, glow, rng, -1, 18, 6, 3, 4, false)
	# galeria z desek i barierka
	box(v, rng, Vector3i(-9, 30, -9), Vector3i(8, 30, 8), Color(0.66, 0.46, 0.25), 0.03)
	for x in range(-9, 9):
		for z in range(-9, 9):
			if x == -9 or x == 8 or z == -9 or z == 8:
				if (x + z) % 3 == 0:
					for y in range(31, 35):
						v[Vector3i(x, y, z)] = j(rng, BEAM, 0.03)
				v[Vector3i(x, 34, z)] = j(rng, BEAM, 0.03)
	for px in [-8, 7]:
		for pz in [-8, 7]:
			box(v, rng, Vector3i(px, 31, pz), Vector3i(px, 40, pz), BEAM, 0.03)
	var top := slate_roof(v, rng, -10, 9, -10, 9, 41, false, Color(0.28, 0.36, 0.62), Color(0.22, 0.30, 0.55), 0.0)
	for y in range(top, top + 10):
		v[Vector3i(0, y, 0)] = Color(0.30, 0.20, 0.12)
	for x in range(1, 7):
		for y in range(top + 5, top + 9):
			v[Vector3i(x, y, 0)] = Color(0.20, 0.35, 0.75) if (x + y) % 5 else Color(0.95, 0.85, 0.30)
	return {"voxels": v, "glow": glow, "height": float(top + 11) * VB.CUBE, "size": Vector2(1.8, 1.8), "door": Vector3(-0.1, 0, 1.2)}


## Chata zwiadowcy (2,0 x 1,8 m): mała chatka z drabiną i czatownią na dachu.
static func scout_hut(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -8
	var x1 := 7
	var z0 := -7
	var z1 := 6
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 1, 0, z1 + 1), STONE, 0.07)
	log_walls(v, rng, x0, x1, z0, z1, 1, 13)
	for x in range(-4, -1):
		for y in range(1, 10):
			v.erase(Vector3i(x, y, z1))
			v[Vector3i(x, y, z1 - 1)] = j(rng, Color(0.40, 0.26, 0.14), 0.02)
	window(v, glow, rng, 1, 6, z1, 4, 4, false)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 2, 14, true, Color(0.48, 0.36, 0.22), Color(0.42, 0.30, 0.18), 0.15)
	# czatownia na słupach i drabina
	for px in [x1 - 3, x1]:
		for pz in [z0, z0 + 3]:
			box(v, rng, Vector3i(px, top - 2, pz), Vector3i(px, top + 6, pz), BEAM, 0.03)
	box(v, rng, Vector3i(x1 - 3, top + 6, z0), Vector3i(x1, top + 6, z0 + 3), Color(0.66, 0.46, 0.25), 0.03)
	for y in range(1, top + 6):
		v[Vector3i(x1 + 2, y, z0 + 1)] = BEAM
		v[Vector3i(x1 + 2, y, z0 + 3)] = BEAM
		if y % 3 == 0:
			v[Vector3i(x1 + 2, y, z0 + 2)] = BEAM.darkened(0.15)
	return {"voxels": v, "glow": glow, "height": float(top + 8) * VB.CUBE, "size": Vector2(2.0, 1.8), "door": Vector3(-0.3, 0, 1.1)}


## Dzwonnica (1,4 x 1,4 m): kamienna podstawa, drewniana wieżyczka, złoty dzwon pod daszkiem.
static func bell_tower(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	box(v, rng, Vector3i(-6, 0, -6), Vector3i(5, 3, 5), STONE, 0.07)
	for px in [-5, 4]:
		for pz in [-5, 4]:
			box(v, rng, Vector3i(px, 4, pz), Vector3i(px, 26, pz), BEAM, 0.03)
	for y in [10, 18, 26]:
		for i in range(-5, 5):
			v[Vector3i(i, y, -5)] = j(rng, BEAM.darkened(0.1), 0.02)
			v[Vector3i(i, y, 4)] = j(rng, BEAM.darkened(0.1), 0.02)
	# dzwon
	for y in range(19, 25):
		var r := 1.2 + (24 - y) * 0.35
		for x in range(-3, 3):
			for z in range(-3, 3):
				if Vector2(x + 0.5, z + 0.5).length() <= r:
					v[Vector3i(x, y, z)] = j(rng, Color(0.90, 0.72, 0.30), 0.04)
	v[Vector3i(0, 18, 0)] = Color(0.40, 0.32, 0.18)
	var top := slate_roof(v, rng, -7, 6, -7, 6, 27, true, Color(0.72, 0.32, 0.22), Color(0.62, 0.26, 0.18), 0.0)
	return {"voxels": v, "glow": glow, "height": float(top + 2) * VB.CUBE, "size": Vector2(1.4, 1.4), "door": Vector3(0, 0, 1.0)}


# ======================= RUNDA 4: WOJSKO =======================

## Kuźnia (2,6 x 2,4 m): kamienne palenisko z żarem, kowadło, otwarta wiata, komin.
static func smithy(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	for x in range(-12, 12):
		for z in range(-11, 10):
			v[Vector3i(x, 0, z)] = j(rng, Color(0.45, 0.43, 0.40), 0.04)
	for x in range(-12, 12):
		for y in range(1, 18):
			v[Vector3i(x, y, -11)] = j(rng, STONE.lightened(0.1) if (x + y) % 3 else STONE, 0.05)
	for z in range(-11, 10):
		for y in range(1, 18):
			v[Vector3i(-12, y, z)] = j(rng, STONE.lightened(0.1) if (z + y) % 3 else STONE, 0.05)
	for pz in [9]:
		for px in [-12, 11]:
			box(v, rng, Vector3i(px, 1, pz), Vector3i(px, 17, pz), BEAM, 0.03)
	box(v, rng, Vector3i(11, 1, -11), Vector3i(11, 17, -11), BEAM, 0.03)
	var top := slate_roof(v, rng, -14, 13, -13, 11, 18, true)
	# palenisko z żarem
	box(v, rng, Vector3i(-10, 1, -9), Vector3i(-3, 6, -4), STONE.darkened(0.1), 0.05)
	for x in range(-8, -4):
		for z in range(-8, -5):
			v.erase(Vector3i(x, 6, z))
			glow[Vector3i(x, 6, z)] = Color(1.0, 0.45, 0.15)
	box(v, rng, Vector3i(-9, 7, -9), Vector3i(-6, top + 3, -7), STONE.darkened(0.15), 0.05)
	# kowadło
	box(v, rng, Vector3i(2, 1, -2), Vector3i(3, 4, 0), Color(0.45, 0.30, 0.18))
	box(v, rng, Vector3i(0, 5, -2), Vector3i(5, 6, 0), Color(0.30, 0.30, 0.33), 0.02)
	return {"voxels": v, "glow": glow, "height": float(top + 4) * VB.CUBE, "size": Vector2(2.6, 2.4),
		"door": Vector3(0.6, 0, 1.4), "work_pos": Vector3(0.25, 0, 0.3), "smoke_pos": Vector3(-0.75, (top + 4) * 0.1, -0.8)}


## Koszary (4,0 x 2,6 m): długi budynek z bali, niebieskie chorągwie, stojak z bronią, kukły treningowe.
static func barracks(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -19
	var x1 := 18
	var z0 := -11
	var z1 := 8
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 1, 0, z1 + 1), STONE, 0.07)
	log_walls(v, rng, x0, x1, z0, z1, 1, 18)
	for x in range(-3, 3):
		for y in range(1, 14):
			v.erase(Vector3i(x, y, z1))
			v[Vector3i(x, y, z1 - 1)] = j(rng, Color(0.40, 0.25, 0.13), 0.02)
	window(v, glow, rng, -14, 8, z1, 5, 5, false)
	window(v, glow, rng, 9, 8, z1, 5, 5, false)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 3, z1 + 3, 19, true)
	for bx in [-7, 6]:
		for y in range(5, 15):
			for x in range(bx, bx + 3):
				v[Vector3i(x, y, z1 + 1)] = Color(0.20, 0.32, 0.65) if y != 10 else Color(0.95, 0.85, 0.30)
	# kukły treningowe
	for dx in [-12, 12]:
		box(v, rng, Vector3i(dx, 0, z1 + 6), Vector3i(dx, 12, z1 + 6), BEAM, 0.03)
		box(v, rng, Vector3i(dx - 3, 9, z1 + 6), Vector3i(dx + 3, 9, z1 + 6), BEAM, 0.03)
		box(v, rng, Vector3i(dx - 1, 6, z1 + 5), Vector3i(dx + 1, 12, z1 + 7), Color(0.85, 0.75, 0.50), 0.05)
	return {"voxels": v, "glow": glow, "height": float(top + 2) * VB.CUBE, "size": Vector2(4.0, 2.6), "door": Vector3(0, 0, 1.5)}


## Obóz bandytów: palisada z zaostrzonych pali (pierścień z wyrwą) i chaty z czerwonym płótnem.
static func palisade(rng: RandomNumberGenerator, r: float) -> Dictionary:
	var v := {}
	var ri := int(r) + 2
	for x in range(-ri, ri + 1):
		for z in range(-ri, ri + 1):
			var d := Vector2(x, z).length()
			if d >= r - 1.0 and d <= r + 0.5:
				var ang := atan2(float(z), float(x))
				if absf(ang - PI * 0.5) < 0.25:
					continue   # brama od południa
				var h := 16 + int(abs(sin(x * 1.3 + z * 0.7)) * 3.0)
				for y in h:
					v[Vector3i(x, y, z)] = j(rng, Color(0.40, 0.27, 0.15) if y < h - 2 else Color(0.55, 0.40, 0.25), 0.04)
	return v


static func bandit_hut(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	for x in range(-7, 7):
		for z in range(-6, 6):
			for y in range(0, 10):
				var edge := x == -7 or x == 6 or z == -6 or z == 5
				if edge:
					v[Vector3i(x, y, z)] = j(rng, Color(0.32, 0.24, 0.16), 0.05)
	var k := 0
	while k < 8:
		for x in range(-8, 8):
			v[Vector3i(x, 10 + k, -7 + k)] = j(rng, Color(0.62, 0.18, 0.15) if k % 2 else Color(0.50, 0.14, 0.12), 0.04)
			v[Vector3i(x, 10 + k, 6 - k)] = j(rng, Color(0.62, 0.18, 0.15) if k % 2 else Color(0.50, 0.14, 0.12), 0.04)
		k += 1
	for y in range(10, 18):
		for z in range(-7 + (y - 10), 7 - (y - 10)):
			v[Vector3i(-7, y, z)] = j(rng, Color(0.32, 0.24, 0.16), 0.05)
			v[Vector3i(6, y, z)] = j(rng, Color(0.32, 0.24, 0.16), 0.05)
	return v


## Kawałek broni (towar).
static func weapon_voxels() -> Dictionary:
	var v := {}
	for z in range(-4, 3):
		v[Vector3i(0, 0, z)] = Color(0.80, 0.82, 0.86)
	for x in range(-1, 2):
		v[Vector3i(x, 0, 3)] = Color(0.75, 0.62, 0.30)
	v[Vector3i(0, 0, 4)] = Color(0.35, 0.22, 0.12)
	v[Vector3i(0, 0, 5)] = Color(0.35, 0.22, 0.12)
	return v


# ======================= ETAP E1: dom 3 poziomy, ognisko, namiot =======================

## Pierścień ścian (tylko obwód prostokąta) od y0 do y1.
static func _ring(v: Dictionary, rng: RandomNumberGenerator, x0: int, x1: int, z0: int, z1: int, y0: int, y1: int, c: Color, a: float = 0.04) -> void:
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			if x == x0 or x == x1 or z == z0 or z == z1:
				for y in range(y0, y1 + 1):
					v[Vector3i(x, y, z)] = j(rng, c, a)


## Dom wg concept/dom_3_poziomy.png (3,0 x 2,6 m, szczyt od frontu):
## 1 = chata z bali z omszałym łupkiem, 2 = piętro z desek na kamiennej podmurówce,
## 3 = kamienica z białym tynkiem, szachulcem i czerwoną dachówką.
static func house_level(rng: RandomNumberGenerator, level: int) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -14
	var x1 := 13
	var z0 := -11
	var z1 := 10
	var plaster := Color(0.92, 0.90, 0.85)
	var plank_a := Color(0.70, 0.47, 0.25)
	var plank_b := Color(0.62, 0.41, 0.21)
	var plinth := 0 if level == 1 else (3 if level == 2 else 4)
	var wall_h := 16 if level == 1 else 31
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 1, 0, z1 + 1), STONE, 0.07)
	var wx0 := x0
	var wx1 := x1
	var wz0 := z0
	var wz1 := z1
	if level == 1:
		log_walls(v, rng, x0, x1, z0, z1, 1, wall_h)
	elif level == 2:
		_ring(v, rng, x0, x1, z0, z1, 1, plinth, STONE, 0.07)
		log_walls(v, rng, x0, x1, z0, z1, plinth + 1, 15)
		# piętro z desek, wysunięte o kostkę, z belką stropową
		wx0 = x0 - 1
		wx1 = x1 + 1
		wz0 = z0 - 1
		wz1 = z1 + 1
		for x in range(wx0, wx1 + 1):
			for z in range(wz0, wz1 + 1):
				if x == wx0 or x == wx1 or z == wz0 or z == wz1:
					for y in range(16, wall_h + 1):
						var corner := (x == wx0 or x == wx1) and (z == wz0 or z == wz1)
						var c := BEAM.darkened(0.25) if corner or y == 16 or y == wall_h else (plank_a if ((x + z) / 2) % 2 == 0 else plank_b)
						v[Vector3i(x, y, z)] = j(rng, c, 0.03)
	else:
		_ring(v, rng, x0, x1, z0, z1, 1, plinth, STONE, 0.07)
		# biały tynk w ramie z ciemnych belek (szachulec)
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				if x == x0 or x == x1 or z == z0 or z == z1:
					for y in range(plinth + 1, wall_h + 1):
						var front := z == z0 or z == z1
						var post := (x == x0 or x == x1) and (z == z0 or z == z1)
						var mid_post := (front and (x - x0) % 9 == 0) or (not front and (z - z0) % 7 == 0)
						var band := y == plinth + 1 or y == 16 or y == 17 or y == wall_h
						var c := BEAM.darkened(0.35) if post or mid_post or band else plaster
						v[Vector3i(x, y, z)] = j(rng, c, 0.02 if c == plaster else 0.03)
	# drzwi
	for x in range(-3, 3):
		for y in range(1, 14):
			v.erase(Vector3i(x, y, z1))
			v[Vector3i(x, y, z1 - 1)] = j(rng, Color(0.46, 0.28, 0.14) if x % 2 else Color(0.40, 0.24, 0.12), 0.02)
	v[Vector3i(1, 7, z1)] = Color(0.15, 0.13, 0.12)
	box(v, rng, Vector3i(-4, 0, z1 + 1), Vector3i(3, 0, z1 + 3), STONE, 0.06)
	box(v, rng, Vector3i(-4, 1, z1 + 1), Vector3i(3, 1, z1 + 1), STONE.lightened(0.05), 0.05)
	# okna parteru i piętra (ze skrzynkami na kwiaty)
	window(v, glow, rng, -11, 6, z1, 6, 6, true)
	window(v, glow, rng, 6, 6, z1, 6, 6, true)
	if level >= 2:
		window(v, glow, rng, -10, 21, wz1, 6, 6, true)
		window(v, glow, rng, 5, 21, wz1, 6, 6, true)
	# dach: szczyt od frontu (kalenica wzdłuż Z)
	var roof_a := SLATE_A
	var roof_b := SLATE_B
	var moss := 0.08
	if level == 2:
		roof_a = SLATE_A.darkened(0.12)
		roof_b = SLATE_B.darkened(0.12)
		moss = 0.0
	elif level == 3:
		roof_a = Color(0.78, 0.30, 0.20)
		roof_b = Color(0.67, 0.24, 0.16)
		moss = 0.0
	var top := slate_roof(v, rng, wx0 - 2, wx1 + 2, wz0 - 3, wz1 + 3, wall_h + 1, false, roof_a, roof_b, moss)
	for y in range(wall_h + 1, top):
		var k := y - wall_h - 1
		for x in range(wx0 + k + 1, wx1 - k):
			for z in [wz0, wz1]:
				var gc: Color
				if level == 1:
					gc = LOG_A if (k / 3) % 2 == 0 else LOG_B
				elif level == 2:
					gc = plank_a if (x / 2) % 2 == 0 else plank_b
				else:
					gc = BEAM.darkened(0.35) if x == 0 or x == -1 else plaster
				v[Vector3i(x, y, z)] = j(rng, gc, 0.03)
	# okienko w szczycie (piętro 2 i 3) albo latarnia nad drzwiami (chata)
	if level == 1:
		lantern(v, glow, Vector3i(4, 13, z1 + 1))
	else:
		window(v, glow, rng, -2, wall_h + 3, wz1, 4, 4, false)
	# komin z kamienia
	box(v, rng, Vector3i(-10, wall_h - 2, -6), Vector3i(-7, top + 3, -3), STONE, 0.08)
	# drewno pod ścianą
	for z in range(z0 + 2, z1 - 2):
		for y in range(1, 7 if level == 1 else 5):
			v[Vector3i(x1 + 1 + (1 if level == 1 else 0), y, z)] = j(rng, LOG_END if (y + z) % 3 else LOG_A, 0.04)
	return {
		"voxels": v, "glow": glow, "height": float(top + 4) * VB.CUBE,
		"size": Vector2(3.0, 2.6), "door": Vector3(0, 0, (z1 + 6) * VB.CUBE),
		"smoke_pos": Vector3(-8.5, top + 5, -4.5) * VB.CUBE,
	}


## Ognisko: krąg kamieni, skrzyżowane polana; z ławkami z bali (with_logs) – miejsce startu osady.
static func campfire_voxels(rng: RandomNumberGenerator, with_logs: bool) -> Dictionary:
	var v := {}
	for x in range(-5, 5):
		for z in range(-5, 5):
			var d := Vector2(x + 0.5, z + 0.5).length()
			if d > 3.0 and d <= 4.8:
				v[Vector3i(x, 0, z)] = j(rng, STONE if (x + z) % 2 else STONE.lightened(0.08), 0.07)
				if (x * 3 + z) % 4 == 0:
					v[Vector3i(x, 1, z)] = j(rng, STONE.darkened(0.05), 0.06)
			elif d <= 3.0:
				v[Vector3i(x, 0, z)] = j(rng, Color(0.18, 0.15, 0.13), 0.04)
	for i in range(-3, 3):
		v[Vector3i(i, 1, 0)] = j(rng, LOG_B, 0.04)
		v[Vector3i(0, 1, i)] = j(rng, LOG_A, 0.04)
		v[Vector3i(i, 1, -1)] = j(rng, Color(0.25, 0.16, 0.10), 0.04)
	if with_logs:
		for bench in [[Vector3i(-12, 0, -3), true], [Vector3i(8, 0, -3), true], [Vector3i(-4, 0, 9), false]]:
			var o: Vector3i = bench[0]
			for a in 8:
				for b in 3:
					for y in range(1, 4):
						var p := o + (Vector3i(b, y, a) if bench[1] else Vector3i(a, y, b))
						var end := a == 0 or a == 7
						v[p] = j(rng, LOG_END if end else (LOG_A if y < 3 else LOG_B), 0.04)
	return v


## Płomienie ogniska (świecące kostki).
static func campfire_flames() -> Dictionary:
	var g := {}
	var cols := [Color(1.0, 0.55, 0.15), Color(1.0, 0.72, 0.25), Color(1.0, 0.88, 0.50)]
	for y in range(2, 8):
		var r := 2 - y / 3
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				if absi(x) + absi(z) <= r + (1 if y < 4 else 0):
					g[Vector3i(x, y, z)] = cols[mini(y / 2 - 1, 2)]
	g[Vector3i(0, 8, 0)] = cols[2]
	return g


## Namiot wędrowców: płócienny daszek na dwóch tyczkach, łaty, posłanie w środku.
static func tent_voxels(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var canvas := Color(0.78, 0.70, 0.54)
	for x in range(0, 16):
		for y in range(0, 11):
			var half := 9 - y
			for z in [-half, half]:
				var patch := (x / 4 + y / 3) % 5 == 0
				v[Vector3i(x, y + 1, z)] = j(rng, Color(0.62, 0.45, 0.30) if patch else canvas, 0.04)
				if half > 0:
					v[Vector3i(x, y + 1, z + (1 if z < 0 else -1))] = j(rng, canvas.darkened(0.08), 0.03)
	for y in range(1, 13):
		v[Vector3i(-1, y, 0)] = j(rng, Color(0.45, 0.28, 0.15), 0.03)
		v[Vector3i(16, y, 0)] = j(rng, Color(0.45, 0.28, 0.15), 0.03)
	for x in range(2, 13):
		for z in range(-5, 2):
			v[Vector3i(x, 1, z)] = j(rng, Color(0.55, 0.38, 0.30), 0.05)
	return v


# ======================= ETAP E2: budynki osady wg concept/budynki_nowe.png =======================

const PLASTER := Color(0.92, 0.90, 0.85)
const TIMBER := Color(0.42, 0.27, 0.14)
const RED_A := Color(0.78, 0.30, 0.20)
const RED_B := Color(0.67, 0.24, 0.16)
const SANDSTONE := Color(0.80, 0.72, 0.58)


## Wypełnia szczyty dachu (trójkąty) między ścianami. ridge_x: szczyty po bokach (x), inaczej z przodu i z tyłu (z).
static func _gables(v: Dictionary, rng: RandomNumberGenerator, x0: int, x1: int, z0: int, z1: int, wall_h: int, top: int, ridge_x: bool, c: Color, c2: Color = Color(-1, 0, 0)) -> void:
	for y in range(wall_h + 1, top):
		var k := y - wall_h - 1
		if ridge_x:
			for z in range(z0 + k + 1, z1 - k):
				for x in [x0, x1]:
					v[Vector3i(x, y, z)] = j(rng, c2 if c2.r >= 0 and (k / 2) % 2 == 1 else c, 0.03)
		else:
			for x in range(x0 + k + 1, x1 - k):
				for z in [z0, z1]:
					v[Vector3i(x, y, z)] = j(rng, c2 if c2.r >= 0 and (k / 2) % 2 == 1 else c, 0.03)


## Ściany z kamienia ciosanego (cegiełki z fugą).
static func _stone_walls(v: Dictionary, rng: RandomNumberGenerator, x0: int, x1: int, z0: int, z1: int, y0: int, y1: int, c: Color) -> void:
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			if x == x0 or x == x1 or z == z0 or z == z1:
				for y in range(y0, y1 + 1):
					var u := x if (z == z0 or z == z1) else z
					var seam := y % 3 == 0 or (u + (y / 3) * 2) % 5 == 0
					v[Vector3i(x, y, z)] = j(rng, c.darkened(0.14) if seam else c, 0.05)


## Ściany z desek pionowych (jaśniejsze i ciemniejsze pasy), belki w narożnikach.
static func _plank_walls(v: Dictionary, rng: RandomNumberGenerator, x0: int, x1: int, z0: int, z1: int, y0: int, y1: int) -> void:
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			if x == x0 or x == x1 or z == z0 or z == z1:
				for y in range(y0, y1 + 1):
					var corner := (x == x0 or x == x1) and (z == z0 or z == z1)
					var u := x if (z == z0 or z == z1) else z
					var c := TIMBER if corner or y == y1 else (Color(0.70, 0.47, 0.25) if (u / 2) % 2 == 0 else Color(0.62, 0.41, 0.21))
					v[Vector3i(x, y, z)] = j(rng, c, 0.03)


## Drzwi w ścianie frontowej (z1) od x_a do x_b, wysokość h; łuk = wyższy środek.
static func _door(v: Dictionary, rng: RandomNumberGenerator, xa: int, xb: int, z: int, h: int, arch: bool) -> void:
	var mid := (xa + xb) / 2.0
	for x in range(xa, xb + 1):
		var hh := h
		if arch:
			hh = h - int(absf(x - mid) * 0.8)
		for y in range(1, hh + 1):
			v.erase(Vector3i(x, y, z))
			v[Vector3i(x, y, z - 1)] = j(rng, Color(0.46, 0.28, 0.14) if x % 2 else Color(0.40, 0.24, 0.12), 0.02)


## Okna w ścianie bocznej (x stałe): szkło świeci, rama ciemna.
static func _side_window(v: Dictionary, glow: Dictionary, rng: RandomNumberGenerator, x: int, inner: int, z0: int, y0: int, w: int, h: int) -> void:
	for z in range(z0, z0 + w):
		for y in range(y0, y0 + h):
			v.erase(Vector3i(x, y, z))
			if z == z0 + w / 2 and h > 4:
				v[Vector3i(inner, y, z)] = FRAME
			else:
				glow[Vector3i(inner, y, z)] = j(rng, GLASS, 0.03)


## Krzyż na szczycie.
static func _cross(v: Dictionary, at: Vector3i, c: Color) -> void:
	for y in 6:
		v[at + Vector3i(0, y, 0)] = c
	for x in [-1, 1]:
		v[at + Vector3i(x, 4, 0)] = c


## Wieżyczka na dzwon (słupki, dzwon, daszek-piramida).
static func _bell_turret(v: Dictionary, rng: RandomNumberGenerator, cx: int, cz: int, y0: int, roof_c: Color) -> int:
	for dx in [-3, 3]:
		for dz in [-3, 3]:
			for y in range(y0, y0 + 9):
				v[Vector3i(cx + dx, y, cz + dz)] = j(rng, TIMBER, 0.03)
	box(v, rng, Vector3i(cx - 3, y0, cz - 3), Vector3i(cx + 3, y0, cz + 3), TIMBER, 0.03)
	box(v, rng, Vector3i(cx - 1, y0 + 3, cz - 1), Vector3i(cx + 1, y0 + 6, cz + 1), Color(0.80, 0.62, 0.25), 0.04)
	var k := 0
	while k <= 4:
		for x in range(cx - 4 + k, cx + 5 - k):
			for z in range(cz - 4 + k, cz + 5 - k):
				if x == cx - 4 + k or x == cx + 4 - k or z == cz - 4 + k or z == cz + 4 - k:
					v[Vector3i(x, y0 + 9 + k, z)] = j(rng, roof_c, 0.04)
		k += 1
	return y0 + 14


static func _ret(v: Dictionary, glow: Dictionary, top: int, size: Vector2, door: Vector3, extra: Dictionary = {}) -> Dictionary:
	var d := {"voxels": v, "glow": glow, "height": float(top + 4) * VB.CUBE, "size": size, "door": door}
	d.merge(extra)
	return d


## Kaplica (2,6 x 3,2 m): drewniana, łupkowy dach od frontu, wieżyczka z dzwonem, schodki.
static func chapel(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -12
	var x1 := 11
	var z0 := -15
	var z1 := 13
	var wh := 20
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 1, 1, z1 + 1), STONE, 0.07)
	_plank_walls(v, rng, x0, x1, z0, z1, 2, wh)
	_door(v, rng, -3, 2, z1, 14, true)
	window(v, glow, rng, -9, 9, z1, 4, 6, false)
	window(v, glow, rng, 5, 9, z1, 4, 6, false)
	for z in [-10, -1, 7]:
		_side_window(v, glow, rng, x0, x0 + 1, z, 8, 3, 7)
		_side_window(v, glow, rng, x1, x1 - 1, z, 8, 3, 7)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 2, wh + 1, false)
	_gables(v, rng, x0, x1, z0, z1, wh, top, false, Color(0.70, 0.47, 0.25), Color(0.62, 0.41, 0.21))
	var tt := _bell_turret(v, rng, 0, z1 - 4, top - 3, SLATE_B)
	_cross(v, Vector3i(0, tt, z1 - 4), Color(0.30, 0.22, 0.16))
	for s in 3:
		box(v, rng, Vector3i(-4, 0, z1 + 1 + s), Vector3i(3, 2 - s, z1 + 1 + s), STONE.lightened(0.05), 0.05)
	return _ret(v, glow, tt + 6, Vector2(2.6, 3.2), Vector3(0, 0, (z1 + 6) * VB.CUBE))


## Kościół (2,8 x 4,2 m): kamienna nawa, wysoka wieża od frontu z ostrym hełmem i krzyżem.
static func church(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -13
	var x1 := 12
	var z0 := -21
	var z1 := 7
	var wh := 24
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 1, 0, 19), STONE, 0.07)
	_stone_walls(v, rng, x0, x1, z0, z1, 1, wh, SANDSTONE)
	for z in [-17, -9, -1]:
		_side_window(v, glow, rng, x0, x0 + 1, z, 10, 3, 10)
		_side_window(v, glow, rng, x1, x1 - 1, z, 10, 3, 10)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 1, wh + 1, false)
	_gables(v, rng, x0, x1, z0, z1, wh, top, false, SANDSTONE)
	# wieża
	var tx0 := -6
	var tx1 := 5
	var tz0 := z1 + 1
	var tz1 := 18
	var th := 46
	_stone_walls(v, rng, tx0, tx1, tz0, tz1, 1, th, SANDSTONE.lightened(0.04))
	_door(v, rng, -2, 1, tz1, 15, true)
	window(v, glow, rng, -2, 22, tz1, 4, 7, false)
	for y in range(36, 42):
		for z in [tz0 + 4, tz0 + 5]:
			v.erase(Vector3i(tx0, y, z))
			v.erase(Vector3i(tx1, y, z))
		for x in [-1, 0]:
			v.erase(Vector3i(x, y, tz1))
	box(v, rng, Vector3i(-1, 37, tz0 + 4), Vector3i(0, 40, tz0 + 5), Color(0.80, 0.62, 0.25), 0.04)
	var k := 0
	var cx := (tx0 + tx1) / 2.0
	var cz := (tz0 + tz1) / 2.0
	while true:
		var r := 6.5 - k * 0.45
		if r < 0.6:
			break
		for x in range(tx0 - 1, tx1 + 2):
			for z in range(tz0 - 1, tz1 + 2):
				var d := maxf(absf(x - cx), absf(z - cz))
				if d <= r and d > r - 1.2:
					v[Vector3i(x, th + 1 + k, z)] = j(rng, SLATE_B if k % 2 else SLATE_A, 0.04)
		k += 1
	_cross(v, Vector3i(0, th + 1 + k, 13), Color(0.86, 0.68, 0.28))
	return _ret(v, glow, th + k + 7, Vector2(2.8, 4.2), Vector3(0, 0, 2.2))


## Plac targowy (3,4 x 3,0 m): dwa kramy z pasiastymi markizami, skrzynie z towarem, bruk.
static func market(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	for x in range(-17, 17):
		for z in range(-15, 15):
			v[Vector3i(x, 0, z)] = j(rng, Color(0.72, 0.60, 0.44) if (x / 3 + z / 3) % 2 == 0 else Color(0.66, 0.54, 0.40), 0.04)
	var goods := [Color(0.85, 0.30, 0.20), Color(0.95, 0.75, 0.25), Color(0.55, 0.70, 0.25), Color(0.90, 0.55, 0.20)]
	for st in [[-15, -2, -9, 5], [1, 14, -12, 1]]:
		var ax: int = st[0]
		var bx: int = st[1]
		var az: int = st[2]
		var bz: int = st[3]
		for px in [ax, bx]:
			for pz in [az, bz]:
				for y in range(1, 19):
					v[Vector3i(px, y, pz)] = j(rng, TIMBER, 0.03)
		# lada ze skrzyń
		box(v, rng, Vector3i(ax + 1, 1, bz - 3), Vector3i(bx - 1, 7, bz - 1), Color(0.62, 0.42, 0.22), 0.04)
		for x in range(ax + 2, bx - 1, 3):
			box(v, rng, Vector3i(x, 8, bz - 3), Vector3i(x + 1, 9, bz - 2), goods[(x + az) % 4 if (x + az) % 4 >= 0 else 0], 0.06)
		# markiza: biało-czerwone pasy, opada do przodu
		for x in range(ax - 1, bx + 2):
			for z in range(az - 1, bz + 3):
				var y := 19 + (bz + 2 - z) / 4
				v[Vector3i(x, y, z)] = Color(0.85, 0.20, 0.18) if ((x - ax) / 2) % 2 == 0 else Color(0.96, 0.94, 0.90)
		# skrzynie i worki obok
		box(v, rng, Vector3i(bx + 2, 1, bz - 1), Vector3i(bx + 4, 3, bz + 1), Color(0.62, 0.42, 0.22), 0.04)
		box(v, rng, Vector3i(bx + 2, 4, bz - 1), Vector3i(bx + 4, 4, bz + 1), goods[2], 0.05)
	return _ret(v, glow, 24, Vector2(3.4, 3.0), Vector3(-0.8, 0, 1.6), {"work_pos": Vector3(-0.8, 0, 0.9)})


## Mennica (3,0 x 2,8 m): kamienna, okratowane okno, ciężkie drzwi, komin z dymem (topienie kruszcu).
static func mint(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -14
	var x1 := 13
	var z0 := -13
	var z1 := 11
	var wh := 18
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 1, 0, z1 + 1), STONE, 0.07)
	_stone_walls(v, rng, x0, x1, z0, z1, 1, wh, Color(0.66, 0.62, 0.55))
	_door(v, rng, -9, -4, z1, 13, true)
	for x in [-9, -4]:
		v[Vector3i(x, 6, z1)] = Color(0.20, 0.18, 0.17)
	# okratowane okno
	for x in range(2, 10):
		for y in range(6, 13):
			v.erase(Vector3i(x, y, z1))
			if x % 2 == 0 or y == 6 or y == 12:
				v[Vector3i(x, y, z1)] = Color(0.18, 0.17, 0.17)
			glow[Vector3i(x, y, z1 - 1)] = Color(1.0, 0.70, 0.35)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 2, wh + 1, true, Color(0.50, 0.50, 0.53), Color(0.43, 0.43, 0.46), 0.0)
	_gables(v, rng, x0, x1, z0, z1, wh, top, true, Color(0.66, 0.62, 0.55))
	box(v, rng, Vector3i(7, wh - 2, -6), Vector3i(10, top + 4, -3), STONE, 0.08)
	return _ret(v, glow, top + 4, Vector2(3.0, 2.8), Vector3(-0.65, 0, (z1 + 6) * VB.CUBE),
		{"smoke_pos": Vector3(8.5, top + 6, -4.5) * VB.CUBE})


## Ratusz (3,4 x 3,0 m): kamienny parter, piętro z szachulca, czerwony dach, balkon i schody z boku.
static func town_hall(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -15
	var x1 := 12
	var z0 := -13
	var z1 := 9
	var wh := 30
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 4, 0, z1 + 4), STONE, 0.07)
	_stone_walls(v, rng, x0, x1, z0, z1, 1, 14, Color(0.62, 0.60, 0.56))
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			if x == x0 or x == x1 or z == z0 or z == z1:
				for y in range(15, wh + 1):
					var front := z == z0 or z == z1
					var post := (front and (x - x0) % 7 == 0) or (not front and (z - z0) % 7 == 0) or ((x == x0 or x == x1) and (z == z0 or z == z1))
					var band := y == 15 or y == wh
					var diag := front and ((x - x0) % 7 == (y - 15) % 7) and y < wh
					v[Vector3i(x, y, z)] = j(rng, TIMBER if post or band or diag else PLASTER, 0.02)
	_door(v, rng, -4, 1, z1, 12, true)
	window(v, glow, rng, -12, 5, z1, 5, 6, false)
	window(v, glow, rng, 5, 5, z1, 5, 6, false)
	window(v, glow, rng, -11, 19, z1, 5, 7, true)
	window(v, glow, rng, 4, 19, z1, 5, 7, true)
	# balkon nad drzwiami
	box(v, rng, Vector3i(-6, 15, z1 + 1), Vector3i(3, 15, z1 + 3), TIMBER, 0.03)
	for x in range(-6, 4):
		v[Vector3i(x, 18, z1 + 3)] = j(rng, TIMBER, 0.03)
		if x % 2 == 0:
			for y in [16, 17]:
				v[Vector3i(x, y, z1 + 3)] = j(rng, TIMBER, 0.03)
	window(v, glow, rng, -3, 17, z1, 3, 9, false)
	# schody wzdłuż prawej ściany
	for s in 14:
		box(v, rng, Vector3i(x1 + 1, s + 1, z1 - 2 - s), Vector3i(x1 + 3, s + 1, z1 - 2 - s), TIMBER.lightened(0.1), 0.03)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 2, wh + 1, true, RED_A, RED_B, 0.0)
	_gables(v, rng, x0, x1, z0, z1, wh, top, true, PLASTER)
	return _ret(v, glow, top, Vector2(3.4, 3.0), Vector3(-0.15, 0, (z1 + 6) * VB.CUBE))


## Karczma (3,2 x 2,8 m): z bali, czerwony dach, ganek, latarnia, beczki i stos drewna, dym z komina.
static func tavern(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -15
	var x1 := 10
	var z0 := -12
	var z1 := 9
	var wh := 18
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 6, 0, z1 + 4), STONE, 0.07)
	log_walls(v, rng, x0, x1, z0, z1, 1, wh)
	_door(v, rng, -5, 0, z1, 14, false)
	window(v, glow, rng, -13, 7, z1, 5, 6, true)
	window(v, glow, rng, 3, 7, z1, 5, 6, true)
	lantern(v, glow, Vector3i(2, 14, z1 + 1))
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 2, wh + 1, false, RED_A, RED_B, 0.06)
	_gables(v, rng, x0, x1, z0, z1, wh, top, false, LOG_A, LOG_B)
	# ganek z prawej: daszek na słupkach i stos drewna
	for pz in [z0 + 2, z1]:
		for y in range(1, 15):
			v[Vector3i(x1 + 5, y, pz)] = j(rng, TIMBER, 0.03)
	for x in range(x1 + 1, x1 + 6):
		for z in range(z0 + 1, z1 + 1):
			v[Vector3i(x, 15 - (x - x1) / 2, z)] = j(rng, Color(0.62, 0.42, 0.22) if z % 2 else Color(0.55, 0.36, 0.18), 0.03)
	for z in range(z0 + 3, z1 - 1):
		for y in range(1, 8):
			for x in range(x1 + 1, x1 + 4):
				v[Vector3i(x, y, z)] = j(rng, LOG_END if (y + z + x) % 3 else LOG_A, 0.04)
	# beczki przed wejściem
	for bx in [-11, 6]:
		for x in range(bx, bx + 4):
			for z in range(z1 + 1, z1 + 4):
				for y in range(1, 6):
					v[Vector3i(x, y, z)] = Color(0.25, 0.22, 0.20) if y == 2 or y == 4 else j(rng, Color(0.52, 0.33, 0.18), 0.03)
	box(v, rng, Vector3i(-9, wh - 2, -7), Vector3i(-6, top + 3, -4), STONE, 0.08)
	return _ret(v, glow, top + 3, Vector2(3.2, 2.8), Vector3(-0.25, 0, (z1 + 6) * VB.CUBE),
		{"smoke_pos": Vector3(-7.5, top + 5, -5.5) * VB.CUBE})


## Stajnia (3,4 x 3,0 m): otwarty front na słupach, ściany z desek, siano, koryto, dach z desek.
static func stable(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -16
	var x1 := 15
	var z0 := -13
	var z1 := 12
	var wh := 20
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			v[Vector3i(x, 0, z)] = j(rng, Color(0.62, 0.50, 0.30) if (x + z) % 4 else Color(0.85, 0.75, 0.35), 0.05)
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			if x == x0 or x == x1 or z == z0:
				for y in range(1, wh + 1):
					var post := (x == x0 or x == x1) and (z == z0)
					v[Vector3i(x, y, z)] = j(rng, TIMBER if post or y == wh else (Color(0.70, 0.47, 0.25) if ((x + z) / 2) % 2 == 0 else Color(0.62, 0.41, 0.21)), 0.03)
	# słupy frontu i belka
	for px in [x0, -5, 5, x1]:
		for y in range(1, wh + 1):
			v[Vector3i(px, y, z1)] = j(rng, TIMBER, 0.03)
	for x in range(x0, x1 + 1):
		v[Vector3i(x, wh, z1)] = j(rng, TIMBER, 0.03)
		v[Vector3i(x, wh - 1, z1)] = j(rng, TIMBER, 0.03)
	# przegrody boksów
	for px in [-5, 5]:
		for z in range(z0 + 1, z1 - 4):
			for y in range(1, 9):
				v[Vector3i(px, y, z)] = j(rng, Color(0.62, 0.41, 0.21), 0.03)
	# siano, koryto
	box(v, rng, Vector3i(x0 + 2, 1, z0 + 2), Vector3i(x0 + 7, 5, z0 + 6), Color(0.90, 0.78, 0.36), 0.06)
	box(v, rng, Vector3i(8, 1, z0 + 2), Vector3i(13, 3, z0 + 6), Color(0.88, 0.76, 0.34), 0.06)
	box(v, rng, Vector3i(x1 + 1, 1, 0), Vector3i(x1 + 3, 4, 6), Color(0.90, 0.78, 0.36), 0.06)
	box(v, rng, Vector3i(-3, 1, z0 + 1), Vector3i(3, 3, z0 + 3), Color(0.45, 0.30, 0.16), 0.03)
	for x in range(-2, 3):
		v[Vector3i(x, 3, z0 + 2)] = Color(0.35, 0.55, 0.85)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 3, wh + 1, true, Color(0.58, 0.38, 0.20), Color(0.50, 0.32, 0.17), 0.0)
	_gables(v, rng, x0, x1, z0, z1, wh, top, true, Color(0.66, 0.44, 0.23))
	return _ret(v, glow, top, Vector2(3.4, 3.0), Vector3(0, 0, (z1 + 5) * VB.CUBE))


## Szkoła (3,0 x 2,8 m): tynk na kamiennej podmurówce, czerwony dach, wieżyczka z dzwonkiem, ławki przed wejściem.
static func school(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -14
	var x1 := 13
	var z0 := -13
	var z1 := 9
	var wh := 20
	box(v, rng, Vector3i(x0 - 1, 0, z0 - 1), Vector3i(x1 + 1, 0, z1 + 5), STONE, 0.07)
	_stone_walls(v, rng, x0, x1, z0, z1, 1, 4, STONE.lightened(0.06))
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			if x == x0 or x == x1 or z == z0 or z == z1:
				for y in range(5, wh + 1):
					var corner := (x == x0 or x == x1) and (z == z0 or z == z1)
					v[Vector3i(x, y, z)] = j(rng, TIMBER if corner or y == wh else Color(0.86, 0.74, 0.58), 0.02)
	_door(v, rng, -3, 2, z1, 13, false)
	window(v, glow, rng, -12, 8, z1, 6, 7, false)
	window(v, glow, rng, 6, 8, z1, 6, 7, false)
	for z in [-9, -1]:
		_side_window(v, glow, rng, x0, x0 + 1, z, 8, 5, 7)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1 + 2, wh + 1, true, RED_A, RED_B, 0.0)
	_gables(v, rng, x0, x1, z0, z1, wh, top, true, Color(0.86, 0.74, 0.58))
	var tt := _bell_turret(v, rng, 0, -2, top - 3, RED_B)
	_cross(v, Vector3i(0, tt, -2), Color(0.30, 0.22, 0.16))
	# ławki
	for bx in [-12, 6]:
		box(v, rng, Vector3i(bx, 3, z1 + 3), Vector3i(bx + 5, 3, z1 + 4), Color(0.62, 0.42, 0.22), 0.03)
		for lx in [bx, bx + 5]:
			box(v, rng, Vector3i(lx, 1, z1 + 3), Vector3i(lx, 2, z1 + 4), TIMBER, 0.03)
	return _ret(v, glow, tt + 6, Vector2(3.0, 2.8), Vector3(0, 0, (z1 + 7) * VB.CUBE))


# ======================= ETAP E8: katedra i zamek =======================

## Katedra (3,6 x 5,2 m): kamienna nawa z rozetą, dwie wieże z hełmami i złotymi krzyżami.
static func cathedral(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var x0 := -15
	var x1 := 14
	var z0 := -25
	var z1 := 14
	var wh := 32
	box(v, rng, Vector3i(x0 - 2, 0, z0 - 2), Vector3i(x1 + 2, 0, z1 + 10), STONE, 0.07)
	_stone_walls(v, rng, x0, x1, z0, z1, 1, wh, SANDSTONE.lightened(0.05))
	for z in [-20, -12, -4, 4]:
		_side_window(v, glow, rng, x0, x0 + 1, z, 12, 4, 14)
		_side_window(v, glow, rng, x1, x1 - 1, z, 12, 4, 14)
	var top := slate_roof(v, rng, x0 - 2, x1 + 2, z0 - 2, z1, wh + 1, false, SLATE_A.darkened(0.1), SLATE_B.darkened(0.1), 0.0)
	_gables(v, rng, x0, x1, z0, z1, wh, top, false, SANDSTONE.lightened(0.05))
	# fasada: portal i rozeta
	_door(v, rng, -3, 2, z1, 18, true)
	for x in range(-5, 5):
		for y in range(22, 32):
			if Vector2(x + 0.5, y - 26.5).length() <= 4.5:
				v.erase(Vector3i(x, y, z1))
				glow[Vector3i(x, y, z1 - 1)] = [Color(0.95, 0.35, 0.25), Color(0.35, 0.55, 0.95), Color(1.0, 0.85, 0.35)][(absi(x) + y) % 3]
	# dwie wieże z hełmami
	for tx in [x0 - 1, x1 - 8]:
		_stone_walls(v, rng, tx, tx + 9, z1 - 9, z1 + 1, 1, 56, SANDSTONE)
		for y in range(44, 50):
			for zz in [z1 - 5, z1 - 4]:
				v.erase(Vector3i(tx, y, zz))
				v.erase(Vector3i(tx + 9, y, zz))
		var cx: float = tx + 4.5
		var cz: float = z1 - 4.0
		var k := 0
		while true:
			var r := 5.5 - k * 0.32
			if r < 0.6:
				break
			for x in range(tx - 1, tx + 11):
				for z in range(z1 - 10, z1 + 3):
					var d := maxf(absf(x - cx), absf(z - cz))
					if d <= r and d > r - 1.2:
						v[Vector3i(x, 57 + k, z)] = j(rng, SLATE_B.darkened(0.1) if k % 2 else SLATE_A.darkened(0.1), 0.04)
			k += 1
		_cross(v, Vector3i(int(cx), 57 + k, int(cz)), Color(0.92, 0.75, 0.30))
	return _ret(v, glow, 80, Vector2(3.6, 5.2), Vector3(0, 0, 2.4))


## Zamek (5,0 x 5,0 m): mur obronny z blankami, cztery okrągłe baszty, wysoki donżon ze sztandarem.
static func castle(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var R := 24
	var wall := Color(0.60, 0.58, 0.55)
	box(v, rng, Vector3i(-R - 1, 0, -R - 1), Vector3i(R + 1, 0, R + 1), STONE, 0.06)
	# mury
	for x in range(-R, R + 1):
		for z in range(-R, R + 1):
			if absi(x) >= R - 1 or absi(z) >= R - 1:
				var top := 24 if ((x + z) / 3) % 2 == 0 else 21
				for y in range(1, top):
					v[Vector3i(x, y, z)] = j(rng, wall if (y % 3 and (x + z + y / 3) % 5) else wall.darkened(0.12), 0.04)
	# brama od południa
	for x in range(-4, 4):
		for y in range(1, 15):
			for z in [R - 1, R]:
				v.erase(Vector3i(x, y, z))
			v[Vector3i(x, y, R - 2)] = j(rng, Color(0.42, 0.26, 0.12), 0.03)
	# baszty w narożach
	for cx in [-R, R]:
		for cz in [-R, R]:
			for x in range(cx - 6, cx + 7):
				for z in range(cz - 6, cz + 7):
					var d := Vector2(x - cx, z - cz).length()
					if d <= 6.0:
						var h := 34
						for y in range(1, h):
							if d > 4.8 or y < 2:
								v[Vector3i(x, y, z)] = j(rng, wall.lightened(0.04), 0.04)
						if d > 4.8 and (x + z) % 3 != 0:
							for y in range(h, h + 3):
								v[Vector3i(x, y, z)] = j(rng, wall, 0.04)
	# donżon
	_stone_walls(v, rng, -9, 9, -12, 4, 1, 46, wall.lightened(0.06))
	for y in range(46, 50):
		for x in range(-9, 10):
			for z in [-12, 4]:
				if (x + y) % 3 != 0:
					v[Vector3i(x, y, z)] = j(rng, wall, 0.04)
		for z in range(-12, 5):
			for x in [-9, 9]:
				if (z + y) % 3 != 0:
					v[Vector3i(x, y, z)] = j(rng, wall, 0.04)
	for y in range(18, 40, 8):
		window(v, glow, rng, -2, y, 4, 4, 5, false)
	# sztandar
	for y in range(46, 72):
		v[Vector3i(0, y, -4)] = Color(0.35, 0.22, 0.12)
	for y in range(60, 72):
		for x in range(1, 13):
			v[Vector3i(x, y, -4)] = Color(0.20, 0.30, 0.65) if (y < 70 and y > 61) or x % 4 else Color(0.90, 0.75, 0.30)
	return _ret(v, glow, 74, Vector2(5.0, 5.0), Vector3(0, 0, 2.9))


# ======================= ROZBUDOWA 6.12: plac ćwiczeń, żelazo, myśliwy, rybak =======================

## Plac ćwiczeń (4,0 x 3,0 m): ubita ziemia, płotek, kukły, tarcze strzeleckie, stojak z bronią, ławka.
static func training_ground(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	for x in range(-20, 20):
		for z in range(-15, 15):
			v[Vector3i(x, 0, z)] = j(rng, Color(0.58, 0.46, 0.30), 0.05)
	for x in range(-20, 20):
		for z in [-15, 14]:
			if x % 4 == 0:
				box(v, rng, Vector3i(x, 1, z), Vector3i(x, 6, z), BEAM, 0.03)
			v[Vector3i(x, 5, z)] = j(rng, LOG_B, 0.03)
	for z in range(-15, 15):
		if z < -3 or z > 3:
			for x in [-20, 19]:
				if z % 4 == 0:
					box(v, rng, Vector3i(x, 1, z), Vector3i(x, 6, z), BEAM, 0.03)
				v[Vector3i(x, 5, z)] = j(rng, LOG_B, 0.03)
	# kukły
	for dx in [-12, -4]:
		box(v, rng, Vector3i(dx, 1, -6), Vector3i(dx, 14, -6), BEAM, 0.03)
		box(v, rng, Vector3i(dx - 4, 11, -6), Vector3i(dx + 4, 11, -6), BEAM, 0.03)
		box(v, rng, Vector3i(dx - 2, 7, -7), Vector3i(dx + 2, 14, -5), Color(0.85, 0.75, 0.50), 0.05)
		box(v, rng, Vector3i(dx - 1, 15, -7), Vector3i(dx + 1, 17, -5), Color(0.80, 0.70, 0.45), 0.05)
	# tarcze strzeleckie
	for dz in [-8, 2]:
		box(v, rng, Vector3i(14, 1, dz + 2), Vector3i(14, 7, dz + 2), BEAM, 0.03)
		for y in range(6, 15):
			for z in range(dz, dz + 5):
				var d := Vector2(y - 10, z - dz - 2).length()
				v[Vector3i(15, y, z)] = Color(0.85, 0.20, 0.15) if d < 1.2 or (d > 2.2 and d < 3.0) else Color(0.95, 0.92, 0.85)
	# stojak z bronią
	box(v, rng, Vector3i(-2, 1, 8), Vector3i(8, 1, 9), BEAM, 0.03)
	box(v, rng, Vector3i(-2, 9, 8), Vector3i(8, 9, 9), BEAM, 0.03)
	for x in range(-1, 8, 2):
		box(v, rng, Vector3i(x, 2, 8), Vector3i(x, 13, 8), Color(0.55, 0.36, 0.18), 0.03)
		v[Vector3i(x, 14, 8)] = Color(0.75, 0.78, 0.82)
	# ławka
	box(v, rng, Vector3i(-16, 1, 8), Vector3i(-8, 3, 10), LOG_A, 0.04)
	return _ret(v, glow, 14, Vector2(4.0, 3.0), Vector3(0, 0, 1.7), {"work_pos": Vector3(-0.8, 0, -0.2)})


## Kopalnia (3,0 x 2,4 m): wejście w skałę z drewnianą ramą, tory, wózek z rudą.
static func mine(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	var rock := Color(0.46, 0.44, 0.42)
	for x in range(-15, 15):
		for z in range(-12, 4):
			var h := int(22.0 - absf(x) * 0.7 - maxf(0.0, z + 2) * 2.0 + rng.randf_range(0.0, 2.0))
			for y in range(0, maxi(h, 1)):
				v[Vector3i(x, y, z)] = j(rng, rock if (x * 3 + y + z) % 5 else rock.darkened(0.15), 0.05)
	# żyły rudy
	for k in 16:
		var p := Vector3i(rng.randi_range(-12, 12), rng.randi_range(3, 14), rng.randi_range(-4, 2))
		if v.has(p):
			v[p] = j(rng, Color(0.62, 0.32, 0.20), 0.05)
	# wejście z ramą
	for x in range(-4, 5):
		for y in range(1, 13):
			for z in range(-8, 4):
				v.erase(Vector3i(x, y, z))
	for x in range(-4, 5):
		for y in range(1, 13):
			v[Vector3i(x, y, -9)] = Color(0.08, 0.07, 0.06)
	for x in [-5, 5]:
		box(v, rng, Vector3i(x, 0, 3), Vector3i(x, 13, 3), BEAM, 0.03)
	box(v, rng, Vector3i(-6, 13, 3), Vector3i(6, 14, 3), BEAM, 0.03)
	glow[Vector3i(-6, 10, 4)] = Color(1.0, 0.7, 0.3)
	# tory i wózek
	for z in range(-8, 14):
		v[Vector3i(-2, 0, z)] = Color(0.35, 0.33, 0.32)
		v[Vector3i(2, 0, z)] = Color(0.35, 0.33, 0.32)
		if z % 3 == 0:
			box(v, rng, Vector3i(-3, 0, z), Vector3i(3, 0, z), Color(0.45, 0.30, 0.16), 0.03)
	box(v, rng, Vector3i(-3, 1, 8), Vector3i(3, 5, 12), Color(0.40, 0.26, 0.14), 0.04)
	box(v, rng, Vector3i(-2, 5, 9), Vector3i(2, 6, 11), Color(0.62, 0.32, 0.20), 0.06)
	return _ret(v, glow, 20, Vector2(3.0, 2.4), Vector3(0, 0, 1.4), {"work_pos": Vector3(0, 0, 0.6)})


## Mielerz węglarza (2,4 x 2,4 m): kopiec przykryty darnią z dymiącym szczytem, stos drewna, szałas.
static func charcoal_kiln(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	for x in range(-12, 12):
		for z in range(-12, 12):
			v[Vector3i(x, 0, z)] = j(rng, Color(0.30, 0.26, 0.22), 0.05)
			var d := Vector2(x + 2, z + 1).length()
			var h := int(10.0 - d * 1.1)
			for y in range(1, h):
				v[Vector3i(x, y, z)] = j(rng, Color(0.34, 0.30, 0.22) if y < h - 1 else Color(0.36, 0.42, 0.18), 0.05)
	for x in range(-3, 0):
		for z in range(-2, 1):
			glow[Vector3i(x, 9, z)] = Color(1.0, 0.45, 0.15)
	# stos drewna
	for k in 4:
		box(v, rng, Vector3i(6, 1 + k * 2, -10 + k), Vector3i(11, 2 + k * 2, -9 + k), LOG_A, 0.05)
	return _ret(v, glow, 10, Vector2(2.4, 2.4), Vector3(0.6, 0, 1.4), {"work_pos": Vector3(0.6, 0, 0.6), "smoke_pos": Vector3(-0.15, 1.0, -0.05)})


## Huta (2,8 x 2,6 m): kamienny piec z czerwonym żarem, miech, kamienne ściany pod łupkowym dachem.
static func smelter(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	box(v, rng, Vector3i(-14, 0, -13), Vector3i(13, 0, 12), STONE.darkened(0.1), 0.05)
	_stone_walls(v, rng, -13, 12, -12, 11, 1, 16, STONE)
	for x in range(-4, 4):
		for y in range(1, 13):
			v.erase(Vector3i(x, y, 11))
	var top := slate_roof(v, rng, -15, 14, -14, 13, 16, true)
	# piec
	for y in range(1, top + 8):
		var r := 5 if y < 10 else 3
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				if absi(x) == r or absi(z) == r:
					v[Vector3i(x + 6, y, z - 5)] = j(rng, Color(0.55, 0.40, 0.32), 0.06)
	for x in range(3, 10):
		for z in range(-8, -1):
			glow[Vector3i(x, 3, z)] = Color(1.0, 0.40, 0.10)
	glow[Vector3i(6, 5, 1)] = Color(1.0, 0.55, 0.20)
	# miech i kowadło
	box(v, rng, Vector3i(-9, 1, -6), Vector3i(-5, 4, -2), Color(0.45, 0.28, 0.15), 0.04)
	box(v, rng, Vector3i(-8, 1, 4), Vector3i(-6, 4, 6), Color(0.45, 0.30, 0.18))
	box(v, rng, Vector3i(-9, 5, 4), Vector3i(-5, 6, 6), Color(0.30, 0.30, 0.33), 0.02)
	return _ret(v, glow, top, Vector2(2.8, 2.6), Vector3(0, 0, 1.5), {"work_pos": Vector3(-0.3, 0, 0.2), "smoke_pos": Vector3(0.6, (top + 9) * 0.1, -0.5)})


## Chata myśliwego (2,4 x 2,2 m): mała chata z bali, poroże nad drzwiami, suszące się skóry.
static func hunter_hut(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	box(v, rng, Vector3i(-12, 0, -11), Vector3i(11, 0, 10), STONE, 0.06)
	log_walls(v, rng, -10, 9, -9, 8, 1, 14)
	_door(v, rng, -2, 2, 8, 10, false)
	window(v, glow, rng, 4, 6, 8, 4, 4, false)
	var top := slate_roof(v, rng, -12, 11, -11, 10, 15, true, Color(0.45, 0.33, 0.20), Color(0.40, 0.29, 0.17), 0.2)
	# poroże
	for k in [-1, 1]:
		box(v, rng, Vector3i(k * 1, 12, 9), Vector3i(k * 3, 12, 9), Color(0.90, 0.85, 0.72), 0.03)
		box(v, rng, Vector3i(k * 3, 13, 9), Vector3i(k * 3, 15, 9), Color(0.90, 0.85, 0.72), 0.03)
	# rama ze skórami
	box(v, rng, Vector3i(12, 0, -6), Vector3i(12, 11, -6), BEAM, 0.03)
	box(v, rng, Vector3i(12, 0, 4), Vector3i(12, 11, 4), BEAM, 0.03)
	box(v, rng, Vector3i(12, 11, -6), Vector3i(12, 11, 4), BEAM, 0.03)
	box(v, rng, Vector3i(13, 4, -5), Vector3i(13, 10, -1), Color(0.60, 0.42, 0.25), 0.06)
	box(v, rng, Vector3i(13, 5, 0), Vector3i(13, 10, 3), Color(0.52, 0.36, 0.22), 0.06)
	return _ret(v, glow, top, Vector2(2.4, 2.2), Vector3(0, 0, 1.2), {"smoke_pos": Vector3(-0.6, (top + 3) * 0.1, -0.5)})


## Chata rybaka (2,4 x 2,2 m): chata z desek, sieci na stojaku, łódka, beczka.
static func fisher_hut(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var glow := {}
	box(v, rng, Vector3i(-12, 0, -11), Vector3i(11, 0, 10), Color(0.62, 0.50, 0.34), 0.05)
	_plank_walls(v, rng, -10, 7, -9, 6, 1, 13)
	_door(v, rng, -3, 0, 6, 10, false)
	window(v, glow, rng, 2, 6, 6, 4, 4, false)
	var top := slate_roof(v, rng, -12, 9, -11, 8, 14, true, Color(0.55, 0.45, 0.28), Color(0.50, 0.40, 0.24), 0.05)
	# sieci
	for x in [9, 12]:
		box(v, rng, Vector3i(x, 0, -8), Vector3i(x, 10, -8), BEAM, 0.03)
	for x in range(9, 13):
		for y in range(3, 10):
			if (x + y) % 2 == 0:
				v[Vector3i(x, y, -8)] = Color(0.80, 0.78, 0.70)
	# łódka
	for x in range(-8, 8):
		var w := 3 - absi(x) / 3
		for z in range(-w, w + 1):
			v[Vector3i(x, 1, z + 10)] = j(rng, Color(0.50, 0.32, 0.18), 0.04)
			if absi(z) == w:
				v[Vector3i(x, 2, z + 10)] = j(rng, Color(0.45, 0.28, 0.15), 0.04)
	box(v, rng, Vector3i(9, 1, 2), Vector3i(11, 5, 4), Color(0.55, 0.36, 0.20), 0.05)
	return _ret(v, glow, top, Vector2(2.4, 2.2), Vector3(-0.15, 0, 1.0))


## Poziom 2 i 3 budynku produkcyjnego: ta sama chata, plus podmurówka, szyld, a na 3. poziomie komin i chorągiew.
static func production_level(voxels: Dictionary, glow: Dictionary, level: int) -> Dictionary:
	var v: Dictionary = voxels.duplicate()
	var g: Dictionary = glow.duplicate()
	if level <= 1 or v.is_empty():
		return {"voxels": v, "glow": g, "smoke": Vector3.ZERO}
	var min_x := 999
	var max_x := -999
	var min_z := 999
	var max_z := -999
	var max_y := 0
	for k in v:
		min_x = mini(min_x, k.x)
		max_x = maxi(max_x, k.x)
		min_z = mini(min_z, k.z)
		max_z = maxi(max_z, k.z)
		max_y = maxi(max_y, k.y)
	var stone := Color(0.55, 0.54, 0.52)
	for x in range(min_x - 1, max_x + 2):
		for z in range(min_z - 1, max_z + 2):
			if x < min_x or x > max_x or z < min_z or z > max_z:
				v[Vector3i(x, 0, z)] = stone
	var sx := (min_x + max_x) / 2
	var sz := max_z + 2
	for y in range(1, 8):
		v[Vector3i(sx, y, sz)] = Color(0.45, 0.28, 0.14)
	v[Vector3i(sx - 1, 7, sz)] = Color(0.90, 0.78, 0.35)
	v[Vector3i(sx, 7, sz)] = Color(0.95, 0.85, 0.40)
	v[Vector3i(sx + 1, 7, sz)] = Color(0.90, 0.78, 0.35)
	var smoke := Vector3.ZERO
	if level >= 3:
		var cx := max_x - 1
		var cz := min_z + 2
		for y in range(max_y, max_y + 8):
			v[Vector3i(cx, y, cz)] = Color(0.55, 0.22, 0.16)
		v[Vector3i(cx, max_y + 8, cz)] = Color(0.28, 0.28, 0.30)
		g[Vector3i(cx, max_y + 6, cz)] = Color(1.0, 0.45, 0.15)
		smoke = Vector3(cx, max_y + 8, cz) * 0.1
		var px := min_x
		for y in range(max_y - 2, max_y + 10):
			v[Vector3i(px, y, max_z)] = Color(0.40, 0.26, 0.14)
		for i in 5:
			v[Vector3i(px + 1 + i, max_y + 8, max_z)] = Color(0.75, 0.12, 0.12)
	return {"voxels": v, "glow": g, "smoke": smoke}


## Skład pod gołym niebem (start w obozowisku): podesty z desek, obramowanie z bali,
## słupki narożne i płachta rozpięta nad tylną częścią. Ten sam obrys co magazyn (4,8 x 3,6 m).
static func stockpile_voxels(rng: RandomNumberGenerator) -> Dictionary:
	var v := {}
	var board := Color(0.58, 0.42, 0.25)
	for x in range(-23, 23):
		for z in range(-17, 17):
			if (z + 17) % 5 != 4:
				v[Vector3i(x, 0, z)] = j(rng, board if (x / 6) % 2 == 0 else board.darkened(0.07), 0.04)
	for x in range(-24, 24):
		for z in [-18, 17]:
			v[Vector3i(x, 1, z)] = j(rng, LOG_A, 0.04)
	for z in range(-18, 18):
		for x in [-24, 23]:
			v[Vector3i(x, 1, z)] = j(rng, LOG_A, 0.04)
	for c in [Vector2i(-24, -18), Vector2i(23, -18), Vector2i(-24, 17), Vector2i(23, 17)]:
		for y in range(1, 16):
			v[Vector3i(c.x, y, c.y)] = j(rng, BEAM, 0.03)
	# płachta: od 1,5 m z tyłu opada do 1,1 m w połowie składu
	var canvas := Color(0.80, 0.72, 0.56)
	for x in range(-24, 24):
		for z in range(-18, -2):
			var y := 15 - int((z + 18) * 0.3)
			v[Vector3i(x, y, z)] = j(rng, canvas if (x + 24) % 8 < 7 else canvas.darkened(0.12), 0.03)
	return v
