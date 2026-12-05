extends Node3D
## Budowla z kostek, którą można rozbić: trafienie usuwa kostki w promieniu,
## a kostki, które straciły podparcie (nie łączą się z ziemią), spadają jako gruz.

const VB = preload("res://scripts/voxel_builder.gd")

var voxels := {}
var initial := 1
var destroyed := false
var title := "Budowla"
var mesh_inst: MeshInstance3D
var debris_mesh: BoxMesh


func setup(v: Dictionary, name_: String) -> void:
	voxels = v
	initial = maxi(v.size(), 1)
	title = name_
	mesh_inst = MeshInstance3D.new()
	add_child(mesh_inst)
	debris_mesh = BoxMesh.new()
	debris_mesh.size = Vector3(0.1, 0.1, 0.1)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.32, 0.20)
	debris_mesh.material = m
	_rebuild()


func health() -> float:
	return float(voxels.size()) / float(initial)


func _rebuild() -> void:
	mesh_inst.mesh = VB.build_mesh(voxels)


## Losowy punkt budowli (do celowania katapulty).
func aim_point() -> Vector3:
	if voxels.is_empty():
		return position
	var keys := voxels.keys()
	var k: Vector3i = keys[randi() % keys.size()]
	return position + Vector3(k) * VB.CUBE


## Trafienie w punkt świata: usuwa kostki w promieniu r (m). Zwraca liczbę usuniętych kostek.
func hit(world_point: Vector3, r: float) -> int:
	if destroyed:
		return 0
	var c := (world_point - position) / VB.CUBE
	var rc := r / VB.CUBE
	var removed := 0
	var ri := int(ceil(rc))
	for x in range(int(c.x) - ri, int(c.x) + ri + 1):
		for y in range(int(c.y) - ri, int(c.y) + ri + 1):
			for z in range(int(c.z) - ri, int(c.z) + ri + 1):
				var k := Vector3i(x, y, z)
				if voxels.has(k) and Vector3(k).distance_to(c) <= rc:
					voxels.erase(k)
					removed += 1
	removed += _drop_floating()
	if removed > 0:
		_debris(world_point, mini(removed, 40))
	if health() < 0.35:
		_collapse()
	else:
		_rebuild()
	return removed


## Usuwa kostki niepołączone z ziemią (y == 0) – „spadają”.
func _drop_floating() -> int:
	var seen := {}
	var queue: Array = []
	for k in voxels:
		if k.y <= 0:
			seen[k] = true
			queue.append(k)
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	while not queue.is_empty():
		var k: Vector3i = queue.pop_back()
		for d in dirs:
			var nk: Vector3i = k + d
			if voxels.has(nk) and not seen.has(nk):
				seen[nk] = true
				queue.append(nk)
	var falling := []
	for k in voxels:
		if not seen.has(k):
			falling.append(k)
	for k in falling:
		voxels.erase(k)
	return falling.size()


func _debris(at: Vector3, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = maxi(amount, 6)
	p.lifetime = 1.4
	p.explosiveness = 0.9
	p.direction = Vector3(0, 1, 0)
	p.spread = 70.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -9.8, 0)
	p.mesh = debris_mesh
	p.position = at - position
	add_child(p)
	p.emitting = true
	if is_inside_tree():
		get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _collapse() -> void:
	destroyed = true
	_debris(position + Vector3(0, 0.8, 0), 60)
	voxels.clear()
	_rebuild()
