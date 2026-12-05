extends CanvasLayer
## Menu główne (etap E8): nowa gra (ziarno świata, zagrożenie, tempo starzenia), wczytanie, wyjście.

var main: Node
var panel: PanelContainer
var seed_edit: LineEdit
var threat: OptionButton
var aging: OptionButton


func setup(m: Node) -> void:
	main = m
	layer = 20
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	panel = PanelContainer.new()
	panel.theme = main.ui.theme_
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(460, 0)
	panel.position = Vector2(-230, -230)
	root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var t := Label.new()
	t.text = "Kostkowe Królestwo"
	t.add_theme_font_size_override("font_size", 34)
	t.add_theme_color_override("font_color", Color(0.93, 0.78, 0.45))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var sub := Label.new()
	sub.text = "Od trzech osadników do korony przodków"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	var row := HBoxContainer.new()
	col.add_child(row)
	var sl := Label.new()
	sl.text = "Ziarno świata: "
	row.add_child(sl)
	seed_edit = LineEdit.new()
	seed_edit.text = str(main.world_seed)
	seed_edit.custom_minimum_size = Vector2(160, 0)
	seed_edit.tooltip_text = "To samo ziarno = ten sam świat. Zmień, żeby zagrać na innej mapie."
	row.add_child(seed_edit)
	var rnd := Button.new()
	rnd.text = "Losuj"
	rnd.pressed.connect(func(): seed_edit.text = str(randi() % 100000))
	row.add_child(rnd)
	threat = _opt(col, "Zagrożenie: ", ["spokojne", "normalne", "surowe"], 1)
	aging = _opt(col, "Tempo starzenia: ", ["wolne (rok = 8 dni)", "normalne (rok = 4 dni)", "szybkie (rok = 2 dni)"], 1)
	var b1 := _button(col, "Nowa gra")
	b1.pressed.connect(_new_game)
	var b2 := _button(col, "Wczytaj zapisaną grę")
	b2.disabled = not FileAccess.file_exists(main.SAVE_PATH)
	b2.pressed.connect(func():
		visible = false
		main.load_game())
	var b3 := _button(col, "Wyjdź")
	b3.pressed.connect(func(): main.get_tree().quit())


func _opt(col: VBoxContainer, label: String, items: Array, sel: int) -> OptionButton:
	var row := HBoxContainer.new()
	col.add_child(row)
	var l := Label.new()
	l.text = label
	row.add_child(l)
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.selected = sel
	row.add_child(o)
	return o


func _button(col: VBoxContainer, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	col.add_child(b)
	return b


func _new_game() -> void:
	var sd := int(seed_edit.text) if seed_edit.text.is_valid_int() else 2026
	main.threat = [0.6, 1.0, 1.5][threat.selected]
	main.year_days = [8, 4, 2][aging.selected]
	var changed: bool = sd != main.world_seed
	main.settings_static(sd, main.threat, main.year_days)
	if changed:
		main.show_menu = false
		main.get_tree().reload_current_scene()
		return
	visible = false
	main.speed = 1
