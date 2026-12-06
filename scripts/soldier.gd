extends "res://scripts/villager.gd"
## Żołnierz: stoi w szyku w miejscu zbiórki, walczy z wrogami w pobliżu, przy obozie bandytów rąbie budowle.

enum State { FORM, FIGHT }

const SPEED := 1.6
const SIGHT := 5.0

var combat: Node
var hp := 6
var slot := Vector3.ZERO
var state := State.FORM
var foe = null
var attack_t := 0.0
## E6: rodzaj wojska: 0 miecznik, 1 włócznik, 2 łucznik, 3 konnica
const TYPES := [
	{"name": "Miecznik", "hp": 6, "dmg": 1, "reach": 0.7, "speed": 1.6, "power": 1.0},
	{"name": "Włócznik", "hp": 8, "dmg": 1, "reach": 1.1, "speed": 1.5, "power": 1.2},
	{"name": "Łucznik", "hp": 4, "dmg": 1, "reach": 6.0, "speed": 1.6, "power": 1.1},
	{"name": "Konnica", "hp": 10, "dmg": 2, "reach": 0.9, "speed": 3.0, "power": 2.0},
	{"name": "Kusznik", "hp": 5, "dmg": 2, "reach": 8.0, "speed": 1.5, "power": 1.5},
]
var utype := 0


func set_type(t: int) -> void:
	utype = t
	hp = TYPES[t]["hp"]
	match t:
		1:
			tool = Tool.SHOVEL
			apron = Color(0.55, 0.20, 0.18)
		2:
			tool = Tool.NONE
			apron = Color(0.22, 0.45, 0.22)
			hat_color = Color(0.25, 0.40, 0.20)
		3:
			apron = Color(0.70, 0.55, 0.15)
		4:
			tool = Tool.NONE
			apron = Color(0.45, 0.20, 0.45)
			hat_color = Color(0.55, 0.56, 0.60)


func _build_extra() -> void:
	match utype:
		1:
			# włócznia: długie drzewce z grotem
			_box(arm_r, Vector3(0.04, 1.6, 0.04), Vector3(0, -0.3, -0.05), Color(0.45, 0.28, 0.16))
			_box(arm_r, Vector3(0.06, 0.16, 0.06), Vector3(0, 0.56, -0.05), Color(0.80, 0.82, 0.86))
		2:
			# łuk
			_box(arm_l, Vector3(0.04, 0.9, 0.04), Vector3(-0.05, -0.45, -0.12), Color(0.45, 0.28, 0.16))
			_box(arm_l, Vector3(0.01, 0.86, 0.01), Vector3(-0.05, -0.45, -0.02), Color(0.90, 0.88, 0.80))
		4:
			# kusza: łoże i poprzeczny łuk z żelaza
			_box(arm_r, Vector3(0.06, 0.06, 0.6), Vector3(0, -0.55, -0.2), Color(0.45, 0.28, 0.16))
			_box(arm_r, Vector3(0.55, 0.04, 0.05), Vector3(0, -0.55, -0.45), Color(0.55, 0.58, 0.62))
		3:
			# koń pod jeźdźcem
			var horse := _pivot(self, Vector3.ZERO)
			_box(horse, Vector3(0.44, 0.45, 1.1), Vector3(0, 0.95, 0.05), Color(0.35, 0.22, 0.12))
			_box(horse, Vector3(0.24, 0.45, 0.3), Vector3(0, 1.3, -0.5), Color(0.35, 0.22, 0.12))
			_box(horse, Vector3(0.22, 0.24, 0.42), Vector3(0, 1.5, -0.74), Color(0.35, 0.22, 0.12))
			_box(horse, Vector3(0.5, 0.3, 0.7), Vector3(0, 0.95, 0.08), Color(0.70, 0.55, 0.15))
			for lp in [Vector3(-0.14, 0.36, -0.35), Vector3(0.14, 0.36, -0.35), Vector3(-0.14, 0.36, 0.45), Vector3(0.14, 0.36, 0.45)]:
				_box(horse, Vector3(0.12, 0.72, 0.13), lp, Color(0.28, 0.17, 0.09))
			var seat := _pivot(self, Vector3(0, 0.55, 0))
			body.reparent(seat, false)
			leg_l.rotation = Vector3(1.3, 0, -0.4)
			leg_r.rotation = Vector3(1.3, 0, 0.4)


func power() -> float:
	return TYPES[utype]["power"]


func _init() -> void:
	tool = Tool.SWORD
	apron = Color(0.20, 0.32, 0.62)
	shirt = Color(0.75, 0.75, 0.78)
	hat_color = Color(0.62, 0.63, 0.68)
	trousers = Color(0.25, 0.22, 0.30)


func state_name() -> String:
	return "walczy" if state == State.FIGHT else "w szyku"


func hurt(dmg: int) -> void:
	hp -= dmg


func tick(delta: float) -> void:
	state_time += delta
	attack_t -= delta
	if foe == null or not is_instance_valid(foe) or foe.hp <= 0:
		foe = combat.nearest_enemy(position, SIGHT)
	if foe and position.distance_to(slot) < 9.0:
		state = State.FIGHT
		var reach: float = TYPES[utype]["reach"]
		if (utype == 2 or utype == 4) and position.distance_to(foe.position) <= reach:
			_face(foe.position)
			if attack_t <= 0.0:
				attack_t = 1.4 if utype == 2 else 2.0
				combat._shoot(position + Vector3(0, 1.4, 0), foe, TYPES[utype]["dmg"])
			_animate_rest()
			return
		if position.distance_to(foe.position) > reach:
			_walk(delta, foe.position, TYPES[utype]["speed"])
			_animate_walk(false)
		else:
			_face(foe.position)
			arm_r.rotation.x = 1.2 + sin(state_time * 10.0) * 1.1
			if attack_t <= 0.0:
				attack_t = 0.8
				foe.hurt(TYPES[utype]["dmg"])
		return
	state = State.FORM
	foe = null
	if _walk(delta, slot, SPEED):
		_face(slot + combat.rally_dir)
		# przy obozie: rąbie najbliższą budowlę
		var s = combat.structure_near(position, 2.2)
		if s:
			_face(s.position)
			arm_r.rotation.x = 1.2 + sin(state_time * 8.0) * 1.0
			if attack_t <= 0.0:
				attack_t = 1.2
				s.hit(position.lerp(s.position, 0.5) + Vector3(0, 0.5, 0), 0.25)
		else:
			_animate_rest()
	else:
		_animate_walk(false)
