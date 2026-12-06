extends CanvasLayer
## Interfejs gracza: pasek zasobów, menu budowy w kategoriach, panel informacji, powiadomienia,
## prędkość gry i pomoc. Styl: ciemne drewno, zaokrąglone panele.

const BuildingScript = preload("res://scripts/building.gd")
const K = BuildingScript.Kind

const GOOD_COLORS := {
	"log": Color(0.55, 0.36, 0.20), "plank": Color(0.88, 0.66, 0.38), "stone": Color(0.62, 0.62, 0.60),
	"wheat": Color(0.95, 0.80, 0.35), "flour": Color(0.95, 0.93, 0.88), "bread": Color(0.80, 0.52, 0.24),
	"weapon": Color(0.70, 0.74, 0.82),
	"ore": Color(0.62, 0.36, 0.25), "coal": Color(0.20, 0.20, 0.22), "iron": Color(0.55, 0.58, 0.62),
	"meat": Color(0.80, 0.32, 0.30), "fish": Color(0.55, 0.70, 0.80),
}
const CATEGORIES := [
	["Wioska", [-1, K.HOUSE, K.WELL]],
	["Drewno i kamień", [K.WOODCUTTER_HUT, K.FORESTER_HUT, K.SAWMILL, K.QUARRY]],
	["Żelazo", [K.MINE, K.CHARCOAL, K.SMELTER]],
	["Żywność", [K.FARM, K.WINDMILL, K.BAKERY, K.HUNTER, K.FISHER]],
	["Obrona", [K.TOWER, K.SCOUT_HUT, K.BELL]],
	["Wojsko", [K.SMITHY, K.BARRACKS, -5, -6, -2, -3, -4]],
	["Mury", [-10, -11, -12, -13, -14, -15]],
	["Miasto", [K.MARKET, K.MINT, K.TOWN_HALL, K.STABLE, K.CASTLE, -20]],
	["Wiara i nauka", [K.CHAPEL, K.TAVERN, K.CHURCH, K.SCHOOL, K.TRAINING_GROUND, K.CATHEDRAL]],
]
const ROAD := -1
const WOOD := Color(0.16, 0.11, 0.07, 0.92)
const WOOD_LIGHT := Color(0.30, 0.20, 0.12, 0.95)
const GOLD := Color(0.93, 0.78, 0.45)
const TEXT := Color(0.98, 0.94, 0.86)

var main: Node
var theme_: Theme
var good_labels := {}
var people_label: Label
var warn_label: Label
var speed_buttons := []
var build_buttons := {}
var tabs: TabBar
var build_grid: HBoxContainer
var info_panel: PanelContainer
var info_title: Label
var info_body: Label
var info_target = null
var toast_box: VBoxContainer
var help_panel: PanelContainer
var hint_label: Label
var explored_label: Label
var bell_button: Button
var clock_label: Label
var quest_label: Label
var quest_reward: Label
var minimap: TextureRect
var mm_img: Image
var mm_base: Image
var mm_tex: ImageTexture
var MM := 128
var demolish_button: Button
var assign_button: Button
var rush_button: Button
var happy_label: Label
var gold_label: Label
var hero_hud: PanelContainer
var hero_hp: ProgressBar
var hero_xp: ProgressBar
var hero_title: Label
var hero_panel: PanelContainer
var hero_text: RichTextLabel
var hero_buttons: VBoxContainer
var level_button: Button
var level_panel: PanelContainer
var level_text: RichTextLabel
var crown_button: Button = null
var upgrade_button: Button
var trade_button: Button
var market_panel: PanelContainer
var market_box: VBoxContainer
var people_panel: PanelContainer
var people_list: RichTextLabel


func setup(main_ref: Node) -> void:
	main = main_ref
	theme_ = _make_theme()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme_
	add_child(root)
	_build_top_bar(root)
	_build_menu(root)
	_build_info(root)
	_build_toasts(root)
	_build_help(root)
	_build_quests(root)
	_build_people(root)
	_build_level(root)
	_build_world_map(root)
	_build_hero(root)
	_build_diplomacy(root)
	_build_dynasty(root)
	_build_event(root)
	_build_minimap(root)


# ---------- styl ----------

func _box(bg: Color, border: Color, radius: int = 10, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.6
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	return sb


func _make_theme() -> Theme:
	var t := Theme.new()
	t.set_stylebox("panel", "PanelContainer", _box(WOOD, Color(0.55, 0.38, 0.20)))
	t.set_stylebox("normal", "Button", _box(WOOD_LIGHT, Color(0.50, 0.34, 0.18), 8, 8))
	t.set_stylebox("hover", "Button", _box(Color(0.42, 0.29, 0.16, 0.98), GOLD, 8, 8))
	t.set_stylebox("pressed", "Button", _box(Color(0.55, 0.38, 0.18, 1.0), GOLD, 8, 8))
	t.set_stylebox("disabled", "Button", _box(Color(0.20, 0.15, 0.11, 0.85), Color(0.30, 0.22, 0.14), 8, 8))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.6, 0.55, 0.48))
	t.set_color("font_color", "Label", TEXT)
	t.set_font_size("font_size", "Label", 16)
	t.set_font_size("font_size", "Button", 15)
	t.set_stylebox("tab_selected", "TabBar", _box(Color(0.42, 0.29, 0.16, 0.98), GOLD, 8, 12))
	t.set_stylebox("tab_unselected", "TabBar", _box(WOOD, Color(0.40, 0.28, 0.16), 8, 12))
	t.set_stylebox("tab_hovered", "TabBar", _box(WOOD_LIGHT, GOLD, 8, 12))
	t.set_color("font_selected_color", "TabBar", GOLD)
	t.set_color("font_unselected_color", "TabBar", TEXT)
	t.set_font_size("font_size", "TabBar", 15)
	t.set_stylebox("panel", "TooltipPanel", _box(Color(0.12, 0.08, 0.05, 0.96), GOLD, 6, 10))
	t.set_color("font_color", "TooltipLabel", TEXT)
	return t


## Zakotwiczenie kontrolki w punkcie ekranu (ax, ay = 0..1) z przesunięciami w pikselach.
func _anchor(c: Control, ax: float, ay: float, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b


func _label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# ---------- pasek zasobów (góra) ----------

func _build_top_bar(root: Control) -> void:
	var panel := PanelContainer.new()
	_anchor(panel, 0.5, 0.0, -690, 6, 690, 6)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	panel.add_child(row)
	for g in ["log", "plank", "stone", "wheat", "flour", "bread", "weapon", "meat", "fish", "ore", "coal", "iron"]:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 5)
		var sw := ColorRect.new()
		sw.color = GOOD_COLORS[g]
		sw.custom_minimum_size = Vector2(16, 16)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.add_child(sw)
		var l := _label("", 14)
		chip.add_child(l)
		chip.tooltip_text = "%s w magazynie" % main.GOOD_NAMES[g].capitalize()
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(chip)
		good_labels[g] = l
	gold_label = _label("", 14, GOLD)
	gold_label.tooltip_text = "Złoto: podatki o świcie (1 od mieszkańca), skarby z ruin. Wydawane na werbunek wędrowców."
	gold_label.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(gold_label)
	row.add_child(VSeparator.new())
	people_label = _label("", 14)
	row.add_child(people_label)
	explored_label = _label("", 14, Color(0.80, 0.86, 0.95))
	row.add_child(explored_label)
	clock_label = _label("", 14, GOLD)
	row.add_child(clock_label)
	level_button = Button.new()
	level_button.tooltip_text = "Poziom osady i warunki awansu"
	level_button.custom_minimum_size = Vector2(0, 30)
	level_button.focus_mode = Control.FOCUS_NONE
	level_button.add_theme_color_override("font_color", GOLD)
	level_button.pressed.connect(toggle_level)
	row.add_child(level_button)
	happy_label = _label("", 14, Color(0.75, 0.95, 0.65))
	happy_label.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(happy_label)
	var ppl := Button.new()
	ppl.text = "Ludzie"
	ppl.tooltip_text = "Lista mieszkańców: cechy, praca, zadowolenie (L)"
	ppl.custom_minimum_size = Vector2(60, 30)
	ppl.focus_mode = Control.FOCUS_NONE
	ppl.pressed.connect(toggle_people)
	row.add_child(ppl)
	var rod := Button.new()
	rod.text = "Ród"
	rod.tooltip_text = "Drzewo rodu, małżeństwa, dzieci, dziedzictwo i kronika (T)"
	rod.custom_minimum_size = Vector2(44, 30)
	rod.focus_mode = Control.FOCUS_NONE
	rod.pressed.connect(func(): toggle_dynasty())
	row.add_child(rod)
	var dip := Button.new()
	dip.text = "Dyplomacja"
	dip.tooltip_text = "Inne wioski: stosunki, handel, zadania (K)"
	dip.custom_minimum_size = Vector2(80, 30)
	dip.focus_mode = Control.FOCUS_NONE
	dip.pressed.connect(func(): toggle_diplomacy())
	row.add_child(dip)
	var mapb := Button.new()
	mapb.text = "Mapa"
	mapb.tooltip_text = "Mapa świata: prowincje, wioski, obozy bandytów (M)"
	mapb.custom_minimum_size = Vector2(56, 30)
	mapb.focus_mode = Control.FOCUS_NONE
	mapb.pressed.connect(toggle_world_map)
	row.add_child(mapb)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	for sp in [[0, "II", "Pauza (spacja)"], [1, "1x", "Normalna prędkość (1)"], [2, "2x", "Szybciej (2)"], [4, "4x", "Najszybciej (3)"]]:
		var b := Button.new()
		b.text = sp[1]
		b.tooltip_text = sp[2]
		b.custom_minimum_size = Vector2(34, 30)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(main.set_speed.bind(sp[0]))
		row.add_child(b)
		speed_buttons.append([sp[0], b])
	bell_button = Button.new()
	bell_button.text = "Dzwon!"
	bell_button.tooltip_text = "Dzwon alarmowy (B): wszyscy chowają się na 35 s"
	bell_button.custom_minimum_size = Vector2(70, 30)
	bell_button.focus_mode = Control.FOCUS_NONE
	bell_button.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	bell_button.pressed.connect(func(): main.combat.ring_bell())
	bell_button.visible = false
	row.add_child(bell_button)
	var help := Button.new()
	help.text = "Menu"
	help.tooltip_text = "Pomoc, zapis i wczytanie gry (F1)"
	help.custom_minimum_size = Vector2(56, 30)
	help.focus_mode = Control.FOCUS_NONE
	help.pressed.connect(toggle_help)
	row.add_child(help)
	warn_label = _label("", 16, Color(1.0, 0.55, 0.35))
	_anchor(warn_label, 0.5, 0.0, -300, 60, 300, 90)
	warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	warn_label.add_theme_constant_override("outline_size", 6)
	root.add_child(warn_label)


# ---------- menu budowy (dół) ----------

func _build_menu(root: Control) -> void:
	var panel := PanelContainer.new()
	_anchor(panel, 0.5, 1.0, -470, -12, 470, -12)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	tabs = TabBar.new()
	for c in CATEGORIES:
		tabs.add_tab(c[0])
	tabs.focus_mode = Control.FOCUS_NONE
	tabs.tab_changed.connect(func(_i): _fill_menu())
	col.add_child(tabs)
	build_grid = HBoxContainer.new()
	build_grid.add_theme_constant_override("separation", 8)
	col.add_child(build_grid)
	hint_label = _label("", 15, GOLD)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint_label)
	_fill_menu()


func _cost_text(k: int) -> String:
	var parts := []
	if BuildingScript.COST[k] > 0:
		parts.append("%d kłody" % BuildingScript.COST[k])
	for m in BuildingScript.MATERIALS[k]:
		parts.append("%d %s" % [BuildingScript.MATERIALS[k][m], main.GOOD_NAMES[m]])
	return ", ".join(parts)


func _fill_menu() -> void:
	for c in build_grid.get_children():
		c.queue_free()
	build_buttons.clear()
	for k in CATEGORIES[tabs.current_tab][1]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(148, 64)
		b.clip_text = true
		if k == ROAD:
			b.text = "Droga\nflaga → flaga"
			b.tooltip_text = "Rysuj drogę: klik na flagę początkową, potem końcową.\nNa każdy odcinek wychodzi tragarz (wolny mieszkaniec)."
			b.pressed.connect(main.start_placing.bind(main.ROAD_MODE))
		elif k == -20:
			b.text = "Wyprawa\n2 wolnych ludzi"
			b.tooltip_text = "Dwóch wolnych mieszkańców rusza w nieznane na ok. 2,5 min.\nWracają z raportem: złoto, towary, przedmiot dla władcy, nowy mieszkaniec… albo nie wszyscy wracają."
			b.disabled = not main.city.can_expedition()
			b.pressed.connect(func():
				main.city.start_expedition()
				_fill_menu())
		elif k == -6:
			b.text = "Szyk:\n%s" % main.combat.FORMATIONS[main.combat.formation]
			b.tooltip_text = "Ustawienie wojska (kliknij, żeby zmienić).\nLinia – szeroki front, Kolumna – wąski marsz, Klin – uderzenie w jeden punkt."
			b.pressed.connect(func():
				main.combat.set_formation((main.combat.formation + 1) % main.combat.FORMATIONS.size())
				_fill_menu())
		elif k == -2:
			b.text = "Zbiórka\nklik na mapie"
			b.tooltip_text = "Wskaż miejsce, gdzie wojsko ma stanąć w szyku."
			b.pressed.connect(main.start_placing.bind(main.RALLY_MODE))
		elif k == -3:
			b.text = "Atakuj obóz\nbandytów"
			b.tooltip_text = "Wojsko i katapulty ruszają na obóz bandytów na wschodzie."
			b.pressed.connect(func(): main.combat.attack_camp())
		elif k == -5:
			var tn := ["Miecznik", "Włócznik", "Łucznik", "Konnica", "Kusznik"]
			b.text = "Szkolenie:\n%s" % tn[main.train_type]
			b.tooltip_text = "Kogo szkolą koszary (kliknij, żeby zmienić).\nMiecznik – zwykły, Włócznik – wytrzymały, Łucznik – strzela z 6 m, Konnica – szybka i silna (wymaga stajni),\nKusznik – strzela z 8 m, mocno (każdy kosztuje dodatkowo 1 żelazo)."
			b.pressed.connect(func():
				main.train_type = (main.train_type + 1) % 5
				_fill_menu())
		elif k == -10 or k == -11:
			var lv := 1 if k == -10 else 2
			b.text = "%s\n%s / m" % [main.walls.LEVELS[lv]["name"], "1 kłoda na 1,5" if lv == 1 else "2 kamień"]
			b.tooltip_text = "Rysuj mur jak drogę: klik – początek, klik – koniec (kolejne kliki przedłużają).\nTylko w Twoich granicach. Wróg musi go wyłamać. Prawy przycisk / Esc – koniec."
			b.pressed.connect(main.start_wall.bind(lv))
		elif k == -12:
			b.text = "Brama\n4 deski"
			b.tooltip_text = "Kliknij na mur: wycina bramę. Swoi przechodzą, wróg musi ją wyłamać."
			b.pressed.connect(main.start_placing.bind(main.GATE_MODE))
		elif k == -13:
			b.text = "Baszta\n6 kamień, 2 deski"
			b.tooltip_text = "Kliknij na mur: kamienna wieżyczka z łucznikiem (strzela do 11 m)."
			b.pressed.connect(main.start_placing.bind(main.WTOWER_MODE))
		elif k == -14:
			b.text = "Podnieś mur\npalisada → kamień → blanki"
			b.tooltip_text = "Kliknij na odcinek muru, żeby go wzmocnić."
			b.pressed.connect(main.start_placing.bind(main.WUP_MODE))
		elif k == -15:
			b.text = "Napraw mury\npół kosztu"
			b.tooltip_text = "Naprawia uszkodzone i wyłamane odcinki."
			b.pressed.connect(func(): main.notify("Naprawiono odcinków: %d." % main.walls.repair_all()))
		elif k == -4:
			b.text = "Katapulta\n4 deski, 2 kamień"
			b.tooltip_text = "Buduje katapultę przy Koszarach. Rozbija budowle z kostek – co straci podparcie, spada."
			b.pressed.connect(func(): main.combat.build_catapult())
		elif not main.unlocked(k):
			var need: String = main.LEVEL_NAMES[main.UNLOCK[k] - 1]
			b.text = "%s\nod poziomu: %s" % [BuildingScript.NAMES[k], need]
			b.tooltip_text = "%s\n\n%s\n\nZablokowane: osada musi osiągnąć poziom „%s” (przycisk z gwiazdką u góry)." % [BuildingScript.NAMES[k], BuildingScript.DESCRIPTIONS[k], need]
			b.disabled = true
			b.modulate = Color(1, 1, 1, 0.55)
		else:
			b.text = "%s\n%s" % [BuildingScript.NAMES[k], _cost_text(k)]
			b.tooltip_text = "%s\n\n%s\nKoszt: %s" % [BuildingScript.NAMES[k], BuildingScript.DESCRIPTIONS[k], _cost_text(k)]
			b.pressed.connect(main.start_placing.bind(k))
		build_grid.add_child(b)
		build_buttons[k] = b


# ---------- panel informacji (lewa strona) ----------

func _build_info(root: Control) -> void:
	info_panel = PanelContainer.new()
	info_panel.position = Vector2(12, 128)
	info_panel.custom_minimum_size = Vector2(330, 0)
	info_panel.visible = false
	root.add_child(info_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	info_panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	info_title = _label("", 20, GOLD)
	info_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(info_title)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(hide_info)
	head.add_child(close)
	info_body = _label("", 15)
	info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_body.custom_minimum_size = Vector2(310, 0)
	col.add_child(info_body)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	col.add_child(actions)
	assign_button = Button.new()
	assign_button.text = "Przydziel najlepszego"
	assign_button.tooltip_text = "Zamienia pracownika na mieszkańca z najwyższą cechą potrzebną w tej pracy."
	assign_button.focus_mode = Control.FOCUS_NONE
	assign_button.pressed.connect(func():
		if info_target != null and info_target != main.storage:
			if main.assign_best(info_target) == "":
				main.notify("Nikt nie nadaje się lepiej do tej pracy."))
	actions.add_child(assign_button)
	rush_button = Button.new()
	rush_button.text = "Pośpiech!"
	rush_button.tooltip_text = "Natychmiast +1 towar. Ryzyko pożaru albo wypadku – mniejsze, gdy pracownik ma wysoką cechę. Raz na minutę."
	rush_button.focus_mode = Control.FOCUS_NONE
	rush_button.add_theme_color_override("font_color", Color(1.0, 0.8, 0.45))
	rush_button.pressed.connect(func():
		if info_target != null and info_target != main.storage:
			info_target.rush())
	actions.add_child(rush_button)
	demolish_button = Button.new()
	demolish_button.text = "Rozbierz budynek"
	demolish_button.tooltip_text = "Budynek zniknie, pracownicy wrócą do puli wolnych, a połowa materiałów do magazynu."
	demolish_button.focus_mode = Control.FOCUS_NONE
	demolish_button.add_theme_color_override("font_color", Color(1.0, 0.65, 0.5))
	demolish_button.pressed.connect(func():
		if info_target != null and info_target != main.storage:
			main.demolish(info_target)
		hide_info())
	upgrade_button = Button.new()
	upgrade_button.text = "Rozbuduj dom"
	upgrade_button.tooltip_text = "Poziom 2: dom z piętrem (5 osób). Poziom 3: kamienica (8 osób). Władca musi być w pobliżu."
	upgrade_button.focus_mode = Control.FOCUS_NONE
	upgrade_button.add_theme_color_override("font_color", Color(0.75, 0.95, 0.65))
	upgrade_button.pressed.connect(func():
		if info_target == main.storage:
			main.build_warehouse()
		elif info_target != null:
			main.upgrade_house(info_target))
	col.add_child(upgrade_button)
	trade_button = Button.new()
	trade_button.text = "Handluj na targu"
	trade_button.focus_mode = Control.FOCUS_NONE
	trade_button.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	trade_button.pressed.connect(toggle_market)
	col.add_child(trade_button)
	col.add_child(demolish_button)
	_build_market(root)


# ---------- targ: kupno i sprzedaż po zmiennych cenach ----------

func _build_market(root: Control) -> void:
	market_panel = PanelContainer.new()
	_anchor(market_panel, 0.5, 0.5, -250, -230, 250, -230)
	market_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	market_panel.visible = false
	root.add_child(market_panel)
	var col := VBoxContainer.new()
	market_panel.add_child(col)
	col.add_child(_label("Plac targowy – ceny zmieniają się co minutę", 18, GOLD))
	market_box = VBoxContainer.new()
	col.add_child(market_box)
	var close := Button.new()
	close.text = "Zamknij"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle_market)
	col.add_child(close)


func toggle_market() -> void:
	market_panel.visible = not market_panel.visible
	if market_panel.visible:
		_fill_market()


func _fill_market() -> void:
	for c in market_box.get_children():
		c.queue_free()
	var C = main.city
	for g in C.BASE_PRICE:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		market_box.add_child(row)
		var arrow: String = ["▼", "•", "▲"][C.trend.get(g, 0) + 1]
		var l := _label("%s %s (masz %d)" % [arrow, main.GOOD_NAMES[g].capitalize(), main.storage.amount(g)], 15)
		l.custom_minimum_size = Vector2(190, 0)
		row.add_child(l)
		for sell in [true, false]:
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.text = ("Sprzedaj +%d zł" % C.sell_price(g)) if sell else ("Kup −%d zł" % C.buy_price(g))
			b.disabled = (sell and main.storage.amount(g) == 0) or (not sell and main.gold < C.buy_price(g))
			b.pressed.connect(func():
				C.trade(g, sell)
				_fill_market())
			row.add_child(b)


func show_info(target) -> void:
	info_target = target
	info_panel.visible = true
	_update_info()


func hide_info() -> void:
	info_target = null
	info_panel.visible = false


func _update_info() -> void:
	if info_target == null:
		return
	demolish_button.visible = info_target != main.storage
	trade_button.visible = false
	assign_button.visible = false
	rush_button.visible = false
	upgrade_button.visible = false
	upgrade_button.disabled = false
	if info_target == main.storage:
		info_title.text = "Magazyn" if main.storage.built else "Skład pod gołym niebem"
		var lines := ["Tu trafiają wszystkie towary. Tragarze rozwożą je drogami na budowy i do przetwórni.", ""]
		if not main.storage.built:
			lines = ["Na razie towary leżą na deskach pod płachtą. Gdy zbierzesz deski i kamień, postaw tu magazyn z dachem.", ""]
			upgrade_button.visible = true
			upgrade_button.disabled = not main.can_build_warehouse()
			upgrade_button.text = "Zbuduj magazyn (6 desek, 4 kamienie)"
		for g in main.GOOD_NAMES:
			lines.append("%s: %d" % [main.GOOD_NAMES[g].capitalize(), main.storage.amount(g)])
		var inc0 = main.city.incident_at(null)
		if inc0:
			lines.append("")
			lines.append("⚠ %s! Podejdź tu władcą albo zapłać %d złota." % [main.city.INCIDENTS[inc0["kind"]]["name"], main.city.INCIDENTS[inc0["kind"]]["cost"]])
		info_body.text = "\n".join(lines)
		return
	if not is_instance_valid(info_target):
		hide_info()
		return
	var b = info_target
	info_title.text = BuildingScript.NAMES[b.kind]
	var lines2 := [BuildingScript.DESCRIPTIONS[b.kind], "", b.status_text()]
	if not b.done and not BuildingScript.MATERIALS[b.kind].is_empty() and not main.city_mode:
		if not main.logistics.connected(main.storage_flag, b.flag):
			lines2.append("⚠ Brak drogi do magazynu – materiały nie dotrą!")
	var ws: Array = main.workers_of(b)
	var t: int = BuildingScript.TRAIT.get(b.kind, 4)
	if not ws.is_empty():
		lines2.append("Ważna cecha: %s" % ws[0].TRAITS[t])
	for w in ws:
		lines2.append("%s: %s" % [w.title_text(), w.state_name()])
		lines2.append("   %s   zadowolenie %d%%   wydajność %d%%" % [w.stats_text(), int(w.happy), int(w.work_speed() * 100.0)])
	if b.kind == BuildingScript.Kind.HOUSE and b.done:
		lines2.append("Poziom %d/3 – mieszka tu %d osób." % [b.level, main.HOUSE_CAP[b.level - 1]])
		upgrade_button.visible = b.level < 3
		upgrade_button.text = "Rozbuduj do poz. %d (%s)" % [b.level + 1, main.upgrade_cost_text(b)]
	elif b.kind in BuildingScript.UPGRADABLE and b.done:
		lines2.append("Poziom %d/3 – praca ×%.2f%s." % [b.level, b.level_work(), ", dwóch pracowników" if b.level >= 3 else ""])
		upgrade_button.visible = b.level < 3
		upgrade_button.text = "Ulepsz do poz. %d (%s)" % [b.level + 1, main.upgrade_cost_text(b)]
	assign_button.visible = not ws.is_empty()
	rush_button.visible = b.done and BuildingScript.RUSH_OUT.has(b.kind)
	rush_button.disabled = b.rush_cd > 0.0
	rush_button.text = "Pośpiech!" if b.rush_cd <= 0.0 else "Pośpiech (%d s)" % int(b.rush_cd)
	if b.done and BuildingScript.RECIPES.has(b.kind) and BuildingScript.RECIPES[b.kind].has("in"):
		var r: Dictionary = BuildingScript.RECIPES[b.kind]
		lines2.append("Surowiec na miejscu: %s %d" % [main.GOOD_NAMES[r["in"]], b.stock.get(r["in"], 0)])
	var nb: float = main.city.neighbor_bonus(b)
	if nb > 1.01:
		lines2.append("Sąsiedztwo: +%d%% (takie same budynki obok siebie pracują szybciej)" % int(round((nb - 1.0) * 100.0)))
	var inc = main.city.incident_at(b)
	if inc:
		lines2.append("⚠ %s! Podejdź tu władcą albo zapłać %d złota." % [main.city.INCIDENTS[inc["kind"]]["name"], main.city.INCIDENTS[inc["kind"]]["cost"]])
	trade_button.visible = b.done and b.kind == BuildingScript.Kind.MARKET
	info_body.text = "\n".join(lines2)


# ---------- powiadomienia ----------

func _build_toasts(root: Control) -> void:
	toast_box = VBoxContainer.new()
	_anchor(toast_box, 1.0, 0.0, -372, 70, -12, 70)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_theme_constant_override("separation", 6)
	root.add_child(toast_box)


func toast(text: String, color: Color = TEXT) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(text, 15, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(330, 0)
	p.add_child(l)
	toast_box.add_child(p)
	if toast_box.get_child_count() > 5:
		toast_box.get_child(0).queue_free()
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_interval(4.5)
		tw.tween_property(p, "modulate:a", 0.0, 0.8)
		tw.tween_callback(p.queue_free)


# ---------- pomoc ----------

func _build_help(root: Control) -> void:
	help_panel = PanelContainer.new()
	_anchor(help_panel, 0.5, 0.5, -320, -240, 320, -240)
	help_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help_panel.visible = false
	root.add_child(help_panel)
	var col := VBoxContainer.new()
	help_panel.add_child(col)
	col.add_child(_label("Kostkowe Królestwo – menu i pomoc", 22, GOLD))
	var t := _label("""• Władca: WASD / strzałki – chodzenie, Shift – bieg. Kamera jedzie za władcą.
  Dwa palce na gładziku / środkowy przycisk – rozejrzyj się, C – kamera wraca do władcy. Kółko – zoom, Q / E – obrót.
  X – cios mieczem (wilki i bandyci atakują też władcę), G – drużyna żołnierzy idzie za władcą.
• Budowa: tylko w zasięgu władcy (złoty krąg, 12 m) albo wieży strażniczej. Wybierz budynek na dole i kliknij miejsce.
  Prawy przycisk lub Esc – anuluj. Gdy władca jest daleko od magazynu, rządzi namiestnik (praca –10%).
• Złoto: podatki o świcie i skarby z ruin. Obozowisko wędrowców (na południu): F – werbunek za 5 złota.
• Domy: kliknij dom → „Rozbuduj” (piętro: 5 osób, kamienica: 8 osób).
• Miasto: budynki w granicach są połączone same – towary trafiają do magazynu i na budowy bez dróg.
  Drogi z tragarzami są potrzebne tylko poza granicami.
• Ludzie (jak w Fallout Shelter): każdy ma 5 cech – Siła, Zręczność, Rozum, Urok, Wytrwałość.
  Kliknij budynek → „Przydziel najlepszego”: wydajność zależy od cechy i zadowolenia.
  „Pośpiech!” daje towar od razu, ale grozi pożarem lub wypadkiem.
  Zadowolenie rośnie od chleba, domów, studni i bezpieczeństwa. Zadowolone miasto przyciąga
  przybyszów, a w domach rodzą się dzieci. Niezadowoleni odchodzą.
• Granice: budujesz tylko w granicach (słupki). Wieża je poszerza.
• Chmury: nieodkryty teren. Zwiadowca i wieże go odkrywają.
• Zagrożenia: wilki polują na samotnych mieszkańców z dala od wież i magazynu.
  Bandyci napadają na magazyn. Łucznicy na wieżach strzelają do wrogów.
  Dzwonnica + klawisz B: wszyscy się chowają.
• Wojsko: Kuźnia robi broń (kamień + deska), Koszary szkolą żołnierzy (broń + chleb + wolny mieszkaniec).
  Katapulta rozbija obóz bandytów na wschodzie – zniszcz go, a napady ustaną.
• Pożary: piece i bandyci mogą podpalić budynki, ogień przechodzi na sąsiednie. Studnia w promieniu 9 m gasi pożar.
• Pory roku: zimą zboże nie rośnie, a wilki są śmielsze – zrób zapasy jesienią.
• Ruiny pod chmurami kryją skarby – wyślij zwiadowcę. Zadania (prawy dół) prowadzą krok po kroku.
• Kliknij budynek lub magazyn, żeby zobaczyć szczegóły. Minimapa (lewy dół) – klik przenosi kamerę.
• Spacja – pauza, 1 / 2 / 3 – prędkość gry, F1 – ta pomoc, F5 – zapisz, F9 – wczytaj.""", 16)
	col.add_child(t)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	col.add_child(buttons)
	for sv in [["Zapisz grę (F5)", func(): main.save_game()], ["Wczytaj grę (F9)", func(): main.load_game()], ["Zamknij", toggle_help]]:
		var sb := Button.new()
		sb.text = sv[0]
		sb.custom_minimum_size = Vector2(180, 40)
		sb.focus_mode = Control.FOCUS_NONE
		sb.pressed.connect(sv[1])
		buttons.add_child(sb)
	var grow := HBoxContainer.new()
	grow.add_theme_constant_override("separation", 10)
	col.add_child(grow)
	grow.add_child(_label("Grafika:", 16))
	var gopt := OptionButton.new()
	for nm in main.GFX_NAMES:
		gopt.add_item(nm)
	gopt.selected = main.gfx_quality
	gopt.focus_mode = Control.FOCUS_NONE
	gopt.tooltip_text = "Wysoka – pełne cienie i światło (jak w konceptach). Średnia / Niska – płynniej na słabszym komputerze."
	gopt.item_selected.connect(func(i): main.set_graphics(i))
	grow.add_child(gopt)
	grow.add_child(_label("F3 – licznik klatek (FPS)", 14))
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 14)
	col.add_child(arow)
	var cm := CheckBox.new()
	cm.text = "Muzyka"
	cm.button_pressed = main.music_on
	cm.focus_mode = Control.FOCUS_NONE
	arow.add_child(cm)
	var ce := CheckBox.new()
	ce.text = "Dźwięki"
	ce.button_pressed = main.sound_on
	ce.focus_mode = Control.FOCUS_NONE
	arow.add_child(ce)
	cm.toggled.connect(func(on): main.set_audio(on, ce.button_pressed))
	ce.toggled.connect(func(on): main.set_audio(cm.button_pressed, on))


var fps_label: Label


func toggle_fps() -> void:
	if fps_label == null:
		fps_label = Label.new()
		fps_label.add_theme_font_size_override("font_size", 15)
		fps_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.7))
		fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		fps_label.add_theme_constant_override("outline_size", 5)
		fps_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		fps_label.position = Vector2(-300, 52)
		fps_label.size = Vector2(290, 60)
		fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		help_panel.get_parent().add_child(fps_label)
		fps_label.visible = false
	fps_label.visible = not fps_label.visible
	set_process(fps_label.visible)


func _process(_d: float) -> void:
	if fps_label and fps_label.visible:
		var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		fps_label.text = "%d FPS\n%.1f mln trójkątów, %d wywołań\ngrafika: %s" % [Engine.get_frames_per_second(), tris / 1000000.0, calls, main.GFX_NAMES[main.gfx_quality]]


func toggle_help() -> void:
	help_panel.visible = not help_panel.visible


# ---------- ludzie ----------

func _build_people(root: Control) -> void:
	people_panel = PanelContainer.new()
	_anchor(people_panel, 0.5, 0.5, -360, -300, 360, -300)
	people_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	people_panel.visible = false
	root.add_child(people_panel)
	var col := VBoxContainer.new()
	people_panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var t := _label("Mieszkańcy", 20, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle_people)
	head.add_child(close)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(700, 460)
	col.add_child(sc)
	people_list = RichTextLabel.new()
	people_list.bbcode_enabled = true
	people_list.fit_content = true
	people_list.custom_minimum_size = Vector2(690, 0)
	people_list.add_theme_font_size_override("normal_font_size", 14)
	people_list.add_theme_font_size_override("bold_font_size", 14)
	people_list.add_theme_color_override("default_color", TEXT)
	sc.add_child(people_list)


func _build_level(root: Control) -> void:
	level_panel = PanelContainer.new()
	_anchor(level_panel, 0.5, 0.0, -260, 52, 260, 52)
	level_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	level_panel.custom_minimum_size = Vector2(520, 0)
	level_panel.visible = false
	root.add_child(level_panel)
	var col := VBoxContainer.new()
	level_panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var t := _label("Rozwój osady", 20, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle_level)
	head.add_child(close)
	level_text = RichTextLabel.new()
	level_text.bbcode_enabled = true
	level_text.fit_content = true
	level_text.custom_minimum_size = Vector2(500, 0)
	level_text.add_theme_font_size_override("normal_font_size", 15)
	level_text.add_theme_font_size_override("bold_font_size", 15)
	col.add_child(level_text)


func _bar(c: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(170, 12)
	b.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = c
	fill.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.06, 0.04)
	bg.set_corner_radius_all(3)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b


## Lewy górny róg: władca (zdrowie, doświadczenie) – jak w concept/ui_hud_pc.png. Klik = panel władcy.
func _build_hero(root: Control) -> void:
	hero_hud = PanelContainer.new()
	hero_hud.position = Vector2(12, 52)
	hero_hud.mouse_filter = Control.MOUSE_FILTER_STOP
	hero_hud.tooltip_text = "Władca – kliknij albo I: ekwipunek, przymioty"
	hero_hud.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			toggle_hero())
	root.add_child(hero_hud)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	hero_hud.add_child(col)
	hero_title = _label("", 14, GOLD)
	col.add_child(hero_title)
	hero_hp = _bar(Color(0.80, 0.18, 0.15))
	col.add_child(hero_hp)
	hero_xp = _bar(Color(0.35, 0.70, 0.25))
	hero_xp.custom_minimum_size = Vector2(170, 6)
	col.add_child(hero_xp)
	hero_panel = PanelContainer.new()
	_anchor(hero_panel, 0.5, 0.5, -300, -280, 300, 280)
	hero_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hero_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	hero_panel.visible = false
	root.add_child(hero_panel)
	var pc := VBoxContainer.new()
	hero_panel.add_child(pc)
	var head := HBoxContainer.new()
	pc.add_child(head)
	var t := _label("Władca", 20, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle_hero)
	head.add_child(close)
	hero_text = RichTextLabel.new()
	hero_text.bbcode_enabled = true
	hero_text.fit_content = true
	hero_text.custom_minimum_size = Vector2(580, 0)
	hero_text.add_theme_font_size_override("normal_font_size", 15)
	hero_text.add_theme_font_size_override("bold_font_size", 15)
	pc.add_child(hero_text)
	hero_buttons = VBoxContainer.new()
	pc.add_child(hero_buttons)


func toggle_hero() -> void:
	hero_panel.visible = not hero_panel.visible
	if hero_panel.visible:
		_update_hero_panel()


func _update_hero_panel() -> void:
	var H = main.hero
	var C = main.caves
	var L := []
	L.append("[b]%s[/b] – poziom %d, doświadczenie %d/%d, wiek %d lat" % [H.full_name, H.hero_level, H.xp, H.xp_needed(), int(H.age)])
	L.append("Zdrowie %d/%d   Atak %.1f   Obrona %.1f" % [int(H.hp), int(H.max_hp()), H.attack_power(), H.defense()])
	var st := []
	for i in 5:
		st.append("%s %d" % [H.TRAITS[i], H.total_stat(i)])
	L.append("   ".join(st))
	L.append("")
	L.append("[b]Ekwipunek:[/b]")
	for slot in [["weapon", "Broń"], ["armor", "Zbroja"], ["amulet", "Amulet"]]:
		var id: String = H.equip[slot[0]]
		L.append("   %s: %s" % [slot[1], C.ITEMS[id]["name"] if id != "" else "—"])
	var relics: Array = H.inventory.filter(func(i): return C.ITEMS[i]["slot"] == "relic")
	if not relics.is_empty():
		L.append("   Skarby: " + ", ".join(relics.map(func(i): return C.ITEMS[i]["name"])))
	L.append("")
	L.append("[b]Przymioty:[/b] " + (", ".join(H.traits.map(func(t): return "%s (%s)" % [t, H.TRAIT_LIST[t]])) if not H.traits.is_empty() else "brak – zdobywaj doświadczenie w jaskiniach"))
	var cleared: int = C.caves.filter(func(c): return c["cleared"]).size()
	L.append("")
	L.append("Jaskinie oczyszczone: %d/%d. Insygnia dawnej korony: %d/3." % [cleared, C.caves.size(), C.INSIGNIA.filter(func(i): return H.has_item(i)).size()])
	hero_text.text = "\n".join(L)
	for c in hero_buttons.get_children():
		c.queue_free()
	if not H.trait_offer.is_empty():
		hero_buttons.add_child(_label("Awans! Wybierz przymiot:", 15, GOLD))
		for tr in H.trait_offer:
			var b := Button.new()
			b.text = "%s – %s" % [tr, H.TRAIT_LIST[tr]]
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(func():
				H.pick_trait(tr)
				_update_hero_panel())
			hero_buttons.add_child(b)
	var gear: Array = H.inventory.filter(func(i): return C.ITEMS[i]["slot"] != "relic")
	if not gear.is_empty():
		hero_buttons.add_child(_label("W torbie (kliknij, żeby założyć):", 15, GOLD))
		for id in gear:
			var it: Dictionary = C.ITEMS[id]
			var b2 := Button.new()
			var bonus := []
			if it.has("atk"):
				bonus.append("atak +%d" % it["atk"])
			if it.has("def"):
				bonus.append("obrona +%d" % it["def"])
			if it.has("hp"):
				bonus.append("zdrowie +%d" % it["hp"])
			if it.has("stat"):
				bonus.append("%s +%d" % [H.TRAITS[it["stat"][0]], it["stat"][1]])
			b2.text = "%s (%s)" % [it["name"], ", ".join(bonus)]
			b2.focus_mode = Control.FOCUS_NONE
			b2.pressed.connect(func():
				H.equip_item(id)
				_update_hero_panel())
			hero_buttons.add_child(b2)


func toggle_level() -> void:
	level_panel.visible = not level_panel.visible
	if level_panel.visible:
		_update_level()


## Po awansie: odśwież menu budowy (odblokowane budynki) i pokaż panel rozwoju.
func show_level_banner() -> void:
	_fill_menu()
	level_panel.visible = true
	_update_level()


func _update_level() -> void:
	var lv: int = main.settlement_level
	var lines := []
	var path := []
	for i in main.LEVEL_NAMES.size():
		var nm: String = main.LEVEL_NAMES[i]
		if i + 1 < lv:
			path.append("[color=#8fbf6a]%s[/color]" % nm)
		elif i + 1 == lv:
			path.append("[b][color=#f0c860]%s[/color][/b]" % nm)
		else:
			path.append("[color=#9a8f80]%s[/color]" % nm)
	lines.append(" → ".join(path))
	lines.append("")
	lines.append("Poziom [b]%d/6: %s[/b]     Renoma: [b]%d[/b]     Złoto: [b]%d[/b]" % [lv, main.level_name(), main.renown, main.gold])
	if lv < 6:
		lines.append("")
		lines.append("[b]Żeby awansować na „%s”, potrzebujesz:[/b]" % main.LEVEL_NAMES[lv])
		for r in main.level_reqs(lv + 1):
			lines.append(("   [color=#8fdf6a]● gotowe:[/color] %s" if r[1] else "   [color=#ff8a6a]○ brakuje:[/color] %s") % r[0])
		var unl: Array = main.level_unlocks(lv + 1)
		lines.append("")
		lines.append("[b]Nagroda:[/b] renoma +%d, złoto +%d%s" % [main.LEVEL_RENOWN[lv], 20 * (lv + 1), (", nowe budowle: " + ", ".join(unl)) if not unl.is_empty() else ""])
	if main.story.crowned:
		lines.append("")
		lines.append("[b][color=#f0c860]Jesteś Królem Kostkowego Królestwa.[/color][/b]")
	elif main.story.final_on:
		lines.append("")
		lines.append("[b][color=#ff8a6a]Trwa ostatnia bitwa z Czarnym Kręgiem![/color][/b]")
	lines.append("")
	lines.append("[color=#c8b89a]Renoma rośnie za awanse, ruiny, zniszczony obóz bandytów oraz codziennie dzięki kaplicy/kościołowi, ratuszowi i karczmie.[/color]")
	level_text.text = "\n".join(lines)
	if crown_button == null:
		crown_button = Button.new()
		crown_button.text = "Ogłoś się Królem (ostatnia bitwa z Czarnym Kręgiem)"
		crown_button.focus_mode = Control.FOCUS_NONE
		crown_button.add_theme_color_override("font_color", GOLD)
		crown_button.pressed.connect(func():
			main.story.proclaim()
			_update_level())
		level_text.get_parent().add_child(crown_button)
	crown_button.visible = main.story.can_crown()


func toggle_people() -> void:
	people_panel.visible = not people_panel.visible
	_update_people()


func _update_people() -> void:
	if not people_panel.visible:
		return
	var t := "[color=#cfc3ad]Cechy: S Siła, Z Zręczność, R Rozum, U Urok, W Wytrwałość (1–10). [color=#eec873]Złota[/color] = cecha ważna w obecnej pracy.[/color]\n\n"
	t += "[table=8][cell][b]Imię[/b]  [/cell][cell][b]Praca[/b]  [/cell]"
	for k in ["S", "Z", "R", "U", "W"]:
		t += "[cell][b]%s[/b] [/cell]" % k
	t += "[cell][b]Zadowolenie / wydajność[/b][/cell]"
	var all: Array = main.all_villagers() + main.combat.soldiers
	all.sort_custom(func(a, b): return a.happy > b.happy)
	for v in all:
		var job: String = v.get_meta("t", "Tragarz" if v in main.carriers else "Mieszkaniec")
		t += "[cell]%s  [/cell][cell]%s  [/cell]" % [v.full_name, job]
		for i2 in 5:
			var col := "#eec873" if i2 == v.job_trait else "#f8efdc"
			t += "[cell][color=%s]%d[/color]  [/cell]" % [col, v.stats[i2]]
		var hc := "#a8e89a" if v.happy >= 60 else ("#ffd27a" if v.happy >= 35 else "#ff8a6a")
		t += "[cell][color=%s]%d%%[/color] / %d%%[/cell]" % [hc, int(v.happy), int(v.work_speed() * 100.0)]
	t += "[/table]\n\nWolni (bez pracy): %d    Miejsca w domach: %d / %d\n\n[b]Zadowolenie miasta – czynniki:[/b]\n" % [main.free_people, main.population(), main.housing()]
	for r in main.happy_reasons:
		t += "  %s\n" % r
	people_list.text = t


# ---------- zadania ----------

func _build_quests(root: Control) -> void:
	var p := PanelContainer.new()
	_anchor(p, 1.0, 1.0, -262, -150, -12, -150)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(p)
	var col := VBoxContainer.new()
	p.add_child(col)
	col.add_child(_label("Zadanie", 17, GOLD))
	quest_label = _label("", 14)
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_label.custom_minimum_size = Vector2(230, 0)
	col.add_child(quest_label)
	quest_reward = _label("", 13, Color(0.75, 0.95, 0.65))
	quest_reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_reward.custom_minimum_size = Vector2(230, 0)
	col.add_child(quest_reward)


# ---------- minimapa ----------

func _build_minimap(root: Control) -> void:
	var p := PanelContainer.new()
	_anchor(p, 0.0, 1.0, 12, -222, 222, -12)
	root.add_child(p)
	minimap = TextureRect.new()
	minimap.custom_minimum_size = Vector2(192, 192)
	minimap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	minimap.tooltip_text = "Minimapa (128 m wokół kamery): kliknij, żeby tam spojrzeć. M – mapa świata."
	minimap.gui_input.connect(_on_minimap_input)
	p.add_child(minimap)
	# szczegółowy obraz doliny startowej (0,5 m / piksel)
	mm_base = Image.create(128, 128, false, Image.FORMAT_RGB8)
	var cols = main.WorldGen.last_colors
	var w: int = main.WorldGen.W
	for z in 128:
		for x in 128:
			var i := (z * 5) * w + x * 5
			mm_base.set_pixel(x, z, cols[i] if i < cols.size() else Color(0.3, 0.5, 0.2))
	MM = 96
	mm_img = Image.create(MM, MM, false, Image.FORMAT_RGB8)
	mm_tex = ImageTexture.create_from_image(mm_img)
	minimap.texture = mm_tex


const MM_SPAN := 128.0           # metrów na szerokość minimapy
var mm_center := Vector2.ZERO
var mm_tick := 0


func _on_minimap_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var f: Vector2 = ev.position / minimap.size
		var wp := mm_center + (f - Vector2(0.5, 0.5)) * MM_SPAN
		main.rig.position = Vector3(wp.x, 0, wp.y)
		main.rig.free_look = true


## Piksel minimapy dla punktu świata (albo (-1,-1) poza nią).
func mm_xy(p: Vector3) -> Vector2i:
	var f := (Vector2(p.x, p.z) - mm_center) / MM_SPAN + Vector2(0.5, 0.5)
	var x := int(f.x * MM)
	var z := int(f.y * MM)
	if x < 0 or z < 0 or x >= MM or z >= MM:
		return Vector2i(-1, -1)
	return Vector2i(x, z)


func _mm_dot(p: Vector3, c: Color, r: int = 0) -> void:
	var q := mm_xy(p)
	if q.x < 0:
		return
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var x := q.x + dx
			var z := q.y + dz
			if x >= 0 and z >= 0 and x < MM and z < MM:
				mm_img.set_pixel(x, z, c)


func _update_minimap() -> void:
	var T = main.territory
	var W = main.world
	mm_center = Vector2(snappedf(main.rig.position.x, 2.0), snappedf(main.rig.position.z, 2.0))
	var step := MM_SPAN / MM
	var x0 := mm_center.x - MM_SPAN * 0.5
	var z0 := mm_center.y - MM_SPAN * 0.5
	var wm: Image = W.map_img if W else null
	for z in MM:
		var wz := z0 + (z + 0.5) * step
		for x in MM:
			var wx := x0 + (x + 0.5) * step
			var c := Color(0.30, 0.45, 0.20)
			if wx >= 0.0 and wz >= 0.0 and wx < 64.0 and wz < 64.0:
				c = mm_base.get_pixel(int(wx * 2.0), int(wz * 2.0))
			else:
				var k := Vector2i(int(floor(wx / 32.0)), int(floor(wz / 32.0)))
				var th = W.thumbs.get(k) if W else null
				if th != null:
					c = th.get_pixel(clampi(int((wx - k.x * 32.0) / 2.0), 0, 15), clampi(int((wz - k.y * 32.0) / 2.0), 0, 15))
				elif wm != null:
					c = wm.get_pixel(clampi(int((wx + 992.0) / 8.0), 0, 255), clampi(int((wz + 992.0) / 8.0), 0, 255))
			var seen: float = T.seen(Vector3(wx, 0, wz))
			mm_img.set_pixel(x, z, Color(0.88, 0.90, 0.95).lerp(c, seen))
	for r in main.logistics.roads:
		for i in 12:
			_mm_dot(r.point_at(r.length * i / 11.0), Color(0.85, 0.70, 0.45))
	for b in main.buildings:
		_mm_dot(b.position, Color(1.0, 0.4, 0.2) if b.burning else Color(0.45, 0.28, 0.14), 1)
	_mm_dot(main.STORAGE_POS, GOLD, 2)
	if main.camp_found:
		_mm_dot(main.VAGRANT_CAMP, Color(0.85, 0.65, 0.35), 1)
	for v in main.all_villagers():
		_mm_dot(v.position, Color(1, 1, 1))
	for s in main.combat.soldiers:
		_mm_dot(s.position, Color(0.3, 0.5, 1.0))
	for e in main.combat.enemies():
		if T.seen(e.position) > 0.4:
			_mm_dot(e.position, Color(0.9, 0.1, 0.1))
	if main.combat.camp_alive() and T.seen(main.combat.camp_pos) > 0.4:
		_mm_dot(main.combat.camp_pos, Color(0.5, 0.05, 0.05), 2)
	if W:
		for pr in W.provinces:
			var a: Vector2 = pr["anchor"]
			if pr["owner"] == W.Owner.VILLAGE and T.seen(Vector3(a.x, 0, a.y)) > 0.3:
				_mm_dot(Vector3(a.x, 0, a.y), pr["color"], 2)
			elif pr["owner"] == W.Owner.BANDITS and T.seen(Vector3(a.x, 0, a.y)) > 0.3:
				_mm_dot(Vector3(a.x, 0, a.y), Color(0.5, 0.05, 0.05), 2)
	if main.ambush_marker:
		_mm_dot(main.ambush_marker.position, Color(1.0, 0.1, 0.1), 3)
	for cv in main.sim.caravans:
		_mm_dot(cv["node"].position, Color(0.95, 0.90, 0.75), 1)
	if main.hero:
		_mm_dot(main.hero.position, Color(0.25, 0.35, 0.95), 2)
	mm_tex.update(mm_img)


# ---------- mapa świata (M) ----------

var map_panel: PanelContainer
var map_rect: TextureRect
var map_label: Label
var map_tex: ImageTexture


func _build_world_map(root: Control) -> void:
	map_panel = PanelContainer.new()
	_anchor(map_panel, 0.5, 0.5, -330, -350, 330, 350)
	map_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	map_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	map_panel.visible = false
	root.add_child(map_panel)
	var col := VBoxContainer.new()
	map_panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var t := _label("Mapa świata (2 × 2 km)", 20, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle_world_map)
	head.add_child(close)
	map_rect = TextureRect.new()
	map_rect.custom_minimum_size = Vector2(600, 600)
	map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	map_rect.gui_input.connect(_on_map_input)
	col.add_child(map_rect)
	map_label = _label("Najedź na prowincję. Złote = Twoje, kolorowe = wioski, ciemne = bandyci. Chmury = nieodkryte.", 14)
	map_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_label.custom_minimum_size = Vector2(600, 40)
	col.add_child(map_label)


var map_wait := false


func toggle_world_map() -> void:
	map_panel.visible = not map_panel.visible
	if map_panel.visible:
		_update_world_map()


func _update_world_map() -> void:
	var W = main.world
	if W.map_base == null or W.map_task != -1:
		if not W.poll_world_map():
			if W.map_task == -1:
				W.request_world_map()
			map_label.text = "Rysuję mapę świata…"
			map_wait = true
			return
	# kolory prowincji z tej chwili, nie z pierwszego otwarcia mapy
	W.rebake_map_owners()
	map_wait = false
	var img: Image = W.map_img.duplicate()
	var T = main.territory
	var S := img.get_width()
	for z in S:
		for x in S:
			var wp := Vector3(-992.0 + (x + 0.5) * 8.0, 0, -992.0 + (z + 0.5) * 8.0)
			var sn: float = T.seen(wp)
			if sn < 0.5:
				img.set_pixel(x, z, Color(0.80, 0.82, 0.88).lerp(img.get_pixel(x, z), 0.15))
	var dot := func(p: Vector2, c: Color, r: int):
		var cx := int((p.x + 992.0) / 8.0)
		var cz := int((p.y + 992.0) / 8.0)
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if cx + dx >= 0 and cz + dz >= 0 and cx + dx < S and cz + dz < S:
					img.set_pixel(cx + dx, cz + dz, c)
	for pr in W.provinces:
		var a: Vector2 = pr["anchor"]
		if T.seen(Vector3(a.x, 0, a.y)) < 0.3 and pr["owner"] != W.Owner.PLAYER:
			continue
		if pr["owner"] == W.Owner.VILLAGE:
			dot.call(a, pr["color"], 3)
		elif pr["owner"] == W.Owner.BANDITS:
			dot.call(a, Color(0.45, 0.05, 0.05), 3)
	dot.call(Vector2(32, 32), GOLD, 3)
	if main.ambush_marker:
		dot.call(Vector2(main.ambush_marker.position.x, main.ambush_marker.position.z), Color(1.0, 0.1, 0.1), 3)
	for cv in main.sim.caravans:
		dot.call(Vector2(cv["node"].position.x, cv["node"].position.z), Color(0.95, 0.90, 0.75), 1)
	if main.hero:
		dot.call(Vector2(main.hero.position.x, main.hero.position.z), Color(0.25, 0.35, 0.95), 2)
	if map_tex == null:
		map_tex = ImageTexture.create_from_image(img)
	else:
		map_tex.update(img)
	map_rect.texture = map_tex


func _on_map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion or (ev is InputEventMouseButton and ev.pressed):
		var f: Vector2 = ev.position / map_rect.size
		var wp := Vector3(-992.0 + f.x * 2048.0, 0, -992.0 + f.y * 2048.0)
		var W = main.world
		var pr: Dictionary = W.provinces[W.province_at(wp)]
		var seen: bool = main.territory.seen(wp) > 0.4 or pr["owner"] == W.Owner.PLAYER
		var own: String = W.owner_name(pr["owner"]) if seen else "nieodkryta"
		if seen and pr["owner"] == W.Owner.VILLAGE:
			own = "wioska %s (%s)" % [pr["village"], pr["kind"]]
		var dist := Vector2(wp.x, wp.z).distance_to(Vector2(main.hero.position.x, main.hero.position.z))
		map_label.text = "Prowincja %s – %s. Odległość od władcy: %d m (konno ok. %d s)." % [pr["name"] if seen else "???", own, int(dist), int(dist / 4.8)]
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			main.rig.position = wp
			main.rig.free_look = true


# ---------- odświeżanie ----------

func refresh() -> void:
	if map_wait and map_panel.visible and main.world and main.world.poll_world_map():
		_update_world_map()
	for g in good_labels:
		var am: int = main.storage.amount(g)
		good_labels[g].text = "%d" % am
		if g in ["meat", "fish", "ore", "coal", "iron"]:
			good_labels[g].get_parent().visible = am > 0     # nowe towary – widoczne, gdy są w magazynie
	people_label.text = "Ludzie %d/%d (wolni %d, wojsko %d) · jedzenie %d dni" % [main.population(), main.housing(), main.free_people, main.combat.soldiers.size(), main.food_days_left()]
	people_label.tooltip_text = "Zapas chleba, mięsa i ryb starczy na %d pełnych dób (1 porcja na osobę na dobę)." % main.food_days_left()
	explored_label.text = ""
	clock_label.text = main.clock_text()
	gold_label.text = "Złoto %d" % main.gold
	var H = main.hero
	hero_title.text = "%s · poz. %d%s" % [H.full_name.split(" ")[0], H.hero_level, "  ★ wybierz przymiot!" if not H.trait_offer.is_empty() else ""]
	hero_hp.max_value = H.max_hp()
	hero_hp.value = H.hp
	hero_hp.tooltip_text = "Zdrowie %d/%d" % [int(H.hp), int(H.max_hp())]
	hero_xp.max_value = H.xp_needed()
	hero_xp.value = H.xp
	happy_label.text = "Zadow. %d%%" % int(main.happiness)
	happy_label.add_theme_color_override("font_color", Color(0.65, 0.92, 0.55) if main.happiness >= 60 else (Color(1.0, 0.82, 0.45) if main.happiness >= 35 else Color(1.0, 0.5, 0.4)))
	happy_label.tooltip_text = "\n".join(main.happy_reasons)
	_update_people()
	quest_label.text = main.quests.current_text()
	quest_reward.text = main.quests.reward_text()
	mm_tick += 1
	if mm_tick % 4 == 1:
		_update_minimap()
	var warns := []
	if not main.pending_roads.is_empty():
		warns.append("⚠ %d dróg bez tragarza – postaw Dom!" % main.pending_roads.size())
	if main.city_mode and main.hunger_days >= 1:
		warns.append("⚠ Głód – od %d dni nie starcza jedzenia dla wszystkich" % main.hunger_days)
	elif main.city_mode and main.population() > 0 and main.food_days_left() < 2:
		warns.append("⚠ Jedzenia starczy na mniej niż 2 dni")
	var c = main.combat
	if c.alarm:
		warns.append("🔔 ALARM – mieszkańcy w ukryciu (%d s)" % int(c.alarm_t))
	var raiders: int = c.bandits.filter(func(b): return b.state != b.State.GUARD).size()
	if raiders > 0:
		warns.append("⚔ Bandyci w wiosce: %d" % raiders)
	warn_label.text = "\n".join(warns)
	bell_button.visible = c.can_ring()
	bell_button.disabled = c.alarm
	for sb in speed_buttons:
		(sb[1] as Button).add_theme_color_override("font_color", GOLD if sb[0] == main.speed else TEXT)
	for k in build_buttons:
		if k >= 0:
			build_buttons[k].disabled = main.storage.count < BuildingScript.COST[k] or not main.unlocked(k)
	level_button.text = "★ %s" % main.level_name()
	if level_panel.visible:
		_update_level()
	if main.placing == main.WALL_MODE:
		hint_label.text = "MUR: klik – początek, klik – koniec odcinka (do 30 m, w granicach, blisko władcy). Prawy przycisk / Esc – koniec."
	elif main.placing in [main.GATE_MODE, main.WTOWER_MODE, main.WUP_MODE]:
		hint_label.text = "Kliknij na mur. Prawy przycisk / Esc – anuluj."
	elif main.placing == main.ROAD_MODE:
		hint_label.text = "DROGA: klik – flaga początkowa, klik – końcowa (kolejne kliki przedłużają). Prawy przycisk / Esc – koniec."
	elif main.placing == main.RALLY_MODE:
		hint_label.text = "ZBIÓRKA: kliknij miejsce, gdzie ma stanąć wojsko."
	elif main.placing != -1:
		hint_label.text = "Kliknij, żeby postawić: %s. Zielone = można, czerwone = zajęte lub poza granicami. Prawy przycisk / Esc – anuluj." % BuildingScript.NAMES[main.placing]
	elif main.in_cave:
		hint_label.text = "JASKINIA: chodź WASD, władca i drużyna walczą sami. Skrzynie otwierasz, podchodząc. F – kop żyłę rudy / wyjdź (przy palenisku na wejściu)."
	elif main.caves.near_entrance(main.hero.position) != -1:
		var cv: Dictionary = main.caves.caves[main.caves.near_entrance(main.hero.position)]
		hint_label.text = "%s – poziom %d%s. F – wejdź (drużyna: %d wojowników z koszar)." % [cv["name"], cv["level"], " (oczyszczona)" if cv["cleared"] else "", mini(main.combat.soldiers.size(), 4)]
	elif main.hero and main.hero.position.distance_to(main.VAGRANT_CAMP) < 4.0:
		hint_label.text = "OBOZOWISKO WĘDROWCÓW: F – zwerbuj wędrowca za %d złota (czeka %d)." % [main.recruit_cost(), main.vagrants.size()]
	elif main.steward_name != "":
		hint_label.text = "Władca poza osadą – rządzi namiestnik %s (praca –10%%). Wróć, żeby budować i dać premię +10%%. C – kamera do władcy." % main.steward_name
	else:
		hint_label.text = ""
	_update_info()


# ---------- dyplomacja (K) – wg concept/ui_dyplomacja.png ----------

var dip_panel: PanelContainer
var dip_list: VBoxContainer


func _build_diplomacy(root: Control) -> void:
	dip_panel = PanelContainer.new()
	_anchor(dip_panel, 0.5, 0.5, -360, -320, 360, 320)
	dip_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dip_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	dip_panel.visible = false
	root.add_child(dip_panel)
	var col := VBoxContainer.new()
	dip_panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var t := _label("Dyplomacja i handel", 20, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle_diplomacy)
	head.add_child(close)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(700, 560)
	col.add_child(sc)
	dip_list = VBoxContainer.new()
	dip_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dip_list.add_theme_constant_override("separation", 6)
	sc.add_child(dip_list)


func toggle_diplomacy() -> void:
	dip_panel.visible = not dip_panel.visible
	if dip_panel.visible:
		_update_diplomacy()


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		cb.call()
		_update_diplomacy())
	return b


func _update_diplomacy() -> void:
	for c in dip_list.get_children():
		c.queue_free()
	var S = main.sim
	dip_list.add_child(_label("Renoma: %d   Złoto: %d   Karawany w drodze: %d" % [main.renown, main.gold, S.caravans.size()], 15, GOLD))
	var unknown := 0
	for i in S.villages():
		var v: Dictionary = S.village(i)
		if not v["known"]:
			unknown += 1
			continue
		var box := PanelContainer.new()
		dip_list.add_child(box)
		var vb := VBoxContainer.new()
		box.add_child(vb)
		var title := _label("%s – władca %s (%s, %d mieszkańców)" % [v["name"], v["ruler"], v["kind"], v["pop"]], 16, v["color"].lightened(0.35))
		vb.add_child(title)
		var rel := HBoxContainer.new()
		vb.add_child(rel)
		var bar := _bar(Color(0.80, 0.25, 0.20) if v["rel"] < 0 else Color(0.35, 0.70, 0.25))
		bar.min_value = -100
		bar.max_value = 100
		bar.value = v["rel"]
		bar.custom_minimum_size = Vector2(200, 12)
		rel.add_child(bar)
		rel.add_child(_label("  stosunki %d – %s.  Sprzedają: %s, kupują: %s" % [v["rel"], S.rel_name(v["rel"]), main.GOOD_NAMES[v["sells"]], main.GOOD_NAMES[v["buys"]]], 14))
		var acts := HBoxContainer.new()
		vb.add_child(acts)
		acts.add_child(_btn("Prezent (15 złota)", func(): S.gift(i)))
		var trading: bool = S.contracts.any(func(c): return c["v"] == i)
		var why: String = S.can_trade(i)
		var tb := _btn("Szlak handlowy" if not trading else "Handel trwa", func(): S.open_trade(i))
		tb.disabled = trading or why != ""
		tb.tooltip_text = why if why != "" else "Co 3 minuty karawana wiezie ich potrzebny towar i wraca z ich nadwyżką."
		acts.add_child(tb)
		if v["rel"] > -50:
			var wb := _btn("Wypowiedz wojnę", func(): main.war.declare_war(i))
			wb.tooltip_text = "Wioska stanie się wrogiem: możesz wysłać wyprawę wojenną, ale oni mogą zaatakować Twoją osadę. Inne wioski stracą do Ciebie zaufanie."
			acts.add_child(wb)
		else:
			var xb := _btn("Wyprawa wojenna (%d wojska)" % main.combat.soldiers.size(), func(): main.war.start_expedition(i))
			xb.tooltip_text = "Całe wojsko maszeruje na wioskę. Zwycięstwo = prowincja Twoja i trybut. Władca na miejscu daje przewagę."
			acts.add_child(xb)
		if v["rel"] >= 30:
			var mb := _btn("Mariaż / sojusz", func(): main.propose_marriage(i))
			mb.tooltip_text = "Przyjaźń pozwala zaproponować mariaż: dziecko władcy poślubia kogoś z rodu tej wioski (sojusz)."
			acts.add_child(mb)
	if unknown > 0:
		dip_list.add_child(_label("Nieodkryte wioski: %d – jedź władcą przez świat (mapa: M)." % unknown, 14, Color(0.80, 0.75, 0.65)))
	var W = main.world
	var camps := []
	for ci in W.provinces.size():
		var cp: Dictionary = W.provinces[ci]
		if cp["owner"] == W.Owner.BANDITS and main.territory.seen(Vector3(cp["anchor"].x, 0, cp["anchor"].y)) > 0.3:
			camps.append(ci)
	if not camps.is_empty():
		dip_list.add_child(_label("Obozy bandytów (odkryte):", 16, GOLD))
		for ci in camps:
			var row2 := HBoxContainer.new()
			dip_list.add_child(row2)
			row2.add_child(_label("• %s – siła ok. %d  " % [W.provinces[ci]["name"], int(main.war.enemy_power(ci))], 14))
			row2.add_child(_btn("Wyprawa (%d wojska)" % main.combat.soldiers.size(), func(): main.war.start_expedition(ci)))
	for e in main.war.expeditions:
		dip_list.add_child(_label("⚔ Wyprawa na %s: %s za %d s" % [W.provinces[e["target"]]["name"], "dotrze" if e["state"] == 0 else "wróci", int(e["t"])], 14, Color(1.0, 0.8, 0.5)))
	dip_list.add_child(_label("Zadania od władców:", 16, GOLD))
	var any := false
	for qi in S.quests.size():
		var q: Dictionary = S.quests[qi]
		if q["done"]:
			continue
		any = true
		var row := HBoxContainer.new()
		dip_list.add_child(row)
		var l := _label("• %s (nagroda: %d złota)" % [q["text"], q["gold"]], 14)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(520, 0)
		row.add_child(l)
		row.add_child(_btn("Wyślij towar" if q["kind"] == "deliver" else "Zgłoś wykonanie", func(): S.complete_quest(qi)))
	if not any:
		dip_list.add_child(_label("Brak – odkrywaj wioski, a ich władcy przyślą gońców z prośbami.", 14))


# ---------- wydarzenia z decyzją ----------

var ev_panel: PanelContainer
var ev_title: Label
var ev_text: Label
var ev_buttons: VBoxContainer


func _build_event(root: Control) -> void:
	ev_panel = PanelContainer.new()
	_anchor(ev_panel, 0.5, 0.0, -260, 120, 260, 120)
	ev_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ev_panel.custom_minimum_size = Vector2(520, 0)
	ev_panel.visible = false
	root.add_child(ev_panel)
	var col := VBoxContainer.new()
	ev_panel.add_child(col)
	ev_title = _label("", 20, GOLD)
	col.add_child(ev_title)
	ev_text = _label("", 15)
	ev_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ev_text.custom_minimum_size = Vector2(500, 0)
	col.add_child(ev_text)
	ev_buttons = VBoxContainer.new()
	col.add_child(ev_buttons)


func show_event(e: Dictionary) -> void:
	ev_title.text = e["title"]
	ev_text.text = e["text"]
	for c in ev_buttons.get_children():
		c.queue_free()
	for o in e["options"]:
		var b := Button.new()
		b.text = o[0]
		b.focus_mode = Control.FOCUS_NONE
		var code: String = o[1]
		b.pressed.connect(func():
			ev_panel.visible = false
			main.sim.choose(code))
		ev_buttons.add_child(b)
	ev_panel.visible = true


# ---------- ród (T) – wg concept/ui_drzewo_rodu.png ----------

var dyn_panel: PanelContainer
var dyn_box: VBoxContainer


func _build_dynasty(root: Control) -> void:
	dyn_panel = PanelContainer.new()
	_anchor(dyn_panel, 0.5, 0.5, -380, -340, 380, 340)
	dyn_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dyn_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	dyn_panel.visible = false
	root.add_child(dyn_panel)
	var col := VBoxContainer.new()
	dyn_panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var t := _label("Ród z Kostkowa", 20, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle_dynasty)
	head.add_child(close)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(740, 600)
	col.add_child(sc)
	dyn_box = VBoxContainer.new()
	dyn_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dyn_box.add_theme_constant_override("separation", 8)
	sc.add_child(dyn_box)


func toggle_dynasty() -> void:
	dyn_panel.visible = not dyn_panel.visible
	if dyn_panel.visible:
		_update_dynasty()


## Karta osoby z „portretem” z kostek (włosy, twarz, strój).
func _card(p: Dictionary, crown: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(150, 0)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)
	var face := VBoxContainer.new()
	face.add_theme_constant_override("separation", 0)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(face)
	var cols := [Color(0.86, 0.66, 0.24) if crown else Color(0, 0, 0, 0), Color(0.40, 0.23, 0.12), Color(0.93, 0.66, 0.47),
		Color(0.40, 0.23, 0.12) if p["sex"] == "m" and p["age"] >= 16 else Color(0.93, 0.66, 0.47), Color(0.24, 0.29, 0.47) if p["sex"] == "m" else Color(0.55, 0.25, 0.30)]
	for i in cols.size():
		var r := ColorRect.new()
		r.color = cols[i] if p["alive"] else (cols[i] as Color).lerp(Color(0.5, 0.5, 0.5), 0.7)
		r.custom_minimum_size = Vector2(44, 6 if i == 0 else 12)
		face.add_child(r)
	var nm: String = p["name"] + ((" " + p["epithet"]) if p["epithet"] != "" else "")
	var l := _label(nm, 15, GOLD if crown else TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(l)
	var st := []
	for i in 5:
		st.append("%s%d" % [["S", "Z", "R", "U", "W"][i], p["stats"][i]])
	var info := _label("%s, %d lat\n%s" % ["żyje" if p["alive"] else "nie żyje", p["age"], " ".join(st)], 12, Color(0.85, 0.80, 0.70))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(info)
	return card


func _update_dynasty() -> void:
	for c in dyn_box.get_children():
		c.queue_free()
	var D = main.dynasty
	dyn_box.add_child(_label("Rok %d.  Dziedzictwo rodu: %d pkt.  %s" % [D.year(), D.legacy_points, ("Dziedzictwa: " + ", ".join(D.legacies)) if not D.legacies.is_empty() else ""], 15, GOLD))
	# przodkowie
	var anc: Array = D.rulers.filter(func(id): return id != D.ruler).map(func(id): return D.person(id)).filter(func(p): return not p.is_empty())
	if not anc.is_empty():
		dyn_box.add_child(_label("Przodkowie:", 15, GOLD))
		var ar := HBoxContainer.new()
		dyn_box.add_child(ar)
		for a in anc:
			ar.add_child(_card(a, true))
	# władca i małżonek
	dyn_box.add_child(_label("Władca:", 15, GOLD))
	var rr := HBoxContainer.new()
	dyn_box.add_child(rr)
	rr.add_child(_card(D.current(), true))
	var sp: Dictionary = D.spouse()
	if not sp.is_empty():
		var sc := _card(sp, false)
		rr.add_child(sc)
		if sp["village"] != -1:
			rr.add_child(_label("  sojusz z wioską %s" % main.world.provinces[sp["village"]]["name"], 14, Color(0.75, 0.95, 0.65)))
	else:
		var mb := Button.new()
		mb.text = "Ślub z mieszkanką osady"
		mb.tooltip_text = "Szybki ślub bez sojuszu. Mariaż z rodem innej wioski (sojusz, posag) – w Dyplomacji przy przyjaźni."
		mb.focus_mode = Control.FOCUS_NONE
		mb.pressed.connect(func():
			D.marry_local()
			_update_dynasty())
		rr.add_child(mb)
	# dzieci
	var kids: Array = D.children()
	dyn_box.add_child(_label("Dzieci (dziedzic: najstarszy dorosły syn, potem córka):", 15, GOLD))
	if kids.is_empty():
		dyn_box.add_child(_label("Brak – po ślubie co roku może urodzić się dziecko.", 14))
	var kr := HBoxContainer.new()
	dyn_box.add_child(kr)
	for c in kids:
		var vb := VBoxContainer.new()
		kr.add_child(vb)
		vb.add_child(_card(c, false))
		if c["age"] < 16:
			var ob := OptionButton.new()
			ob.focus_mode = Control.FOCUS_NONE
			var opts := ["(bez nauki)", "szkoła", "koszary", "kościół", "stajnia"]
			for o in opts:
				ob.add_item("nauka: " + o)
			ob.selected = maxi(opts.find(c["education"]), 0)
			var cid: int = c["id"]
			ob.item_selected.connect(func(ix): D.set_education(cid, "" if ix == 0 else opts[ix]))
			ob.tooltip_text = "Co rok nauki: szkoła +Rozum, koszary +Siła, kościół/kaplica +Urok, stajnia +Zręczność (budynek musi stać)."
			vb.add_child(ob)
	# dziedzictwo
	if D.legacy_points >= 100:
		dyn_box.add_child(_label("Wybierz dziedzictwo rodu (100 pkt):", 15, GOLD))
		for lg in D.LEGACIES:
			if D.legacies.has(lg):
				continue
			var lb := Button.new()
			lb.text = "%s – %s" % [lg, D.LEGACIES[lg]]
			lb.focus_mode = Control.FOCUS_NONE
			var lname: String = lg
			lb.pressed.connect(func():
				D.pick_legacy(lname)
				_update_dynasty())
			dyn_box.add_child(lb)
	# kronika
	dyn_box.add_child(_label("Kronika rodu:", 15, GOLD))
	var ch: Array = D.chronicle.slice(maxi(0, D.chronicle.size() - 14))
	for e in ch:
		var l := _label("Rok %d: %s" % [e[0], e[1]], 13, Color(0.88, 0.84, 0.74))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(720, 0)
		dyn_box.add_child(l)
