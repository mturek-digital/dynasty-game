extends SceneTree
var main
var f := 0
func _initialize() -> void:
	var M = load("res://scripts/main.gd")
	M.stream_world = false
	M.show_menu = false
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	f += 1
	if f < 3:
		return false
	print("start: drwale=", main.woodcutters.size(), " leśn=", main.foresters.size(), " wolni=", main.free_people, " city=", main.city_mode, " kłody=", main.storage.count)
	for i in 3000:
		main.simulate(0.1)
		if i % 300 == 0:
			var s := ""
			for w in main.woodcutters:
				s += " [st=%d %s carry=%s]" % [w.state, str(w.position.snapped(Vector3(0.1,0.1,0.1))), str(w.get("carried") != null)]
			for w in main.woodcutters:
				print("   cel=", w.walk_target, " via=", main.via_bridge(w.position, w.walk_target), " strony ", main.stream_side(w.position), "/", main.stream_side(w.walk_target))
			print("t=", i / 10, " kłody=", main.storage.count, s)
	quit()
	return true
