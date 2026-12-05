extends RefCounted
## Zamienia listę kostek (Vector3i -> Color) na siatkę 3D.
## Rysowane są tylko ściany stykające się z powietrzem.

const CUBE := 0.1 # 1 kostka = 10 cm

const FACE_DIRS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]

const FACE_CORNERS := [
	[Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(1, 0, 1)],
	[Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0), Vector3(0, 0, 0)],
	[Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0)],
	[Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)],
	[Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1), Vector3(0, 0, 1)],
	[Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)],
]

static var _material: ShaderMaterial
static var _glow_material: StandardMaterial3D


class MeshData:
	const C := 0.1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	func quad(origin: Vector3, corners: Array, n: Vector3, c: Color, s: Vector3 = Vector3.ONE) -> void:
		var base := verts.size()
		for corner in corners:
			var cv: Vector3 = corner
			verts.append((origin + cv * s) * C)
			norms.append(n)
			cols.append(c)
		idx.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))

	func to_mesh(mat: Material) -> ArrayMesh:
		var m := ArrayMesh.new()
		if verts.is_empty():
			return m
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(0, mat)
		return m


## Materiał kostek z mgłą wojny (scripts/voxel.gdshader).
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://scripts/voxel.gdshader")
	return _material


## Materiał świecący (okna, latarnie): ciepłe światło, łapie efekt poświaty.
static func glow_material() -> StandardMaterial3D:
	if _glow_material == null:
		_glow_material = StandardMaterial3D.new()
		_glow_material.vertex_color_use_as_albedo = true
		_glow_material.vertex_color_is_srgb = true
		_glow_material.emission_enabled = true
		_glow_material.emission = Color(1.0, 0.72, 0.32)
		_glow_material.emission_energy_multiplier = 2.2
	return _glow_material


## Siatka z dowolnego zbioru kostek (dom, drzewo, kłoda...).
static func build_mesh(voxels: Dictionary, mat: Material = null) -> ArrayMesh:
	var md := MeshData.new()
	for key in voxels:
		var p: Vector3i = key
		var c: Color = voxels[key]
		for f in 6:
			var d: Vector3i = FACE_DIRS[f]
			if voxels.has(p + d):
				continue
			md.quad(Vector3(p), FACE_CORNERS[f], Vector3(d), c)
	return md.to_mesh(mat if mat != null else material())


## Liczy widoczne ściany (do testów).
static func count_faces(voxels: Dictionary) -> int:
	var n := 0
	for key in voxels:
		var p: Vector3i = key
		for d in FACE_DIRS:
			var dd: Vector3i = d
			if not voxels.has(p + dd):
				n += 1
	return n


## Teren jako mapa wysokości: górna ściana każdej kolumny + boki tam, gdzie sąsiad jest niższy.
## Kolor skarpy pod pasem trawy.
static func slope_color(c: Color) -> Color:
	return Color(0.47, 0.34, 0.21) if c.g > c.r + 0.04 else c.darkened(0.22)


static func build_heightmap(w: int, d: int, heights: PackedInt32Array, colors: PackedColorArray, area := Rect2i()) -> ArrayMesh:
	var md := MeshData.new()
	var side_faces := [0, 1, 4, 5]
	if area.size == Vector2i.ZERO:
		area = Rect2i(0, 0, w, d)
	for z in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var i := z * w + x
			var h := heights[i]
			var c := colors[i]
			md.quad(Vector3(x, h - 1, z), FACE_CORNERS[2], Vector3.UP, c)
			for f in side_faces:
				var fi: int = f
				var dir: Vector3i = FACE_DIRS[fi]
				var nx := x + dir.x
				var nz := z + dir.z
				var nh := 0
				var edge := true
				if nx >= 0 and nx < w and nz >= 0 and nz < d:
					nh = heights[nz * w + nx]
					edge = false
				if nh < h:
					if edge and h > 1:
						# brzeg mapy: warstwa ziemi pod darnią
						md.quad(Vector3(x, nh, z), FACE_CORNERS[fi], Vector3(dir), Color(0.45, 0.30, 0.18), Vector3(1, h - 1 - nh, 1))
						md.quad(Vector3(x, h - 1, z), FACE_CORNERS[fi], Vector3(dir), c.darkened(0.12))
					else:
						if h - nh > 1:
							# skarpa: pas trawy na górze, pod nim ziemia (zielone) albo ciemniejsza skała
							var under := Color(0.47, 0.34, 0.21) if c.g > c.r + 0.04 else c.darkened(0.22)
							md.quad(Vector3(x, nh, z), FACE_CORNERS[fi], Vector3(dir), under, Vector3(1, h - 1 - nh, 1))
							md.quad(Vector3(x, h - 1, z), FACE_CORNERS[fi], Vector3(dir), c.darkened(0.12))
						else:
							md.quad(Vector3(x, nh, z), FACE_CORNERS[fi], Vector3(dir), c.darkened(0.12), Vector3(1, h - nh, 1))
	return md.to_mesh(material())
