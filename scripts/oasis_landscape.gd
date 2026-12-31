extends RefCounted
## Geometria decorativa e perfil de margem do Oásis do Cânion.

const Rocks := preload("res://scripts/world/canyon_geometry.gd")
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
	var irregular := 0.74 * sin(9*a + 0.8) + 0.41 * cos(14*a) + 0.23 * sin(21*a)
	return (d + irregular * smoothstep(0, 6, -x)) * Layout.LAKE_SCALE

static func shore_height(x: float, z: float, base: float) -> float:
	# A margem do acampamento mantém suas cotas e colisões.
	var d := coast_distance(x, z)
	var beach := smoothstep(-0.6, 0.7, sin(x*.32 + z*.14) + .42*cos(z*.51))
	var dry := lerpf(1.34, 0.16, smoothstep(-1.5 - beach*4.2, 0.0, d))
	var shelf := lerpf(dry, -5.4, smoothstep(-0.2, 3.8 + beach*1.3, d))
	shelf += 0.75 * smoothstep(5.5, 7.5, -d) * (1.0 - smoothstep(-6,0,x))
	return lerpf(maxf(base, shelf), base, smoothstep(4.2, 6.0, x))

const SHELVES := [
	Vector4(-27.5, 0.5, 3.8, 5.0), Vector4(-25.0, 10.0, 4.2, 3.0),
	Vector4(-17.0, 16.0, 4.0, 2.4), Vector4(-27.0, -11.0, 3.6, 4.0),
	Vector4(-11.5, -17.0, 3.2, 3.0), Vector4(-4.5, -7.5, 2.8, 4.0)
]

static func bed_shelves(x: float, z: float, base: float) -> float:
	# Bancos de arenito submersos em duas cotas, concentrados junto às margens.
	var local := Layout.world_to_lake(Vector2(x, z))
	x = local.x
	z = local.y
	var h := base
	for shelf: Vector4 in SHELVES:
		var p := Vector2((x - shelf.x) / shelf.z, (z - shelf.y) / shelf.w)
		var r := pow(pow(absf(p.x), 3.0) + pow(absf(p.y), 3.0), 0.33333)
		r += sin(x * 1.1 + z * 0.7) * 0.058 + cos(z * 2.2) * 0.032
		var terrace := (1.0 - smoothstep(0.43, 0.54, r)) * 0.55
		terrace += (1.0 - smoothstep(0.83, 0.97, r)) * 0.45
		h = maxf(h, lerpf(base, -0.54 + 0.16 * sin(shelf.x), terrace))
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

static func build(parent: Node3D, terrain: Callable, make_mat: Callable, terrain_mat: Material) -> void:
	var root := Node3D.new()
	root.name = "OasisLandscape"
	parent.add_child(root)
	var sandstone: Material = make_mat.call(Color("d88a56"), Color("d48a72"), 0.18, 0.0, true)
	var red: Material = make_mat.call(Color("cc784b"), Color("bd7568"), 0.18, 0.0, true)
	sandstone.set_shader_parameter("sandstone_wash", 1.0)
	red.set_shader_parameter("sandstone_wash", 1.0)
	var cliffs := _new_surface()
	var towers := _new_surface()
	var rng := RandomNumberGenerator.new()
	rng.seed = 73109
	var center := Vector2(-26.46, 0)
	for i in range(40):
		var a := TAU * i / 40.0
		var outward := Vector2.from_angle(a)
		var tangent := outward.orthogonal()
		var shore := center + outward * 20.0
		while coast_distance(shore.x, shore.y) > 0 and shore.distance_to(center) < 48:
			shore += outward * 0.5
		if shore.x > -2.0 and absf(shore.y) < 24:
			continue
		var gap := smoothstep(-0.7, 0.85, sin(3*a + 1.1))
		var depth := rng.randf_range(6, 10)
		var p := shore + outward * (depth + 4 + gap * 6)
		# Keep the northern spillway and the southern passage open.
		if shore.y < -24 and absf(shore.x + 14.33) < 16:
			p.y = minf(p.y, -53.0)
		if shore.y > 23 and absf(shore.x + 18.66) < 12:
			p.y = maxf(p.y, 47.0)
		var high := rng.randf_range(14, 24) + 8 * cos(5*a) - 4 * sin(3*a)
		var yaw := -a + rng.randf_range(-0.18, 0.18)
		var phase := rng.randf_range(0, TAU)
		Rocks.sandstone(cliffs, Vector3(p.x,-2,p.y), Vector3(depth, high, rng.randf_range(6,10)), yaw, Rocks.WALL, phase)
		if cos(7*a + 0.7) > 0.0 and i != 21 and p.y > -53.0:
			var spur := p - outward * (depth * 0.68) + tangent * 3
			Rocks.sandstone(towers, Vector3(spur.x,-1,spur.y), Vector3(3.6 + sin(3*a), high * rng.randf_range(.42,1.03), 4.6 + cos(6*a)), yaw + .35, Rocks.SPIRE, phase+2)
		if i in [21, 22]:
			continue
		if absf(shore.x + 14.33) < 7 and shore.y < 0 or absf(shore.x + 18.66) < 6 and shore.y > 0:
			continue
		var shelf := shore + outward * (5.0 + gap * 4)
		Rocks.sandstone(towers, Vector3(shelf.x,-1,shelf.y), Vector3(4.1, rng.randf_range(3,7),5), yaw, Rocks.BENCH, phase)
		for j in range(9):
			var q := shelf - outward * rng.randf_range(2.8,4.6) + tangent * rng.randf_range(-4,4)
			var radius := rng.randf_range(.22,1.15)
			var y := float(terrain.call(q.x,q.y))
			if y > .25 and coast_distance(q.x,q.y) < -radius:
				Rocks.sandstone(cliffs, Vector3(q.x,y-radius*.52,q.y), Vector3(radius,radius*1.3,radius*.76), phase+j, Rocks.BENCH, phase+j)
	_add_mesh(root, cliffs, sandstone, "ArenitoEmTerracos")
	_add_mesh(root, towers, red, "Contrafortes")
	var arch := _new_surface()
	_arch(arch, Layout.lake_point(Vector3(-33.0, -0.2, -5.2)))
	_add_mesh(root, arch, sandstone, "ArcoNatural")
	var distant := _new_surface()
	for i in range(28):
		var a := TAU * i / 28.0
		var p := center + Vector2.from_angle(a) * rng.randf_range(90, 134)
		Rocks.sandstone(distant, Vector3(p.x,-3,p.y), Vector3(16,rng.randf_range(16,38),rng.randf_range(14,26)), -a, Rocks.MESA, a*4)
	var far_mat: Material = make_mat.call(Color("94869d"), Color("695a79"), 0.08)
	_add_mesh(root, distant, far_mat, "MesasNoHorizonte")
	root.get_node("MesasNoHorizonte").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vegetation(root, terrain, make_mat)

static func _vegetation(parent: Node3D, terrain: Callable, make_mat: Callable) -> void:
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
	_add_mesh(parent, reeds, make_mat.call(Color(0.49, 0.54, 0.27), Color(0.34, 0.33, 0.46), 0.12), "Juncos")
	_add_mesh(parent, seed_heads, make_mat.call(Color(0.85, 0.69, 0.37), Color(0.38, 0.30, 0.44), 0.12), "Espigas")
