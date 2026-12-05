extends "res://scripts/villager.gd"
## Rolnik: sieje zboże na poletkach przy farmie, zbiera dojrzałe kłosy i odnosi snopy na flagę.

enum State { IDLE, WALK_TO_FIELD, SOW, HARVEST, WALK_BACK, DROP }

const STATE_NAMES := {
	State.IDLE: "czeka, aż zboże urośnie", State.WALK_TO_FIELD: "idzie na pole", State.SOW: "sieje zboże",
	State.HARVEST: "zbiera zboże", State.WALK_BACK: "niesie snop", State.DROP: "odkłada snop",
}
const SPEED := 1.3
const SOW_TIME := 2.0
const HARVEST_TIME := 2.5

var state := State.IDLE
var home: Node3D
var field = null
var carried: Node3D = null
var idle_wait := 1.0


func _init() -> void:
	tool = Tool.SICKLE
	apron = Color(0.55, 0.48, 0.30)
	hat_color = Color(0.86, 0.74, 0.40)
	has_beard = false


func state_name() -> String:
	return STATE_NAMES[state]


func _set_state(s: State) -> void:
	state = s
	state_time = 0.0


func _field_pos(f) -> Vector3:
	return home.position + (f[0] as Node3D).position + Vector3(0, 0, 0.35)


func tick(delta: float) -> void:
	state_time += delta
	match state:
		State.IDLE:
			_animate_rest()
			idle_wait -= delta
			if idle_wait > 0.0:
				return
			idle_wait = 1.0
			for f in home.fields:       # najpierw zbiór, potem siew
				if f[1] == 2:
					field = f
					_set_state(State.WALK_TO_FIELD)
					return
			for f in home.fields:
				if f[1] == 0:
					field = f
					_set_state(State.WALK_TO_FIELD)
					return
		State.WALK_TO_FIELD:
			if _walk(delta, _field_pos(field), SPEED):
				_face(home.position + (field[0] as Node3D).position)
				_set_state(State.HARVEST if field[1] == 2 else State.SOW)
			else:
				_animate_walk(false)
		State.SOW:
			body.position.y = -0.2
			arm_r.rotation.x = 0.8 + sin(state_time * 6.0) * 0.5
			if state_time >= SOW_TIME:
				field[1] = 1
				field[2] = 0.0
				body.position.y = 0.0
				_set_state(State.IDLE)
		State.HARVEST:
			body.position.y = -0.25
			arm_r.rotation.x = 1.0 + sin(state_time * 9.0) * 0.6
			if state_time >= HARVEST_TIME:
				field[1] = 0
				(field[0] as MeshInstance3D).mesh = home.field_meshes[0]
				body.position.y = 0.0
				carried = main.make_item_node("wheat")
				add_child(carried)
				_carry(carried)
				_set_state(State.WALK_BACK)
		State.WALK_BACK:
			if _walk(delta, home.flag.pos + Vector3(-0.4, 0, 0.3), SPEED):
				_set_state(State.DROP)
			else:
				_animate_walk(true)
		State.DROP:
			if state_time >= 0.4 and home.output("wheat"):
				carried.queue_free()
				carried = null
				_animate_rest()
				_set_state(State.IDLE)
