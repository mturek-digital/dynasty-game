extends "res://scripts/villager.gd"
## Kamieniarz: idzie do skały pod górami, kuje blok kamienia, odnosi go na flagę kamieniołomu.

enum State { IDLE, WALK_TO_ROCK, MINE, WALK_BACK, DROP }

const STATE_NAMES := {
	State.IDLE: "odpoczywa", State.WALK_TO_ROCK: "idzie do skały", State.MINE: "kuje kamień",
	State.WALK_BACK: "niesie kamień", State.DROP: "odkłada kamień",
}
const SPEED := 1.4
const SPEED_LOADED := 1.0
const SWING_TIME := 0.9
const HITS := 5

var state := State.IDLE
var home: Node3D                 # budynek kamieniołomu
var rock = null
var hits := 0
var hit_done := false
var carried: Node3D = null
var idle_wait := 1.0
var stand := Vector3.ZERO


func _init() -> void:
	tool = Tool.PICKAXE
	apron = Color(0.45, 0.45, 0.48)
	hat_color = Color(0.70, 0.66, 0.58)


func state_name() -> String:
	return STATE_NAMES[state]


func _set_state(s: State) -> void:
	state = s
	state_time = 0.0
	hit_done = false


func tick(delta: float) -> void:
	state_time += delta
	match state:
		State.IDLE:
			_animate_rest()
			idle_wait -= delta
			if idle_wait <= 0.0:
				rock = main.nearest_rock(position)
				if rock == null:
					idle_wait = 3.0
				else:
					var away: Vector3 = position - rock.position
					away.y = 0
					stand = rock.position + away.normalized() * (rock.radius + 0.35)
					_set_state(State.WALK_TO_ROCK)
		State.WALK_TO_ROCK:
			if not is_instance_valid(rock) or rock.amount <= 0:
				_set_state(State.IDLE)
				return
			if _walk(delta, stand, SPEED):
				_face(rock.position)
				hits = 0
				_set_state(State.MINE)
			else:
				_animate_walk(false)
		State.MINE:
			var p := state_time / SWING_TIME
			arm_r.rotation.x = lerpf(3.0, 1.2, clampf((p - 0.4) / 0.25, 0.0, 1.0)) if p > 0.4 else lerpf(0.5, 3.0, p / 0.4)
			arm_l.rotation.x = arm_r.rotation.x - 0.2
			if not hit_done and p >= 0.65:
				hit_done = true
				hits += 1
			if state_time >= SWING_TIME:
				if hits >= HITS:
					carried = main.mine_rock(rock)
					if carried == null:
						_set_state(State.IDLE)
						return
					add_child(carried)
					_carry(carried)
					_animate_rest()
					_set_state(State.WALK_BACK)
				else:
					state_time = 0.0
					hit_done = false
		State.WALK_BACK:
			if _walk(delta, home.flag.pos + Vector3(-0.4, 0, 0.3), SPEED_LOADED):
				_set_state(State.DROP)
			else:
				_animate_walk(true)
		State.DROP:
			if state_time >= 0.4 and home.output("stone"):
				carried.queue_free()
				carried = null
				_animate_rest()
				idle_wait = 2.0
				_set_state(State.IDLE)
