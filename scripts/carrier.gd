extends "res://scripts/villager.gd"
## Tragarz: pilnuje jednego odcinka drogi i przenosi towary między jego flagami.

enum State { GO_TO_ROAD, WAIT, TO_PICKUP, PICKUP, CARRY, DROP }

const STATE_NAMES := {
	State.GO_TO_ROAD: "idzie na swoją drogę",
	State.WAIT: "czeka na towar",
	State.TO_PICKUP: "idzie po towar",
	State.PICKUP: "podnosi towar",
	State.CARRY: "niesie towar",
	State.DROP: "odkłada towar",
}

const SPEED := 1.5
const SPEED_LOADED := 1.2

var state := State.GO_TO_ROAD
var road = null
var logistics: Node
var s := 0.0                 # pozycja na drodze (m od flagi a)
var job = null               # Item
var job_from = null          # Flag
var carried := 0


func _init() -> void:
	apron = Color(0.30, 0.36, 0.55)
	hat_color = Color(0.85, 0.80, 0.68)
	hair = Color(0.48, 0.30, 0.15)
	has_beard = false


func state_name() -> String:
	return STATE_NAMES[state]


func _set_state(st: State) -> void:
	state = st
	state_time = 0.0


## Idzie po drodze do pozycji target_s. Zwraca true po dojściu.
func _walk_road(delta: float, target_s: float, speed: float) -> bool:
	var d := target_s - s
	if absf(d) < 0.02:
		s = target_s
		position = road.point_at(s)
		return true
	var step := minf(absf(d), speed * delta) * signf(d)
	var before: Vector3 = road.point_at(s)
	s += step
	position = road.point_at(s)
	var dir := position - before
	if dir.length() > 0.0001:
		rotation.y = atan2(-dir.x, -dir.z)
	walk_phase += delta * speed * 6.0
	return false


func tick(delta: float) -> void:
	state_time += delta
	match state:
		State.GO_TO_ROAD:
			s = road.length * 0.5
			if _walk(delta, road.point_at(s), SPEED):
				_set_state(State.WAIT)
			else:
				_animate_walk(false)
		State.WAIT:
			var here = road.a if absf(s) < 0.05 else (road.b if absf(s - road.length) < 0.05 else null)
			var order := [road.a, road.b]
			if here == road.b:
				order = [road.b, road.a]
			for f in order:
				var it = logistics.job_for(road, f)
				if it:
					it.claimed = true
					job = it
					job_from = f
					_set_state(State.TO_PICKUP)
					return
			# bez pracy wraca na środek drogi
			if not _walk_road(delta, road.length * 0.5, SPEED):
				_animate_walk(false)
			else:
				_animate_rest()
		State.TO_PICKUP:
			if _walk_road(delta, road.s_of(job_from), SPEED):
				_set_state(State.PICKUP)
			else:
				_animate_walk(false)
		State.PICKUP:
			var p := clampf(state_time / 0.5, 0.0, 1.0)
			body.position.y = -0.2 * sin(p * PI)
			if p >= 1.0:
				logistics.take_item(job_from, job)
				job.node.get_parent().remove_child(job.node)
				body.add_child(job.node)
				job.node.position = Vector3(0.34, 1.36, 0)
				job.node.rotation = Vector3(0, PI * 0.5, 0)
				_set_state(State.CARRY)
		State.CARRY:
			var target: float = road.s_of(road.other(job_from))
			if _walk_road(delta, target, SPEED_LOADED):
				_set_state(State.DROP)
			else:
				_animate_walk(true)
		State.DROP:
			var p2 := clampf(state_time / 0.4, 0.0, 1.0)
			body.position.y = -0.15 * sin(p2 * PI)
			if p2 >= 1.0:
				logistics.arrive(job, road.other(job_from))
				job = null
				carried += 1
				work_done += 1
				body.position.y = 0.0
				_animate_rest()
				_set_state(State.WAIT)
