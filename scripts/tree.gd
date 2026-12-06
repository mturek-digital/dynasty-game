extends Node3D
const VB = preload("res://scripts/voxel_builder.gd")
## Drzewo: stoi, chwieje się po uderzeniu, przewraca się z dala od drwala.

enum State { STANDING, FALLING, FALLEN, GROWING }

const FALL_TIME := 1.6
const GROW_TIME := 120.0   # sekundy gry od sadzonki do dorosłego drzewa
const SAPLING_SCALE := 0.12

var state := State.STANDING
var reserved := false
var fall_dir := Vector3.RIGHT
var fall_axis := Vector3.FORWARD
var fall_t := 0.0
var shake := 0.0
var grow_t := 1.0
var mesh_inst: MeshInstance3D


func setup(mesh: ArrayMesh) -> void:
	mesh_inst = MeshInstance3D.new()
	mesh_inst.mesh = mesh
	add_child(mesh_inst)
	VB.attach_proxy(mesh_inst, mesh)     # cień z uproszczonej bryły (dużo szybciej)


## Sadzonka: zaczyna mała i rośnie do pełnego drzewa.
func plant() -> void:
	state = State.GROWING
	grow_t = 0.0
	mesh_inst.scale = Vector3.ONE * SAPLING_SCALE


func hit() -> void:
	shake = 0.3


func fell(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.RIGHT
	fall_dir = dir.normalized()
	fall_axis = Vector3.UP.cross(fall_dir).normalized()
	state = State.FALLING


## Kierunek, w którym wskazuje czubek drzewa.
func top_direction() -> Vector3:
	return mesh_inst.basis * Vector3.UP


func tick(delta: float) -> void:
	match state:
		State.STANDING:
			if shake > 0.0:
				shake = maxf(shake - delta, 0.0)
				var a := sin(shake * 55.0) * 0.03 * (shake / 0.3)
				mesh_inst.basis = Basis(Vector3(1, 0, 1).normalized(), a)
		State.GROWING:
			grow_t = minf(grow_t + delta / GROW_TIME, 1.0)
			mesh_inst.scale = Vector3.ONE * lerpf(SAPLING_SCALE, 1.0, grow_t)
			if grow_t >= 1.0:
				state = State.STANDING
		State.FALLING:
			fall_t = minf(fall_t + delta / FALL_TIME, 1.0)
			var angle := PI * 0.5 * fall_t * fall_t
			mesh_inst.basis = Basis(fall_axis, angle)
			if fall_t >= 1.0:
				state = State.FALLEN
