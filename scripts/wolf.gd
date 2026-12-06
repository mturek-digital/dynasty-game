extends Node3D
## Wilk: krąży wokół legowiska, poluje na samotnych mieszkańców, ucieka ranny.

enum State { ROAM, HUNT, RETURN }

const SPEED := 2.2
const SIGHT := 9.0

var combat: Node
var den := Vector3.ZERO
var hp := 3
var state := State.ROAM
var target = null
var goal := Vector3.ZERO
var wait := 0.0
var cooldown := 0.0
var phase := 0.0
var legs: Array = []
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = int(position.x * 97.0 + position.z * 13.0)
	var fur := Color(0.45, 0.44, 0.42)
	var dark := Color(0.28, 0.27, 0.26)
	_box(Vector3(0.3, 0.3, 0.75), Vector3(0, 0.45, 0), fur)
	_box(Vector3(0.24, 0.22, 0.3), Vector3(0, 0.6, -0.48), fur)
	_box(Vector3(0.14, 0.1, 0.16), Vector3(0, 0.54, -0.68), dark)
	_box(Vector3(0.06, 0.1, 0.04), Vector3(-0.08, 0.75, -0.45), dark)
	_box(Vector3(0.06, 0.1, 0.04), Vector3(0.08, 0.75, -0.45), dark)
	_box(Vector3(0.08, 0.08, 0.35), Vector3(0, 0.55, 0.5), fur)
	_box(Vector3(0.04, 0.04, 0.02), Vector3(-0.07, 0.65, -0.64), Color(0.95, 0.8, 0.2))
	_box(Vector3(0.04, 0.04, 0.02), Vector3(0.07, 0.65, -0.64), Color(0.95, 0.8, 0.2))
	for lx in [-0.1, 0.1]:
		for lz in [-0.25, 0.25]:
			legs.append(_box(Vector3(0.08, 0.3, 0.08), Vector3(lx, 0.15, lz), dark))
	goal = den


func _box(size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	bm.material = m
	mi.mesh = bm
	mi.position = pos
	add_child(mi)
	return mi


func _move(delta: float, to: Vector3, speed: float) -> bool:
	var final := to
	if combat and combat.main:
		to = combat.main.via_bridge(position, to)    # wilki też nie przepłyną strumienia
	var d := to - position
	d.y = 0
	if d.length() < 0.1:
		if to != final:
			position = to
			return false
		return true
	var old := position
	position += d.normalized() * minf(speed * delta, d.length())
	var W = combat.main.walls if combat and combat.main else null
	if W:
		var s = W.blocking(old, position)
		if s:
			position = old
			W.damage(s, delta * 1.5)
	rotation.y = atan2(-d.x, -d.z)
	phase += delta * speed * 7.0
	for i in legs.size():
		legs[i].position.y = 0.15 + absf(sin(phase + i * PI * 0.5)) * 0.05
	return false


func hurt(dmg: int) -> void:
	hp -= dmg
	if hp <= 1:
		state = State.RETURN
		target = null


func tick(delta: float) -> void:
	cooldown -= delta
	match state:
		State.ROAM:
			if wait > 0.0:
				wait -= delta
			elif _move(delta, goal, SPEED * 0.4):
				wait = rng.randf_range(2.0, 5.0)
				goal = den + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
			if cooldown <= 0.0:
				target = combat.find_prey(position, SIGHT)
				if target:
					state = State.HUNT
		State.HUNT:
			if target == null or not is_instance_valid(target) or not target.visible:
				state = State.RETURN
				return
			if position.distance_to(den) > 16.0:
				state = State.RETURN
				return
			if target == combat.main.hero:
				# władca: wilk gryzie co chwilę, dopóki nie zostanie ranny albo przegoniony
				if position.distance_to(target.position) > 0.8:
					_move(delta, target.position, SPEED)
				else:
					rotation.y = atan2(-(target.position.x - position.x), -(target.position.z - position.z))
					if cooldown <= 0.0:
						cooldown = 1.3
						combat.wolf_bite_hero(self)
				return
			if _move(delta, target.position, SPEED):
				combat.wolf_kill(self, target)
				target = null
				cooldown = 40.0
				state = State.RETURN
		State.RETURN:
			if _move(delta, den, SPEED * 0.8):
				hp = maxi(hp, 2)
				state = State.ROAM
