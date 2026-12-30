extends RefCounted
## Geometria decorativa e perfil de margem do Oásis do Cânion.

const Layout := preload("res://scripts/world_layout.gd")

static func coast_distance(x: float, z: float) -> float:
	var local := Layout.world_to_lake(Vector2(x, z))
	x = local.x
	z = local.y
	var p := Vector2((x + 13.5) / 18.6, z / 22.0)
	var a := atan2(p.y, p.x)
	var edge := 1.0 + 0.095 * sin(a * 3.0 + 0.6) + 0.055 * sin(a * 5.0 - 1.1)
	# Limites seguros para navegação e uma enseada no pé da cachoeira.
	var d := (edge - p.length()) * 18.6
	d = minf(d, x + 32.1)
	d = minf(d, 21.3 - absf(z))
	var inlet := 4.5 - absf(x + 6.5) * 1.15 - absf(z + 20.5) * 0.65
	d = maxf(d, inlet)
	return d * Layout.LAKE_SCALE

static func shore_height(x: float, z: float, base: float) -> float:
	# A margem do acampamento mantém suas cotas e colisões.
	var d := coast_distance(x, z)
	var shelf := lerpf(1.34, -5.4, smoothstep(-1.2, 3.8, d))
	return lerpf(maxf(base, shelf), base, smoothstep(4.2, 6.0, x))

static func bed_shelves(x: float, z: float, base: float) -> float:
	# Bancos de arenito submersos em duas cotas, concentrados junto às margens.
	var local := Layout.world_to_lake(Vector2(x, z))
	x = local.x
	z = local.y
	var h := base
	for shelf in [
		Vector4(-27.5, 0.5, 3.8, 5.0), Vector4(-25.0, 10.0, 4.2, 3.0),
		Vector4(-17.0, 16.0, 4.0, 2.4), Vector4(-27.0, -11.0, 3.6, 4.0),
		Vector4(-11.5, -17.0, 3.2, 3.0), Vector4(-4.5, -7.5, 2.8, 4.0)
	]:
		var p := Vector2((x - shelf.x) / shelf.z, (z - shelf.y) / shelf.w)
		var r := p.length() + sin(x * 1.1 + z * 0.7) * 0.035
		var terrace := (1.0 - smoothstep(0.35, 0.50, r)) * 0.55
		terrace += (1.0 - smoothstep(0.77, 1.05, r)) * 0.45
		h = maxf(h, lerpf(base, -0.65, terrace))
	return h

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

static func _double_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, c, b, a)

static func _add_mesh(parent: Node3D, st: SurfaceTool, material: Material, label: String) -> void:
	st.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = st.commit()
	instance.material_override = material
	parent.add_child(instance)

static func _new_surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func rock_mass(parent: Node3D, base: Vector3, radius: Vector2, height: float, material: Material, seed_value: float) -> void:
	var st := _new_surface()
	var levels := [0.0, 0.30, 0.36, 0.60, 0.65, 0.88, 1.0]
	var widths := [1.0, 0.91, 0.79, 0.73, 0.59, 0.53, 0.34]
	var rings: Array[Array] = []
	for k in range(levels.size()):
		var ring: Array[Vector3] = []
		for i in range(12):
			var a := TAU * float(i) / 12.0
			var r: float = widths[k] * (1.0 + 0.14 * sin(a * 3.0 + seed_value) + 0.07 * cos(a * 5.0 + seed_value))
			var y: float = height * levels[k] + sin(a * 2.0 + seed_value) * levels[k] * 0.35
			ring.append(base + Vector3(cos(a) * radius.x * r, y, sin(a) * radius.y * r))
		rings.append(ring)
	for k in range(levels.size() - 1):
		for i in range(12):
			var n := (i + 1) % 12
			_tri(st, rings[k][i], rings[k][n], rings[k + 1][i])
			_tri(st, rings[k][n], rings[k + 1][n], rings[k + 1][i])
	for i in range(12):
		_tri(st, base + Vector3.UP * (height + 0.2), rings[-1][i], rings[-1][(i + 1) % 12])
	_add_mesh(parent, st, material, "ArenitoDaCachoeira")

static func _arch(st: SurfaceTool, center: Vector3) -> void:
	# Arco natural erodido, com seção irregular e estratos contínuos.
	var front_outer: Array[Vector3] = []
	var front_inner: Array[Vector3] = []
	var back_outer: Array[Vector3] = []
	var back_inner: Array[Vector3] = []
	for i in range(17):
		var t := PI * float(i) / 16.0
		var wobble := sin(t * 5.0 + 0.3) * 0.27 + sin(t * 9.0) * 0.12
		var outer := center + Vector3(0.0, sin(t) * 8.0 + wobble, cos(t) * 5.4)
		var inner := center + Vector3(0.0, sin(t) * 5.3 + wobble * 0.5, cos(t) * 3.4)
		front_outer.append(outer + Vector3(1.4 + sin(t * 3.0) * 0.4, 0, 0))
		front_inner.append(inner + Vector3(1.2, 0, 0))
		back_outer.append(outer - Vector3(1.5, 0, 0))
		back_inner.append(inner - Vector3(1.4, 0, 0))
	for i in range(16):
		for pair in [[front_outer, front_inner], [back_inner, back_outer], [back_outer, front_outer], [front_inner, back_inner]]:
			var a: Array = pair[0]
			var b: Array = pair[1]
			_double_tri(st, a[i], a[i + 1], b[i])
			_double_tri(st, b[i], a[i + 1], b[i + 1])

static func build(parent: Node3D, terrain: Callable, make_mat: Callable, add_butte: Callable, terrain_mat: Material) -> void:
	var root := Node3D.new()
	root.name = "OasisLandscape"
	parent.add_child(root)
	var sandstone: Material = make_mat.call(Color(0.82, 0.55, 0.40), Color(0.38, 0.29, 0.48), 0.14, 0.0, true)
	var cliffs := _new_surface()
	# Aberturas entre maciços deixam o horizonte visível.
	for b in [
		[Vector3(-43, -1, -17), 12.0, 5.8, 14.0, 0.5],
		[Vector3(-44, -1, 5), 12.0, 5.7, 11.0, 1.5],
		[Vector3(-26, -1, -32), 10.0, 5.0, 13.0, 1.9],
		[Vector3(-29, -1, 29), 9.0, 4.2, 10.0, 2.3],
		[Vector3(-12, -1, -33), 5.0, 2.5, 8.5, 2.8]
	]:
		add_butte.call(cliffs, Layout.lake_point(b[0]), b[1] * 1.45, b[2] * 1.45, b[3], b[4])
	for b in [
		[Vector3(-41, -1, -8), 10.0, 4.0, 6.5, 0.8],
		[Vector3(-39, -1, 18), 10.0, 4.0, 6.0, 2.0],
		[Vector3(-18, -1, -34), 8.0, 4.0, 7.0, 3.1],
		[Vector3(-16, -1, 29), 9.0, 4.0, 6.0, 4.3]
	]:
		add_butte.call(cliffs, Layout.lake_point(b[0]), b[1] * 1.35, b[2] * 1.35, b[3], b[4])
	_add_mesh(root, cliffs, sandstone, "ArenitoEmTerracos")
	var arch := _new_surface()
	_arch(arch, Layout.lake_point(Vector3(-33.0, -0.2, -5.2)))
	_add_mesh(root, arch, sandstone, "ArcoNatural")
	for rock in Layout.camp_rocks():
		rock_mass(root, Vector3(rock.x, 0.45, rock.y), Vector2(rock.z, rock.w),
			6.5 + sin(rock.x * 1.7 + rock.y) * 2.0, sandstone, rock.y)
		rock_mass(root, Vector3(rock.x + 1.8, 0.55, rock.y + 1.2),
			Vector2(rock.z * 0.65, rock.w * 0.7), 4.2, sandstone, rock.x)
	for rock in [Vector4(48, -14, 10, 6), Vector4(50, 9, 11, 7), Vector4(68, -18, 15, 9)]:
		rock_mass(root, Vector3(rock.x, 0.5, rock.y), Vector2(rock.z, rock.w),
			8.0 + sin(rock.x) * 2.0, sandstone, rock.y)
	var masonry: Material = make_mat.call(Color(0.74, 0.53, 0.37), Color(0.36, 0.29, 0.46), 0.12, 0.0, false, 3)
	var transforms: Array[Transform3D] = []
	for segment in Layout.camp_wall_segments():
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var delta := b - a
		var count := maxi(1, roundi(delta.length() / 1.55))
		var yaw := -atan2(delta.y, delta.x)
		for tier in range(3):
			for i in range(count):
				var t := (float(i) + 0.5) / float(count)
				var p := a.lerp(b, t)
				var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(delta.length() / float(count) - 0.025, 0.46, 0.72))
				transforms.append(Transform3D(basis, Vector3(p.x, 1.55 + float(tier) * 0.47, p.y)))
	var wall := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = BoxMesh.new()
	batch.instance_count = transforms.size()
	for i in range(transforms.size()):
		batch.set_instance_transform(i, transforms[i])
	wall.name = "MuralhaDeArenito"
	wall.multimesh = batch
	wall.material_override = masonry
	root.add_child(wall)
	var gate := Node3D.new()
	gate.name = "PortaoDePedra"
	root.add_child(gate)
	for side in [-1.0, 1.0]:
		for tier in range(5):
			var block := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(1.55, 0.76, 1.50) * (1.16 if tier == 0 else 1.0)
			block.mesh = box
			block.position = Vector3(28, 1.72 + tier * 0.78, side * 2.8)
			block.rotation.y = sin(float(tier) * 2.1) * 0.045
			block.material_override = masonry
			gate.add_child(block)
	var lintel := MeshInstance3D.new()
	var lintel_mesh := BoxMesh.new()
	lintel_mesh.size = Vector3(1.75, 0.90, 7.0)
	lintel.mesh = lintel_mesh
	lintel.position = Vector3(28, 5.55, 0)
	lintel.material_override = masonry
	gate.add_child(lintel)
	var distant := _new_surface()
	var rng := RandomNumberGenerator.new()
	rng.seed = 73109
	for i in range(18):
		var a := TAU * float(i) / 18.0 + rng.randf_range(-0.10, 0.10)
		var r := rng.randf_range(105.0, 150.0)
		var pos := Vector3(-27.0 + cos(a) * r, 0.5, sin(a) * r)
		add_butte.call(distant, pos, rng.randf_range(13, 23), 7.0, rng.randf_range(9, 22), a)
	var far_mat: Material = make_mat.call(Color(0.70, 0.50, 0.43), Color(0.40, 0.32, 0.50), 0.08, 0.0, true)
	_add_mesh(root, distant, far_mat, "MesasNoHorizonte")
	_vegetation(root, terrain, make_mat)

static func _vegetation(parent: Node3D, terrain: Callable, make_mat: Callable) -> void:
	var trunks := _new_surface()
	var leaves := _new_surface()
	var reeds := _new_surface()
	var seed_heads := _new_surface()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6817
	var spots: Array[Vector3] = []
	for i in range(38):
		var ang := TAU * float(i) / 38.0
		var target := Vector2(-13.5 + cos(ang) * 18.6, sin(ang) * 22.0)
		# Busca uma faixa seca junto à água sem ocupar o acampamento ou os portais.
		for j in range(14):
			var p := Layout.lake_to_world(target.lerp(Vector2(-13.5, 0), float(j - 6) * -0.012))
			if p.x > 0.0 or p.distance_to(Vector2(-9, 17.5)) < 3.5 or p.distance_to(Vector2(-6.5, -19.5)) < 5.0 or p.distance_to(Vector2(-16.2, -12.6)) < 3.0:
				continue
			var y: float = terrain.call(p.x, p.y)
			if y > 0.25 and y < 1.40:
				spots.append(Vector3(p.x, y - 0.06, p.y))
				break
	for i in range(spots.size()):
		var p := spots[i]
		if i % 5 == 0:
			var h := rng.randf_range(2.5, 4.0)
			for k in range(6):
				var t0 := float(k) / 6.0
				var t1 := float(k + 1) / 6.0
				var c0 := p + Vector3(0.45 * t0 * t0, h * t0, 0.18 * t0)
				var c1 := p + Vector3(0.45 * t1 * t1, h * t1, 0.18 * t1)
				for side in range(6):
					var a0 := TAU * float(side) / 6.0
					var a1 := TAU * float(side + 1) / 6.0
					var v0 := c0 + Vector3(cos(a0), 0, sin(a0)) * lerpf(0.19, 0.11, t0)
					var v1 := c0 + Vector3(cos(a1), 0, sin(a1)) * lerpf(0.19, 0.11, t0)
					var v2 := c1 + Vector3(cos(a0), 0, sin(a0)) * lerpf(0.19, 0.11, t1)
					var v3 := c1 + Vector3(cos(a1), 0, sin(a1)) * lerpf(0.19, 0.11, t1)
					_double_tri(trunks, v0, v1, v2)
					_double_tri(trunks, v1, v3, v2)
			var crown := p + Vector3(0.45, h, 0.18)
			for k in range(8):
				var a := TAU * float(k) / 8.0 + rng.randf_range(-0.15, 0.15)
				var dir := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-sin(a), 0, cos(a))
				var mid := crown + dir * 0.85 + Vector3.UP * 0.34
				var tip := crown + dir * rng.randf_range(1.4, 1.9) - Vector3.UP * 0.42
				for edge in [-1.0, 1.0]:
					var wing: Vector3 = mid + side * 0.48 * float(edge) - Vector3.UP * 0.13
					_double_tri(leaves, crown, mid, wing)
					_double_tri(leaves, mid, tip, wing)
		for k in range(18):
			var a := rng.randf_range(0, TAU)
			var base := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.72)
			base.y = float(terrain.call(base.x, base.z)) - 0.04
			var side := Vector3(cos(a + PI / 2.0), 0, sin(a + PI / 2.0)) * 0.045
			var tip := base + Vector3(cos(a) * 0.24, rng.randf_range(0.45, 1.12), sin(a) * 0.24)
			_double_tri(reeds, base - side, base + side, tip)
			if k % 5 == 0:
				var top := tip + Vector3.UP * 0.18
				_double_tri(seed_heads, tip - side * 0.7, tip + side * 0.7, top)
				_double_tri(seed_heads, tip - side * 0.7, top, tip - Vector3.UP * 0.08)
	_add_mesh(parent, trunks, make_mat.call(Color(0.48, 0.32, 0.19), Color(0.34, 0.29, 0.43), 0.12), "Troncos")
	_add_mesh(parent, leaves, make_mat.call(Color(0.43, 0.54, 0.24), Color(0.32, 0.34, 0.48), 0.12), "Palmas")
	_add_mesh(parent, reeds, make_mat.call(Color(0.49, 0.54, 0.27), Color(0.34, 0.33, 0.46), 0.12), "Juncos")
	_add_mesh(parent, seed_heads, make_mat.call(Color(0.85, 0.69, 0.37), Color(0.38, 0.30, 0.44), 0.12), "Espigas")
