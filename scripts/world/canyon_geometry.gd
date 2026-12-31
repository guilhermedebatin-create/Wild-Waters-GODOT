@tool
extends RefCounted
## Primitivas usadas pela paisagem do cânion.

static func add_tapered_prism(st: SurfaceTool, center: Vector3, bot_r: float, top_r: float, height: float, sides: int, bot_col: Color, top_col: Color, yaw := 0.0) -> void:
	var half_h := height * 0.5
	var bot_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	for i in range(sides):
		var ang := yaw + (TAU * float(i)) / float(sides)
		var ca := cos(ang)
		var sa := sin(ang)
		bot_pts.append(center + Vector3(ca * bot_r, -half_h, sa * bot_r))
		top_pts.append(center + Vector3(ca * top_r, half_h, sa * top_r))

	for i in range(sides):
		var ni := (i + 1) % sides
		var b0 := bot_pts[i]
		var b1 := bot_pts[ni]
		var t0 := top_pts[i]
		var t1 := top_pts[ni]

		st.set_color(bot_col); st.add_vertex(b0)
		st.set_color(bot_col); st.add_vertex(b1)
		st.set_color(top_col); st.add_vertex(t0)

		st.set_color(bot_col); st.add_vertex(b1)
		st.set_color(top_col); st.add_vertex(t1)
		st.set_color(top_col); st.add_vertex(t0)

		st.set_color(top_col); st.add_vertex(center + Vector3(0.0, half_h, 0.0))
		st.set_color(top_col); st.add_vertex(t0)
		st.set_color(top_col); st.add_vertex(t1)

static func add_sculpted_butte(st: SurfaceTool, base_center: Vector3, bot_r: float, top_r: float, height: float, seed_v: float) -> void:
	var sides: int = 16
	# Perfis escalonados: paredes quase verticais intercaladas com terraços horizontais
	var prof_v: Array[float] = [0.00, 0.26, 0.31, 0.58, 0.64, 0.88, 1.00]
	var prof_r: Array[float] = [1.00, 0.92, 0.74, 0.68, 0.50, 0.45, 0.36]
	var rings: Array[Array] = []

	for k in range(prof_v.size()):
		var v: float = prof_v[k]
		var r_blend: float = lerpf(top_r, bot_r, prof_r[k])
		var pts: Array[Vector3] = []
		for i in range(sides):
			var ang: float = (TAU * float(i)) / float(sides) + seed_v
			var asym: float = 1.0 + sin(ang * 2.0 + seed_v * 1.3) * 0.22
			var cleft: float = pow(maxf(0.0, cos(ang * 3.0 - seed_v * 1.9 + v * 0.6)), 3.0) * 0.28
			var spur: float = sin(ang * 5.0 + seed_v * 2.7) * 0.09
			var r: float = r_blend * (asym - cleft + spur)
			var y_off: float = (sin(ang * 2.0 + seed_v) * 0.65 + cos(ang * 3.0) * 0.35) * v
			var y: float = base_center.y + v * height + y_off
			pts.append(Vector3(base_center.x + cos(ang) * r, y, base_center.z + sin(ang) * r))
		rings.append(pts)

	var tiers: int = prof_v.size() - 1
	for t_i in range(tiers):
		var r0: Array = rings[t_i]
		var r1: Array = rings[t_i + 1]
		var c0: Color = Color(0.68, 0.54, 0.48).lerp(Color(0.88, 0.74, 0.66), float(t_i) / float(tiers))
		var c1: Color = Color(0.68, 0.54, 0.48).lerp(Color(0.92, 0.80, 0.72), float(t_i + 1) / float(tiers))
		for i in range(sides):
			var ni: int = (i + 1) % sides
			st.set_color(c0); st.add_vertex(r0[i])
			st.set_color(c0); st.add_vertex(r0[ni])
			st.set_color(c1); st.add_vertex(r1[i])

			st.set_color(c0); st.add_vertex(r0[ni])
			st.set_color(c1); st.add_vertex(r1[ni])
			st.set_color(c1); st.add_vertex(r1[i])

	var top_ring: Array = rings[tiers]
	var top_center := Vector3(base_center.x, base_center.y + height + 0.45, base_center.z)
	var top_c := Color(0.90, 0.78, 0.68)
	for i in range(sides):
		var ni: int = (i + 1) % sides
		st.set_color(top_c); st.add_vertex(top_center)
		st.set_color(top_c); st.add_vertex(top_ring[i])
		st.set_color(top_c); st.add_vertex(top_ring[ni])
