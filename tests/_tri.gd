extends SceneTree
var main
var f := 0
func _initialize() -> void:
	var M = load("res://scripts/main.gd")
	M.show_menu = false
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _count(m: Mesh) -> int:
	if m == null:
		return 0
	var t := 0
	for i in m.get_surface_count():
		var arr = m.surface_get_arrays(i)
		if arr[Mesh.ARRAY_INDEX] != null and arr[Mesh.ARRAY_INDEX].size() > 0:
			t += arr[Mesh.ARRAY_INDEX].size() / 3
		else:
			t += arr[Mesh.ARRAY_VERTEX].size() / 3
	return t
func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		main.world.wait_all()
	if f < 30:
		return false
	main.world.wait_all()
	var cats := {}
	var stack: Array = [main]
	while not stack.is_empty():
		var n = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var t := 0
		if n is MeshInstance3D and n.visible:
			t = _count(n.mesh)
		elif n is MultiMeshInstance3D and n.multimesh:
			t = _count(n.multimesh.mesh) * n.multimesh.instance_count
		if t > 0:
			var p: String = str(n.get_parent().name) if n.get_parent() else "?"
			var key: String = n.get_class() + ":" + (p if not p.begins_with("@") else "anon") + "/" + (str(n.name) if not str(n.name).begins_with("@") else "")
			if n.get_parent() and n.get_parent().get_parent() == main.world:
				key = "WORLD_CHUNK:" + n.get_class() + "/" + (str(n.name) if not str(n.name).begins_with("@") else "")
			cats[key] = cats.get(key, 0) + t
	var keys := cats.keys()
	keys.sort_custom(func(a, b): return cats[a] > cats[b])
	var tot := 0
	for k in keys:
		tot += cats[k]
	print("RAZEM trójkątów: ", tot, "  kawałków świata: ", main.world.chunks.size())
	for k in keys.slice(0, 18):
		print("  ", cats[k], "  ", k)
	quit()
	return true
