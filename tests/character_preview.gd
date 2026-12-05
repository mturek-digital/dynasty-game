extends SceneTree
## Podgląd postaci z 4 stron (jak arkusz postaci): godot --path . -s res://tests/character_preview.gd -- plik.png

const WoodcutterScript = preload("res://scripts/woodcutter.gd")
const ForesterScript = preload("res://scripts/forester.gd")

var frame := 0
var out_path := "user://postac.png"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_path = args[0]
	var world := Node3D.new()
	root.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.98, 0.95, 0.90)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 35, 0)
	sun.light_energy = 1.2
	world.add_child(sun)
	var yaws := [180.0, 90.0, 0.0, 215.0]
	for i in 4:
		var v = WoodcutterScript.new() if i < 3 else ForesterScript.new()
		v.position = Vector3(-1.8 + i * 1.2, 0, 0)
		v.rotation_degrees.y = yaws[i]
		world.add_child(v)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.9
	cam.position = Vector3(0, 3.6, 10)
	cam.rotation_degrees.x = -15.0
	world.add_child(cam)
	cam.current = true


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		# pozy: chód, chód z ładunkiem, odpoczynek, praca
		var vs := []
		for c in root.get_child(0).get_children():
			if c.has_method("_animate_walk"):
				vs.append(c)
		for i in vs.size():
			vs[i].walk_phase = 1.2 + i * 0.8
			if i == 1:
				vs[i]._animate_walk(true)
			elif i == 2:
				vs[i]._animate_rest()
			else:
				vs[i]._animate_walk(false)
	if frame == 40:
		root.get_viewport().get_texture().get_image().save_png(out_path)
		return true
	return false
