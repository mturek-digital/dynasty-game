extends "res://scripts/villager.gd"
## Zwiadowca: wybiera nieodkryte miejsce w pobliżu, idzie tam (odkrywając teren wokół siebie) i wraca.

enum State { IDLE, EXPLORE, RETURN }

const SPEED := 1.8
const SIGHT := 4.5
const RANGE := 16.0

var state := State.IDLE
var home: Node3D
var target := Vector3.ZERO
var idle_wait := 1.0
var trips := 0
var reveal_t := 0.0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	apron = Color(0.30, 0.42, 0.26)
	hat_color = Color(0.32, 0.46, 0.28)
	hair = Color(0.30, 0.20, 0.12)
	rng.seed = 991


func state_name() -> String:
	match state:
		State.EXPLORE:
			return "bada nieznany teren"
		State.RETURN:
			return "wraca z wyprawy"
	return "odpoczywa"


func _set_state(s: State) -> void:
	state = s
	state_time = 0.0


## Najbliższe nieodkryte miejsce spośród losowych prób (albo null).
func _pick_target():
	var best = null
	var bd := INF
	for i in 60:
		var a := rng.randf() * TAU
		var d := rng.randf_range(4.0, RANGE)
		var p: Vector3 = home.position + Vector3(cos(a), 0, sin(a)) * d
		if p.x < 1 or p.z < 8 or p.x > main.MAP_SIZE - 1 or p.z > main.MAP_SIZE - 1:
			continue
		if main.territory.seen(p) > 0.5:
			continue
		var dist := p.distance_to(position)
		if dist < bd:
			bd = dist
			best = p
	return best


func tick(delta: float) -> void:
	state_time += delta
	reveal_t -= delta
	if reveal_t <= 0.0 and state != State.IDLE:
		reveal_t = 0.4
		main.territory.reveal(position, SIGHT)
	match state:
		State.IDLE:
			_animate_rest()
			idle_wait -= delta
			if idle_wait <= 0.0:
				var t = _pick_target()
				if t == null:
					idle_wait = 10.0
				else:
					target = t
					_set_state(State.EXPLORE)
		State.EXPLORE:
			if _walk(delta, target, SPEED):
				main.territory.reveal(position, SIGHT + 1.0)
				_set_state(State.RETURN)
			else:
				_animate_walk(false)
		State.RETURN:
			if _walk(delta, home.door_position(), SPEED):
				trips += 1
				idle_wait = 3.0
				_set_state(State.IDLE)
			else:
				_animate_walk(false)
