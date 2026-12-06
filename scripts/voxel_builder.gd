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


## Bryły cienia: uproszczona wersja obiektu z kostek po 3 x 3 x 3 (do rzucania cienia).
## Wygląd zostaje ten sam (rysowany jest pełny model), a cień liczy się z ~20× mniejszej siatki.
static var proxies := {}             # ArrayMesh pełnego modelu -> ArrayMesh bryły cienia


static func shadow_proxy(voxels: Dictionary, block := 3) -> ArrayMesh:
	var cnt := {}
	for key in voxels:
		var p: Vector3i = key
		var b := Vector3i(floori(p.x / float(block)), floori(p.y / float(block)), floori(p.z / float(block)))
		cnt[b] = cnt.get(b, 0) + 1
	var need := maxi(1, int(block * block * block * 0.22))
	var occ := {}
	for b in cnt:
		if cnt[b] >= need:
			occ[b] = true
	var md := MeshData.new()
	var bs := Vector3(block, block, block)
	for key in occ:
		var p: Vector3i = key
		for f in 6:
			var d: Vector3i = FACE_DIRS[f]
			if occ.has(p + d):
				continue
			md.quad(Vector3(p * block), FACE_CORNERS[f], Vector3(d), Color(0.5, 0.5, 0.5), bs)
	return md.to_mesh(material())


## Siatka modelu + zapamiętana bryła cienia.
static func build_mesh_with_proxy(voxels: Dictionary) -> ArrayMesh:
	var m := build_mesh(voxels)
	proxies[m] = shadow_proxy(voxels)
	return m


## Do węzła z pełnym modelem dodaje bryłę cienia (pełny model przestaje rzucać cień).
static func attach_proxy(mi: GeometryInstance3D, mesh: Mesh) -> void:
	if not proxies.has(mesh):
		return
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := MeshInstance3D.new()
	sh.mesh = proxies[mesh]
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.add_child(sh)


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


## Górne ściany terenu scalone w prostokąty o tej samej wysokości (kolor z tekstury, alfa 0).
## skip: komórki pominięte (np. dolina w kawałku świata); cell: rozmiar komórki w kostkach.
static func greedy_tops(md: MeshData, nx: int, nz: int, h_at: PackedInt32Array, stride: int, off: int, skip: PackedByteArray, cell: int) -> void:
	var used := PackedByteArray()
	used.resize(nx * nz)
	var mark := Color(1, 1, 1, 0)
	for z in nz:
		for x in nx:
			var i := z * nx + x
			if used[i] == 1 or (skip.size() > 0 and skip[i] == 1):
				continue
			var h := h_at[off + z * stride + x]
			var x2 := x + 1
			while x2 < nx and used[z * nx + x2] == 0 and (skip.size() == 0 or skip[z * nx + x2] == 0) and h_at[off + z * stride + x2] == h:
				x2 += 1
			var z2 := z + 1
			var grow := true
			while z2 < nz and grow:
				for xx in range(x, x2):
					var j := z2 * nx + xx
					if used[j] == 1 or (skip.size() > 0 and skip[j] == 1) or h_at[off + z2 * stride + xx] != h:
						grow = false
						break
				if grow:
					z2 += 1
			for zz in range(z, z2):
				for xx in range(x, x2):
					used[zz * nx + xx] = 1
			md.quad(Vector3(x * cell, h - 1, z * cell), FACE_CORNERS[2], Vector3.UP, mark, Vector3((x2 - x) * cell, 1, (z2 - z) * cell))


## Tekstura kolorów kostek (1 piksel = 1 komórka) do terenu ze scalonymi płatami.
static func cell_texture(colors: PackedColorArray, nx: int, nz: int) -> ImageTexture:
	var img := Image.create(nx, nz, false, Image.FORMAT_RGB8)
	for z in nz:
		for x in nx:
			img.set_pixel(x, z, colors[z * nx + x])
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Materiał terenu z teksturą kolorów (prostokąt w metrach).
static func cell_material(tex: Texture2D, rect: Rect2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = material().shader
	m.set_shader_parameter("cell_tex", tex)
	m.set_shader_parameter("cell_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	m.set_shader_parameter("use_cell", true)
	return m


static func build_heightmap(w: int, d: int, heights: PackedInt32Array, colors: PackedColorArray, area := Rect2i(), mat: Material = null) -> ArrayMesh:
	var md := MeshData.new()
	var side_faces := [0, 1, 4, 5]
	if area.size == Vector2i.ZERO:
		area = Rect2i(0, 0, w, d)
	if mat != null:
		# górne ściany jako scalone płaty (kolor z tekstury); przesunięcie, żeby płaty leżały w obszarze
		var sub := MeshData.new()
		greedy_tops(sub, area.size.x, area.size.y, heights, w, area.position.y * w + area.position.x, PackedByteArray(), 1)
		for vi in sub.verts.size():
			sub.verts[vi] += Vector3(area.position.x, 0, area.position.y) * MeshData.C
		md.verts.append_array(sub.verts)
		md.norms.append_array(sub.norms)
		md.cols.append_array(sub.cols)
		md.idx.append_array(sub.idx)
	for z in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var i := z * w + x
			var h := heights[i]
			var c := colors[i]
			if mat == null:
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
	return md.to_mesh(mat if mat != null else material())
