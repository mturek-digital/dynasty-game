extends Node3D
## Magazyn: osobny budynek w przekroju. Towary leżą w środku w 6 strefach,
## nad każdą strefą wisi licznik (nazwa + liczba sztuk).

const ZONES := {
	# towar: [róg strefy (lokalnie, m), kolumny X, kolumny Z, odstęp X, odstęp Z, wysokość warstwy, max warstw, obrót Y]
	"log":   [Vector3(-1.95, 0.1, -0.85), 4, 1, 0.42, 0.0, 0.4, 4, 0.0],
	"plank": [Vector3(0.45, 0.1, -1.35), 1, 4, 0.0, 0.26, 0.1, 10, 0.0],
	"stone": [Vector3(-1.9, 0.1, 0.35), 3, 2, 0.36, 0.45, 0.3, 4, 0.0],
	"wheat": [Vector3(-0.55, 0.1, 0.35), 3, 2, 0.32, 0.4, 0.6, 2, 0.0],
	"flour": [Vector3(0.6, 0.1, 0.35), 2, 2, 0.32, 0.4, 0.4, 3, 0.0],
	"bread": [Vector3(1.45, 0.1, 0.35), 2, 3, 0.42, 0.3, 0.2, 4, 0.0],
	"weapon": [Vector3(1.4, 0.1, -1.35), 2, 3, 0.3, 0.22, 0.12, 4, 0.0],
}
const NAMES := {"log": "Kłody", "plank": "Deski", "stone": "Kamień", "wheat": "Zboże", "flour": "Mąka", "bread": "Chleb", "weapon": "Broń",
	"ore": "Ruda", "coal": "Węgiel", "iron": "Żelazo", "meat": "Mięso", "fish": "Ryby"}
## Towary bez własnej strefy na podłodze: liczone na tablicy pod dachem.
const EXTRA := ["ore", "coal", "iron", "meat", "fish"]

var count := 0                      # kłody (zgodność wstecz)
var logs: Array[Node3D] = []
var planks := 0
var plank_nodes: Array = []
var plank_mesh: ArrayMesh
var log_mesh: ArrayMesh
var item_meshes := {}
var goods := {"stone": 0, "wheat": 0, "flour": 0, "bread": 0, "weapon": 0, "ore": 0, "coal": 0, "iron": 0, "meat": 0, "fish": 0}
var good_nodes := {"stone": [], "wheat": [], "flour": [], "bread": [], "weapon": [], "ore": [], "coal": [], "iron": [], "meat": [], "fish": []}
var extra_label: Label3D
var labels := {}


var built := true                 # false = skład pod gołym niebem (start w obozowisku)
var house_nodes: Array = []
var pile_node: MeshInstance3D


func setup(mesh: ArrayMesh, glow: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	var gi := MeshInstance3D.new()
	gi.mesh = glow
	add_child(gi)
	house_nodes = [mi, gi]
	for k in ZONES:
		var lb := Label3D.new()
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.font_size = 44
		lb.outline_size = 12
		lb.pixel_size = 0.006
		lb.modulate = Color(1, 0.97, 0.88)
		lb.outline_modulate = Color(0.18, 0.11, 0.06)
		var z: Array = ZONES[k]
		var corner: Vector3 = z[0]
		lb.position = corner + Vector3(z[3] * (z[1] - 1) * 0.5, 2.9, z[4] * (z[2] - 1) * 0.5)
		add_child(lb)
		labels[k] = lb
	extra_label = Label3D.new()
	extra_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	extra_label.no_depth_test = true
	extra_label.font_size = 40
	extra_label.outline_size = 12
	extra_label.pixel_size = 0.006
	extra_label.modulate = Color(1, 0.92, 0.75)
	extra_label.outline_modulate = Color(0.18, 0.11, 0.06)
	extra_label.position = Vector3(0, 3.6, -0.4)
	add_child(extra_label)
	_refresh()


## Punkt przed wejściem, do którego podchodzą drwale i tragarze.
func drop_point() -> Vector3:
	return position + Vector3(0.9, 0, 2.1)


func amount(kind: String) -> int:
	match kind:
		"log":
			return count
		"plank":
			return planks
	return goods.get(kind, 0)


## Skład pod gołym niebem albo prawdziwy magazyn (po rozbudowie).
func set_built(b: bool, pile_mesh: ArrayMesh = null) -> void:
	built = b
	if pile_mesh and pile_node == null:
		pile_node = MeshInstance3D.new()
		pile_node.mesh = pile_mesh
		add_child(pile_node)
	for n in house_nodes:
		n.visible = b
	if pile_node:
		pile_node.visible = not b


func _refresh() -> void:
	for k in labels:
		labels[k].text = "%s\n%d" % [NAMES[k], amount(k)]
	if extra_label:
		var parts := []
		for k in EXTRA:
			if goods[k] > 0:
				parts.append("%s %d" % [NAMES[k], goods[k]])
		extra_label.text = "  ".join(parts)


## Pozycja i-tej sztuki towaru w strefie (None, gdy strefa wizualnie pełna).
func _slot(kind: String, i: int) -> Variant:
	var z: Array = ZONES[kind]
	var per_layer: int = z[1] * z[2]
	var layer := i / per_layer
	if layer >= z[6]:
		return null
	var r := i % per_layer
	var cx := r % int(z[1])
	var cz := r / int(z[1])
	var corner: Vector3 = z[0]
	return corner + Vector3(cx * z[3], layer * z[5], cz * z[4])


func _place(node: Node3D, kind: String, i: int) -> void:
	var p = _slot(kind, i)
	node.visible = p != null
	if p != null:
		node.position = p
	node.rotation = Vector3(0, ZONES[kind][7], 0)


func add_log(log_node: Node3D) -> void:
	var parent := log_node.get_parent()
	if parent:
		parent.remove_child(log_node)
	add_child(log_node)
	_place(log_node, "log", logs.size())
	logs.append(log_node)
	count += 1
	_refresh()


## Wydaje kłodę z wierzchu stosu (zwraca null, gdy pusto). Kłoda jest odłączona od magazynu.
func take_log() -> Node3D:
	if logs.is_empty():
		return null
	var log_node: Node3D = logs.pop_back()
	remove_child(log_node)
	log_node.visible = true
	count -= 1
	_refresh()
	return log_node


## Towar dowieziony drogą do flagi magazynu.
func receive(item_kind: String) -> void:
	if item_kind == "log":
		var ln := Node3D.new()
		var lmi := MeshInstance3D.new()
		lmi.mesh = log_mesh
		ln.add_child(lmi)
		add_log(ln)
		return
	var mi := MeshInstance3D.new()
	if item_kind == "plank":
		mi.mesh = plank_mesh
		add_child(mi)
		_place(mi, "plank", plank_nodes.size())
		plank_nodes.append(mi)
		planks += 1
	elif goods.has(item_kind) and not ZONES.has(item_kind):
		mi.free()
		goods[item_kind] += 1
	elif goods.has(item_kind):
		mi.mesh = item_meshes.get(item_kind, plank_mesh)
		add_child(mi)
		_place(mi, item_kind, good_nodes[item_kind].size())
		good_nodes[item_kind].append(mi)
		goods[item_kind] += 1
	else:
		mi.free()
	_refresh()


func take_plank() -> bool:
	if planks <= 0:
		return false
	planks -= 1
	plank_nodes.pop_back().queue_free()
	_refresh()
	return true


## Wydaje jedną sztukę towaru (zwraca false, gdy brak).
func take(kind: String) -> bool:
	match kind:
		"log":
			var ln := take_log()
			if ln == null:
				return false
			ln.queue_free()
			return true
		"plank":
			return take_plank()
	if goods.get(kind, 0) <= 0:
		return false
	goods[kind] -= 1
	if not good_nodes[kind].is_empty():
		good_nodes[kind].pop_back().queue_free()
	_refresh()
	return true
