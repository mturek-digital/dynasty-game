extends SceneTree
const MainScript = preload("res://scripts/main.gd")
## Krótkie nagranie rozgrywki (Movie Maker Godota):
## godot --path . --resolution 1280x720 --fixed-fps 24 --write-movie klatki/k.png -s res://tests/wideo.gd -- <klatki>

var main: Node
var frame := 0
var total := 288
var path := [Vector3(17.5, 0, 28.0), Vector3(16.5, 0, 25.0), Vector3(18.0, 0, 23.0), Vector3(20.5, 0, 22.0)]
var wp := 0


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		total = int(OS.get_cmdline_user_args()[0])
	MainScript.show_menu = false
	MainScript.stream_world = false
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(delta: float) -> bool:
	frame += 1
	if frame == 2:
		var t := 0.0
		while t < 25.0:
			main.simulate(0.05)
			t += 0.05
		main.world.generate_sync(Vector3(32, 0, 20), 70.0)
		main.territory.reveal(Vector3(22, 0, 22), 26.0)
		main.territory.flush()
		main.hero.position = path[0]
		main.rig.follow = null
		main.rig.position = Vector3(16.0, 0, 26.0)
		main.rig.zoom = 7.0
		main.speed = 2
		main.ui.visible = false if main.ui is CanvasItem else main.ui.visible
		for c in main.ui.get_children():
			if c is CanvasItem:
				c.visible = false
	if frame > 2:
		# władca idzie po ścieżce, kamera powoli się oddala
		if wp < path.size():
			var to: Vector3 = path[wp] - main.hero.position
			to.y = 0
			if to.length() < 0.4:
				wp += 1
			else:
				var cam_yaw: float = main.rig.rotation.y
				var d := Vector2(to.x, to.z).normalized().rotated(cam_yaw)
				main.hero.control(delta, d, false, cam_yaw)
		var k := clampf(float(frame) / total, 0.0, 1.0)
		main.rig.zoom = lerpf(7.0, 13.0, k)
		main.rig.position = Vector3(16.0, 0, 26.0).lerp(Vector3(20.0, 0, 21.0), k)
		if frame == total / 2:
			main.ambience.set_weather(main.ambience.Weather.RAIN)
	if frame >= total:
		quit()
	return false
