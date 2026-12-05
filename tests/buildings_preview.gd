extends SceneTree
## Podgląd nowych budynków (gotowych) w świecie: godot --path . -s res://tests/buildings_preview.gd -- plik.png x z zoom

var main: Node
var frame := 0
var out := "user://budynki.png"
var cam := Vector3(9, 0, 12)
var zoom := 12.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 2:
		cam = Vector3(float(a[1]), 0, float(a[2]))
	if a.size() > 3:
		zoom = float(a[3])
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 2:
		while main.storage.count < 20:
			main.simulate(0.1)
		var B = preload("res://scripts/building.gd")
		var plan := [[B.Kind.QUARRY, Vector3(6.0, 0, 11.6)], [B.Kind.WINDMILL, Vector3(16.5, 0, 10.8)],
			[B.Kind.BAKERY, Vector3(10.6, 0, 10.0)], [B.Kind.FORESTER_HUT, Vector3(2.0, 0, 19.5)],
			[B.Kind.FARM, Vector3(4.2, 0, 26.8)]]
		for p in plan:
			var b = main.place_building(p[0], p[1])
			if b == null:
				print("NIE MOŻNA: ", B.NAMES[p[0]], " ", p[1])
				continue
			b.delivered = B.MATERIALS[p[0]].duplicate()
		var t := 0.0
		while t < 120.0:
			main.simulate(0.1)
			t += 0.1
		main.set_process(false)
		main.rig.position = cam
		main.rig.zoom = zoom
		main.rig.cam.size = zoom
		main.rig.set_process(false)
	if frame == 12:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("zapisano ", out)
		return true
	return false
