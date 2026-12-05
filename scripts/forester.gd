extends "res://scripts/villager.gd"
## Leśniczy: wychodzi do lasu, sadzi młode drzewko i wraca do chaty.

enum State { IDLE, WALK_TO_SPOT, PLANT, WALK_HOME }

const STATE_NAMES := {
	State.IDLE: "odpoczywa",
	State.WALK_TO_SPOT: "idzie sadzić",
	State.PLANT: "sadzi drzewko",
	State.WALK_HOME: "wraca do chaty",
}

const SPEED := 1.4
const PLANT_TIME := 2.5
const REST_TIME := 3.0     # przerwa między sadzeniem

var state := State.IDLE
var home := Vector3.ZERO
var spot := Vector3.ZERO
var idle_wait := 3.0
var planted := 0


func _init() -> void:
	tool = Tool.SHOVEL
	apron = Color(0.33, 0.45, 0.22)
	hat_color = Color(0.42, 0.30, 0.18)
	hair = Color(0.55, 0.40, 0.22)
	has_beard = false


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
				var found = main.find_planting_spot()
				if found == null:
					idle_wait = 3.0
				else:
					spot = found
					_set_state(State.WALK_TO_SPOT)
		State.WALK_TO_SPOT:
			# staje pół metra przed miejscem sadzenia
			var to := spot - position
			to.y = 0.0
			var stand := spot - to.normalized() * 0.5 if to.length() > 0.5 else position
			if _walk(delta, stand, SPEED):
				_face(spot)
				_set_state(State.PLANT)
			else:
				_animate_walk(false)
		State.PLANT:
			var p := clampf(state_time / PLANT_TIME, 0.0, 1.0)
			body.position.y = -0.3 * sin(minf(p * 2.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.85, 1.0, p))
			arm_r.rotation.x = 0.8 + sin(state_time * 8.0) * 0.4
			arm_l.rotation.x = 0.8 + sin(state_time * 8.0 + 1.0) * 0.4
			if p >= 1.0:
				main.plant_tree(spot)
				planted += 1
				_animate_rest()
				_set_state(State.WALK_HOME)
		State.WALK_HOME:
			if _walk(delta, home, SPEED):
				idle_wait = REST_TIME
				_set_state(State.IDLE)
			else:
				_animate_walk(false)
