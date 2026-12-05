extends "res://scripts/villager.gd"
## Tracz: bierze kłodę z magazynu, niesie do tartaku, tnie ją na deski.

enum State { IDLE, WALK_TO_STORE, TAKE, WALK_TO_MILL, SAW }

const STATE_NAMES := {
	State.IDLE: "czeka na kłody",
	State.WALK_TO_STORE: "idzie po kłodę",
	State.TAKE: "bierze kłodę",
	State.WALK_TO_MILL: "niesie kłodę do tartaku",
	State.SAW: "tnie deski",
}

const SPEED := 1.4
const SPEED_LOADED := 1.0
const SAW_TIME := 6.0
const PLANKS_PER_LOG := 2

var state := State.IDLE
var mill: Node3D
var carried_log: Node3D = null
var idle_wait := 1.0
var sawn := 0


func _init() -> void:
	apron = Color(0.40, 0.30, 0.22)
	hat_color = Color(0.78, 0.72, 0.60)
	hair = Color(0.20, 0.14, 0.10)


func state_name() -> String:
	return STATE_NAMES[state]


func _set_state(s: State) -> void:
	state = s
	state_time = 0.0


func tick(delta: float) -> void:
	state_time += delta
	match state:
		State.IDLE:
			_animate_rest()
			idle_wait -= delta
			if idle_wait <= 0.0:
				if main.storage.count > 0:
					_set_state(State.WALK_TO_STORE)
				else:
					idle_wait = 2.0
		State.WALK_TO_STORE:
			if _walk(delta, main.storage.drop_point() + Vector3(0, 0, 0.6), SPEED):
				_face(main.storage.position)
				_set_state(State.TAKE)
			else:
				_animate_walk(false)
		State.TAKE:
			var p := clampf(state_time / 0.6, 0.0, 1.0)
			body.position.y = -0.2 * sin(p * PI)
			if p >= 1.0:
				carried_log = main.storage.take_log()
				if carried_log == null:
					idle_wait = 2.0
					_set_state(State.IDLE)
				else:
					body.add_child(carried_log)
					carried_log.position = Vector3(0.34, 1.32, 0)
					carried_log.rotation = Vector3.ZERO
					_set_state(State.WALK_TO_MILL)
		State.WALK_TO_MILL:
			if _walk(delta, mill.work_position(), SPEED_LOADED):
				_face(mill.work_position() + Vector3(0, 0, -1))
				carried_log.queue_free()
				carried_log = null
				mill.working = true
				_set_state(State.SAW)
			else:
				_animate_walk(true)
		State.SAW:
			var s := sin(state_time * 6.0)
			arm_l.rotation.x = 1.3 + s * 0.25
			arm_r.rotation.x = 1.3 - s * 0.25
			body.rotation.x = 0.1 + s * 0.05
			if state_time >= SAW_TIME:
				for i in PLANKS_PER_LOG:
					mill.add_plank()
				sawn += 1
				mill.working = false
				_animate_rest()
				idle_wait = 1.0
				_set_state(State.IDLE)
