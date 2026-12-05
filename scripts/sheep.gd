extends Node3D
## Owca: spaceruje po pastwisku i skubie trawę.

var area := Rect2(1.5, 24.5, 6.0, 4.5)
var target := Vector3.ZERO
var wait := 0.0
var rng := RandomNumberGenerator.new()
var head: Node3D
var phase := 0.0
var legs: Array = []


func _ready() -> void:
	rng.seed = int(position.x * 1000.0 + position.z)
	var wool := Color(0.95, 0.94, 0.90)
	var dark := Color(0.22, 0.18, 0.16)
	_box(self, Vector3(0.5, 0.4, 0.7), Vector3(0, 0.5, 0), wool)
	_box(self, Vector3(0.4, 0.1, 0.6), Vector3(0, 0.75, 0), wool.darkened(0.05))
	head = Node3D.new()
	head.position = Vector3(0, 0.6, -0.38)
	add_child(head)
	_box(head, Vector3(0.24, 0.24, 0.26), Vector3(0, 0, -0.08), dark)
	_box(head, Vector3(0.3, 0.08, 0.1), Vector3(0, 0.08, 0.02), wool)
	for lx in [-0.15, 0.15]:
		for lz in [-0.22, 0.22]:
			var leg := _box(self, Vector3(0.1, 0.3, 0.1), Vector3(lx, 0.15, lz), dark)
			legs.append(leg)
	target = position


func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	bm.material = m
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi


func tick(delta: float) -> void:
	if wait > 0.0:
		wait -= delta
		head.rotation.x = -0.6 + sin(wait * 3.0) * 0.1   # skubie trawę
		return
	head.rotation.x = 0.0
	var to := target - position
	to.y = 0.0
	if to.length() < 0.05:
		wait = rng.randf_range(3.0, 8.0)
		target = Vector3(rng.randf_range(area.position.x, area.end.x), 0, rng.randf_range(area.position.y, area.end.y))
		return
	var step := minf(0.45 * delta, to.length())
	position += to.normalized() * step
	rotation.y = atan2(-to.x, -to.z)
	phase += delta * 8.0
	for i in legs.size():
		legs[i].position.y = 0.15 + absf(sin(phase + i * PI * 0.5)) * 0.04
