extends Node
## Wojna (etap E6): wyprawy wojenne na obozy bandytów i wioski (rozstrzygane po dotarciu wojska),
## wojny wypowiadane przez wrogie wioski (ich wojsko maszeruje na Twoją osadę), trybut od podbitych.

const BanditScript = preload("res://scripts/bandit.gd")
const SoldierScript = preload("res://scripts/soldier.gd")

var main: Node
var rng := RandomNumberGenerator.new()
var expeditions: Array = []          # {target, types, t, state, dist}
var enemy_army: Array = []           # wrogowie z wioski
var war_with := -1                   # indeks prowincji, z którą trwa wojna (atak na nas)
var war_t := 0.0


func setup(m: Node) -> void:
	main = m
	rng.seed = 777


## Siła wyprawy z tablicy rodzajów wojska. Kusznik (indeks 4) też ma wagę – brak jej zerował całą armię.
func _army_power(types: Array) -> float:
	var p := 0.0
	var n := SoldierScript.TYPES.size()
	for t in types:
		var i := int(t)
		if i >= 0 and i < n:
			p += float(SoldierScript.TYPES[i]["power"])
	return p


func enemy_power(i: int) -> float:
	var W = main.world
	var p: Dictionary = W.provinces[i]
	if p["owner"] == W.Owner.BANDITS:
		var L := 1 + int((p["anchor"] as Vector2).distance_to(Vector2(32, 32)) / 400.0)
		return 3.0 + L * 2.5
	return float(p.get("pop", 20)) / 4.0 * (1.5 if p.get("kind", "") == "wojownicza" else 1.0)


## Wyprawa: żołnierze opuszczają osadę i maszerują na cel (prowincja bandytów albo wioska, z którą jest wojna).
func start_expedition(i: int) -> bool:
	var W = main.world
	var p: Dictionary = W.provinces[i]
	var C = main.combat
	if C.soldiers.is_empty():
		main.notify("Nie masz wojska. Koszary szkolą żołnierzy (broń + chleb + wolny mieszkaniec).", Color(1.0, 0.6, 0.4))
		return false
	if p["owner"] == W.Owner.VILLAGE and p.get("rel", 0) > -50:
		main.notify("Z wioską %s nie ma wojny. Najpierw ją wypowiedz (Dyplomacja)." % p["name"], Color(1.0, 0.6, 0.4))
		return false
	if p["owner"] != W.Owner.VILLAGE and p["owner"] != W.Owner.BANDITS:
		return false
	var types := []
	for s in C.soldiers.duplicate():
		types.append(s.utype)
		C.soldiers.erase(s)
		s.queue_free()
	var dist: float = (p["anchor"] as Vector2).distance_to(Vector2(main.STORAGE_POS.x, main.STORAGE_POS.z))
	expeditions.append({"target": i, "types": types, "t": dist / 2.2, "state": 0, "dist": dist})
	main.notify("Wyprawa wojenna (%d żołnierzy) rusza na %s. Dotrze za ok. %d s – jeśli władca tam będzie, wojsko walczy lepiej." % [types.size(), p["name"], int(dist / 2.2)], Color(0.95, 0.85, 0.40))
	return true


func _resolve(e: Dictionary) -> void:
	var W = main.world
	var i: int = e["target"]
	var p: Dictionary = W.provinces[i]
	var power := _army_power(e["types"])
	var a: Vector2 = p["anchor"]
	var led: bool = main.hero.position.distance_to(Vector3(a.x, 0, a.y)) < 45.0
	if led:
		power *= 1.3 + main.hero.attack_power() * 0.02
	if main.dynasty and main.dynasty.legacies.has("Ród wojowników"):
		power *= 1.2
	var foe := enemy_power(i)
	var chance := power / (power + foe)
	var win := rng.randf() < chance
	var lost := int(round(e["types"].size() * foe / (power + foe) * rng.randf_range(0.3, 0.8)))
	if not win:
		lost = maxi(lost, e["types"].size() / 2)
	for k in mini(lost, e["types"].size()):
		e["types"].pop_back()
	var msg := ""
	if win:
		if p["owner"] == W.Owner.BANDITS:
			p["owner"] = W.Owner.FREE
			p["destroyed"] = true
			if W.village_nodes.has(i):
				W.village_nodes[i].queue_free()
				W.village_nodes.erase(i)
			main.renown += 50
			msg = "ZWYCIĘSTWO! Obóz bandytów w prowincji %s spalony (straty: %d). Ziemia jest wolna – postaw tam wieżę strażniczą." % [p["name"], lost]
		else:
			p["owner"] = W.Owner.PLAYER
			p["vassal"] = true
			p["rel"] = 0
			main.renown += 80
			if war_with == i:
				war_with = -1
			msg = "ZWYCIĘSTWO! %s się poddaje – prowincja %s jest Twoja, wioska płaci trybut 10 złota dziennie (straty: %d)." % [p["village"], p["name"], lost]
		main.world.refresh_map_owners()
		main.hero.gain_xp(60 if led else 20)
	else:
		msg = "Porażka pod %s. Wojsko wraca z niczym (straty: %d)." % [p["name"], lost]
	if led:
		msg += " Władca prowadził natarcie."
	main.sim.send_messenger(msg, "war")
	if win and main.dynasty:
		main.dynasty.write("Zwycięska wyprawa na %s." % p["name"])
	e["state"] = 1
	e["t"] = e["dist"] / 2.2


func _return(e: Dictionary) -> void:
	var C = main.combat
	for t in e["types"]:
		var s = C.SoldierScript.new()
		s.combat = C
		s.main = main
		s.set_type(t)
		s.set_meta("t", "Żołnierz")
		s.position = main.STORAGE_POS + Vector3(rng.randf_range(-2, 2), 0, 4)
		C.add_child(s)
		C.soldiers.append(s)
	C._assign_slots()
	main.notify("Wojsko wróciło z wyprawy (%d żołnierzy)." % e["types"].size(), Color(0.75, 0.85, 1.0))


## Wypowiedzenie wojny wiosce (przez gracza).
func declare_war(i: int) -> void:
	var p: Dictionary = main.world.provinces[i]
	p["rel"] = -60
	main.notify("Wypowiedziano wojnę wiosce %s. Możesz wysłać wyprawę wojenną – ale oni też mogą zaatakować." % p["name"], Color(1.0, 0.5, 0.35))
	for j in main.sim.villages():
		if j != i:
			var v: Dictionary = main.world.provinces[j]
			v["rel"] = maxi(v["rel"] - 8, -100)


## Codziennie (o świcie): wrogie wioski mogą ruszyć na Twoją osadę.
func dawn() -> int:
	var tribute := 0
	var W = main.world
	for i in W.provinces.size():
		var p: Dictionary = W.provinces[i]
		if p.get("vassal", false):
			tribute += 10
		if p["owner"] == W.Owner.VILLAGE and war_with == -1 and enemy_army.is_empty():
			var hostile: bool = (p.get("rel", 0) <= -50 or (p.get("kind", "") == "wojownicza" and p.get("rel", 0) < -20)) and not p.get("ally", false)
			if hostile and rng.randf() < 0.35:
				_enemy_attack(i)
	return tribute


func _enemy_attack(i: int) -> void:
	var W = main.world
	var p: Dictionary = W.provinces[i]
	war_with = i
	war_t = 0.0
	var a: Vector2 = p["anchor"]
	var dir := (Vector2(32, 32) - a).normalized()
	var start := Vector2(32, 32) - dir * 110.0
	var n := 3 + int(p.get("pop", 20)) / 10
	for k in n:
		var b := BanditScript.new()
		b.combat = main.combat
		b.main = main
		b.army = true
		b.hp = 6
		b.shirt = (p["color"] as Color)
		b.apron = (p["color"] as Color).darkened(0.4)
		b.tool = b.Tool.SWORD
		b.home = Vector3(start.x, 0, start.y)
		b.position = Vector3(start.x + (k % 3) * 0.8, 0, start.y + (k / 3) * 0.8)
		main.combat.add_child(b)
		main.combat.bandits.append(b)
		enemy_army.append(b)
	# oblężenie: na osadę z murami wróg przyciąga taran
	var siege: bool = main.walls != null and main.walls.segs.size() > 0
	if siege:
		var rb := BanditScript.new()
		rb.combat = main.combat
		rb.main = main
		rb.army = true
		rb.shirt = (p["color"] as Color)
		rb.home = Vector3(start.x, 0, start.y)
		rb.position = Vector3(start.x - 1.5, 0, start.y - 1.5)
		main.combat.add_child(rb)
		rb.make_ram()
		main.combat.bandits.append(rb)
		enemy_army.append(rb)
	if main.dynasty and not main.dynasty.allies().is_empty():
		var ally: Dictionary = W.provinces[main.dynasty.allies()[0]]
		for k in 3:
			var s = main.combat.SoldierScript.new()
			s.combat = main.combat
			s.main = main
			s.set_type(1)
			s.apron = (ally["color"] as Color)
			s.position = main.STORAGE_POS + Vector3(k - 1, 0, 5)
			main.combat.add_child(s)
			main.combat.soldiers.append(s)
		main.combat._assign_slots()
		main.notify("Sojusznik %s przysyła 3 włóczników na pomoc!" % ally["name"], Color(0.75, 0.95, 0.65))
	main.sim.send_messenger("WOJNA! %s z wioski %s wysłał na nas %d wojowników%s. Nadchodzą od strony %s – przygotuj mury, bramy i wojsko!" % [
		main.sim.village(i).get("ruler", "Władca"), p["name"], n, " i TARAN – to oblężenie" if siege else "", _dir_name(dir)], "war")


func _dir_name(d: Vector2) -> String:
	if absf(d.x) > absf(d.y):
		return "zachodu" if d.x > 0 else "wschodu"
	return "północy" if d.y > 0 else "południa"


## Wrogi żołnierz dotarł do magazynu: podpala budynek obok.
func army_sack(b) -> void:
	for bd in main.buildings:
		if bd.done and not bd.burning and bd.position.distance_to(b.position) < 8.0 and not main.BuildingScript.FIREPROOF.has(bd.kind):
			bd.ignite()
			return


func tick(delta: float) -> void:
	for e in expeditions.duplicate():
		e["t"] -= delta
		if e["t"] <= 0.0:
			if e["state"] == 0:
				_resolve(e)
			else:
				_return(e)
				expeditions.erase(e)
	if war_with != -1:
		war_t += delta
		for b in enemy_army.duplicate():
			if not is_instance_valid(b) or b.hp <= 0 or not main.combat.bandits.has(b):
				enemy_army.erase(b)
		if enemy_army.is_empty() and war_t > 2.0:
			var p: Dictionary = main.world.provinces[war_with]
			p["rel"] = -10
			main.gold += 30
			main.renown += 30
			main.sim.send_messenger("Wróg z %s rozbity! Ich władca prosi o pokój i płaci 30 złota okupu." % p["name"], "peace")
			war_with = -1


func to_dict() -> Dictionary:
	var W = main.world
	var vas := []
	var destroyed := []
	for i in W.provinces.size():
		if W.provinces[i].get("vassal", false):
			vas.append(i)
		if W.provinces[i].get("destroyed", false):
			destroyed.append(i)
	return {"exp": expeditions, "vassals": vas, "destroyed": destroyed}


func from_dict(d: Dictionary) -> void:
	var W = main.world
	expeditions = d.get("exp", [])
	for e in expeditions:
		e["target"] = int(e["target"])
		e["state"] = int(e["state"])
		e["types"] = e["types"].map(func(x): return int(x))
	for i in d.get("vassals", []):
		W.provinces[int(i)]["vassal"] = true
	for i in d.get("destroyed", []):
		W.provinces[int(i)]["destroyed"] = true
		if W.village_nodes.has(int(i)):
			W.village_nodes[int(i)].queue_free()
			W.village_nodes.erase(int(i))
