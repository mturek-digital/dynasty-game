extends "res://scripts/villager.gd"
## Bandyta: wychodzi z obozu, idzie do magazynu, kradnie towary i ucieka. Walczy z żołnierzami.

enum State { GO_STEAL, FLEE, GUARD, FIGHT }

const SPEED := 1.6

var combat: Node
var hp := 4
var state := State.GO_STEAL
var home := Vector3.ZERO
var loot := 0
var foe = null
var attack_t := 0.0
var army := false                # E6: żołnierz wrogiej wioski (wojna)
var wall_t := 0.0


func _init() -> void:
	tool = Tool.AXE
	apron = Color(0.20, 0.18, 0.18)
	shirt = Color(0.35, 0.16, 0.14)
	hat_color = Color(0.15, 0.12, 0.12)
	trousers = Color(0.22, 0.18, 0.15)
	hair = Color(0.15, 0.10, 0.08)


## Ruch z murami: wróg nie przejdzie przez mur ani bramę – rąbie je, aż wyłamie.
func _walk(delta: float, target: Vector3, speed: float) -> bool:
	var old := position
	var r := super._walk(delta, target, speed)
	var W = combat.main.walls if combat and combat.main else null
	if W:
		var s = W.blocking(old, position)
		if s:
			position = old
			wall_t += delta
			arm_r.rotation.x = 1.2 + sin(wall_t * 9.0) * 1.0
			W.damage(s, delta * (5.0 if army else 3.0))
			return false
	return r


func hurt(dmg: int) -> void:
	hp -= dmg
	body.position.y = 0.05


func tick(delta: float) -> void:
	state_time += delta
	attack_t -= delta
	# walka z żołnierzem, który jest blisko
	var s = combat.nearest_soldier(position, 2.5)
	if s and state != State.FLEE:
		foe = s
		state = State.FIGHT
	elif state != State.FLEE and state != State.FIGHT and combat.hero_target(position, 2.5):
		foe = combat.main.hero      # bandyta rzuca się na władcę
		state = State.FIGHT
	match state:
		State.GO_STEAL:
			if _walk(delta, combat.main.storage.drop_point(), SPEED):
				loot = combat.steal(3)
				if army:
					combat.main.war.army_sack(self)
				state = State.FLEE
			else:
				_animate_walk(false)
		State.FLEE:
			if _walk(delta, home, SPEED * 1.1):
				combat.bandit_escaped(self)
			else:
				_animate_walk(loot > 0)
		State.GUARD:
			if position.distance_to(home) > 0.3:
				if not _walk(delta, home, SPEED):
					_animate_walk(false)
			else:
				_animate_rest()
		State.FIGHT:
			if foe == null or not is_instance_valid(foe) or foe.hp <= 0:
				foe = null
				state = State.GUARD if combat.camp_alive() and position.distance_to(combat.camp_pos) < 6.0 else State.FLEE
				return
			if position.distance_to(foe.position) > 0.8:
				_walk(delta, foe.position, SPEED)
				_animate_walk(false)
			else:
				_face(foe.position)
				arm_r.rotation.x = 1.2 + sin(state_time * 9.0) * 1.0
				if attack_t <= 0.0:
					attack_t = 1.0
					foe.hurt(1)
