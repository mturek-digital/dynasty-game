extends SceneTree
## Zrzut magazynu w przekroju z towarami: godot --path . -s res://tests/storage_preview.gd -- plik.png

var main: Node
var frame := 0
var out := "user://magazyn.png"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 2:
		var t := 0.0
		while t < 40.0:
			main.simulate(0.1)
			t += 0.1
		var fill := {"log": 9, "plank": 14, "stone": 10, "wheat": 7, "flour": 5, "bread": 9}
		for k in fill:
			for i in fill[k]:
				main.storage.receive(k)
		main.set_process(false)
		main.rig.position = main.storage.position + Vector3(0, 0, 0.3)
		main.rig.zoom = 6.5
		main.rig.cam.size = 6.5
		main.rig.set_process(false)
	if frame == 12:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("zapisano ", out)
		return true
	return false
