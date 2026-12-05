extends Node
## Zadania (samouczek): prowadzą gracza krok po kroku, za każde jest nagroda.

const B = preload("res://scripts/building.gd")

var main: Node
var index := 0
var check_t := 0.0
var list: Array = []


func setup(main_ref: Node) -> void:
	main = main_ref
	var K = B.Kind
	list = [
		["Postaw Tartak (zakładka „Drewno i kamień”).", func(): return _built(K.SAWMILL), {"log": 4}],
		["Kliknij tartak i przydziel do niego najsilniejszego mieszkańca („Przydziel najlepszego”).", func(): return _connected(K.SAWMILL) and (main.quest_flags.has("assigned") or not main.city_mode), {"log": 3}],
		["Zbierz 8 desek w magazynie.", func(): return main.storage.amount("plank") >= 8, {"people": 2}],
		["Postaw Dom i połącz go drogą – da 3 nowych mieszkańców.", func(): return _built(K.HOUSE), {"plank": 3}],
		["Postaw Chatę leśniczego, żeby las odrastał.", func(): return _built(K.FORESTER_HUT), {"log": 4}],
		["Postaw Kamieniołom pod górami.", func(): return _built(K.QUARRY), {"stone": 3}],
		["Zbuduj Wieżę strażniczą – poszerzy granice i obroni przed wilkami.", func(): return _built(K.TOWER), {"plank": 3, "stone": 2}],
		["Zbuduj Dzwonnicę i Studnię (studnia gasi pożary w pobliżu).", func(): return _built(K.BELL) and _built(K.WELL), {"bread": 3}],
		["Zbuduj Farmę, Młyn i Piekarnię.", func(): return _built(K.FARM) and _built(K.WINDMILL) and _built(K.BAKERY), {"plank": 4}],
		["Zbierz 5 bochenków chleba.", func(): return main.storage.amount("bread") >= 5, {"people": 2}],
		["Zbuduj Kuźnię i Koszary.", func(): return _built(K.SMITHY) and _built(K.BARRACKS), {"weapon": 2}],
		["Wyszkol 4 żołnierzy.", func(): return main.combat.soldiers.size() >= 4, {"plank": 4, "stone": 2}],
		["Zniszcz obóz bandytów na wschodzie (katapulta + „Atakuj obóz”).", func(): return main.combat.camp_cleared, {"people": 4}],
	]


func _built(kind: int) -> bool:
	for b in main.buildings:
		if b.kind == kind and b.done:
			return true
	return false


func _connected(kind: int) -> bool:
	if main.city_mode:
		return _built(kind)
	for b in main.buildings:
		if b.kind == kind and b.flag != null and main.logistics.connected(b.flag, main.storage_flag):
			return true
	return false


func current_text() -> String:
	if index >= list.size():
		return "Wszystkie zadania wykonane! Królestwo kwitnie."
	return list[index][0]


func reward_text() -> String:
	if index >= list.size():
		return ""
	var parts := []
	var r: Dictionary = list[index][2]
	for k in r:
		parts.append("%d %s" % [r[k], "mieszkańców" if k == "people" else main.GOOD_NAMES[k]])
	return "Nagroda: " + ", ".join(parts)


func tick(delta: float) -> void:
	check_t -= delta
	if check_t > 0.0 or index >= list.size():
		return
	check_t = 1.0
	if list[index][1].call():
		var r: Dictionary = list[index][2]
		for k in r:
			if k == "people":
				main.free_people += r[k]
				main._assign_pending_roads()
			else:
				for i in r[k]:
					main.storage.receive(k)
		main.notify("Zadanie wykonane! %s" % reward_text(), Color(0.95, 0.85, 0.40))
		index += 1
