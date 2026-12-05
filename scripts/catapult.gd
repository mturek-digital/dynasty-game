extends Node3D
## Katapulta: jedzie za wojskiem, a w zasięgu obozu bandytów miota kamienie, które rozbijają budowle z kostek.

const VB = preload("res://scripts/voxel_builder.gd")
const RANGE := 13.0
const RELOAD := 4.0
const FLIGHT := 1.3

var combat: Node
var hp := 10
var slot := Vector3.ZERO
var reload_t := 1.0
var arm: Node3D
var shots: Array = []          # [węzeł, start, cel, budowla, t]
var shots_fired := 0
var stone_mesh: BoxMesh


func _ready() -> void:
	var v := {}
	var wood := Color(0.55, 0.36, 0.19)
	for x in range(-4, 4):
		for z in range(-7, 7):
			if x == -4 or x == 3:
				v[Vector3i(x, 2, z)] = wood
	for z in range(-7, 7):
		for x in range(-4, 4):
			if z == -7 or z == 6:
				v[Vector3i(x, 2, z)] = wood
	for zz in [-5, 4]:
		for x in [-5, 4]:
			for y in range(0, 4):
				for dz in range(-1, 2):
					if absi(y - 2) + absi(dz) <= 2:
						v[Vector3i(x, y, zz + dz)] = Color(0.35, 0.22, 0.12)
	for y in range(3, 9):
		v[Vector3i(-3, y, 0)] = wood
		v[Vector3i(2, y, 0)] = wood
	for x in range(-3, 3):
		v[Vector3i(x, 8, 0)] = wood
	var mi := MeshInstance3D.new()
	mi.mesh = VB.build_mesh(v)
	add_child(mi)
	arm = Node3D.new()
	arm.position = Vector3(0, 0.45, 0)
	add_child(arm)
	var a := {}
	for z in range(-1, 12):
		a[Vector3i(0, 0, z)] = Color(0.48, 0.30, 0.15)
	for x in range(-1, 2):
		for z in range(10, 13):
			a[Vector3i(x, 1, z)] = Color(0.40, 0.25, 0.12)
	var am := MeshInstance3D.new()
	am.mesh = VB.build_mesh(a)
	arm.add_child(am)
	arm.rotation.x = 0.3
	stone_mesh = BoxMesh.new()
	stone_mesh.size = Vector3(0.25, 0.25, 0.25)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.55, 0.53)
	stone_mesh.material = m


func hurt(dmg: int) -> void:
	hp -= dmg


func tick(delta: float) -> void:
	# jazda do swojego miejsca za wojskiem
	var to := slot - position
	to.y = 0
	if to.length() > 0.1:
		position += to.normalized() * minf(0.9 * delta, to.length())
		rotation.y = atan2(-to.x, -to.z)
	arm.rotation.x = lerpf(arm.rotation.x, 0.3, delta * 2.0)
	reload_t -= delta
	if reload_t <= 0.0:
		var target = combat.structure_near(position, RANGE)
		if target:
			reload_t = RELOAD
			_fire(target)
	for i in range(shots.size() - 1, -1, -1):
		var s: Array = shots[i]
		s[4] += delta / FLIGHT
		var p: Vector3 = (s[1] as Vector3).lerp(s[2], minf(s[4], 1.0))
		p.y += sin(minf(s[4], 1.0) * PI) * 3.0
		s[0].position = p
		if s[4] >= 1.0:
			if is_instance_valid(s[3]):
				s[3].hit(s[2], 0.45)
			s[0].queue_free()
			shots.remove_at(i)


func _fire(target) -> void:
	var from := position + Vector3(0, 1.4, 0)
	var to: Vector3 = target.aim_point()
	rotation.y = atan2(-(to.x - position.x), -(to.z - position.z))
	arm.rotation.x = -1.4
	var st := MeshInstance3D.new()
	st.mesh = stone_mesh
	st.position = from
	combat.add_child(st)
	shots.append([st, from, to, target, 0.0])
	shots_fired += 1
