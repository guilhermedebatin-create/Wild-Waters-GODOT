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

# Normalized (height, radius) profiles shared by the shoreline and skyline.
const WALL := [Vector2(0,1), Vector2(.17,.94), Vector2(.22,.81), Vector2(.48,.78),
	Vector2(.50,.81), Vector2(.54,.80), Vector2(.57,.68), Vector2(.91,.62),
	Vector2(.94,.65), Vector2(.98,.64), Vector2(1,.58)]
const SPIRE := [Vector2(0,1), Vector2(.25,.79), Vector2(.31,.62), Vector2(.69,.54),
	Vector2(.73,.43), Vector2(.9,.42), Vector2(.93,.49), Vector2(.98,.48), Vector2(1,.39)]
const BENCH := [Vector2(0,1), Vector2(.38,.95), Vector2(.49,.81), Vector2(.88,.8), Vector2(1,.72)]
const MESA := [Vector2(0,1), Vector2(.35,.74), Vector2(.94,.64), Vector2(1,.58)]

static func sandstone(st: SurfaceTool, base: Vector3, size: Vector3, yaw: float, profile: Array, phase: float) -> void:
	var sides := 12 if profile == MESA or size.y < 2 else 28
	var previous := PackedVector3Array()
	var frame := Basis(Vector3.UP, yaw)
	for level: Vector2 in profile:
		var ring := PackedVector3Array()
		for i in range(sides):
			var a := TAU * i / sides
			var axis := Vector2.from_angle(a)
			# Squared shoulders, worn ledges and vertical fissures.
			var radius := pow(pow(absf(axis.x), 4) + pow(absf(axis.y), 4), -0.25)
			radius *= 1.0 + 0.075 * sin(3*a + phase) + 0.04 * cos(7*a - phase)
			radius -= 0.15 * pow(maxf(0, cos(5*a + phase)), 12)
			var h := level.x
			var r := radius * level.y + 0.023 * sin(9*a + 8*h + phase)
			var y := h + h * (0.025 * sin(2*a + phase) + 0.012 * cos(5*a + h))
			ring.append(base + frame * (size * Vector3(axis.x*r, y, axis.y*r)))
		if not previous.is_empty():
			for i in range(sides):
				var j := (i+1) % sides
				for v in [previous[i], previous[j], ring[i], previous[j], ring[j], ring[i]]:
					st.add_vertex(v)
		previous = ring
	for i in range(sides):
		st.add_vertex(base + Vector3.UP * size.y)
		st.add_vertex(previous[i])
		st.add_vertex(previous[(i + 1) % sides])
