extends "res://scripts/villager.gd"
## Drwal: idzie do drzewa, ścina je, odcina kłodę i zanosi ją do magazynu.

enum State { IDLE, WALK_TO_TREE, CHOP, WAIT_FALL, CUT_LOG, PICK_UP, WALK_TO_STORE, DROP }

const STATE_NAMES := {
	State.IDLE: "odpoczywa",
	State.WALK_TO_TREE: "idzie do drzewa",
	State.CHOP: "ścina drzewo",
	State.WAIT_FALL: "drzewo się przewraca!",
	State.CUT_LOG: "odcina kłodę",
	State.PICK_UP: "podnosi kłodę",
	State.WALK_TO_STORE: "niesie kłodę do magazynu",
	State.DROP: "odkłada kłodę",
}

const SPEED := 1.5          # m/s (spokojny marsz)
const SPEED_LOADED := 1.1   # z kłodą na ramieniu
const SWING_TIME := 0.8     # jedno uderzenie siekierą
const HIT_MOMENT := 0.62    # moment trafienia w trakcie zamachu (0-1)
const HITS_TO_FELL := 4
const HITS_TO_CUT := 2
const STAND_DIST := 0.85    # odległość od pnia podczas rąbania

var state := State.IDLE
var target_tree: Node3D = null
var carried_log: Node3D = null
var walk_target := Vector3.ZERO
var hit_done := false
var hits := 0
var idle_wait := 1.0
var delivered := 0
var home: Node3D = null      # chata drwala: kłody idą na jej flagę i dalej drogami
var chips: CPUParticles3D


func _init() -> void:
	tool = Tool.AXE


func state_name() -> String:
	return STATE_NAMES[state]


func _build_extra() -> void:
	chips = CPUParticles3D.new()
	chips.emitting = false
	chips.one_shot = true
	chips.amount = 10
	chips.lifetime = 0.6
	chips.explosiveness = 1.0
	chips.direction = Vector3(0, 1, 0)
	chips.spread = 60.0
	chips.initial_velocity_min = 1.0
	chips.initial_velocity_max = 2.2
	chips.gravity = Vector3(0, -9.8, 0)
	var chip_mesh := BoxMesh.new()
	chip_mesh.size = Vector3(0.05, 0.05, 0.05)
	chip_mesh.material = _mat(Color(0.85, 0.70, 0.45))
	chips.mesh = chip_mesh
	chips.position = Vector3(0, 1.2, -STAND_DIST + 0.1)
	add_child(chips)


# ---------- logika ----------

func _set_state(s: State) -> void:
	state = s
	state_time = 0.0
	hit_done = false


## Idzie w stronę celu. Zwraca true po dojściu.
func tick(delta: float) -> void:
	state_time += delta
	match state:
		State.IDLE:
			idle_wait -= delta
			if idle_wait <= 0.0:
				target_tree = main.claim_tree(position)
				if target_tree == null:
					idle_wait = 2.0
				else:
					var away := position - target_tree.position
					away.y = 0.0
					if away.length() < 0.01:
						away = Vector3.RIGHT
					walk_target = target_tree.position + away.normalized() * STAND_DIST
					_set_state(State.WALK_TO_TREE)
		State.WALK_TO_TREE:
			if _walk(delta, walk_target, SPEED):
				_face(target_tree.position)
				hits = 0
				_set_state(State.CHOP)
		State.CHOP:
			if _swing(delta):
				target_tree.hit()
				hits += 1
				if main.ambience:
					main.ambience.play_at("chop", position)
			if state_time >= SWING_TIME:
				if hits >= HITS_TO_FELL:
					target_tree.fell(target_tree.position - position)
					_set_state(State.WAIT_FALL)
				else:
					_set_state(State.CHOP)
		State.WAIT_FALL:
			_animate_rest()
			if target_tree.state == target_tree.State.FALLEN:
				hits = 0
				_set_state(State.CUT_LOG)
		State.CUT_LOG:
			if _swing(delta):
				hits += 1
				if main.ambience:
					main.ambience.play_at("chop", position, -9.0)
			if state_time >= SWING_TIME:
				if hits >= HITS_TO_CUT:
					var fwd := -global_basis.z if is_inside_tree() else Vector3(-sin(rotation.y), 0, -cos(rotation.y))
					carried_log = main.spawn_log(position + fwd * 0.5, rotation.y)
					main.remove_tree(target_tree)
					target_tree = null
					_set_state(State.PICK_UP)
				else:
					_set_state(State.CUT_LOG)
		State.PICK_UP:
			var p := clampf(state_time / 0.6, 0.0, 1.0)
			var bend := sin(p * PI)
			body.position.y = -0.25 * bend
			arm_l.rotation.x = 1.2 * bend
			arm_r.rotation.x = 1.2 * bend
			if p > 0.5 and carried_log.get_parent() != body:
				_attach_log()
			if p >= 1.0:
				body.position.y = 0.0
				walk_target = home.flag.pos + Vector3(0.45, 0, 0.3) if (home and not main.city_mode) else main.storage.drop_point()
				_set_state(State.WALK_TO_STORE)
		State.WALK_TO_STORE:
			if _walk(delta, walk_target, SPEED_LOADED):
				_face(home.flag.pos if (home and not main.city_mode) else main.storage.position)
				_set_state(State.DROP)
			else:
				_animate_walk(true)
		State.DROP:
			var p2 := clampf(state_time / 0.5, 0.0, 1.0)
			body.position.y = -0.15 * sin(p2 * PI)
			if p2 >= 1.0:
				if home and not main.city_mode:
					if main.logistics.flag_full(home.flag):
						return          # flaga pełna: czeka, aż tragarz zabierze towar
					carried_log.queue_free()
					main.logistics.add_item(home.flag, "log", main.storage_flag)
				else:
					main.storage.add_log(carried_log)
				carried_log = null
				delivered += 1
				work_done += 1
				body.position.y = 0.0
				idle_wait = 4.0
				_set_state(State.IDLE)
	if state == State.WALK_TO_TREE:
		_animate_walk(false)
	elif state == State.IDLE:
		_animate_rest()


func _attach_log() -> void:
	var parent := carried_log.get_parent()
	if parent:
		parent.remove_child(carried_log)
	body.add_child(carried_log)
	carried_log.position = Vector3(0.34, 1.32, 0)
	carried_log.rotation = Vector3.ZERO


## Animacja zamachu siekierą. Zwraca true dokładnie w chwili trafienia.
func _swing(_delta: float) -> bool:
	var p := state_time / SWING_TIME
	var angle: float
	if p < 0.5:
		angle = lerpf(0.4, 3.3, smoothstep(0.0, 1.0, p / 0.5))
	elif p < HIT_MOMENT:
		angle = lerpf(3.3, 1.45, (p - 0.5) / (HIT_MOMENT - 0.5))
	else:
		angle = lerpf(1.45, 0.4, smoothstep(0.0, 1.0, (p - HIT_MOMENT) / (1.0 - HIT_MOMENT)))
	arm_r.rotation.x = angle
	arm_l.rotation.x = angle - 0.1
	arm_l.rotation.z = -0.35
	body.rotation.x = -0.12 if p < 0.5 else 0.08
	leg_l.rotation.x = 0.0
	leg_r.rotation.x = 0.0
	if not hit_done and p >= HIT_MOMENT:
		hit_done = true
		if chips:
			chips.restart()
			chips.emitting = true
		return true
	return false
