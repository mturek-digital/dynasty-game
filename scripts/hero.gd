extends "res://scripts/villager.gd"
## Władca: jedyna postać sterowana bezpośrednio (WASD, Shift = bieg).
## Model wg concept/wladca_pieszo.png: granatowa tunika, beżowa peleryna z kapturem,
## złota opaska na kręconych włosach, broda, pas ze sprzączką, kostur.
## Rozkazy (budowa) działają tylko w zasięgu władcy – patrz main.in_command_range().

const WorldGen = preload("res://scripts/world_gen.gd")
const WALK := 3.0
const RUN := 5.2
const RANGE := 12.0

var cape: Node3D
var seat: Node3D                 # punkt mocowania jeźdźca (podnoszony na koniu)
var horse: Node3D
var horse_legs: Array = []
var mounted := false
## E4: zdrowie, doświadczenie, ekwipunek, przymioty
const TRAIT_LIST := {
	"Wojownik": "+3 do ataku",
	"Twardy": "+30 zdrowia",
	"Odkrywca": "+50% doświadczenia",
	"Kupiecki zmysł": "werbunek o 2 złota taniej, podatki +10%",
	"Budowniczy": "budowa w zasięgu władcy o 25% szybciej",
	"Zręczny": "+2 Zręczności (pułapki)",
	"Mądry": "+2 Rozumu",
	"Charyzmatyczny": "+2 Uroku (wioski, mariaże)",
}
var hp := 100.0
var xp := 0
var hero_level := 1
var inventory: Array = []            # id przedmiotów (caves.ITEMS)
var equip := {"weapon": "", "armor": "", "amulet": ""}
var traits: Array = []
var trait_offer: Array = []          # 3 przymioty do wyboru po awansie
var age := 25.0                      # lata (E7: dynastia)
var female := false                  # władczyni (dziedziczka)
var ring: MeshInstance3D
var reveal_t := 0.0
var moving := false


func _ready() -> void:
	full_name = "Bolesław z Kostkowa"
	stats = [6, 5, 6, 7, 6]
	happy = 100.0
	set_meta("t", "Władca")
	super._ready()
	_build_ring()


func _build_model() -> void:
	var tunic := Color(0.24, 0.29, 0.47)
	var tunic_dark := tunic.darkened(0.2)
	var cloak := Color(0.80, 0.71, 0.56)
	var cloak_dark := cloak.darkened(0.12)
	var cuff := Color(0.84, 0.76, 0.60)
	var boots := Color(0.38, 0.22, 0.12)
	var belt := Color(0.45, 0.26, 0.12)
	var gold := Color(0.86, 0.66, 0.24)
	var skin := Color(0.93, 0.66, 0.47)
	var hair_c := Color(0.40, 0.23, 0.12)
	var wood := Color(0.48, 0.30, 0.16)

	seat = _pivot(self, Vector3.ZERO)
	body = _pivot(seat, Vector3.ZERO)
	leg_l = _pivot(body, Vector3(-0.11, 0.7, 0))
	leg_r = _pivot(body, Vector3(0.11, 0.7, 0))
	knee_l = _pivot(leg_l, Vector3(0, -0.28, 0))
	knee_r = _pivot(leg_r, Vector3(0, -0.28, 0))
	for leg in [leg_l, leg_r]:
		_box(leg, Vector3(0.2, 0.3, 0.2), Vector3(0, -0.14, 0), boots.darkened(0.15))
	for knee in [knee_l, knee_r]:
		# wysokie buty z wywinięciem
		_box(knee, Vector3(0.21, 0.08, 0.21), Vector3(0, -0.02, 0), boots.lightened(0.12))
		_box(knee, Vector3(0.19, 0.22, 0.19), Vector3(0, -0.14, 0), boots)
		_box(knee, Vector3(0.22, 0.12, 0.3), Vector3(0, -0.34, -0.04), boots.darkened(0.1))

	# tunika do połowy uda z jasnym obszyciem
	_box(body, Vector3(0.46, 0.62, 0.28), Vector3(0, 1.0, 0), tunic)
	_box(body, Vector3(0.48, 0.05, 0.30), Vector3(0, 0.68, 0), cuff)
	_box(leg_l, Vector3(0.22, 0.14, 0.27), Vector3(0, -0.04, 0), tunic_dark)
	_box(leg_r, Vector3(0.22, 0.14, 0.27), Vector3(0, -0.04, 0), tunic_dark)
	# pas ze złotą sprzączką i zwisającym końcem
	_box(body, Vector3(0.48, 0.07, 0.30), Vector3(0, 0.84, 0), belt)
	_box(body, Vector3(0.09, 0.07, 0.02), Vector3(0, 0.84, -0.16), gold)
	_box(body, Vector3(0.05, 0.16, 0.02), Vector3(0.06, 0.74, -0.16), belt)
	# peleryna: kaptur na ramionach, zapinka z krzyżykiem, płaszcz z tyłu do łydek
	_box(body, Vector3(0.52, 0.12, 0.34), Vector3(0, 1.3, 0.01), cloak)
	_box(body, Vector3(0.36, 0.06, 0.05), Vector3(0, 1.23, -0.16), cloak_dark)
	_box(body, Vector3(0.05, 0.10, 0.02), Vector3(0, 1.19, -0.165), gold)
	_box(body, Vector3(0.09, 0.03, 0.02), Vector3(0, 1.2, -0.17), gold)
	cape = _pivot(body, Vector3(0, 1.3, 0.16))
	_box(cape, Vector3(0.54, 0.95, 0.05), Vector3(0, -0.47, 0.0), cloak)
	_box(cape, Vector3(0.54, 0.05, 0.06), Vector3(0, -0.93, 0.0), cloak_dark)
	for sx in [-0.27, 0.27]:
		_box(cape, Vector3(0.04, 0.8, 0.16), Vector3(sx, -0.42, -0.06), cloak_dark)

	# głowa: kręcone włosy (schodkowa czupryna), pełna broda, złota opaska
	head = _pivot(body, Vector3(0, 1.36, 0))
	_box(head, Vector3(0.32, 0.32, 0.3), Vector3(0, 0.16, 0), skin)
	_box(head, Vector3(0.36, 0.14, 0.34), Vector3(0, 0.36, 0.01), hair_c)
	_box(head, Vector3(0.28, 0.06, 0.28), Vector3(0, 0.45, 0.02), hair_c.lightened(0.06))
	_box(head, Vector3(0.36, 0.26, 0.12), Vector3(0, 0.2, 0.11), hair_c)
	_box(head, Vector3(0.05, 0.22, 0.24), Vector3(-0.175, 0.2, 0.02), hair_c)
	_box(head, Vector3(0.05, 0.22, 0.24), Vector3(0.175, 0.2, 0.02), hair_c)
	_box(head, Vector3(0.38, 0.05, 0.36), Vector3(0, 0.31, 0.01), gold)
	_box(head, Vector3(0.06, 0.07, 0.02), Vector3(0, 0.33, -0.19), gold.lightened(0.15))
	if female:
		# długie warkocze zamiast brody
		_box(head, Vector3(0.36, 0.5, 0.1), Vector3(0, 0.0, 0.14), hair_c)
		for bx in [-0.17, 0.17]:
			_box(head, Vector3(0.07, 0.45, 0.08), Vector3(bx, -0.05, 0.02), hair_c)
	else:
		# broda i wąsy
		_box(head, Vector3(0.33, 0.14, 0.06), Vector3(0, 0.06, -0.15), hair_c)
		_box(head, Vector3(0.22, 0.08, 0.06), Vector3(0, -0.04, -0.13), hair_c)
		_box(head, Vector3(0.16, 0.04, 0.02), Vector3(0, 0.12, -0.165), hair_c.darkened(0.1))
	_box(head, Vector3(0.05, 0.06, 0.02), Vector3(-0.075, 0.2, -0.155), Color(0.12, 0.08, 0.06))
	_box(head, Vector3(0.05, 0.06, 0.02), Vector3(0.075, 0.2, -0.155), Color(0.12, 0.08, 0.06))
	_box(head, Vector3(0.06, 0.08, 0.04), Vector3(0, 0.15, -0.165), skin.darkened(0.08))

	# ręce: rękaw tuniki z jasnym mankietem; prawa trzyma kostur
	arm_l = _pivot(body, Vector3(-0.29, 1.24, 0))
	arm_r = _pivot(body, Vector3(0.29, 1.24, 0))
	for arm in [arm_l, arm_r]:
		_box(arm, Vector3(0.15, 0.36, 0.17), Vector3(0, -0.15, 0), tunic)
		_box(arm, Vector3(0.16, 0.07, 0.18), Vector3(0, -0.35, 0), cuff)
		_box(arm, Vector3(0.11, 0.12, 0.12), Vector3(0, -0.44, 0), skin)
		_box(arm, Vector3(0.12, 0.11, 0.13), Vector3(0, -0.53, 0), skin)
	_box(arm_r, Vector3(0.05, 1.5, 0.05), Vector3(0, -0.42, -0.08), wood)
	_box(arm_r, Vector3(0.07, 0.08, 0.07), Vector3(0, 0.32, -0.08), wood.darkened(0.15))
	_build_horse()


## Koń wg concept/wladca_konno.png: kasztan, jasna strzałka i białe pęciny, granatowy czaprak ze złotym obszyciem.
func _build_horse() -> void:
	var coat := Color(0.55, 0.32, 0.17)
	var dark := Color(0.30, 0.17, 0.10)
	var blaze := Color(0.93, 0.86, 0.74)
	var cloth := Color(0.20, 0.25, 0.45)
	var gold := Color(0.86, 0.66, 0.24)
	horse = _pivot(self, Vector3.ZERO)
	_box(horse, Vector3(0.48, 0.5, 1.25), Vector3(0, 1.02, 0.08), coat)
	_box(horse, Vector3(0.44, 0.12, 1.15), Vector3(0, 0.74, 0.08), coat.darkened(0.08))
	# szyja i głowa (przód = -Z)
	_box(horse, Vector3(0.28, 0.55, 0.34), Vector3(0, 1.38, -0.55), coat)
	_box(horse, Vector3(0.26, 0.28, 0.52), Vector3(0, 1.62, -0.84), coat)
	_box(horse, Vector3(0.22, 0.2, 0.16), Vector3(0, 1.55, -1.1), coat.lightened(0.08))
	_box(horse, Vector3(0.08, 0.2, 0.3), Vector3(0, 1.66, -0.95), blaze)
	_box(horse, Vector3(0.28, 0.05, 0.04), Vector3(0, 1.66, -1.0), dark)
	for ex in [-0.08, 0.08]:
		_box(horse, Vector3(0.06, 0.12, 0.06), Vector3(ex, 1.81, -0.7), coat.darkened(0.1))
		_box(horse, Vector3(0.04, 0.05, 0.02), Vector3(ex * 1.7, 1.66, -0.85), Color(0.1, 0.07, 0.05))
	# grzywa i ogon
	_box(horse, Vector3(0.08, 0.6, 0.2), Vector3(0, 1.45, -0.42), dark)
	_box(horse, Vector3(0.12, 0.55, 0.14), Vector3(0, 0.95, 0.76), dark)
	# czaprak ze złotym brzegiem i krzyżem, siodło
	_box(horse, Vector3(0.54, 0.34, 0.86), Vector3(0, 1.0, 0.1), cloth)
	_box(horse, Vector3(0.56, 0.05, 0.88), Vector3(0, 0.84, 0.1), gold)
	for sx in [-0.28, 0.28]:
		_box(horse, Vector3(0.02, 0.14, 0.04), Vector3(sx, 1.0, 0.2), gold)
		_box(horse, Vector3(0.02, 0.04, 0.12), Vector3(sx, 1.03, 0.2), gold)
	_box(horse, Vector3(0.36, 0.08, 0.42), Vector3(0, 1.3, 0.05), Color(0.40, 0.22, 0.11))
	# nogi (biodra na 0,8 m)
	for lp in [Vector3(-0.15, 0.8, -0.4), Vector3(0.15, 0.8, -0.4), Vector3(-0.15, 0.8, 0.55), Vector3(0.15, 0.8, 0.55)]:
		var leg := _pivot(horse, lp)
		_box(leg, Vector3(0.13, 0.62, 0.15), Vector3(0, -0.31, 0), coat)
		_box(leg, Vector3(0.14, 0.12, 0.16), Vector3(0, -0.68, 0), blaze)
		_box(leg, Vector3(0.15, 0.06, 0.17), Vector3(0, -0.77, 0), dark)
		horse_legs.append(leg)
	horse.visible = false


func set_mounted(on: bool) -> void:
	mounted = on
	horse.visible = on
	seat.position = Vector3(0, 0.6, 0.06) if on else Vector3.ZERO
	if not on:
		leg_l.rotation = Vector3.ZERO
		leg_r.rotation = Vector3.ZERO


## Złoty krąg zasięgu władzy (widoczny przy stawianiu budynków).
func _build_ring() -> void:
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = RANGE - 0.12
	tm.outer_radius = RANGE + 0.12
	tm.rings = 96
	tm.ring_segments = 6
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.85, 0.35, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = m
	ring.mesh = tm
	ring.scale = Vector3(1, 0.15, 1)
	ring.position.y = 0.06
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)


## Krok po gruncie: bez ściany i bez skoku wyższego niż dwa tarasy (0,8 m).
func _step_ok(target: Vector3) -> bool:
	if not main.hero_walkable(target):
		return false
	return absf(main.ground_y(target) - position.y) <= 0.85


## Ruch władcy. dir = kierunek z klawiszy (x w prawo, y w dół ekranu), cam_yaw = obrót kamery.
func control(delta: float, dir: Vector2, run: bool, cam_yaw: float) -> void:
	moving = dir != Vector2.ZERO
	if not moving:
		_animate_rest()
		return
	var world := Basis(Vector3.UP, cam_yaw) * Vector3(dir.x, 0, dir.y).normalized()
	var sp := (RUN if run else WALK) * (1.6 if mounted else 1.0)
	if main.in_river(position):
		sp *= 0.45   # brodzenie w strumieniu
	var step := world * sp * delta
	var target := position + step
	if not _step_ok(target):
		# ślizg wzdłuż przeszkody albo zbyt stromego progu
		var tx := position + Vector3(step.x, 0, 0)
		var tz := position + Vector3(0, 0, step.z)
		if _step_ok(tx):
			target = tx
		elif _step_ok(tz):
			target = tz
		else:
			_animate_rest()
			return
	target.y = main.ground_y(target)
	_face(target)
	position = target
	var old_phase := walk_phase
	walk_phase += delta * sp * 6.0
	if main.ambience and int(old_phase / PI) != int(walk_phase / PI):
		main.ambience.play_at("step", position, -20.0 if not mounted else -14.0)
	_animate_walk(false)
	cape.rotation.x = lerpf(cape.rotation.x, 0.18 if run else 0.08, minf(1.0, delta * 6.0))
	reveal_t -= delta
	if reveal_t <= 0.0:
		reveal_t = 0.4
		main.territory.reveal(position, 5.0)


func _process(delta: float) -> void:
	super._process(delta)
	if cape and not moving:
		cape.rotation.x = lerpf(cape.rotation.x, 0.0, minf(1.0, delta * 4.0))
	if mounted:
		# jeździec siedzi: uda do przodu i na boki, łydki w dół; koń stępa/kłusuje
		leg_l.rotation = Vector3(1.35, 0, -0.45)
		leg_r.rotation = Vector3(1.35, 0, 0.45)
		knee_l.rotation.x = -1.35
		knee_r.rotation.x = -1.35
		body.position.y = 0.0
		var ph := walk_phase * 0.7
		for i in horse_legs.size():
			var sgn := 1.0 if i == 0 or i == 3 else -1.0
			horse_legs[i].rotation.x = sin(ph) * 0.55 * sgn if moving else lerpf(horse_legs[i].rotation.x, 0.0, minf(1.0, delta * 6.0))
		horse.position.y = absf(sin(ph)) * 0.04 if moving else 0.0
		seat.position.y = 0.6 + horse.position.y
	if ring:
		ring.visible = main.placing >= 0 and main.placing < main.ROAD_MODE and main.range_limit


# ======================= E4: walka, rozwój, ekwipunek =======================

func item(id: String) -> Dictionary:
	return main.caves.ITEMS.get(id, {}) if id != "" else {}


func has_item(id: String) -> bool:
	return inventory.has(id) or equip.values().has(id)


## Cecha z premiami (0 Siła, 1 Zręczność, 2 Rozum, 3 Urok, 4 Wytrwałość).
func total_stat(i: int) -> int:
	var v: int = stats[i]
	for slot in equip:
		var it := item(equip[slot])
		if it.has("stat") and it["stat"][0] == i:
			v += it["stat"][1]
	if i == 1 and traits.has("Zręczny"):
		v += 2
	if i == 2 and traits.has("Mądry"):
		v += 2
	if i == 3 and traits.has("Charyzmatyczny"):
		v += 2
	return v


func max_hp() -> float:
	var m: float = 80.0 + total_stat(4) * 5.0 + (hero_level - 1) * 5.0
	m += item(equip["armor"]).get("hp", 0)
	if traits.has("Twardy"):
		m += 30.0
	return m


func attack_power() -> float:
	var a: float = 3.0 + total_stat(0) * 0.5 + item(equip["weapon"]).get("atk", 0)
	if traits.has("Wojownik"):
		a += 3.0
	return a


func defense() -> float:
	return item(equip["armor"]).get("def", 0) + total_stat(4) * 0.2


func take_damage(d: float) -> void:
	hp -= maxf(d - defense(), 1.0)
	since_hit = 0.0


var since_hit := 99.0
var attack_cd := 0.0
var swing_t := 0.0


## Obrażenia od wilków i bandytów w świecie (1 = cios zwykłego bandyty).
func hurt(d: float) -> void:
	take_damage(d * 7.0)


## Leczenie tylko poza walką (8 s od ostatniego ciosu) i odliczanie ciosów.
## W osadzie 2 HP/s, w dziczy 0,5 HP/s. W trakcie walki zdrowia nie przybywa.
func combat_tick(delta: float) -> void:
	since_hit += delta
	attack_cd -= delta
	if since_hit > 8.0 and hp < max_hp():
		var rate := 2.0
		if main and not main.in_cave:
			rate = 2.0 if main.lord_home() else 0.5
		hp = minf(max_hp(), hp + delta * rate)
	if swing_t > 0.0:
		swing_t -= delta
		if arm_r:
			arm_r.rotation.x = -2.2 + (0.35 - swing_t) * 9.0


func swing() -> void:
	swing_t = 0.35


func xp_needed() -> int:
	return int(50.0 * pow(hero_level, 1.5))


func gain_xp(n: int) -> void:
	if traits.has("Odkrywca"):
		n = int(n * 1.5)
	xp += n
	while xp >= xp_needed():
		xp -= xp_needed()
		hero_level += 1
		stats[hero_level % 5] = mini(stats[hero_level % 5] + 1, 10)
		hp = max_hp()
		_offer_traits()
		main.notify("Władca awansuje na poziom %d! Wybierz przymiot (przycisk „Władca” albo I)." % hero_level, Color(1.0, 0.86, 0.35))


func _offer_traits() -> void:
	var left: Array = TRAIT_LIST.keys().filter(func(t): return not traits.has(t))
	left.shuffle()
	trait_offer = left.slice(0, 3)


func pick_trait(t: String) -> void:
	if trait_offer.has(t):
		traits.append(t)
		trait_offer.clear()
		hp = minf(hp, max_hp())


func add_item(id: String) -> void:
	var it := item(id)
	if it.is_empty():
		return
	var slot: String = it["slot"]
	if equip.has(slot) and (equip[slot] == "" or _score(id) > _score(equip[slot])):
		if equip[slot] != "":
			inventory.append(equip[slot])
		equip[slot] = id
	else:
		inventory.append(id)


func equip_item(id: String) -> void:
	var it := item(id)
	if it.is_empty() or not inventory.has(id) or not equip.has(it["slot"]):
		return
	inventory.erase(id)
	if equip[it["slot"]] != "":
		inventory.append(equip[it["slot"]])
	equip[it["slot"]] = id


func _score(id: String) -> float:
	var it := item(id)
	return it.get("atk", 0) * 2.0 + it.get("def", 0) * 2.0 + it.get("hp", 0) * 0.1 + (it["stat"][1] if it.has("stat") else 0) + it.get("rar", 0)


func to_dict() -> Dictionary:
	return {"hp": hp, "xp": xp, "lvl": hero_level, "inv": inventory, "equip": equip, "traits": traits, "offer": trait_offer, "stats": stats, "age": age, "name": full_name}


func from_dict(d: Dictionary) -> void:
	hp = float(d.get("hp", 100.0))
	xp = int(d.get("xp", 0))
	hero_level = int(d.get("lvl", 1))
	inventory = d.get("inv", [])
	var e: Dictionary = d.get("equip", {})
	for k in e:
		equip[k] = e[k]
	traits = d.get("traits", [])
	trait_offer = d.get("offer", [])
	if d.has("stats"):
		stats = d["stats"].map(func(x): return int(x))
	age = float(d.get("age", 25.0))
	full_name = d.get("name", full_name)


## Nowy model (po koronacji dziedzica).
func rebuild() -> void:
	for c in get_children():
		if c != ring:
			c.queue_free()
	horse_legs.clear()
	_build_model()
	set_mounted(mounted)
