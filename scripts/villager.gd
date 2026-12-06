extends Node3D
## Wspólna baza dla mieszkańców: model z kostek (18 kostek wysokości) i chodzenie.
## Przód postaci = oś -Z.

enum Tool { NONE, AXE, SHOVEL, PICKAXE, SICKLE, SWORD }

var main: Node
# Kolory wg arkusza postaci (concept/postac_drwal.png)
var shirt := Color(0.90, 0.84, 0.70)
var apron := Color(0.62, 0.33, 0.16)
var hat_color := Color(0.90, 0.84, 0.70)
var trousers := Color(0.36, 0.22, 0.13)
var hair := Color(0.36, 0.21, 0.12)
var has_beard := true
var female := false              # kobieta: chusta, warkocz i spódnica zamiast brody i czapki
var tool := Tool.NONE

const FIRST_NAMES := ["Bogdan", "Mieszko", "Zbyszko", "Jarosław", "Wojciech", "Stanisław", "Bolesław", "Leszek",
	"Radosław", "Dobrosław", "Ziemowit", "Przemysł", "Kazimierz", "Wit", "Bronisław", "Sławomir", "Mirosław",
	"Gniewko", "Tomko", "Jaśko", "Maciek", "Wojtek", "Szymek", "Bartosz", "Florian", "Kuba", "Marcin", "Piotr"]
const FEMALE_NAMES := ["Dobrawa", "Jadwiga", "Bogna", "Zofia", "Agnieszka", "Małgorzata", "Wisława", "Ludmiła",
	"Świętosława", "Halina", "Bożena", "Jagna", "Kunegunda", "Elżbieta", "Marta", "Zdzisława", "Wanda", "Grażyna"]
const FEMALE_NICKS := ["Mądra", "Ruda", "Wesoła", "Cicha", "Dzielna", "Szybka", "Pracowita", "Śmiała", "Rumiana"]
const NICKS := ["Silny", "Rudy", "Mały", "Wesoły", "Cichy", "Mądry", "Kudłaty", "Szybki", "Krzywonos", "Brodaty", "Zaspany", "Dzielny"]

const TRAITS := ["Siła", "Zręczność", "Rozum", "Urok", "Wytrwałość"]
const TRAIT_SHORT := ["S", "Z", "R", "U", "W"]

var full_name := ""
var stats := []                  # 5 cech 1–10 (jak S.P.E.C.I.A.L.)
var happy := 70.0                # zadowolenie 0–100
var job_trait := 4                   # cecha ważna w obecnej pracy (indeks w TRAITS)
var work_done := 0               # ile pracy wykonał (kłody, deski, towary…)
var state_time := 0.0
var walk_phase := 0.0

var body: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var head: Node3D
# animacja: cele póz (wygładzane w _process), czas i „charakter” ruchu
var anim_t := 0.0
var anim_seed := 0.0
var idle := true
var t_leg := [0.0, 0.0]
var t_knee := [0.0, 0.0]
var t_bob := 0.0
var t_lean := 0.0
var t_twist := 0.0
var t_head_x := 0.0
var t_head_y := 0.0


func _ready() -> void:
	if full_name == "":
		var h := absi(hash(str(get_instance_id()) + str(position)))
		if female:
			full_name = "%s %s" % [FEMALE_NAMES[h % FEMALE_NAMES.size()], FEMALE_NICKS[(h / 7) % FEMALE_NICKS.size()]]
		else:
			full_name = "%s %s" % [FIRST_NAMES[h % FIRST_NAMES.size()], NICKS[(h / 7) % NICKS.size()]]
	if stats.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = absi(hash(full_name + str(get_instance_id())))
		for i in 5:
			stats.append(clampi(int(round(r.randfn(4.5, 2.0))), 1, 10))
	_build_model()


func title_text() -> String:
	return "%s – %s" % [full_name, get_meta("t", "mieszkaniec")]


func stats_text() -> String:
	var parts := []
	for i in 5:
		parts.append("%s%d" % [TRAIT_SHORT[i], stats[i] if i < stats.size() else 5])
	return " ".join(parts)


## Wydajność pracy: cecha ważna w tej pracy (1–10) i zadowolenie. 5 pkt i 70% zadowolenia ≈ 100%.
func work_speed() -> float:
	if stats.is_empty():
		return 1.0
	return (0.6 + stats[job_trait] * 0.08) * (0.72 + happy / 100.0 * 0.4)


## Zamiana „tożsamości” z innym mieszkańcem (przydział jak w Fallout Shelter).
func swap_identity(o) -> void:
	var a := [full_name, stats, happy, work_done]
	full_name = o.full_name
	stats = o.stats
	happy = o.happy
	work_done = o.work_done
	o.full_name = a[0]
	o.stats = a[1]
	o.happy = a[2]
	o.work_done = a[3]


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(color)
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _build_model() -> void:
	var boots := Color(0.30, 0.17, 0.10)
	var skin := Color(0.93, 0.66, 0.47)
	var apron_dark := apron.darkened(0.18)
	var steel := Color(0.62, 0.63, 0.68)

	body = _pivot(self, Vector3.ZERO)

	# nogi: udo + kolano + łydka z butem (biodro na 0,7 m)
	leg_l = _pivot(body, Vector3(-0.11, 0.7, 0))
	leg_r = _pivot(body, Vector3(0.11, 0.7, 0))
	knee_l = _pivot(leg_l, Vector3(0, -0.28, 0))
	knee_r = _pivot(leg_r, Vector3(0, -0.28, 0))
	for leg in [leg_l, leg_r]:
		_box(leg, Vector3(0.2, 0.3, 0.2), Vector3(0, -0.14, 0), trousers)
	for knee in [knee_l, knee_r]:
		_box(knee, Vector3(0.19, 0.24, 0.19), Vector3(0, -0.1, 0), trousers.darkened(0.06))
		_box(knee, Vector3(0.22, 0.2, 0.3), Vector3(0, -0.32, -0.04), boots)

	# tułów: kremowa koszula
	_box(body, Vector3(0.44, 0.6, 0.26), Vector3(0, 1.0, 0), shirt)
	# fartuch: przód z kieszenią, szelki, pasek i wiązanie z tyłu
	_box(body, Vector3(0.38, 0.62, 0.03), Vector3(0, 0.96, -0.145), apron)
	_box(body, Vector3(0.18, 0.12, 0.02), Vector3(0, 0.82, -0.165), apron_dark)
	_box(body, Vector3(0.46, 0.06, 0.28), Vector3(0, 0.84, 0), apron_dark)
	for sx in [-0.12, 0.12]:
		_box(body, Vector3(0.06, 0.06, 0.28), Vector3(sx, 1.28, 0), apron_dark)
		_box(body, Vector3(0.06, 0.44, 0.02), Vector3(sx, 1.06, 0.14), apron_dark)
	_box(body, Vector3(0.14, 0.08, 0.04), Vector3(0, 0.84, 0.155), apron)
	# dolna część fartucha kołysze się razem z udami (na lewej nodze)
	_box(leg_l, Vector3(0.18, 0.18, 0.03), Vector3(0.1, -0.06, -0.145), apron)
	_box(leg_r, Vector3(0.18, 0.18, 0.03), Vector3(-0.1, -0.06, -0.145), apron)

	# głowa na szyi (osobny węzeł: kiwa się i rozgląda)
	head = _pivot(body, Vector3(0, 1.3, 0))
	_box(head, Vector3(0.32, 0.32, 0.3), Vector3(0, 0.16, 0), skin)
	_box(head, Vector3(0.34, 0.24, 0.12), Vector3(0, 0.2, 0.1), hair)
	_box(head, Vector3(0.04, 0.2, 0.22), Vector3(-0.17, 0.18, 0.02), hair)
	_box(head, Vector3(0.04, 0.2, 0.22), Vector3(0.17, 0.18, 0.02), hair)
	if has_beard and not female:
		_box(head, Vector3(0.3, 0.12, 0.05), Vector3(0, 0.06, -0.155), hair)
		_box(head, Vector3(0.2, 0.06, 0.05), Vector3(0, -0.02, -0.14), hair)
	_box(head, Vector3(0.05, 0.06, 0.02), Vector3(-0.075, 0.2, -0.155), Color(0.12, 0.08, 0.06))
	_box(head, Vector3(0.05, 0.06, 0.02), Vector3(0.075, 0.2, -0.155), Color(0.12, 0.08, 0.06))
	if female:
		# chusta na głowie i warkocz na plecach
		var scarf := hat_color
		_box(head, Vector3(0.36, 0.12, 0.36), Vector3(0, 0.34, 0.0), scarf)
		_box(head, Vector3(0.36, 0.22, 0.06), Vector3(0, 0.22, 0.15), scarf.darkened(0.06))
		_box(head, Vector3(0.09, 0.42, 0.08), Vector3(0, -0.05, 0.19), hair)
		_box(head, Vector3(0.1, 0.06, 0.09), Vector3(0, -0.28, 0.19), scarf)
		# długa spódnica do kostek (kołysze się z tułowiem)
		_box(body, Vector3(0.48, 0.5, 0.32), Vector3(0, 0.5, 0), apron.darkened(0.25))
		_box(body, Vector3(0.52, 0.12, 0.36), Vector3(0, 0.3, 0), apron.darkened(0.3))
	else:
		_box(head, Vector3(0.42, 0.13, 0.4), Vector3(0, 0.37, -0.01), hat_color)
		_box(head, Vector3(0.34, 0.08, 0.32), Vector3(0, 0.47, 0.0), hat_color.lightened(0.05))

	# ręce: bufiasty rękaw, przedramię, pięść
	arm_l = _pivot(body, Vector3(-0.28, 1.24, 0))
	arm_r = _pivot(body, Vector3(0.28, 1.24, 0))
	for arm in [arm_l, arm_r]:
		_box(arm, Vector3(0.15, 0.17, 0.19), Vector3(0, -0.05, 0), shirt)
		_box(arm, Vector3(0.11, 0.34, 0.12), Vector3(0, -0.3, 0), skin)
		_box(arm, Vector3(0.12, 0.11, 0.13), Vector3(0, -0.5, 0), skin)

	match tool:
		Tool.AXE:
			_box(arm_r, Vector3(0.045, 0.42, 0.045), Vector3(0, -0.72, 0), Color(0.45, 0.28, 0.16))
			_box(arm_r, Vector3(0.07, 0.15, 0.2), Vector3(0, -0.88, -0.09), steel)
		Tool.PICKAXE:
			_box(arm_r, Vector3(0.045, 0.45, 0.045), Vector3(0, -0.74, 0), Color(0.45, 0.28, 0.16))
			_box(arm_r, Vector3(0.05, 0.05, 0.34), Vector3(0, -0.95, -0.02), steel)
		Tool.SICKLE:
			_box(arm_r, Vector3(0.04, 0.2, 0.04), Vector3(0, -0.62, 0), Color(0.45, 0.28, 0.16))
			_box(arm_r, Vector3(0.03, 0.04, 0.22), Vector3(0, -0.72, -0.1), steel)
			_box(arm_r, Vector3(0.03, 0.1, 0.04), Vector3(0, -0.67, -0.2), steel)
		Tool.SWORD:
			_box(arm_r, Vector3(0.04, 0.12, 0.04), Vector3(0, -0.62, 0), Color(0.35, 0.22, 0.12))
			_box(arm_r, Vector3(0.12, 0.03, 0.05), Vector3(0, -0.56, 0), Color(0.75, 0.62, 0.30))
			_box(arm_r, Vector3(0.04, 0.45, 0.02), Vector3(0, -0.88, 0), Color(0.80, 0.82, 0.86))
			_box(arm_l, Vector3(0.05, 0.36, 0.30), Vector3(-0.08, -0.38, 0), Color(0.20, 0.32, 0.62))
			_box(arm_l, Vector3(0.06, 0.10, 0.10), Vector3(-0.1, -0.38, 0), Color(0.95, 0.85, 0.30))
		Tool.SHOVEL:
			_box(arm_r, Vector3(0.045, 0.55, 0.045), Vector3(0, -0.78, 0), Color(0.45, 0.28, 0.16))
			_box(arm_r, Vector3(0.15, 0.17, 0.03), Vector3(0, -1.1, 0), steel)
	_build_extra()


## Do nadpisania: dodatkowe elementy modelu (np. iskry wiórów).
func _build_extra() -> void:
	pass


func _face(target: Vector3) -> void:
	var dir := target - position
	dir.y = 0.0
	if dir.length() > 0.001:
		rotation.y = atan2(-dir.x, -dir.z)


## Idzie w stronę celu. Zwraca true po dojściu.
func _walk(delta: float, target: Vector3, speed: float) -> bool:
	var goal := target
	if main and main.has_method("via_bridge"):
		goal = main.via_bridge(position, target)     # przez strumień tylko mostem
	var to := goal - position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.03:
		position = Vector3(goal.x, 0.0, goal.z)
		return goal == target
	_face(goal)
	var step := minf(speed * delta, dist)
	position += to / dist * step
	walk_phase += delta * speed * 6.0
	return false


## Kładzie towar (węzeł) na ramieniu.
func _carry(node: Node3D) -> void:
	if node.get_parent():
		node.get_parent().remove_child(node)
	body.add_child(node)
	node.position = Vector3(0.34, 1.34, 0)
	node.rotation = Vector3.ZERO


func _animate_walk(loaded: bool) -> void:
	idle = false
	var ph := walk_phase
	var sw := sin(ph)
	var amp := 0.45 if loaded else 0.6
	t_leg = [sw * amp, -sw * amp]
	# kolano zgina się, gdy noga idzie do tyłu
	t_knee = [-maxf(0.0, -sw) * 1.0, -maxf(0.0, sw) * 1.0]
	t_bob = absf(sw) * (0.035 if loaded else 0.05)
	t_lean = -0.12 if loaded else -0.05
	t_twist = sw * 0.07
	t_head_x = sin(ph * 2.0) * 0.05 + (0.1 if loaded else 0.0)
	t_head_y = 0.0
	arm_l.rotation.x = -sw * 0.5
	arm_l.rotation.z = 0.0
	arm_r.rotation.x = 2.7 if loaded else sw * 0.5
	body.rotation.x = 0.0


func _animate_rest() -> void:
	idle = true
	t_leg = [0.0, 0.0]
	t_knee = [0.0, 0.0]
	t_bob = 0.0
	t_lean = 0.0
	t_twist = 0.0
	arm_l.rotation.x = 0.0
	arm_l.rotation.z = 0.0
	arm_r.rotation.x = 0.0
	body.rotation.x = 0.0
	body.position.y = 0.0


## Wygładzanie póz + ruchy „na luzie”: oddech, przenoszenie ciężaru, rozglądanie się.
func _process(delta: float) -> void:
	if leg_l == null or not visible:
		return
	anim_t += delta
	if anim_seed == 0.0:
		anim_seed = float(absi(hash(full_name)) % 1000) * 0.01 + 0.1
	var k := minf(1.0, delta * 14.0)
	if idle:
		var breathe := sin(anim_t * 2.1 + anim_seed) * 0.012
		body.scale = Vector3(1.0, 1.0 + breathe, 1.0)
		var look := sin(anim_t * 0.37 + anim_seed * 3.0)
		t_head_y = (0.55 * signf(look) if absf(look) > 0.75 else 0.0)
		t_head_x = sin(anim_t * 0.6 + anim_seed) * 0.05
		var shift := sin(anim_t * 0.45 + anim_seed) * 0.05
		t_leg = [shift, -shift]
		t_knee = [-maxf(0.0, shift) * 1.5, -maxf(0.0, -shift) * 1.5]
	else:
		body.scale = Vector3.ONE
	leg_l.rotation.x = lerpf(leg_l.rotation.x, t_leg[0], k)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, t_leg[1], k)
	knee_l.rotation.x = lerpf(knee_l.rotation.x, t_knee[0], k)
	knee_r.rotation.x = lerpf(knee_r.rotation.x, t_knee[1], k)
	body.rotation.y = lerpf(body.rotation.y, t_twist, k)
	head.rotation.x = lerpf(head.rotation.x, t_head_x + (-t_lean * 0.6), k * 0.6)
	head.rotation.y = lerpf(head.rotation.y, t_head_y, k * 0.15)
	if not idle:
		body.position.y = lerpf(body.position.y, t_bob, k)
		body.rotation.x = lerpf(body.rotation.x, t_lean, k * 0.5)
