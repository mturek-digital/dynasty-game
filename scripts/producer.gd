extends "res://scripts/villager.gd"
## Młynarz / piekarz: czeka na surowiec dowieziony drogą, przetwarza go i wystawia towar na flagę.

enum State { IDLE, WORK, DELIVER }

var state := State.IDLE
var home: Node3D
var recipe: Dictionary
var job_name := "pracuje"
var bonus := false


func state_name() -> String:
	match state:
		State.WORK:
			return job_name
		State.DELIVER:
			return "wystawia towar"
	if not recipe.has("in"):
		return "odpoczywa"
	if recipe.has("in2"):
		return "czeka na: %s + %s" % [main.GOOD_NAMES[recipe["in"]], main.GOOD_NAMES[recipe["in2"]]]
	return "czeka na " + main.GOOD_NAMES[recipe["in"]]


func _set_state(s: State) -> void:
	state = s
	state_time = 0.0


func tick(delta: float) -> void:
	state_time += delta
	match state:
		State.IDLE:
			if not _walk(delta, home.work_position(), 1.3):
				_animate_walk(false)
				return
			_animate_rest()
			var has1: bool = not recipe.has("in") or home.stock.get(recipe["in"], 0) > 0
			var has2: bool = not recipe.has("in2") or home.stock.get(recipe["in2"], 0) > 0
			if has1 and has2:
				if recipe.has("in"):
					home.stock[recipe["in"]] -= 1
				if recipe.has("in2"):
					home.stock[recipe["in2"]] -= 1
				bonus = false
				var bk = home.BONUS_IN.get(home.kind, "")
				if bk != "" and home.stock.get(bk, 0) > 0:
					home.stock[bk] -= 1
					bonus = true      # np. kowal z żelazem: 2 sztuki broni
				home.working = true
				_set_state(State.WORK)
		State.WORK:
			arm_l.rotation.x = 1.0 + sin(state_time * 5.0) * 0.4
			arm_r.rotation.x = 1.0 - sin(state_time * 5.0) * 0.4
			if state_time >= recipe["time"]:
				_animate_rest()
				_set_state(State.DELIVER)
		State.DELIVER:
			if home.output(recipe["out"]):
				if bonus:
					bonus = false
					return        # druga sztuka w następnym kroku
				home.working = false
				_set_state(State.IDLE)
