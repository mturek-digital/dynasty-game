extends Node
## Fabuła w tle (etap E8): „Upadła Korona”. Fragmenty dawnej kroniki w ruinach i jaskiniach,
## wieści o Czarnym Kręgu, trzy insygnia, finał: ogłoszenie się Królem i ostatnia bitwa.

const BanditScript = preload("res://scripts/bandit.gd")

const FRAGMENTS := [
	"…a Kostkowe Królestwo sięgało od Szarej Przełęczy po Cichą Zatokę. Król nosił koronę z kostek złota, a każda wieś płaciła mu dziesięcinę…",
	"…ostatni król, Kazimierz Kamienny, miał trzech synów. Każdemu dał jedno insygnium: miecz, berło i koronę, by strzegli ich razem…",
	"…bracia pokłócili się o tron. Najmłodszy wezwał na pomoc ludzi w czarnych płaszczach – Czarny Krąg – obiecując im skarbiec…",
	"…Czarny Krąg zdradził. Spalił stolicę, a insygnia zniknęły. Bracia uciekli każdy w inną stronę świata…",
	"…mówią, że miecz zakopano w najdalszej jaskini na zachodzie, berło utopiono w bagnie, a koronę ukryto pod górą…",
	"…najstarszy syn osiadł w dolinie pod górami i przyjął nazwisko «z Kostkowa». Jego ród zapomniał o koronie…",
	"…kto zbierze trzy insygnia i zbuduje katedrę na relikwii, ten może ogłosić się Królem. Tak spisano w księdze praw…",
	"…Czarny Krąg nie zniknął. Jego ludzie czekają w obozach rozsianych po prowincjach, szukając insygniów dla swojego pana…",
	"…ich przywódca, Mroczny Wit, przysiągł, że żaden potomek starego króla nie usiądzie na tronie, póki on żyje…",
	"…gdy nowy król wzniesie sztandar, Czarny Krąg ruszy całą siłą. Tylko mury, wojsko i odwaga władcy mogą go powstrzymać…",
]

var main: Node
var found := 0                       # ile fragmentów odnaleziono
var crowned := false
var final_army: Array = []
var final_on := false
var warned := {}


func setup(m: Node) -> void:
	main = m


## Następny fragment kroniki (ruiny, jaskinie).
func next_fragment(where: String) -> void:
	if found >= FRAGMENTS.size():
		return
	var text: String = FRAGMENTS[found]
	found += 1
	if main.dynasty:
		main.dynasty.write("Odnaleziono zapis dawnych dziejów (%s): %s" % [where, text.substr(0, 60) + "…"])
	if main.ui:
		main.ui.show_event({"title": "Kronika dawnych dziejów (%d/%d)" % [found, FRAGMENTS.size()], "text": text,
			"options": [["Zamknij", "none"]]})


## Wieści o Czarnym Kręgu przy kolejnych awansach osady.
func on_level(lvl: int) -> void:
	if warned.has(lvl):
		return
	warned[lvl] = true
	match lvl:
		3:
			main.sim.send_messenger("Wędrowny mnich szepcze: ludzie w czarnych płaszczach pytali o Twój ród. Czarny Krąg wie, że rośniesz w siłę.", "story")
		4:
			main.sim.send_messenger("Kupcy mówią, że Czarny Krąg szuka trzech insygniów dawnej korony. Uprzedź ich – szukaj w najdalszych jaskiniach.", "story")
		5:
			main.sim.send_messenger("Mroczny Wit, wódz Czarnego Kręgu, przysiągł zniszczyć Twój ród, jeśli sięgniesz po koronę.", "story")


func insignia_count() -> int:
	return main.caves.INSIGNIA.filter(func(i): return main.hero.has_item(i)).size()


func can_crown() -> bool:
	return main.settlement_level >= 6 and not crowned and not final_on


## Ogłoszenie się Królem: Czarny Krąg rusza do ostatniej bitwy.
func proclaim() -> bool:
	if not can_crown():
		return false
	final_on = true
	var start := Vector3(32, 0, 32) + Vector3(90, 0, 40)
	for k in 16:
		var b := BanditScript.new()
		b.combat = main.combat
		b.main = main
		b.army = true
		b.hp = 8
		b.shirt = Color(0.10, 0.10, 0.12)
		b.apron = Color(0.05, 0.05, 0.06)
		b.hat_color = Color(0.08, 0.08, 0.10)
		b.tool = b.Tool.SWORD
		b.home = start
		b.position = start + Vector3((k % 4) * 0.9, 0, (k / 4) * 0.9)
		main.combat.add_child(b)
		main.combat.bandits.append(b)
		final_army.append(b)
	main.sim.send_messenger("Wzniosłeś sztandar króla! Mroczny Wit prowadzi cały Czarny Krąg (16 wojowników) na Twój gród. To ostatnia bitwa!", "story")
	if main.dynasty:
		main.dynasty.write("%s ogłasza się Królem. Czarny Krąg rusza do ostatniej bitwy." % main.dynasty.current()["name"])
	return true


func tick(_delta: float) -> void:
	if not final_on:
		return
	for b in final_army.duplicate():
		if not is_instance_valid(b) or b.hp <= 0 or not main.combat.bandits.has(b):
			final_army.erase(b)
	if final_army.is_empty():
		final_on = false
		crowned = true
		main.renown += 500
		if main.dynasty:
			main.dynasty.write("Czarny Krąg rozbity! %s zostaje koronowany na Króla Kostkowego Królestwa." % main.dynasty.current()["name"])
		if main.ui:
			main.ui.show_event({"title": "KRÓL KOSTKOWEGO KRÓLESTWA",
				"text": "Czarny Krąg rozbity, Mroczny Wit poległ. Trzy insygnia znów są razem, a %s nosi koronę przodków. Dawne królestwo odrodziło się.\n\nDziękujemy za grę! Możesz grać dalej – świat żyje, a ród trwa." % main.dynasty.current()["name"],
				"options": [["Graj dalej", "none"], ["Zobacz kronikę rodu", "chronicle"]]})


func to_dict() -> Dictionary:
	return {"found": found, "crowned": crowned, "warned": warned.keys()}


func from_dict(d: Dictionary) -> void:
	found = int(d.get("found", 0))
	crowned = bool(d.get("crowned", false))
	for k in d.get("warned", []):
		warned[int(k)] = true
