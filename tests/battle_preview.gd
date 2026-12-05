extends SceneTree
## Zrzut bitwy o obóz bandytów: godot --path . -s res://tests/battle_preview.gd -- plik.png sekundy

var main: Node
var frame := 0
var out := "user://bitwa.png"
var secs := 20.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 1:
		secs = float(a[1])
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 2:
		var C = main.combat
		C.enabled = false
		main.territory.reveal(C.camp_pos, 12.0)
		var S = preload("res://scripts/soldier.gd")
		var Cat = preload("res://scripts/catapult.gd")
		for i in 8:
			var s = S.new()
			s.combat = C
			s.main = main
			s.position = C.camp_pos + Vector3(-3 + i * 0.6, 0, 9.0)
			C.add_child(s)
			C.soldiers.append(s)
		for i in 2:
			var c = Cat.new()
			c.combat = C
			c.position = C.camp_pos + Vector3(-1.5 + i * 3.0, 0, 11.0)
			C.add_child(c)
			C.catapults.append(c)
		C.set_rally(C.camp_pos + Vector3(0, 0, 5.5))
		var t := 0.0
		while t < secs:
			main.simulate(0.05)
			t += 0.05
		main.set_process(false)
		main.rig.position = C.camp_pos + Vector3(0, 0, 3.5)
		main.rig.zoom = 11.0
		main.rig.cam.size = 11.0
		main.rig.set_process(false)
	if frame == 12:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("zapisano ", out)
		return true
	return false
