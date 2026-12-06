extends Node3D
## Budynek stawiany przez gracza: najpierw plac budowy (rusztowanie, budynek rośnie od fundamentów,
## materiały dowożą tragarze), potem działa: daje mieszkańca-pracownika i produkuje towary.

enum Kind { WOODCUTTER_HUT, SAWMILL, HOUSE, WELL, FORESTER_HUT, QUARRY, FARM, WINDMILL, BAKERY, TOWER, SCOUT_HUT, BELL, SMITHY, BARRACKS,
	CHAPEL, CHURCH, MARKET, MINT, TOWN_HALL, TAVERN, STABLE, SCHOOL, CATHEDRAL, CASTLE,
	TRAINING_GROUND, MINE, CHARCOAL, SMELTER, HUNTER, FISHER }

const NAMES := {
	Kind.WOODCUTTER_HUT: "Chata drwala", Kind.SAWMILL: "Tartak", Kind.HOUSE: "Dom", Kind.WELL: "Studnia",
	Kind.FORESTER_HUT: "Chata leśniczego", Kind.QUARRY: "Kamieniołom", Kind.FARM: "Farma",
	Kind.WINDMILL: "Młyn", Kind.BAKERY: "Piekarnia", Kind.TOWER: "Wieża strażnicza", Kind.SCOUT_HUT: "Chata zwiadowcy", Kind.BELL: "Dzwonnica", Kind.SMITHY: "Kuźnia", Kind.BARRACKS: "Koszary",
	Kind.CHAPEL: "Kaplica", Kind.CHURCH: "Kościół", Kind.MARKET: "Plac targowy", Kind.MINT: "Mennica",
	Kind.TOWN_HALL: "Ratusz", Kind.TAVERN: "Karczma", Kind.STABLE: "Stajnia", Kind.SCHOOL: "Szkoła",
	Kind.CATHEDRAL: "Katedra", Kind.CASTLE: "Zamek",
	Kind.TRAINING_GROUND: "Plac ćwiczeń", Kind.MINE: "Kopalnia", Kind.CHARCOAL: "Węglarz", Kind.SMELTER: "Huta",
	Kind.HUNTER: "Chata myśliwego", Kind.FISHER: "Chata rybaka",
}
const DESCRIPTIONS := {
	Kind.WOODCUTTER_HUT: "Mieszka tu drwal. Ścina drzewa, a kłody odkłada na flagę – dalej wiozą je tragarze.",
	Kind.SAWMILL: "Tracz bierze kłody z magazynu i tnie je na deski (2 z każdej kłody).",
	Kind.HOUSE: "Dom dla mieszkańców: chata (3 osoby), po rozbudowie dom z piętrem (5) i kamienica (8).",
	Kind.WELL: "Studnia na placu wioski. Ozdoba i miejsce spotkań.",
	Kind.FORESTER_HUT: "Leśniczy sadzi nowe drzewa, żeby las się nie skończył.",
	Kind.QUARRY: "Kamieniarz kuje kamień ze skał pod górami. Skały z czasem się wyczerpują.",
	Kind.FARM: "Rolnik sieje i zbiera zboże na 20 poletkach.",
	Kind.WINDMILL: "Młynarz miele zboże na mąkę.",
	Kind.BAKERY: "Piekarz piecze chleb z mąki.",
	Kind.TOWER: "Poszerza granice królestwa i odkrywa teren wokół.",
	Kind.SCOUT_HUT: "Zwiadowca wyrusza w nieznane i odkrywa teren pod chmurami.",
	Kind.SMITHY: "Kowal wykuwa broń z kamienia i desek.",
	Kind.BARRACKS: "Szkoli żołnierzy: wolny mieszkaniec + broń + chleb = żołnierz.",
	Kind.BELL: "Dzwon alarmowy (klawisz B lub przycisk u góry): na sygnał wszyscy chowają się przed wilkami i bandytami.",
	Kind.CHAPEL: "Miejsce modlitwy: +6 do zadowolenia, +1 renomy dziennie. Potrzebna, żeby osada stała się Wsią.",
	Kind.CHURCH: "Kamienny kościół z wieżą: +10 do zadowolenia (zamiast kaplicy), +3 renomy dziennie. Potrzebny do Miasteczka.",
	Kind.MARKET: "Kramy z towarem: podatki o świcie wyższe o 25% i +3 złota, +4 do zadowolenia. Potrzebny, żeby osada stała się Wsią.",
	Kind.MINT: "Mincerz bije monety z kamienia: 1 kamień = 3 złota. Potrzebna do Miasteczka.",
	Kind.TOWN_HALL: "Siedziba władzy: +2 renomy dziennie, poszerza granice, a budować można w promieniu 14 m od ratusza (jak przy wieży). Potrzebny do Miasteczka.",
	Kind.TAVERN: "Karczma przyciąga wędrowców (w obozowisku pojawiają się 2× częściej): +5 do zadowolenia, +1 renomy dziennie.",
	Kind.STABLE: "Stajnia daje władcy konia: jeździ 1,6× szybciej (R – zsiądź / wsiądź).",
	Kind.SCHOOL: "Nauczyciel uczy mieszkańców: co minutę ktoś zyskuje +1 Rozumu. Potrzebna do Miasta z murami.",
	Kind.CATHEDRAL: "Wielka katedra – wymaga Relikwii św. Kostka z jaskiń. +15 zadowolenia, +5 renomy dziennie. Potrzebna do Grodu królewskiego.",
	Kind.CASTLE: "Siedziba króla: budowa w promieniu 20 m bez władcy, granice +16 m, +3 renomy dziennie. Potrzebny do Grodu królewskiego.",
	Kind.TRAINING_GROUND: "Mieszkańcy ćwiczą: co 45 s ktoś zyskuje +1 Siły albo Wytrwałości. Żołnierze szkolą się tu 2× szybciej.",
	Kind.MINE: "Górnik wydobywa rudę żelaza.",
	Kind.CHARCOAL: "Węglarz wypala węgiel drzewny z kłód (1 kłoda = 1 węgiel).",
	Kind.SMELTER: "Hutnik wytapia żelazo z rudy i węgla. Kowal z żelazem wykuwa 2 sztuki broni naraz.",
	Kind.HUNTER: "Myśliwy poluje w lesie i przynosi mięso (jedzenie dla mieszkańców). Stawiaj blisko drzew.",
	Kind.FISHER: "Rybak łowi ryby (jedzenie dla mieszkańców). Stawiaj przy jeziorze albo strumieniu.",
}
## Kłody: pobierane z magazynu od razu przy stawianiu.
const COST := {
	Kind.WOODCUTTER_HUT: 4, Kind.SAWMILL: 6, Kind.HOUSE: 0, Kind.WELL: 0,
	Kind.FORESTER_HUT: 3, Kind.QUARRY: 3, Kind.FARM: 2, Kind.WINDMILL: 0, Kind.BAKERY: 0,
	Kind.TOWER: 2, Kind.SCOUT_HUT: 2, Kind.BELL: 1, Kind.SMITHY: 2, Kind.BARRACKS: 4,
	Kind.CHAPEL: 2, Kind.CHURCH: 2, Kind.MARKET: 2, Kind.MINT: 1, Kind.TOWN_HALL: 3, Kind.TAVERN: 3, Kind.STABLE: 3, Kind.SCHOOL: 2,
	Kind.CATHEDRAL: 4, Kind.CASTLE: 6,
	Kind.TRAINING_GROUND: 2, Kind.MINE: 3, Kind.CHARCOAL: 2, Kind.SMELTER: 2, Kind.HUNTER: 2, Kind.FISHER: 2,
}
## Materiały dowożone drogami na plac budowy.
const MATERIALS := {
	Kind.WOODCUTTER_HUT: {}, Kind.SAWMILL: {}, Kind.HOUSE: {"plank": 4}, Kind.WELL: {"plank": 3},
	Kind.FORESTER_HUT: {}, Kind.QUARRY: {}, Kind.FARM: {"plank": 3},
	Kind.WINDMILL: {"plank": 3, "stone": 4}, Kind.BAKERY: {"plank": 2, "stone": 3},
	Kind.TOWER: {"plank": 2, "stone": 4}, Kind.SCOUT_HUT: {"plank": 1}, Kind.BELL: {"plank": 2, "stone": 2},
	Kind.SMITHY: {"plank": 2, "stone": 4}, Kind.BARRACKS: {"plank": 4, "stone": 3},
	Kind.CHAPEL: {"plank": 4, "stone": 2}, Kind.CHURCH: {"plank": 6, "stone": 10}, Kind.MARKET: {"plank": 6},
	Kind.MINT: {"plank": 3, "stone": 8}, Kind.TOWN_HALL: {"plank": 8, "stone": 6}, Kind.TAVERN: {"plank": 6, "stone": 2},
	Kind.STABLE: {"plank": 6}, Kind.SCHOOL: {"plank": 5, "stone": 4},
	Kind.CATHEDRAL: {"plank": 12, "stone": 30}, Kind.CASTLE: {"plank": 15, "stone": 40},
	Kind.TRAINING_GROUND: {"plank": 4}, Kind.MINE: {"plank": 4, "stone": 2}, Kind.CHARCOAL: {"plank": 1},
	Kind.SMELTER: {"plank": 3, "stone": 8}, Kind.HUNTER: {"plank": 2}, Kind.FISHER: {"plank": 3},
}
const BUILD_TIME := {
	Kind.WOODCUTTER_HUT: 20.0, Kind.SAWMILL: 30.0, Kind.HOUSE: 25.0, Kind.WELL: 15.0,
	Kind.FORESTER_HUT: 15.0, Kind.QUARRY: 20.0, Kind.FARM: 25.0, Kind.WINDMILL: 30.0, Kind.BAKERY: 25.0,
	Kind.TOWER: 30.0, Kind.SCOUT_HUT: 15.0, Kind.BELL: 15.0, Kind.SMITHY: 25.0, Kind.BARRACKS: 30.0,
	Kind.CHAPEL: 30.0, Kind.CHURCH: 50.0, Kind.MARKET: 25.0, Kind.MINT: 35.0, Kind.TOWN_HALL: 45.0, Kind.TAVERN: 35.0,
	Kind.STABLE: 30.0, Kind.SCHOOL: 35.0, Kind.CATHEDRAL: 90.0, Kind.CASTLE: 100.0,
	Kind.TRAINING_GROUND: 20.0, Kind.MINE: 35.0, Kind.CHARCOAL: 15.0, Kind.SMELTER: 35.0, Kind.HUNTER: 20.0, Kind.FISHER: 20.0,
}
## Przetwórnie: co biorą, co dają, ile trwa praca.
const RECIPES := {
	Kind.WINDMILL: {"in": "wheat", "out": "flour", "time": 6.0},
	Kind.BAKERY: {"in": "flour", "out": "bread", "time": 8.0},
	Kind.SMITHY: {"in": "stone", "in2": "plank", "out": "weapon", "time": 8.0},
	Kind.BARRACKS: {"in": "weapon", "in2": "bread", "out": "soldier", "time": 10.0},
	Kind.MINT: {"in": "stone", "out": "gold", "time": 10.0},
	Kind.MINE: {"out": "ore", "time": 10.0},
	Kind.CHARCOAL: {"in": "log", "out": "coal", "time": 9.0},
	Kind.SMELTER: {"in": "ore", "in2": "coal", "out": "iron", "time": 10.0},
	Kind.HUNTER: {"out": "meat", "time": 14.0},
	Kind.FISHER: {"out": "fish", "time": 12.0},
}
## Kowal z żelazem w zapasie wykuwa 2 sztuki broni (żelazo jest dodatkiem, nie warunkiem).
const BONUS_IN := {Kind.SMITHY: "iron"}
const INPUT_STOCK := 2
## Cecha mieszkańca najważniejsza w danej pracy: 0 Siła, 1 Zręczność, 2 Rozum, 3 Urok, 4 Wytrwałość
const TRAIT := {
	Kind.WOODCUTTER_HUT: 0, Kind.SAWMILL: 0, Kind.QUARRY: 0, Kind.FARM: 4, Kind.WINDMILL: 4, Kind.BAKERY: 2,
	Kind.SMITHY: 2, Kind.FORESTER_HUT: 1, Kind.SCOUT_HUT: 1, Kind.BARRACKS: 0, Kind.TOWER: 1,
	Kind.HOUSE: 3, Kind.WELL: 4, Kind.BELL: 3,
	Kind.MINT: 2, Kind.CHAPEL: 3, Kind.CHURCH: 3, Kind.MARKET: 3, Kind.TOWN_HALL: 2, Kind.TAVERN: 3, Kind.STABLE: 1, Kind.SCHOOL: 2, Kind.CATHEDRAL: 3, Kind.CASTLE: 0,
	Kind.TRAINING_GROUND: 4, Kind.MINE: 0, Kind.CHARCOAL: 4, Kind.SMELTER: 4, Kind.HUNTER: 1, Kind.FISHER: 1,
}
const RUSH_OUT := {Kind.MINE: "ore", Kind.HUNTER: "meat", Kind.FISHER: "fish", Kind.SAWMILL: "plank", Kind.QUARRY: "stone", Kind.FARM: "wheat", Kind.WINDMILL: "flour", Kind.BAKERY: "bread", Kind.SMITHY: "weapon", Kind.WOODCUTTER_HUT: "log"}
## Budynki produkcyjne z poziomami 2 i 3 (wygląd, tempo, drugi pracownik).
const UPGRADABLE := [Kind.WOODCUTTER_HUT, Kind.SAWMILL, Kind.QUARRY, Kind.FARM, Kind.WINDMILL, Kind.BAKERY, Kind.MINE, Kind.SMELTER, Kind.SMITHY]
const PROD_UPGRADE := {2: {"plank": 4, "stone": 2}, 3: {"plank": 6, "stone": 4}}
const FIREPROOF := [Kind.WELL, Kind.TOWER, Kind.QUARRY, Kind.CHURCH, Kind.MINT, Kind.CATHEDRAL, Kind.CASTLE, Kind.MINE, Kind.SMELTER, Kind.TRAINING_GROUND]   # kamień nie płonie
const BURN_TIME := 28.0          # tyle płonie budynek, zanim spłonie doszczętnie
const DOUSE_TIME := 9.0          # tyle gaszą go mieszkańcy ze studni w pobliżu           # ile surowca przetwórnia trzyma na zapas

var kind := Kind.WOODCUTTER_HUT
var main: Node
var info: Dictionary
var progress := 0.0
var done := false
var working := false
var planks := 0                  # tartak: ile desek wyprodukował
var produced := 0                # ile towarów wyprodukował (przetwórnie, kamieniołom, farma)
var delivered := {}              # plac budowy: dowiezione materiały
var incoming := {}               # towary w drodze do tego budynku
var stock := {}                  # przetwórnia: surowiec na miejscu
var flag = null                  # flaga przy drzwiach (Logistics.Flag)
var fields: Array = []           # farma: poletka [węzeł, stan, czas]
var rush_cd := 0.0
var level := 1                   # dom: poziom 1–3 (chata, dom z piętrem, kamienica)
var burning := false
var burn_t := 0.0
var douse_t := 0.0
var fire: CPUParticles3D
var fire_light: OmniLight3D

var body_mesh: MeshInstance3D
var glow_mesh: MeshInstance3D
var scaffold_mesh: MeshInstance3D
var wheel: Node3D
var blade: Node3D
var sails: Node3D
var smoke: CPUParticles3D
var plank_mesh: ArrayMesh
var field_meshes: Array = []


## Prostokąt zajmowany na mapie (w metrach, XZ).
func footprint() -> Rect2:
	var s: Vector2 = info["size"]
	return Rect2(Vector2(position.x, position.z) - s * 0.5, s)


func door_position() -> Vector3:
	return position + info["door"]


func work_position() -> Vector3:
	return position + info.get("work_pos", info["door"])


func _spinner(meshes: Dictionary, key: String, pos_key: String) -> Node3D:
	if not meshes.has(key):
		return null
	var n := Node3D.new()
	n.position = info[pos_key]
	var mi := MeshInstance3D.new()
	mi.mesh = meshes[key]
	n.add_child(mi)
	n.visible = false
	add_child(n)
	return n


func setup(k: Kind, meshes: Dictionary, construction_mat: Material, scaffold: ArrayMesh) -> void:
	kind = k
	info = meshes["info"]
	body_mesh = MeshInstance3D.new()
	body_mesh.mesh = meshes["body"]
	body_mesh.material_override = construction_mat
	add_child(body_mesh)
	glow_mesh = MeshInstance3D.new()
	glow_mesh.mesh = meshes["glow"]
	glow_mesh.visible = false
	add_child(glow_mesh)
	scaffold_mesh = MeshInstance3D.new()
	scaffold_mesh.mesh = scaffold
	add_child(scaffold_mesh)
	wheel = _spinner(meshes, "wheel", "wheel_pos")
	blade = _spinner(meshes, "blade", "blade_pos")
	sails = _spinner(meshes, "sails", "sails_pos")
	plank_mesh = meshes.get("plank")
	field_meshes = meshes.get("field", [])
	_set_clip(0.0)


func _set_clip(h: float) -> void:
	body_mesh.set_instance_shader_parameter("clip_height", h)


func materials_text() -> String:
	var parts := []
	for m in MATERIALS[kind]:
		parts.append("%s %d/%d" % [main.GOOD_NAMES[m], delivered.get(m, 0), MATERIALS[kind][m]])
	return ", ".join(parts)


func status_text() -> String:
	if burning:
		return "%s: PŁONIE! (%d%%)" % [NAMES[kind], int((1.0 - burn_t / BURN_TIME) * 100.0)]
	if not done:
		if not MATERIALS[kind].is_empty():
			return "%s: budowa %d%% (%s)" % [NAMES[kind], int(progress * 100.0), materials_text()]
		return "%s: budowa %d%%" % [NAMES[kind], int(progress * 100.0)]
	if kind == Kind.SAWMILL:
		return "%s: deski %d" % [NAMES[kind], planks]
	if produced > 0 or RECIPES.has(kind) or kind in [Kind.QUARRY, Kind.FARM]:
		return "%s: wyprodukowano %d" % [NAMES[kind], produced]
	return "%s: gotowe" % NAMES[kind]


## Jaki ułamek materiałów już dotarł (budowa nie może wyprzedzić dostaw).
func _materials_ratio() -> float:
	var need := 0
	var have := 0
	for m in MATERIALS[kind]:
		need += MATERIALS[kind][m]
		have += mini(delivered.get(m, 0), MATERIALS[kind][m])
	return 1.0 if need == 0 else float(have) / float(need)


## Podpalenie (bandyci, iskra z pieca, sąsiedni pożar).
func ignite() -> bool:
	if not done or burning or kind in FIREPROOF:
		return false
	burning = true
	burn_t = 0.0
	douse_t = 0.0
	fire = CPUParticles3D.new()
	fire.amount = 40
	fire.lifetime = 1.1
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var s: Vector2 = info["size"]
	fire.emission_box_extents = Vector3(s.x * 0.4, 0.3, s.y * 0.4)
	fire.position = Vector3(0, float(info.get("height", 2.0)) * 0.55, 0)
	fire.direction = Vector3(0, 1, 0)
	fire.spread = 15.0
	fire.gravity = Vector3(0, 1.5, 0)
	fire.initial_velocity_min = 0.4
	fire.initial_velocity_max = 1.0
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.6
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.3, 1.0))
	g.add_point(0.5, Color(1.0, 0.35, 0.05, 0.9))
	g.set_color(g.get_point_count() - 1, Color(0.25, 0.22, 0.2, 0.0))
	fire.color_ramp = g
	var m := BoxMesh.new()
	m.size = Vector3(0.14, 0.14, 0.14)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	fire.mesh = m
	add_child(fire)
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.5, 0.15)
	fire_light.omni_range = 4.0
	fire_light.position = fire.position
	add_child(fire_light)
	return true


func extinguish() -> void:
	burning = false
	if fire:
		fire.queue_free()
		fire = null
	if fire_light:
		fire_light.queue_free()
		fire_light = null


func _burn(delta: float) -> void:
	burn_t += delta
	if fire_light:
		fire_light.light_energy = 2.0 + sin(burn_t * 17.0) * 0.6 + sin(burn_t * 7.3) * 0.4
	if main.well_near(position, 9.0) or main.raining():
		douse_t += delta * (1.0 if main.well_near(position, 9.0) else 0.6)   # deszcz też gasi
		if douse_t >= DOUSE_TIME:
			extinguish()
			main.notify("Ugaszono pożar: %s (woda ze studni)." % NAMES[kind], Color(0.65, 0.85, 1.0))
			return
	# budynek ciemnieje od ognia
	body_mesh.transparency = 0.0
	if burn_t >= BURN_TIME:
		main.burn_down(self)


## Pośpiech (jak „Rush” w Fallout Shelter): towar od razu, ale ryzyko pożaru lub wypadku.
## Ryzyko maleje z cechą pracowników. Zwraca: "ok", "fire", "accident" albo "" gdy niedostępne.
func rush() -> String:
	if not done or burning or rush_cd > 0.0 or not RUSH_OUT.has(kind):
		return ""
	rush_cd = 60.0
	var best := 1
	for w in main.workers_of(self):
		best = maxi(best, w.stats[w.job_trait] if not w.stats.is_empty() else 5)
	var risk := clampf(0.45 - best * 0.04, 0.05, 0.45)
	main.storage.receive(RUSH_OUT[kind])
	produced += 1
	if randf() < risk:
		if not (kind in FIREPROOF) and ignite():
			main.notify("Pośpiech się nie udał – pożar w budynku: %s!" % NAMES[kind], Color(1.0, 0.45, 0.25))
			return "fire"
		for w in main.workers_of(self):
			w.happy = maxf(w.happy - 25.0, 0.0)
		main.notify("Wypadek przy pośpiechu: %s. Pracownicy są niezadowoleni." % NAMES[kind], Color(1.0, 0.6, 0.4))
		return "accident"
	main.notify("Pośpiech udany: +1 %s." % main.GOOD_NAMES[RUSH_OUT[kind]], Color(0.75, 0.95, 0.65))
	return "ok"


func tick(delta: float) -> void:
	rush_cd = maxf(rush_cd - delta, 0.0)
	if burning:
		_burn(delta)
	if not done:
		progress = minf(progress + delta / BUILD_TIME[kind] * main.build_factor(self), _materials_ratio())
		_set_clip(float(info["height"]) * progress)
		if progress >= 1.0:
			_finish()
		return
	if wheel:
		wheel.rotation.z += delta * (1.2 if working else 0.3)
	if blade and working:
		blade.rotation.z += delta * 25.0
		if main.ambience:
			main.ambience.work_sound(self, "saw", 1.8)
	if sails:
		sails.rotation.z += delta * (1.4 if working else 0.15)
	for f in fields:
		if f[1] == 1 and main.season() != 3:   # zimą zboże nie rośnie
			f[2] += delta * (1.3 if main.raining() else 1.0)   # deszcz podlewa pola
			var stage := 1 + int(f[2] / main.FIELD_GROW_TIME * 2.0)
			if f[2] >= main.FIELD_GROW_TIME:
				f[1] = 2
				stage = 3
			(f[0] as MeshInstance3D).mesh = field_meshes[mini(stage, 3)]


## Zmiana poziomu budynku (dom): nowy model z kostek i dym z nowego komina.
## Poziom 1 = zwykłe tempo, 2 = szybciej, 3 = wyraźnie szybciej.
func level_work() -> float:
	if not (kind in UPGRADABLE):
		return 1.0
	return [1.0, 1.25, 1.5][clampi(level, 1, 3) - 1]


func set_level(l: int, meshes: Dictionary) -> void:
	level = l
	if not meshes.has("levels"):
		return
	var lv: Dictionary = meshes["levels"][l - 1]
	body_mesh.mesh = lv["body"]
	glow_mesh.mesh = lv["glow"]
	if smoke and lv.has("smoke_pos"):
		smoke.position = lv["smoke_pos"]


func _finish() -> void:
	done = true
	body_mesh.material_override = null
	glow_mesh.visible = true
	scaffold_mesh.queue_free()
	for n in [wheel, blade, sails]:
		if n:
			n.visible = true
	if info.has("smoke_pos"):
		smoke = main.make_smoke()
		smoke.position = info["smoke_pos"]
		add_child(smoke)
	if info.has("fields"):
		for fp in info["fields"]:
			var mi := MeshInstance3D.new()
			mi.mesh = field_meshes[0]
			mi.position = fp
			add_child(mi)
			fields.append([mi, 0, 0.0])   # 0 = puste, 1 = rośnie, 2 = dojrzałe
	main.on_building_done(self)


## Czego budynek potrzebuje z magazynu: materiały na budowę albo surowiec do przetwórni.
func needs() -> Dictionary:
	var out := {}
	if not done:
		for m in MATERIALS[kind]:
			var n: int = MATERIALS[kind][m] - delivered.get(m, 0) - incoming.get(m, 0)
			if n > 0:
				out[m] = n
	elif RECIPES.has(kind):
		var r: Dictionary = RECIPES[kind]
		for key in ["in", "in2"]:
			if r.has(key):
				var n2: int = INPUT_STOCK - stock.get(r[key], 0) - incoming.get(r[key], 0)
				if n2 > 0:
					out[r[key]] = n2
		if BONUS_IN.has(kind) and main.storage.amount(BONUS_IN[kind]) > 0:
			var n3: int = INPUT_STOCK - stock.get(BONUS_IN[kind], 0) - incoming.get(BONUS_IN[kind], 0)
			if n3 > 0:
				out[BONUS_IN[kind]] = n3
	return out


## Towar dowieziony przez tragarza do flagi budynku.
func receive(item_kind: String) -> void:
	incoming[item_kind] = maxi(incoming.get(item_kind, 0) - 1, 0)
	if not done:
		delivered[item_kind] = delivered.get(item_kind, 0) + 1
	else:
		stock[item_kind] = stock.get(item_kind, 0) + 1


## Gotowy towar trafia na flagę budynku i jedzie do magazynu. False, gdy flaga jest pełna.
func output(item_kind: String) -> bool:
	if item_kind == "gold":
		main.gold += 3
		produced += 1
		return true
	if main.city_mode:
		main.storage.receive(item_kind)   # w mieście towar trafia do magazynu bez dróg
		produced += 1
		return true
	if flag == null or main.logistics.flag_full(flag):
		return false
	main.logistics.add_item(flag, item_kind, main.storage_flag)
	produced += 1
	return true


## Tartak: gotowa deska trafia na flagę (do wywiezienia drogą), a gdy flaga jest pełna – na stos.
func add_plank() -> void:
	if main.city_mode:
		main.storage.receive("plank")
		planks += 1
		return
	if flag != null and not main.logistics.flag_full(flag):
		main.logistics.add_item(flag, "plank", main.storage_flag)
		planks += 1
		return
	var mi := MeshInstance3D.new()
	mi.mesh = plank_mesh
	var col := planks % 2
	var row := planks / 2
	var p: Vector3 = info["planks_pos"]
	mi.position = p + Vector3(0, 0.1 * row, 0.3 * col)
	add_child(mi)
	planks += 1
