extends RefCounted
class_name FishModels3D

const SOBERANO_MODEL := preload("res://assets/models/fish/soberano_sino_afogado.glb")
const SOBERANO_SHADER := preload("res://shaders/wa_fish_legendary.gdshader")

# Modelos 3D procedurais das 27 espécies de Filgaia (portado de Wild/prototype/fish3d.js)
# Atlas 512x512 com 8 faixas verticais de textura pintada à mão em aquarela:
const BAND_SCALES := 0
const BAND_FINS := 1
const BAND_BRASS := 2
const BAND_IRON := 3
const BAND_STONE := 4
const BAND_RUNE := 5
const BAND_EYE := 6
const BAND_BELLY := 7

static var _mesh_cache: Dictionary = {}

static func clear_cache() -> void:
	_mesh_cache.clear()

static func _clamp01(v: float) -> float:
	return clampf(v, 0.0, 1.0)

static func _col(r: float, g: float, b: float) -> Color:
	return Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), 1.0)

static func _to_gd(p: Vector3) -> Vector3:
	# Rotação +90° no eixo Y (det=+1): +X_js (nariz) -> +Z_gd, +Z_js -> -X_gd
	return Vector3(-p.z, p.y, p.x)

static func _band_uv(band: int, u: float, v01: float) -> Vector2:
	var cu: float = 0.04 + _clamp01(u) * 0.92
	var v_base: float = float(band) * 0.125
	var cv: float = v_base + 0.008 + _clamp01(v01) * (0.125 - 0.016)
	return Vector2(cu, cv)

static func _mk_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _tri_norm_js(p0: Vector3, p1: Vector3, p2: Vector3) -> Vector3:
	var n: Vector3 = (p1 - p0).cross(p2 - p0)
	var l: float = n.length()
	return (n / l) if l > 0.00001 else Vector3(0.0, 1.0, 0.0)

static func _push_vert(st: SurfaceTool, p_js: Vector3, n_js: Vector3, uv: Vector2, col: Color, flex: float, em: float) -> void:
	st.set_color(col)
	st.set_normal(_to_gd(n_js))
	st.set_uv(uv)
	st.set_uv2(Vector2(flex, em))
	st.add_vertex(_to_gd(p_js))

static func _push_tri(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2,
	col0: Color, col1: Color, col2: Color,
	flex0: float, flex1: float, flex2: float,
	em: float = 0.0,
	n0: Vector3 = Vector3.ZERO, n1: Vector3 = Vector3.ZERO, n2: Vector3 = Vector3.ZERO,
	use_custom_n: bool = false
) -> void:
	var fn: Vector3 = _tri_norm_js(p0, p1, p2) if not use_custom_n else Vector3.ZERO
	var na: Vector3 = n0 if use_custom_n else fn
	var nb: Vector3 = n1 if use_custom_n else fn
	var nc: Vector3 = n2 if use_custom_n else fn
	# Godot front-face winding é horário (CW): envia p0, p2, p1 para preservar normais externas
	_push_vert(st, p0, na, uv0, col0, flex0, em)
	_push_vert(st, p2, nc, uv2, col2, flex2, em)
	_push_vert(st, p1, nb, uv1, col1, flex1, em)

static func _push_loft(st: SurfaceTool, rings: Array, n_sides: int = 8, smooth: bool = true, nose_len: float = 0.06, tail_cap_len: float = 0.02) -> void:
	if rings.size() < 2:
		return
	# The first loft is the body. Its nose is rigid in the swim shader.
	if not st.has_meta("mouth_anchor"):
		var nose: Dictionary = rings[0]
		st.set_meta("mouth_anchor", _to_gd(Vector3(
			float(nose.get("x", 0.0)) + nose_len + 0.012,
			float(nose.get("cy", 0.0)) - 0.012, float(nose.get("cz", 0.0)))))
	var ring_pts: Array = []
	for ri in range(rings.size()):
		var r: Dictionary = rings[ri]
		var rx: float = float(r.get("x", 0.0))
		var cy: float = float(r.get("cy", 0.0))
		var cz: float = float(r.get("cz", 0.0))
		var ry: float = maxf(0.004, float(r.get("ry", 0.1)))
		var rz: float = maxf(0.004, float(r.get("rz", 0.1)))
		var band: int = int(r.get("band", BAND_SCALES))
		var belly_band: int = int(r.get("belly_band", BAND_BELLY))
		var em_r: float = float(r.get("em", 0.0))
		var flex_r: float = float(r.get("flex", 0.0))
		var top_col: Color = r.get("top", Color(0.5, 0.6, 0.8))
		var side_col: Color = r.get("side", Color(0.85, 0.85, 0.88))
		var belly_col: Color = r.get("belly", Color(0.95, 0.95, 0.95))
		var has_top: bool = r.has("top")
		var has_belly: bool = r.has("belly")
		var u: float = float(ri) / float(rings.size() - 1)
		var pts: Array = []
		for k in range(n_sides):
			var ang: float = (float(k) / float(n_sides)) * TAU
			var sa: float = sin(ang)
			var ca: float = cos(ang)
			var p := Vector3(rx, cy + sa * ry, cz + ca * rz)
			var n_raw := Vector3(0.0, sa / ry, ca / rz)
			var n: Vector3 = n_raw.normalized() if n_raw.length_squared() > 0.0001 else Vector3.UP
			var c: Color = side_col
			var b: int = band
			if sa > 0.28 and has_top:
				c = c.lerp(top_col, _clamp01((sa - 0.28) / 0.62))
			elif sa < -0.25 and has_belly:
				var bt: float = _clamp01((-sa - 0.25) / 0.65)
				c = c.lerp(belly_col, bt)
				if bt > 0.55:
					b = belly_band
			var uv: Vector2 = _band_uv(b, fmod(u * 2.2, 1.0), float(k) / float(n_sides))
			pts.append({"p": p, "n": n, "uv": uv, "col": c, "flex": flex_r, "em": em_r})
		ring_pts.append(pts)

	for ri in range(rings.size() - 1):
		var r0: Array = ring_pts[ri]
		var r1: Array = ring_pts[ri + 1]
		for k in range(n_sides):
			var k2: int = (k + 1) % n_sides
			var v00: Dictionary = r0[k]
			var v01: Dictionary = r0[k2]
			var v10: Dictionary = r1[k]
			var v11: Dictionary = r1[k2]
			var em_tri: float = maxf(float(v00["em"]), float(v10["em"]))
			_push_tri(st, v00["p"], v01["p"], v10["p"], v00["uv"], v01["uv"], v10["uv"], v00["col"], v01["col"], v10["col"], float(v00["flex"]), float(v01["flex"]), float(v10["flex"]), em_tri, v00["n"], v01["n"], v10["n"], smooth)
			_push_tri(st, v01["p"], v11["p"], v10["p"], v01["uv"], v11["uv"], v10["uv"], v01["col"], v11["col"], v10["col"], float(v01["flex"]), float(v11["flex"]), float(v10["flex"]), em_tri, v01["n"], v11["n"], v10["n"], smooth)

	if nose_len > 0.0:
		var fr: Dictionary = rings[0]
		var f_pts: Array = ring_pts[0]
		var c_nose := Vector3(float(fr.get("x", 0.0)) + nose_len, float(fr.get("cy", 0.0)), float(fr.get("cz", 0.0)))
		var uv_cn: Vector2 = _band_uv(int(fr.get("band", BAND_SCALES)), 0.05, 0.5)
		var col_cn: Color = fr.get("side", Color(0.85, 0.85, 0.88))
		var em_fn: float = float(fr.get("em", 0.0))
		for k in range(n_sides):
			var k2: int = (k + 1) % n_sides
			var pa: Dictionary = f_pts[k2]
			var pb: Dictionary = f_pts[k]
			_push_tri(st, c_nose, pa["p"], pb["p"], uv_cn, pa["uv"], pb["uv"], col_cn, pa["col"], pb["col"], 0.0, float(pa["flex"]), float(pb["flex"]), em_fn)

	if tail_cap_len > 0.0:
		var lr: Dictionary = rings[rings.size() - 1]
		var l_pts: Array = ring_pts[ring_pts.size() - 1]
		var c_tail := Vector3(float(lr.get("x", 0.0)) - tail_cap_len, float(lr.get("cy", 0.0)), float(lr.get("cz", 0.0)))
		var uv_ct: Vector2 = _band_uv(int(lr.get("band", BAND_SCALES)), 0.95, 0.5)
		var col_ct: Color = lr.get("side", Color(0.85, 0.85, 0.88))
		var em_tl: float = float(lr.get("em", 0.0))
		var fl_tl: float = float(lr.get("flex", 1.0))
		for k in range(n_sides):
			var k2: int = (k + 1) % n_sides
			var pa: Dictionary = l_pts[k]
			var pb: Dictionary = l_pts[k2]
			_push_tri(st, c_tail, pa["p"], pb["p"], uv_ct, pa["uv"], pb["uv"], col_ct, pa["col"], pb["col"], fl_tl, float(pa["flex"]), float(pb["flex"]), em_tl)

static func _push_fin(
	st: SurfaceTool,
	root0: Vector3, root1: Vector3, tip0: Vector3, tip1: Vector3,
	thick: float, col_root: Color, col_tip: Color,
	band: int = BAND_FINS, em: float = 0.0,
	flex_r0: float = 0.25, flex_r1: float = 0.45, flex_t0: float = 0.40, flex_t1: float = 0.65
) -> void:
	var n_base: Vector3 = _tri_norm_js(root0, root1, tip0)
	var hz: float = thick * 0.5
	var r0l: Vector3 = root0 + n_base * hz
	var r1l: Vector3 = root1 + n_base * hz
	var t0l: Vector3 = tip0 + n_base * (hz * 0.35)
	var t1l: Vector3 = tip1 + n_base * (hz * 0.35)
	var r0r: Vector3 = root0 - n_base * hz
	var r1r: Vector3 = root1 - n_base * hz
	var t0r: Vector3 = tip0 - n_base * (hz * 0.35)
	var t1r: Vector3 = tip1 - n_base * (hz * 0.35)
	var uv_r0: Vector2 = _band_uv(band, 0.1, 0.9)
	var uv_r1: Vector2 = _band_uv(band, 0.9, 0.9)
	var uv_t0: Vector2 = _band_uv(band, 0.2, 0.1)
	var uv_t1: Vector2 = _band_uv(band, 0.8, 0.1)

	_push_tri(st, r0l, r1l, t0l, uv_r0, uv_r1, uv_t0, col_root, col_root, col_tip, flex_r0, flex_r1, flex_t0, em)
	_push_tri(st, r1l, t1l, t0l, uv_r1, uv_t1, uv_t0, col_root, col_tip, col_tip, flex_r1, flex_t1, flex_t0, em)
	_push_tri(st, r1r, r0r, t0r, uv_r1, uv_r0, uv_t0, col_root, col_root, col_tip, flex_r1, flex_r0, flex_t0, em)
	_push_tri(st, t1r, r1r, t0r, uv_t1, uv_r1, uv_t0, col_tip, col_root, col_tip, flex_t1, flex_r1, flex_t0, em)
	_push_tri(st, r0r, r0l, t0l, uv_r0, uv_r0, uv_t0, col_root, col_root, col_tip, flex_r0, flex_r0, flex_t0, em)
	_push_tri(st, r0r, t0l, t0r, uv_r0, uv_t0, uv_t0, col_root, col_tip, col_tip, flex_r0, flex_t0, flex_t0, em)
	_push_tri(st, t0l, t1l, t1r, uv_t0, uv_t1, uv_t1, col_tip, col_tip, col_tip, flex_t0, flex_t1, flex_t1, em)
	_push_tri(st, t0l, t1r, t0r, uv_t0, uv_t1, uv_t0, col_tip, col_tip, col_tip, flex_t0, flex_t1, flex_t0, em)
	_push_tri(st, t1l, r1l, r1r, uv_t1, uv_r1, uv_r1, col_tip, col_root, col_root, flex_t1, flex_r1, flex_r1, em)
	_push_tri(st, t1l, r1r, t1r, uv_t1, uv_r1, uv_t1, col_tip, col_root, col_tip, flex_t1, flex_r1, flex_t1, em)

static func _push_tail_fork(
	st: SurfaceTool,
	x_base: float, cy: float, h_top: float, h_bot: float, x_tip: float, notch_x: float,
	thick: float, col_base: Color, col_tip: Color,
	band: int = BAND_FINS, em: float = 0.0, flex_base: float = 0.72, flex_tip: float = 1.0
) -> void:
	var pb0 := Vector3(x_base, cy + 0.04, 0.0)
	var pb1 := Vector3(x_base, cy - 0.04, 0.0)
	var pn := Vector3(notch_x, cy, 0.0)
	var p_top := Vector3(x_tip, cy + h_top, 0.0)
	var p_bot := Vector3(x_tip, cy - h_bot, 0.0)
	var mid_fl: float = (flex_base + flex_tip) * 0.5
	_push_fin(st, pb0, pn, p_top, Vector3(lerpf(x_base, x_tip, 0.72), cy + h_top * 0.55, 0.0), thick, col_base, col_tip, band, em, flex_base, mid_fl, flex_tip, flex_tip * 0.94)
	_push_fin(st, pn, pb1, Vector3(lerpf(x_base, x_tip, 0.72), cy - h_bot * 0.55, 0.0), p_bot, thick, col_base, col_tip, band, em, mid_fl, flex_base, flex_tip * 0.94, flex_tip)

static func _rot_pt(p: Vector3, rx: float, ry: float, rz: float) -> Vector3:
	var v: Vector3 = p
	if rx != 0.0:
		var cx: float = cos(rx); var sx: float = sin(rx)
		v = Vector3(v.x, v.y * cx - v.z * sx, v.y * sx + v.z * cx)
	if ry != 0.0:
		var cy: float = cos(ry); var sy: float = sin(ry)
		v = Vector3(v.x * cy + v.z * sy, v.y, -v.x * sy + v.z * cy)
	if rz != 0.0:
		var cz: float = cos(rz); var sz: float = sin(rz)
		v = Vector3(v.x * cz - v.y * sz, v.x * sz + v.y * cz, v.z)
	return v

static func _push_box(
	st: SurfaceTool,
	cx: float, cy: float, cz: float,
	sx: float, sy: float, sz: float,
	rx: float, ry: float, rz: float,
	col: Color, band: int = BAND_BRASS, em: float = 0.0, flex_val: float = 0.0
) -> void:
	var hx: float = sx * 0.5
	var hy: float = sy * 0.5
	var hz: float = sz * 0.5
	var norms := [
		Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0, 1, 0),
		Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(-1, 0, 0),
	]
	var face_verts := [
		[Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)],
		[Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz)],
		[Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz)],
		[Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)],
		[Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz)],
		[Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz)],
	]
	var uvs := [
		_band_uv(band, 0.05, 0.92), _band_uv(band, 0.95, 0.92),
		_band_uv(band, 0.95, 0.08), _band_uv(band, 0.05, 0.08),
	]
	var ctr := Vector3(cx, cy, cz)
	for fi in range(6):
		var n: Vector3 = _rot_pt(norms[fi], rx, ry, rz)
		var fv: Array = face_verts[fi]
		var pts: Array[Vector3] = []
		for vi in range(4):
			pts.append(ctr + _rot_pt(fv[vi], rx, ry, rz))
		_push_tri(st, pts[0], pts[1], pts[2], uvs[0], uvs[1], uvs[2], col, col, col, flex_val, flex_val, flex_val, em, n, n, n, true)
		_push_tri(st, pts[0], pts[2], pts[3], uvs[0], uvs[2], uvs[3], col, col, col, flex_val, flex_val, flex_val, em, n, n, n, true)

static func _push_prism(
	st: SurfaceTool,
	cx: float, cy: float, cz: float,
	rx0: float, rz0: float, rx1: float, rz1: float, h: float, sides: int,
	rx: float, ry: float, rz: float,
	col: Color, band: int = BAND_STONE, em: float = 0.0, flex_val: float = 0.0
) -> void:
	var hy: float = h * 0.5
	var ctr := Vector3(cx, cy, cz)
	var bot: Array[Vector3] = []
	var top: Array[Vector3] = []
	for i in range(sides):
		var ang: float = (float(i) / float(sides)) * TAU
		bot.append(ctr + _rot_pt(Vector3(cos(ang) * rx0, -hy, sin(ang) * rz0), rx, ry, rz))
		top.append(ctr + _rot_pt(Vector3(cos(ang) * rx1, hy, sin(ang) * rz1), rx, ry, rz))
	var pb: Vector3 = ctr + _rot_pt(Vector3(0.0, -hy, 0.0), rx, ry, rz)
	var pt: Vector3 = ctr + _rot_pt(Vector3(0.0, hy, 0.0), rx, ry, rz)
	var uvc: Vector2 = _band_uv(band, 0.5, 0.5)
	for i in range(sides):
		var j: int = (i + 1) % sides
		var uv0: Vector2 = _band_uv(band, float(i) / float(sides), 0.9)
		var uv1: Vector2 = _band_uv(band, float(i + 1) / float(sides), 0.9)
		var uv2: Vector2 = _band_uv(band, float(i + 1) / float(sides), 0.1)
		var uv3: Vector2 = _band_uv(band, float(i) / float(sides), 0.1)
		_push_tri(st, bot[j], bot[i], top[i], uv1, uv0, uv3, col, col, col, flex_val, flex_val, flex_val, em)
		_push_tri(st, bot[j], top[i], top[j], uv1, uv3, uv2, col, col, col, flex_val, flex_val, flex_val, em)
		_push_tri(st, pt, top[i], top[j], uvc, uv3, uv2, col, col, col, flex_val, flex_val, flex_val, em)
		_push_tri(st, pb, bot[j], bot[i], uvc, uv1, uv0, col, col, col, flex_val, flex_val, flex_val, em)

static func _push_eyes(st: SurfaceTool, x: float, y: float, z_off: float, r: float, iris_col: Color = Color(1.0, 0.88, 0.38), em: float = 0.0, flex_val: float = 0.02) -> void:
	for s in [-1.0, 1.0]:
		_push_box(st, x, y, s * z_off, r * 1.4, r * 1.4, r * 0.65, 0.0, 0.0, 0.0, iris_col, BAND_EYE, em, flex_val)

static func _add_part(parts_out: Array, st_part: SurfaceTool, kind: String, pivot_js: Vector3, speed: float, amp: float, axis: String = "z", phase: float = 0.0) -> void:
	var p_gd: Vector3 = _to_gd(pivot_js)
	# Desloca mesh local do subpart em torno do pivot antes de commitar
	var mesh_p: ArrayMesh = st_part.commit()
	parts_out.append({
		"mesh": mesh_p,
		"kind": kind,
		"pivot": p_gd,
		"speed": speed,
		"amp": amp,
		"axis": axis,
		"phase": phase,
	})

# ==============================================================================
# CONSTRUTORES INDIVIDUAIS DAS 27 ESPÉCIES
# ==============================================================================
static func _b_lambari(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.42, 0.62, 0.86)
	var side := _col(0.88, 0.94, 0.99)
	var bel := _col(0.97, 0.98, 1.0)
	var fin := _col(0.76, 0.88, 0.98)
	_push_loft(st, [
		{"x": 0.34, "ry": 0.055, "rz": 0.036, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.18, "ry": 0.125, "rz": 0.068, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": 0.00, "ry": 0.135, "rz": 0.072, "flex": 0.25, "top": top, "side": side, "belly": bel},
		{"x": -0.18, "ry": 0.098, "rz": 0.052, "flex": 0.52, "top": top, "side": side, "belly": bel},
		{"x": -0.34, "ry": 0.042, "rz": 0.025, "flex": 0.78, "top": top, "side": side, "belly": bel},
	], 8, true, 0.06, 0.02)
	for s in [-1.0, 1.0]:
		var xs := [0.10, -0.02, -0.14]
		for idx in range(xs.size()):
			_push_box(st, float(xs[idx]), 0.015, s * (0.066 - float(idx) * 0.008), 0.075, 0.048, 0.014, 0.0, s * 0.08, 0.04, Color.WHITE, BAND_SCALES, 0.15, 0.12 + float(idx) * 0.16)
		_push_fin(st, Vector3(0.16, -0.04, s * 0.062), Vector3(0.08, -0.06, s * 0.062), Vector3(0.01, -0.11, s * 0.18), Vector3(-0.05, -0.12, s * 0.16), 0.012, side, fin, BAND_FINS, 0.0, 0.08, 0.16, 0.22, 0.30)
	_push_fin(st, Vector3(0.05, 0.125, 0.0), Vector3(-0.11, 0.095, 0.0), Vector3(-0.04, 0.24, 0.0), Vector3(-0.16, 0.20, 0.0), 0.014, top, fin, BAND_FINS, 0.0, 0.20, 0.44, 0.28, 0.52)
	_push_fin(st, Vector3(-0.10, -0.10, 0.0), Vector3(-0.22, -0.075, 0.0), Vector3(-0.16, -0.19, 0.0), Vector3(-0.25, -0.16, 0.0), 0.012, bel, fin, BAND_FINS, 0.0, 0.36, 0.58, 0.42, 0.65)
	_push_tail_fork(st, -0.34, 0.0, 0.18, 0.18, -0.52, -0.42, 0.016, side, fin, BAND_FINS, 0.0, 0.78, 1.0)
	_push_eyes(st, 0.25, 0.032, 0.054, 0.034, _col(0.95, 0.98, 1.0))

static func _b_riscafio(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.18, 0.68, 0.84)
	var side := _col(0.36, 0.88, 0.94)
	var bel := _col(0.88, 0.96, 0.98)
	var fin := _col(0.98, 0.58, 0.22)
	_push_loft(st, [
		{"x": 0.40, "ry": 0.038, "rz": 0.028, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.22, "ry": 0.088, "rz": 0.054, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": 0.00, "ry": 0.098, "rz": 0.058, "flex": 0.26, "top": top, "side": side, "belly": bel},
		{"x": -0.20, "ry": 0.074, "rz": 0.044, "flex": 0.52, "top": top, "side": side, "belly": bel},
		{"x": -0.38, "ry": 0.034, "rz": 0.022, "flex": 0.78, "top": top, "side": side, "belly": bel},
	], 8, true, 0.08, 0.02)
	_push_box(st, 0.04, 0.096, 0.0, 0.44, 0.024, 0.028, 0.0, 0.0, 0.0, _col(1.0, 0.64, 0.22), BAND_RUNE, 0.48, 0.24)
	_push_fin(st, Vector3(0.12, 0.09, 0.0), Vector3(-0.14, 0.07, 0.0), Vector3(-0.04, 0.29, 0.0), Vector3(-0.24, 0.23, 0.0), 0.014, _col(0.96, 0.52, 0.18), _col(1.0, 0.84, 0.38), BAND_FINS, 0.2, 0.16, 0.46, 0.28, 0.58)
	_push_fin(st, Vector3(-0.12, -0.075, 0.0), Vector3(-0.26, -0.05, 0.0), Vector3(-0.22, -0.17, 0.0), Vector3(-0.31, -0.14, 0.0), 0.012, side, fin, BAND_FINS, 0.0, 0.42, 0.64, 0.50, 0.72)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.18, -0.03, s * 0.048), Vector3(0.10, -0.045, s * 0.048), Vector3(0.02, -0.09, s * 0.16), Vector3(-0.06, -0.10, s * 0.14), 0.011, side, fin, BAND_FINS, 0.0, 0.08, 0.16, 0.22, 0.32)
	_push_tail_fork(st, -0.38, 0.0, 0.17, 0.17, -0.56, -0.45, 0.015, side, fin, BAND_FINS, 0.15, 0.78, 1.0)
	_push_eyes(st, 0.30, 0.025, 0.042, 0.028, _col(1.0, 0.82, 0.36))

static func _b_trout(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.24, 0.52, 0.48)
	var side := _col(0.76, 0.82, 0.85)
	var bel := _col(0.95, 0.90, 0.84)
	var fin := _col(0.88, 0.52, 0.44)
	_push_loft(st, [
		{"x": 0.36, "ry": 0.080, "rz": 0.055, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.18, "ry": 0.152, "rz": 0.094, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": 0.00, "ry": 0.162, "rz": 0.098, "flex": 0.25, "top": top, "side": side, "belly": bel},
		{"x": -0.18, "ry": 0.118, "rz": 0.072, "flex": 0.50, "top": top, "side": side, "belly": bel},
		{"x": -0.35, "ry": 0.062, "rz": 0.036, "flex": 0.76, "top": top, "side": side, "belly": bel},
	], 8, true, 0.065, 0.02)
	for s in [-1.0, 1.0]:
		_push_box(st, 0.21, 0.005, s * 0.082, 0.085, 0.115, 0.022, 0.0, s * 0.22, 0.0, _col(0.90, 0.56, 0.30), BAND_BRASS, 0.0, 0.04)
		_push_box(st, -0.02, 0.018, s * 0.090, 0.38, 0.042, 0.016, 0.0, s * 0.04, 0.0, _col(0.98, 0.54, 0.64), BAND_SCALES, 0.12, 0.22)
		_push_fin(st, Vector3(0.16, -0.06, s * 0.078), Vector3(0.06, -0.08, s * 0.078), Vector3(0.0, -0.13, s * 0.20), Vector3(-0.07, -0.14, s * 0.17), 0.014, _col(0.85, 0.52, 0.38), fin, BAND_FINS, 0.0, 0.08, 0.18, 0.22, 0.32)
	_push_fin(st, Vector3(0.06, 0.15, 0.0), Vector3(-0.11, 0.12, 0.0), Vector3(-0.01, 0.28, 0.0), Vector3(-0.15, 0.24, 0.0), 0.018, top, fin, BAND_FINS, 0.0, 0.22, 0.44, 0.28, 0.52)
	_push_fin(st, Vector3(-0.22, 0.09, 0.0), Vector3(-0.29, 0.07, 0.0), Vector3(-0.26, 0.15, 0.0), Vector3(-0.31, 0.13, 0.0), 0.012, top, fin, BAND_FINS, 0.0, 0.55, 0.68, 0.60, 0.72)
	_push_fin(st, Vector3(-0.35, 0.05, 0.0), Vector3(-0.35, -0.05, 0.0), Vector3(-0.51, 0.16, 0.0), Vector3(-0.51, -0.16, 0.0), 0.020, top, fin, BAND_FINS, 0.0, 0.76, 0.76, 1.0, 1.0)
	_push_eyes(st, 0.29, 0.042, 0.068, 0.036, _col(0.96, 0.78, 0.42))

static func _b_cascudo_campanario(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.46, 0.34, 0.24)
	var side := _col(0.64, 0.48, 0.34)
	var bel := _col(0.80, 0.72, 0.58)
	var br := _col(0.76, 0.56, 0.32)
	_push_loft(st, [
		{"x": 0.35, "cy": -0.02, "ry": 0.068, "rz": 0.115, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.18, "cy": -0.01, "ry": 0.105, "rz": 0.148, "flex": 0.06, "top": top, "side": side, "belly": bel},
		{"x": -0.02, "cy": -0.01, "ry": 0.112, "rz": 0.142, "flex": 0.20, "top": top, "side": side, "belly": bel},
		{"x": -0.20, "cy": -0.01, "ry": 0.088, "rz": 0.102, "flex": 0.46, "top": top, "side": side, "belly": bel},
		{"x": -0.36, "cy": 0.00, "ry": 0.052, "rz": 0.048, "flex": 0.75, "top": top, "side": side, "belly": bel},
	], 8, false, 0.06, 0.02)
	var pxs := [0.14, 0.02, -0.10, -0.22]
	for idx in range(pxs.size()):
		_push_box(st, float(pxs[idx]), 0.102 - float(idx) * 0.012, 0.0, 0.105, 0.042, 0.17 - float(idx) * 0.025, 0.0, 0.0, -0.16, br, BAND_BRASS, 0.0, 0.08 + float(idx) * 0.14)
	for s in [-1.0, 1.0]:
		_push_box(st, 0.37, -0.05, s * 0.08, 0.11, 0.018, 0.018, 0.0, s * 0.45, -0.18, br, BAND_BRASS, 0.0, 0.0)
		_push_fin(st, Vector3(0.16, -0.06, s * 0.12), Vector3(0.02, -0.07, s * 0.12), Vector3(0.04, -0.10, s * 0.28), Vector3(-0.10, -0.11, s * 0.24), 0.022, br, top, BAND_BRASS, 0.0, 0.06, 0.18, 0.18, 0.28)
	_push_fin(st, Vector3(0.02, 0.10, 0.0), Vector3(-0.14, 0.08, 0.0), Vector3(-0.06, 0.24, 0.0), Vector3(-0.19, 0.19, 0.0), 0.020, br, side, BAND_FINS, 0.0, 0.20, 0.42, 0.28, 0.50)
	_push_tail_fork(st, -0.36, 0.0, 0.15, 0.13, -0.52, -0.45, 0.020, br, side, BAND_FINS, 0.0, 0.75, 1.0)
	_push_eyes(st, 0.26, 0.042, 0.088, 0.032, _col(0.92, 0.74, 0.36))

static func _b_tilapia(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.46, 0.54, 0.36)
	var side := _col(0.82, 0.76, 0.56)
	var bel := _col(0.95, 0.90, 0.74)
	var stc := _col(0.84, 0.56, 0.34)
	_push_loft(st, [
		{"x": 0.32, "ry": 0.092, "rz": 0.048, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.16, "ry": 0.195, "rz": 0.076, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": -0.02, "ry": 0.212, "rz": 0.078, "flex": 0.25, "top": top, "side": side, "belly": bel},
		{"x": -0.18, "ry": 0.155, "rz": 0.062, "flex": 0.50, "top": top, "side": side, "belly": bel},
		{"x": -0.33, "ry": 0.075, "rz": 0.034, "flex": 0.76, "top": top, "side": side, "belly": bel},
	], 8, true, 0.055, 0.02)
	for s in [-1.0, 1.0]:
		var bxs := [0.10, -0.01, -0.12]
		for i in range(bxs.size()):
			_push_box(st, float(bxs[i]), 0.01, s * (0.074 - float(i) * 0.007), 0.045, 0.22 - float(i) * 0.03, 0.014, 0.0, 0.0, 0.0, stc, BAND_STONE, 0.0, 0.14 + float(i) * 0.16)
		_push_fin(st, Vector3(0.16, -0.05, s * 0.068), Vector3(0.08, -0.08, s * 0.068), Vector3(0.01, -0.11, s * 0.17), Vector3(-0.05, -0.13, s * 0.15), 0.014, side, stc, BAND_FINS, 0.0, 0.08, 0.16, 0.20, 0.28)
	for i in range(6):
		var rx: float = 0.14 - float(i) * 0.062
		var ry: float = 0.19 - absf(float(i - 2)) * 0.022
		_push_fin(st, Vector3(rx + 0.025, ry, 0.0), Vector3(rx - 0.025, ry - 0.01, 0.0), Vector3(rx + 0.005, ry + 0.10, 0.0), Vector3(rx - 0.02, ry + 0.09, 0.0), 0.014, top, stc, BAND_FINS, 0.0, 0.14 + float(i) * 0.07, 0.18 + float(i) * 0.07, 0.22 + float(i) * 0.07, 0.26 + float(i) * 0.07)
	_push_fin(st, Vector3(-0.08, -0.14, 0.0), Vector3(-0.23, -0.10, 0.0), Vector3(-0.15, -0.24, 0.0), Vector3(-0.26, -0.19, 0.0), 0.014, bel, stc, BAND_FINS, 0.0, 0.35, 0.56, 0.42, 0.65)
	_push_fin(st, Vector3(-0.33, 0.065, 0.0), Vector3(-0.33, -0.065, 0.0), Vector3(-0.49, 0.16, 0.0), Vector3(-0.49, -0.16, 0.0), 0.018, side, stc, BAND_FINS, 0.0, 0.76, 0.76, 1.0, 1.0)
	_push_eyes(st, 0.25, 0.045, 0.056, 0.036, _col(0.95, 0.85, 0.44))

static func _b_bass(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.22, 0.44, 0.24)
	var side := _col(0.46, 0.76, 0.40)
	var bel := _col(0.90, 0.94, 0.82)
	var iron := _col(0.34, 0.46, 0.38)
	_push_loft(st, [
		{"x": 0.34, "ry": 0.095, "rz": 0.062, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.18, "ry": 0.168, "rz": 0.102, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": -0.02, "ry": 0.175, "rz": 0.106, "flex": 0.24, "top": top, "side": side, "belly": bel},
		{"x": -0.20, "ry": 0.125, "rz": 0.075, "flex": 0.50, "top": top, "side": side, "belly": bel},
		{"x": -0.35, "ry": 0.066, "rz": 0.038, "flex": 0.76, "top": top, "side": side, "belly": bel},
	], 8, true, 0.05, 0.02)
	_push_box(st, 0.25, 0.098, 0.0, 0.16, 0.045, 0.135, 0.0, 0.0, -0.25, iron, BAND_IRON, 0.0, 0.02)
	for s in [-1.0, 1.0]:
		_push_box(st, 0.20, 0.01, s * 0.092, 0.09, 0.10, 0.024, 0.0, s * 0.18, 0.0, iron, BAND_IRON, 0.0, 0.04)
		_push_fin(st, Vector3(0.16, -0.06, s * 0.088), Vector3(0.07, -0.08, s * 0.088), Vector3(-0.01, -0.14, s * 0.21), Vector3(-0.08, -0.15, s * 0.18), 0.016, side, top, BAND_FINS, 0.0, 0.08, 0.18, 0.22, 0.32)
	_push_fin(st, Vector3(0.09, 0.16, 0.0), Vector3(-0.04, 0.15, 0.0), Vector3(0.03, 0.28, 0.0), Vector3(-0.04, 0.25, 0.0), 0.018, iron, side, BAND_FINS, 0.0, 0.18, 0.32, 0.22, 0.38)
	_push_fin(st, Vector3(-0.07, 0.14, 0.0), Vector3(-0.20, 0.11, 0.0), Vector3(-0.10, 0.26, 0.0), Vector3(-0.22, 0.21, 0.0), 0.016, top, side, BAND_FINS, 0.0, 0.36, 0.54, 0.42, 0.60)
	_push_tail_fork(st, -0.35, 0.0, 0.17, 0.17, -0.52, -0.45, 0.020, top, side, BAND_FINS, 0.0, 0.76, 1.0)
	_push_eyes(st, 0.28, 0.048, 0.075, 0.038, _col(1.0, 0.62, 0.24))
	var jaw := _mk_st()
	_push_box(jaw, 0.07, -0.002, 0.0, 0.14, 0.042, 0.092, 0.0, 0.0, 0.05, iron, BAND_IRON, 0.0, 0.0)
	_push_box(jaw, 0.12, 0.012, 0.0, 0.04, 0.034, 0.084, 0.0, 0.0, 0.0, _col(0.95, 0.94, 0.86), BAND_BELLY, 0.0, 0.0)
	_add_part(_parts, jaw, "jaw", Vector3(0.27, -0.04, 0.0), 4.5, 0.28)

static func _b_rebitado_usina(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.42, 0.48, 0.38)
	var side := _col(0.62, 0.68, 0.56)
	var bel := _col(0.76, 0.78, 0.70)
	var ir := _col(0.46, 0.52, 0.44)
	_push_loft(st, [
		{"x": 0.32, "ry": 0.105, "rz": 0.085, "flex": 0.00, "top": top, "side": side, "belly": bel, "band": BAND_IRON},
		{"x": 0.16, "ry": 0.162, "rz": 0.118, "flex": 0.08, "top": top, "side": side, "belly": bel, "band": BAND_IRON},
		{"x": -0.02, "ry": 0.158, "rz": 0.114, "flex": 0.24, "top": top, "side": side, "belly": bel, "band": BAND_IRON},
		{"x": -0.18, "ry": 0.120, "rz": 0.086, "flex": 0.48, "top": top, "side": side, "belly": bel, "band": BAND_IRON},
		{"x": -0.34, "ry": 0.064, "rz": 0.044, "flex": 0.75, "top": top, "side": side, "belly": bel, "band": BAND_IRON},
	], 8, false, 0.05, 0.02)
	var rxs := [0.14, 0.03, -0.08, -0.19]
	for idx in range(rxs.size()):
		_push_box(st, float(rxs[idx]), 0.0, 0.0, 0.048, 0.33 - float(idx) * 0.03, 0.245 - float(idx) * 0.022, 0.0, 0.0, 0.0, ir, BAND_IRON, 0.0, 0.08 + float(idx) * 0.14)
	_push_fin(st, Vector3(0.06, 0.16, 0.0), Vector3(-0.14, 0.13, 0.0), Vector3(-0.03, 0.27, 0.0), Vector3(-0.17, 0.23, 0.0), 0.022, ir, _col(0.85, 0.66, 0.32), BAND_BRASS, 0.0, 0.18, 0.42, 0.26, 0.48)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.15, -0.05, s * 0.105), Vector3(0.06, -0.07, s * 0.105), Vector3(0.0, -0.11, s * 0.21), Vector3(-0.06, -0.12, s * 0.19), 0.018, ir, _col(0.78, 0.62, 0.35), BAND_BRASS, 0.0, 0.08, 0.18, 0.20, 0.28)
	_push_fin(st, Vector3(-0.34, 0.06, 0.0), Vector3(-0.34, -0.06, 0.0), Vector3(-0.49, 0.15, 0.0), Vector3(-0.49, -0.15, 0.0), 0.020, ir, _col(0.84, 0.68, 0.36), BAND_BRASS, 0.0, 0.75, 0.75, 1.0, 1.0)
	_push_eyes(st, 0.24, 0.042, 0.095, 0.040, _col(1.0, 0.68, 0.16), 0.75)

static func _b_lascazul(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.14, 0.62, 0.88)
	var side := _col(0.28, 0.88, 1.0)
	var bel := _col(0.74, 0.96, 1.0)
	var cry := _col(0.42, 0.98, 1.0)
	_push_loft(st, [
		{"x": 0.37, "ry": 0.045, "rz": 0.032, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.18, "ry": 0.112, "rz": 0.074, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": 0.00, "ry": 0.118, "rz": 0.078, "flex": 0.26, "top": top, "side": side, "belly": bel},
		{"x": -0.19, "ry": 0.085, "rz": 0.056, "flex": 0.52, "top": top, "side": side, "belly": bel},
		{"x": -0.36, "ry": 0.038, "rz": 0.024, "flex": 0.78, "top": top, "side": side, "belly": bel},
	], 6, false, 0.075, 0.02)
	var shards := [[0.10, 0.11, 0.0, 0.036, 0.14, -0.32], [-0.02, 0.11, 0.02, 0.042, 0.18, -0.45], [-0.04, 0.10, -0.025, 0.032, 0.13, -0.25], [-0.15, 0.09, 0.0, 0.034, 0.12, -0.52]]
	for idx in range(shards.size()):
		var sh: Array = shards[idx]
		_push_prism(st, float(sh[0]), float(sh[1]) + float(sh[4]) * 0.35, float(sh[2]), float(sh[3]), float(sh[3]), 0.006, 0.006, float(sh[4]), 5, 0.0, 0.2, float(sh[5]), cry, BAND_RUNE, 0.85, 0.15 + float(idx) * 0.14)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.16, -0.03, s * 0.068), Vector3(0.08, -0.05, s * 0.068), Vector3(0.01, -0.09, s * 0.17), Vector3(-0.05, -0.10, s * 0.15), 0.012, side, cry, BAND_RUNE, 0.45, 0.08, 0.16, 0.22, 0.30)
	_push_fin(st, Vector3(-0.36, 0.04, 0.0), Vector3(-0.36, -0.04, 0.0), Vector3(-0.55, 0.12, 0.0), Vector3(-0.55, -0.12, 0.0), 0.016, side, cry, BAND_RUNE, 0.65, 0.78, 0.78, 1.0, 1.0)
	_push_eyes(st, 0.28, 0.028, 0.052, 0.032, _col(0.55, 1.0, 1.0), 0.80)

static func _b_carp(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.78, 0.48, 0.16)
	var side := _col(0.98, 0.78, 0.28)
	var bel := _col(0.98, 0.92, 0.68)
	var br := _col(0.98, 0.82, 0.34)
	var fin := _col(0.96, 0.64, 0.28)
	_push_loft(st, [
		{"x": 0.34, "cy": -0.02, "ry": 0.088, "rz": 0.068, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.16, "cy": 0.02, "ry": 0.185, "rz": 0.114, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": -0.02, "cy": 0.02, "ry": 0.195, "rz": 0.118, "flex": 0.24, "top": top, "side": side, "belly": bel},
		{"x": -0.20, "cy": 0.00, "ry": 0.135, "rz": 0.082, "flex": 0.50, "top": top, "side": side, "belly": bel},
		{"x": -0.36, "cy": 0.00, "ry": 0.068, "rz": 0.040, "flex": 0.76, "top": top, "side": side, "belly": bel},
	], 8, true, 0.055, 0.02)
	for s in [-1.0, 1.0]:
		for row in range(2):
			for col_i in range(4):
				var sx: float = 0.12 - float(col_i) * 0.088
				var sy: float = 0.05 - float(row) * 0.075
				var sz: float = (0.114 - absf(sx) * 0.14) * s
				_push_box(st, sx, sy, sz, 0.064, 0.056, 0.016, 0.0, s * 0.10, 0.0, br, BAND_BRASS, 0.10, _clamp01((0.25 - sx) / 0.65) * 0.55)
		_push_fin(st, Vector3(0.16, -0.08, s * 0.095), Vector3(0.05, -0.10, s * 0.095), Vector3(-0.04, -0.18, s * 0.25), Vector3(-0.14, -0.20, s * 0.21), 0.016, br, fin, BAND_FINS, 0.0, 0.08, 0.18, 0.25, 0.36)
	_push_fin(st, Vector3(0.12, 0.19, 0.0), Vector3(-0.16, 0.13, 0.0), Vector3(0.02, 0.33, 0.0), Vector3(-0.24, 0.26, 0.0), 0.020, br, fin, BAND_FINS, 0.0, 0.14, 0.44, 0.24, 0.54)
	_push_fin(st, Vector3(-0.08, -0.15, 0.0), Vector3(-0.24, -0.10, 0.0), Vector3(-0.16, -0.27, 0.0), Vector3(-0.28, -0.22, 0.0), 0.016, bel, fin, BAND_FINS, 0.0, 0.34, 0.58, 0.44, 0.66)
	_push_tail_fork(st, -0.36, 0.0, 0.22, 0.22, -0.57, -0.45, 0.020, br, fin, BAND_FINS, 0.0, 0.76, 1.0)
	_push_eyes(st, 0.26, 0.036, 0.082, 0.040, _col(1.0, 0.88, 0.42))
	var bl := _mk_st()
	var br_p := _mk_st()
	_push_box(bl, 0.03, -0.015, 0.015, 0.10, 0.018, 0.018, 0.2, 0.42, -0.38, br, BAND_BRASS)
	_push_box(br_p, 0.03, -0.015, -0.015, 0.10, 0.018, 0.018, -0.2, -0.42, -0.38, br, BAND_BRASS)
	_add_part(_parts, bl, "barbelL", Vector3(0.33, -0.03, 0.04), 4.5, 0.24)
	_add_part(_parts, br_p, "barbelR", Vector3(0.33, -0.03, -0.04), 4.5, 0.24)

static func _b_lucio_vidralume(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.22, 0.46, 0.78)
	var side := _col(0.68, 0.86, 1.0)
	var bel := _col(0.92, 0.96, 1.0)
	var gls := _col(0.76, 0.96, 1.0)
	_push_loft(st, [
		{"x": 0.44, "ry": 0.042, "rz": 0.032, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.24, "ry": 0.104, "rz": 0.066, "flex": 0.06, "top": top, "side": side, "belly": bel},
		{"x": 0.00, "ry": 0.118, "rz": 0.072, "flex": 0.24, "top": top, "side": side, "belly": bel},
		{"x": -0.22, "ry": 0.095, "rz": 0.056, "flex": 0.52, "top": top, "side": side, "belly": bel},
		{"x": -0.40, "ry": 0.048, "rz": 0.028, "flex": 0.78, "top": top, "side": side, "belly": bel},
	], 8, true, 0.09, 0.02)
	for s in [-1.0, 1.0]:
		var pxs := [0.14, -0.02, -0.18]
		for idx in range(pxs.size()):
			_push_box(st, float(pxs[idx]), 0.01, s * (0.068 - float(idx) * 0.006), 0.11, 0.075, 0.014, 0.0, s * 0.06, 0.08, gls, BAND_RUNE, 0.52, 0.12 + float(idx) * 0.20)
		_push_fin(st, Vector3(0.18, -0.04, s * 0.06), Vector3(0.09, -0.06, s * 0.06), Vector3(0.01, -0.11, s * 0.18), Vector3(-0.06, -0.12, s * 0.15), 0.013, side, gls, BAND_FINS, 0.25, 0.08, 0.16, 0.24, 0.32)
	_push_fin(st, Vector3(-0.14, 0.105, 0.0), Vector3(-0.30, 0.07, 0.0), Vector3(-0.20, 0.24, 0.0), Vector3(-0.34, 0.19, 0.0), 0.016, top, gls, BAND_FINS, 0.3, 0.42, 0.66, 0.48, 0.72)
	_push_fin(st, Vector3(-0.16, -0.09, 0.0), Vector3(-0.31, -0.06, 0.0), Vector3(-0.23, -0.20, 0.0), Vector3(-0.34, -0.16, 0.0), 0.014, side, gls, BAND_FINS, 0.25, 0.44, 0.68, 0.50, 0.74)
	_push_tail_fork(st, -0.40, 0.0, 0.19, 0.19, -0.58, -0.47, 0.017, top, gls, BAND_FINS, 0.35, 0.78, 1.0)
	_push_eyes(st, 0.32, 0.030, 0.052, 0.034, _col(0.70, 0.98, 1.0), 0.45)
	var jaw := _mk_st()
	_push_box(jaw, 0.09, -0.008, 0.0, 0.16, 0.028, 0.058, 0.0, 0.0, 0.04, top, BAND_SCALES)
	for tx in [0.14, 0.09, 0.04]:
		_push_box(jaw, tx, 0.012, 0.022, 0.014, 0.026, 0.010, 0.0, 0.0, 0.0, gls, BAND_RUNE, 0.8)
		_push_box(jaw, tx, 0.012, -0.022, 0.014, 0.026, 0.010, 0.0, 0.0, 0.0, gls, BAND_RUNE, 0.8)
	_add_part(_parts, jaw, "jaw", Vector3(0.32, -0.02, 0.0), 5.2, 0.26)

static func _b_catfish(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.34, 0.25, 0.18)
	var side := _col(0.58, 0.46, 0.34)
	var bel := _col(0.85, 0.78, 0.64)
	var cop := _col(0.88, 0.56, 0.30)
	_push_loft(st, [
		{"x": 0.36, "cy": -0.02, "ry": 0.072, "rz": 0.138, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.18, "cy": -0.01, "ry": 0.128, "rz": 0.155, "flex": 0.06, "top": top, "side": side, "belly": bel},
		{"x": -0.02, "cy": -0.01, "ry": 0.132, "rz": 0.135, "flex": 0.22, "top": top, "side": side, "belly": bel},
		{"x": -0.22, "cy": 0.00, "ry": 0.102, "rz": 0.088, "flex": 0.50, "top": top, "side": side, "belly": bel},
		{"x": -0.38, "cy": 0.00, "ry": 0.058, "rz": 0.042, "flex": 0.76, "top": top, "side": side, "belly": bel},
	], 8, true, 0.06, 0.02)
	_push_box(st, 0.24, 0.088, 0.0, 0.20, 0.042, 0.23, 0.0, 0.0, -0.18, cop, BAND_BRASS, 0.0, 0.02)
	var pxs := [0.06, -0.08]
	for idx in range(pxs.size()):
		_push_box(st, float(pxs[idx]), 0.12 - float(idx) * 0.015, 0.0, 0.11, 0.036, 0.14 - float(idx) * 0.03, 0.0, 0.0, -0.08, cop, BAND_BRASS, 0.0, 0.12 + float(idx) * 0.14)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.16, -0.06, s * 0.13), Vector3(0.04, -0.07, s * 0.13), Vector3(0.0, -0.12, s * 0.29), Vector3(-0.10, -0.13, s * 0.25), 0.024, cop, side, BAND_BRASS, 0.0, 0.08, 0.18, 0.22, 0.30)
	_push_fin(st, Vector3(0.06, 0.12, 0.0), Vector3(-0.08, 0.10, 0.0), Vector3(-0.02, 0.27, 0.0), Vector3(-0.12, 0.22, 0.0), 0.020, cop, side, BAND_FINS, 0.0, 0.18, 0.34, 0.24, 0.40)
	_push_tail_fork(st, -0.38, 0.0, 0.17, 0.17, -0.55, -0.47, 0.022, side, cop, BAND_FINS, 0.0, 0.76, 1.0)
	_push_eyes(st, 0.26, 0.042, 0.108, 0.034, _col(0.95, 0.76, 0.32))
	var bl := _mk_st()
	var br_p := _mk_st()
	_push_box(bl, 0.06, 0.0, 0.03, 0.18, 0.018, 0.018, 0.1, 0.52, -0.22, cop, BAND_BRASS)
	_push_box(bl, 0.04, -0.03, -0.01, 0.12, 0.015, 0.015, 0.2, 0.32, -0.40, cop, BAND_BRASS)
	_push_box(br_p, 0.06, 0.0, -0.03, 0.18, 0.018, 0.018, -0.1, -0.52, -0.22, cop, BAND_BRASS)
	_push_box(br_p, 0.04, -0.03, 0.01, 0.12, 0.015, 0.015, -0.2, -0.32, -0.40, cop, BAND_BRASS)
	_add_part(_parts, bl, "barbelL", Vector3(0.35, -0.03, 0.08), 5.2, 0.28)
	_add_part(_parts, br_p, "barbelR", Vector3(0.35, -0.03, -0.08), 4.8, 0.28)

static func _b_raia_veu_cinzento(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.46, 0.56, 0.68)
	var side := _col(0.68, 0.78, 0.88)
	var bel := _col(0.88, 0.92, 0.96)
	var veil := _col(0.80, 0.88, 0.96)
	var iron := _col(0.36, 0.42, 0.48)
	_push_loft(st, [
		{"x": 0.30, "ry": 0.038, "rz": 0.085, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.14, "ry": 0.062, "rz": 0.155, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": -0.04, "ry": 0.056, "rz": 0.148, "flex": 0.22, "top": top, "side": side, "belly": bel},
		{"x": -0.20, "ry": 0.038, "rz": 0.088, "flex": 0.46, "top": top, "side": side, "belly": bel},
		{"x": -0.32, "ry": 0.022, "rz": 0.032, "flex": 0.72, "top": top, "side": side, "belly": bel},
	], 8, true, 0.06, 0.02)
	_push_loft(st, [
		{"x": -0.30, "ry": 0.022, "rz": 0.028, "flex": 0.72, "top": top, "side": top, "belly": bel},
		{"x": -0.46, "ry": 0.015, "rz": 0.016, "flex": 0.88, "top": top, "side": top, "belly": bel},
		{"x": -0.64, "ry": 0.008, "rz": 0.009, "flex": 1.00, "top": veil, "side": veil, "belly": veil},
	], 6, true, 0.0, 0.02)
	_push_prism(st, -0.42, 0.04, 0.0, 0.016, 0.012, 0.004, 0.004, 0.12, 4, 0.0, 0.0, 0.85, iron, BAND_IRON, 0.0, 0.84)
	_push_eyes(st, 0.20, 0.046, 0.075, 0.032, _col(0.76, 0.90, 1.0))
	var wl := _mk_st()
	var wr := _mk_st()
	_push_fin(wl, Vector3(0.18, 0.01, 0.0), Vector3(-0.22, 0.0, -0.01), Vector3(0.0, 0.02, 0.34), Vector3(-0.18, 0.0, 0.26), 0.020, top, veil, BAND_FINS, 0.12, 0.06, 0.36, 0.14, 0.42)
	_push_fin(wr, Vector3(0.18, 0.01, 0.0), Vector3(-0.22, 0.0, 0.01), Vector3(0.0, 0.02, -0.34), Vector3(-0.18, 0.0, -0.26), 0.020, top, veil, BAND_FINS, 0.12, 0.06, 0.36, 0.14, 0.42)
	_add_part(_parts, wl, "wingL", Vector3(0.04, 0.0, 0.12), 4.0, 0.34)
	_add_part(_parts, wr, "wingR", Vector3(0.04, 0.0, -0.12), 4.0, 0.34)

static func _b_dorado(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.76, 0.56, 0.12)
	var side := _col(1.0, 0.82, 0.22)
	var bel := _col(0.98, 0.94, 0.72)
	var crest := _col(1.0, 0.88, 0.34)
	var crim := _col(0.94, 0.32, 0.22)
	_push_loft(st, [
		{"x": 0.38, "ry": 0.072, "rz": 0.048, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.20, "ry": 0.158, "rz": 0.095, "flex": 0.07, "top": top, "side": side, "belly": bel},
		{"x": 0.00, "ry": 0.168, "rz": 0.098, "flex": 0.24, "top": top, "side": side, "belly": bel},
		{"x": -0.20, "ry": 0.120, "rz": 0.068, "flex": 0.50, "top": top, "side": side, "belly": bel},
		{"x": -0.38, "ry": 0.056, "rz": 0.032, "flex": 0.76, "top": top, "side": side, "belly": bel},
	], 8, true, 0.065, 0.02)
	var cxs := [0.14, 0.04, -0.06]
	for i in range(cxs.size()):
		_push_box(st, float(cxs[i]), 0.165 - float(i) * 0.015, 0.0, 0.085, 0.038, 0.072, 0.0, 0.0, -0.18, crest, BAND_BRASS, 0.22, 0.10 + float(i) * 0.12)
	_push_fin(st, Vector3(0.08, 0.16, 0.0), Vector3(-0.14, 0.12, 0.0), Vector3(-0.01, 0.31, 0.0), Vector3(-0.18, 0.25, 0.0), 0.018, crest, crim, BAND_FINS, 0.12, 0.18, 0.44, 0.28, 0.54)
	_push_fin(st, Vector3(-0.10, -0.13, 0.0), Vector3(-0.25, -0.09, 0.0), Vector3(-0.18, -0.24, 0.0), Vector3(-0.28, -0.19, 0.0), 0.015, side, crim, BAND_FINS, 0.0, 0.34, 0.56, 0.42, 0.64)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.18, -0.05, s * 0.082), Vector3(0.08, -0.07, s * 0.082), Vector3(0.0, -0.13, s * 0.22), Vector3(-0.08, -0.14, s * 0.19), 0.016, crest, crim, BAND_FINS, 0.0, 0.08, 0.18, 0.22, 0.32)
	_push_tail_fork(st, -0.38, 0.0, 0.22, 0.22, -0.58, -0.46, 0.020, crest, crim, BAND_FINS, 0.15, 0.76, 1.0)
	_push_eyes(st, 0.29, 0.044, 0.072, 0.038, _col(1.0, 0.88, 0.30), 0.2)
	var jaw := _mk_st()
	_push_box(jaw, 0.08, -0.006, 0.0, 0.14, 0.036, 0.076, 0.0, 0.0, 0.06, crest, BAND_BRASS)
	_add_part(_parts, jaw, "jaw", Vector3(0.28, -0.03, 0.0), 5.0, 0.26)

static func _b_prisma_caverna(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.36, 0.72, 1.0)
	var side := _col(0.62, 0.52, 0.98)
	var bel := _col(0.74, 0.92, 1.0)
	var cry := _col(0.58, 0.96, 1.0)
	var vio := _col(0.78, 0.46, 1.0)
	_push_loft(st, [
		{"x": 0.35, "ry": 0.055, "rz": 0.042, "flex": 0.00, "top": top, "side": cry, "belly": bel, "band": BAND_RUNE, "em": 0.35},
		{"x": 0.17, "ry": 0.145, "rz": 0.092, "flex": 0.08, "top": top, "side": side, "belly": bel, "band": BAND_RUNE, "em": 0.42},
		{"x": 0.00, "ry": 0.155, "rz": 0.095, "flex": 0.25, "top": vio, "side": cry, "belly": bel, "band": BAND_RUNE, "em": 0.55},
		{"x": -0.18, "ry": 0.110, "rz": 0.068, "flex": 0.50, "top": top, "side": side, "belly": bel, "band": BAND_RUNE, "em": 0.42},
		{"x": -0.35, "ry": 0.046, "rz": 0.028, "flex": 0.78, "top": vio, "side": cry, "belly": bel, "band": BAND_RUNE, "em": 0.48},
	], 6, false, 0.08, 0.02)
	_push_box(st, 0.02, 0.01, 0.0, 0.18, 0.085, 0.115, 0.35, 0.4, 0.2, _col(0.85, 0.96, 1.0), BAND_RUNE, 1.0, 0.22)
	_push_fin(st, Vector3(0.08, 0.14, 0.0), Vector3(-0.14, 0.11, 0.0), Vector3(-0.01, 0.30, 0.0), Vector3(-0.20, 0.24, 0.0), 0.016, cry, vio, BAND_RUNE, 0.85, 0.18, 0.46, 0.28, 0.56)
	_push_fin(st, Vector3(-0.10, -0.12, 0.0), Vector3(-0.24, -0.08, 0.0), Vector3(-0.16, -0.22, 0.0), Vector3(-0.26, -0.18, 0.0), 0.014, cry, vio, BAND_RUNE, 0.75, 0.38, 0.58, 0.46, 0.66)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.16, -0.04, s * 0.085), Vector3(0.06, -0.06, s * 0.085), Vector3(-0.02, -0.10, s * 0.21), Vector3(-0.08, -0.11, s * 0.18), 0.014, vio, cry, BAND_RUNE, 0.75, 0.08, 0.18, 0.22, 0.30)
	_push_tail_fork(st, -0.35, 0.0, 0.20, 0.20, -0.54, -0.44, 0.018, vio, cry, BAND_RUNE, 0.85, 0.78, 1.0)
	_push_eyes(st, 0.27, 0.036, 0.066, 0.036, _col(0.85, 0.70, 1.0), 0.90)

static func _b_carapaca_valvula(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.32, 0.52, 0.46)
	var side := _col(0.48, 0.68, 0.58)
	var bel := _col(0.68, 0.74, 0.66)
	var br := _col(0.88, 0.68, 0.32)
	var ir := _col(0.34, 0.42, 0.44)
	_push_loft(st, [
		{"x": 0.34, "ry": 0.115, "rz": 0.095, "flex": 0.00, "top": top, "side": side, "belly": bel, "band": BAND_IRON},
		{"x": 0.16, "ry": 0.188, "rz": 0.145, "flex": 0.06, "top": top, "side": side, "belly": bel, "band": BAND_IRON},
		{"x": -0.04, "ry": 0.185, "rz": 0.142, "flex": 0.20, "top": top, "side": side, "belly": bel, "band": BAND_IRON},
		{"x": -0.22, "ry": 0.130, "rz": 0.098, "flex": 0.46, "top": top, "side": side, "belly": bel, "band": BAND_IRON},
		{"x": -0.36, "ry": 0.065, "rz": 0.046, "flex": 0.74, "top": top, "side": side, "belly": bel, "band": BAND_IRON},
	], 8, false, 0.05, 0.02)
	for s in [-1.0, 1.0]:
		_push_box(st, -0.06, 0.03, s * 0.148, 0.26, 0.046, 0.046, 0.0, 0.0, 0.06, ir, BAND_IRON, 0.0, 0.18)
		_push_box(st, -0.19, 0.02, s * 0.150, 0.03, 0.062, 0.062, 0.0, 0.0, 0.0, br, BAND_BRASS, 0.0, 0.38)
		_push_fin(st, Vector3(0.16, -0.07, s * 0.13), Vector3(0.05, -0.09, s * 0.13), Vector3(-0.02, -0.13, s * 0.25), Vector3(-0.10, -0.14, s * 0.22), 0.020, br, top, BAND_BRASS, 0.0, 0.08, 0.18, 0.22, 0.30)
	_push_tail_fork(st, -0.36, 0.0, 0.16, 0.16, -0.52, -0.44, 0.022, br, top, BAND_BRASS, 0.0, 0.74, 1.0)
	_push_eyes(st, 0.26, 0.048, 0.112, 0.038, _col(0.35, 0.96, 1.0), 0.85)
	var vxs := [0.10, -0.02, -0.14]
	for idx in range(vxs.size()):
		var va := _mk_st()
		var vx: float = float(vxs[idx])
		_push_prism(va, 0.0, 0.005 - float(idx) * 0.012, 0.0, 0.040, 0.040, 0.036, 0.036, 0.09, 6, 0.0, 0.0, 0.0, br, BAND_BRASS, 0.0, 0.12 + float(idx) * 0.12)
		_push_box(va, 0.0, 0.055 - float(idx) * 0.012, 0.0, 0.095, 0.022, 0.095, 0.0, 0.0, 0.0, _col(0.45, 0.96, 1.0), BAND_RUNE, 0.65, 0.12 + float(idx) * 0.12)
		_add_part(_parts, va, "valve", Vector3(vx, 0.20, 0.0), 5.5, 0.048, "y", float(idx) * 1.6)

static func _b_sand_trout(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.82, 0.44, 0.20)
	var side := _col(0.96, 0.62, 0.30)
	var bel := _col(0.96, 0.84, 0.58)
	var br := _col(0.94, 0.76, 0.34)
	var amb := _col(1.0, 0.72, 0.24)
	_push_loft(st, [
		{"x": 0.35, "ry": 0.078, "rz": 0.056, "flex": 0.00, "top": top, "side": side, "belly": bel, "band": BAND_STONE},
		{"x": 0.18, "ry": 0.148, "rz": 0.095, "flex": 0.08, "top": top, "side": side, "belly": bel, "band": BAND_STONE},
		{"x": 0.00, "ry": 0.156, "rz": 0.098, "flex": 0.24, "top": top, "side": side, "belly": bel, "band": BAND_STONE},
		{"x": -0.18, "ry": 0.115, "rz": 0.072, "flex": 0.50, "top": top, "side": side, "belly": bel, "band": BAND_STONE},
		{"x": -0.35, "ry": 0.058, "rz": 0.036, "flex": 0.76, "top": top, "side": side, "belly": bel, "band": BAND_STONE},
	], 8, false, 0.06, 0.02)
	var pxs := [0.20, 0.09, -0.02, -0.13, -0.24]
	for idx in range(pxs.size()):
		var px: float = float(pxs[idx])
		var sc: float = 1.0 - float(idx) * 0.11
		var fl: float = 0.06 + float(idx) * 0.15
		_push_box(st, px, 0.02, 0.0, 0.085, 0.29 * sc, 0.205 * sc, 0.0, 0.0, -0.10, side, BAND_STONE, 0.0, fl)
		_push_box(st, px - 0.042, 0.015, 0.0, 0.022, 0.26 * sc, 0.19 * sc, 0.0, 0.0, 0.0, br, BAND_BRASS, 0.15, fl + 0.04)
		_push_box(st, px, 0.16 * sc, 0.0, 0.06, 0.022, 0.04, 0.0, 0.0, 0.0, amb, BAND_RUNE, 0.7, fl)
	_push_fin(st, Vector3(0.06, 0.16, 0.0), Vector3(-0.14, 0.12, 0.0), Vector3(-0.01, 0.29, 0.0), Vector3(-0.18, 0.24, 0.0), 0.018, br, amb, BAND_BRASS, 0.2, 0.18, 0.44, 0.28, 0.54)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.16, -0.06, s * 0.09), Vector3(0.06, -0.08, s * 0.09), Vector3(-0.01, -0.13, s * 0.22), Vector3(-0.09, -0.14, s * 0.19), 0.016, br, top, BAND_BRASS, 0.0, 0.08, 0.18, 0.22, 0.30)
	_push_tail_fork(st, -0.35, 0.0, 0.18, 0.18, -0.53, -0.44, 0.020, br, amb, BAND_BRASS, 0.15, 0.76, 1.0)
	_push_eyes(st, 0.28, 0.044, 0.072, 0.038, _col(1.0, 0.78, 0.28), 0.65)

static func _b_coroa_de_ambar(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.84, 0.56, 0.16)
	var side := _col(1.0, 0.80, 0.34)
	var bel := _col(1.0, 0.94, 0.72)
	var amb := _col(1.0, 0.84, 0.26)
	var br := _col(0.92, 0.72, 0.28)
	_push_loft(st, [
		{"x": 0.34, "ry": 0.102, "rz": 0.056, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.16, "ry": 0.215, "rz": 0.088, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": -0.02, "ry": 0.220, "rz": 0.088, "flex": 0.24, "top": top, "side": side, "belly": bel},
		{"x": -0.20, "ry": 0.150, "rz": 0.064, "flex": 0.50, "top": top, "side": side, "belly": bel},
		{"x": -0.35, "ry": 0.068, "rz": 0.032, "flex": 0.76, "top": top, "side": side, "belly": bel},
	], 8, true, 0.065, 0.02)
	var pts := [[0.24, 0.22, 0.00, 0.16, -0.15], [0.14, 0.25, 0.00, 0.19, -0.28], [0.04, 0.24, 0.00, 0.15, -0.40], [0.17, 0.22, 0.05, 0.13, -0.22], [0.17, 0.22, -0.05, 0.13, -0.22]]
	for idx in range(pts.size()):
		var cp: Array = pts[idx]
		_push_prism(st, float(cp[0]), float(cp[1]), float(cp[2]), 0.032, 0.028, 0.005, 0.005, float(cp[3]), 5, 0.0, 0.0, float(cp[4]), amb, BAND_RUNE, 0.95, 0.06 + float(idx) * 0.04)
	_push_box(st, 0.04, 0.02, 0.0, 0.14, 0.11, 0.19, 0.2, 0.3, 0.0, _col(1.0, 0.94, 0.58), BAND_RUNE, 1.0, 0.20)
	_push_fin(st, Vector3(-0.06, 0.20, 0.0), Vector3(-0.26, 0.12, 0.0), Vector3(-0.18, 0.36, 0.0), Vector3(-0.42, 0.28, 0.0), 0.016, br, amb, BAND_RUNE, 0.65, 0.26, 0.58, 0.42, 0.78)
	_push_fin(st, Vector3(-0.08, -0.17, 0.0), Vector3(-0.26, -0.10, 0.0), Vector3(-0.20, -0.32, 0.0), Vector3(-0.42, -0.26, 0.0), 0.016, br, amb, BAND_RUNE, 0.65, 0.28, 0.58, 0.44, 0.78)
	_push_tail_fork(st, -0.35, 0.0, 0.25, 0.25, -0.66, -0.45, 0.016, br, amb, BAND_RUNE, 0.75, 0.76, 1.0)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.16, -0.06, s * 0.082), Vector3(0.06, -0.08, s * 0.082), Vector3(-0.04, -0.15, s * 0.22), Vector3(-0.14, -0.16, s * 0.19), 0.014, br, amb, BAND_FINS, 0.45, 0.08, 0.18, 0.26, 0.38)
	_push_eyes(st, 0.26, 0.055, 0.068, 0.038, _col(1.0, 0.92, 0.46), 0.85)

static func _b_rune_eel(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.08, 0.46, 0.58)
	var side := _col(0.16, 0.76, 0.82)
	var bel := _col(0.58, 0.94, 0.92)
	var rune := _col(0.28, 1.0, 0.96)
	var erings := [
		{"x": 0.44, "ry": 0.056, "rz": 0.052, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.30, "ry": 0.072, "rz": 0.064, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": 0.15, "ry": 0.074, "rz": 0.064, "flex": 0.22, "top": top, "side": side, "belly": bel},
		{"x": 0.00, "ry": 0.070, "rz": 0.058, "flex": 0.40, "top": top, "side": side, "belly": bel},
		{"x": -0.15, "ry": 0.062, "rz": 0.050, "flex": 0.58, "top": top, "side": side, "belly": bel},
		{"x": -0.30, "ry": 0.052, "rz": 0.040, "flex": 0.76, "top": top, "side": side, "belly": bel},
		{"x": -0.44, "ry": 0.038, "rz": 0.028, "flex": 0.94, "top": top, "side": side, "belly": bel},
		{"x": -0.56, "ry": 0.020, "rz": 0.016, "flex": 1.12, "top": top, "side": side, "belly": bel},
	]
	_push_loft(st, erings, 8, true, 0.06, 0.04)
	for i in range(6):
		var x0: float = 0.22 - float(i) * 0.125
		var x1: float = x0 - 0.125
		var f0: float = 0.16 + float(i) * 0.16
		var f1: float = f0 + 0.16
		_push_fin(st, Vector3(x0, 0.064, 0.0), Vector3(x1, 0.050, 0.0), Vector3(x0 - 0.03, 0.145, 0.0), Vector3(x1 - 0.03, 0.132, 0.0), 0.012, top, rune, BAND_RUNE, 0.78, f0, f1, f0 + 0.04, f1 + 0.04)
		if i >= 2:
			_push_fin(st, Vector3(x0, -0.058, 0.0), Vector3(x1, -0.045, 0.0), Vector3(x0 - 0.03, -0.125, 0.0), Vector3(x1 - 0.03, -0.112, 0.0), 0.010, bel, rune, BAND_RUNE, 0.65, f0, f1, f0 + 0.04, f1 + 0.04)
		for s in [-1.0, 1.0]:
			_push_box(st, x0 - 0.04, 0.01, s * (0.062 - float(i) * 0.006), 0.042, 0.034, 0.012, 0.4, 0.0, 0.4, rune, BAND_RUNE, 1.0, f0)
	_push_eyes(st, 0.37, 0.028, 0.052, 0.032, _col(0.42, 1.0, 0.98), 0.95)

static func _b_pirarucu(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.36, 0.24, 0.22)
	var side := _col(0.68, 0.34, 0.28)
	var bel := _col(0.84, 0.74, 0.62)
	var iron := _col(0.42, 0.46, 0.50)
	var crim := _col(0.96, 0.32, 0.22)
	_push_loft(st, [
		{"x": 0.44, "cy": -0.01, "ry": 0.088, "rz": 0.075, "flex": 0.00, "top": iron, "side": iron, "belly": bel, "band": BAND_IRON},
		{"x": 0.24, "cy": 0.00, "ry": 0.145, "rz": 0.114, "flex": 0.06, "top": top, "side": side, "belly": bel},
		{"x": 0.00, "cy": 0.00, "ry": 0.152, "rz": 0.116, "flex": 0.24, "top": top, "side": side, "belly": bel},
		{"x": -0.22, "cy": 0.00, "ry": 0.132, "rz": 0.095, "flex": 0.50, "top": top, "side": side, "belly": bel},
		{"x": -0.40, "cy": 0.00, "ry": 0.092, "rz": 0.056, "flex": 0.76, "top": crim, "side": crim, "belly": side},
	], 8, true, 0.06, 0.02)
	_push_box(st, 0.30, 0.075, 0.0, 0.22, 0.048, 0.17, 0.0, 0.0, -0.14, iron, BAND_IRON, 0.0, 0.02)
	var pxs := [0.12, -0.01, -0.14, -0.26]
	for idx in range(pxs.size()):
		var px: float = float(pxs[idx])
		_push_box(st, px, 0.145 - float(idx) * 0.008, 0.0, 0.105, 0.036, 0.145 - float(idx) * 0.015, 0.0, 0.0, -0.06, crim, BAND_BRASS, 0.15, 0.12 + float(idx) * 0.16)
		for s in [-1.0, 1.0]:
			_push_box(st, px, 0.04, s * (0.112 - float(idx) * 0.008), 0.088, 0.085, 0.018, 0.0, 0.0, 0.2, crim, BAND_BRASS, 0.1, 0.12 + float(idx) * 0.16)
	_push_fin(st, Vector3(-0.18, 0.12, 0.0), Vector3(-0.36, 0.09, 0.0), Vector3(-0.22, 0.22, 0.0), Vector3(-0.38, 0.18, 0.0), 0.022, crim, _col(1.0, 0.56, 0.28), BAND_FINS, 0.25, 0.45, 0.70, 0.52, 0.76)
	_push_fin(st, Vector3(-0.18, -0.11, 0.0), Vector3(-0.36, -0.08, 0.0), Vector3(-0.24, -0.20, 0.0), Vector3(-0.38, -0.17, 0.0), 0.020, crim, _col(1.0, 0.56, 0.28), BAND_FINS, 0.25, 0.45, 0.70, 0.52, 0.76)
	_push_fin(st, Vector3(-0.40, 0.085, 0.0), Vector3(-0.40, -0.085, 0.0), Vector3(-0.58, 0.175, 0.0), Vector3(-0.58, -0.175, 0.0), 0.024, crim, _col(1.0, 0.56, 0.26), BAND_FINS, 0.32, 0.76, 0.76, 1.0, 1.0)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.22, -0.06, s * 0.105), Vector3(0.10, -0.08, s * 0.105), Vector3(0.02, -0.15, s * 0.24), Vector3(-0.08, -0.16, s * 0.20), 0.018, iron, crim, BAND_BRASS, 0.0, 0.06, 0.16, 0.20, 0.28)
	_push_eyes(st, 0.34, 0.036, 0.082, 0.038, _col(1.0, 0.52, 0.24), 0.45)
	var jaw := _mk_st()
	_push_box(jaw, 0.09, -0.002, 0.0, 0.16, 0.038, 0.115, 0.0, 0.0, 0.04, iron, BAND_IRON)
	_add_part(_parts, jaw, "jaw", Vector3(0.29, -0.04, 0.0), 3.6, 0.24)

static func _b_ether_manta(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.18, 0.62, 0.94)
	var side := _col(0.34, 0.86, 1.0)
	var bel := _col(0.84, 0.96, 1.0)
	var rune := _col(0.46, 0.98, 1.0)
	_push_loft(st, [
		{"x": 0.34, "ry": 0.044, "rz": 0.095, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.14, "ry": 0.072, "rz": 0.165, "flex": 0.08, "top": top, "side": side, "belly": bel},
		{"x": -0.06, "ry": 0.064, "rz": 0.155, "flex": 0.22, "top": top, "side": side, "belly": bel},
		{"x": -0.22, "ry": 0.042, "rz": 0.092, "flex": 0.46, "top": top, "side": side, "belly": bel},
		{"x": -0.34, "ry": 0.024, "rz": 0.036, "flex": 0.72, "top": top, "side": side, "belly": bel},
	], 8, true, 0.05, 0.02)
	_push_box(st, 0.04, 0.068, 0.0, 0.18, 0.018, 0.12, 0.0, 0.78, 0.0, rune, BAND_RUNE, 0.95, 0.14)
	_push_box(st, 0.04, 0.072, 0.0, 0.22, 0.018, 0.04, 0.0, 0.0, 0.0, rune, BAND_RUNE, 0.95, 0.14)
	for s in [-1.0, 1.0]:
		_push_box(st, 0.39, -0.01, s * 0.085, 0.14, 0.024, 0.042, 0.0, s * 0.24, 0.0, side, BAND_FINS, 0.35, 0.0)
		_push_loft(st, [
			{"x": -0.32, "cz": s * 0.02, "ry": 0.016, "rz": 0.016, "flex": 0.72, "top": side, "side": rune, "belly": rune, "band": BAND_RUNE, "em": 0.75},
			{"x": -0.50, "cz": s * 0.05, "ry": 0.010, "rz": 0.010, "flex": 0.88, "top": rune, "side": rune, "belly": rune, "band": BAND_RUNE, "em": 0.90},
			{"x": -0.66, "cz": s * 0.08, "ry": 0.005, "rz": 0.005, "flex": 1.00, "top": rune, "side": rune, "belly": rune, "band": BAND_RUNE, "em": 1.00},
		], 6, true, 0.0, 0.02)
	_push_eyes(st, 0.24, 0.048, 0.088, 0.034, _col(0.55, 1.0, 1.0), 0.85)
	var wl := _mk_st()
	var wr := _mk_st()
	_push_fin(wl, Vector3(0.18, 0.01, 0.0), Vector3(-0.22, 0.0, -0.02), Vector3(-0.02, 0.03, 0.39), Vector3(-0.18, 0.0, 0.29), 0.022, top, rune, BAND_RUNE, 0.55, 0.06, 0.36, 0.14, 0.42)
	_push_fin(wr, Vector3(0.18, 0.01, 0.0), Vector3(-0.22, 0.0, 0.02), Vector3(-0.02, 0.03, -0.39), Vector3(-0.18, 0.0, -0.29), 0.022, top, rune, BAND_RUNE, 0.55, 0.06, 0.36, 0.14, 0.42)
	_add_part(_parts, wl, "wingL", Vector3(0.04, 0.0, 0.13), 3.8, 0.38)
	_add_part(_parts, wr, "wingR", Vector3(0.04, 0.0, -0.13), 3.8, 0.38)

static func _b_bronze_nautilus(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var ox := _col(0.36, 0.58, 0.46)
	var br := _col(0.92, 0.68, 0.30)
	var dark := _col(0.46, 0.32, 0.18)
	var eyec := _col(1.0, 0.84, 0.34)
	for i in range(8):
		var ang: float = float(i) * 0.62
		var rad: float = 0.04 + float(i) * 0.022
		var sx: float = -0.06 + cos(ang) * rad
		var sy: float = 0.04 + sin(ang) * rad
		var sz: float = 0.075 + float(i) * 0.015
		_push_box(st, sx, sy, 0.0, 0.11 + float(i) * 0.016, 0.11 + float(i) * 0.016, sz * 1.45, 0.0, 0.0, ang, br if (i % 2 == 0) else ox, BAND_BRASS, 0.0, 0.04)
	_push_box(st, 0.18, -0.02, 0.0, 0.14, 0.16, 0.22, 0.0, 0.0, 0.25, dark, BAND_BRASS)
	_push_box(st, 0.19, 0.06, 0.0, 0.16, 0.05, 0.20, 0.0, 0.0, -0.22, br, BAND_BRASS)
	_push_eyes(st, 0.23, 0.03, 0.105, 0.038, eyec, 0.70)
	var ga := _mk_st()
	for s in [-1.0, 1.0]:
		_push_prism(ga, 0.0, 0.0, s * 0.125, 0.078, 0.078, 0.078, 0.078, 0.024, 6, PI * 0.5, 0.0, 0.0, eyec, BAND_BRASS, 0.25, 0.04)
		_push_box(ga, 0.0, 0.0, s * 0.132, 0.17, 0.026, 0.020, 0.0, 0.0, 0.0, br, BAND_BRASS, 0.2, 0.04)
		_push_box(ga, 0.0, 0.0, s * 0.132, 0.026, 0.17, 0.020, 0.0, 0.0, 0.0, br, BAND_BRASS, 0.2, 0.04)
	_add_part(_parts, ga, "gear", Vector3(-0.06, 0.04, 0.0), 3.2, 1.0, "x")
	var tl := _mk_st()
	var tr := _mk_st()
	for ti in range(3):
		var ty: float = -0.01 + float(ti - 1) * 0.04
		_push_box(tl, 0.09, ty, float(ti) * 0.014, 0.19, 0.024, 0.024, 0.0, 0.18, -0.08 * float(ti), ox, BAND_SCALES)
		_push_box(tr, 0.09, ty, -float(ti) * 0.014, 0.19, 0.024, 0.024, 0.0, -0.18, -0.08 * float(ti), ox, BAND_SCALES)
	_add_part(_parts, tl, "barbelL", Vector3(0.25, -0.04, 0.05), 4.5, 0.22)
	_add_part(_parts, tr, "barbelR", Vector3(0.25, -0.04, -0.05), 4.5, 0.22)

static func _b_abyss_lantern(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var top := _col(0.24, 0.18, 0.44)
	var side := _col(0.42, 0.32, 0.68)
	var bel := _col(0.58, 0.50, 0.80)
	var lum := _col(0.52, 0.88, 1.0)
	var fang := _col(0.78, 0.96, 1.0)
	_push_loft(st, [
		{"x": 0.30, "ry": 0.142, "rz": 0.115, "flex": 0.00, "top": top, "side": side, "belly": bel},
		{"x": 0.12, "ry": 0.205, "rz": 0.148, "flex": 0.06, "top": top, "side": side, "belly": bel},
		{"x": -0.08, "ry": 0.175, "rz": 0.122, "flex": 0.24, "top": top, "side": side, "belly": bel},
		{"x": -0.24, "ry": 0.115, "rz": 0.078, "flex": 0.52, "top": top, "side": side, "belly": bel},
		{"x": -0.36, "ry": 0.058, "rz": 0.036, "flex": 0.76, "top": top, "side": side, "belly": bel},
	], 8, true, 0.045, 0.02)
	var fxs := [0.32, 0.28, 0.24]
	for i in range(fxs.size()):
		var fx: float = float(fxs[i])
		_push_box(st, fx, -0.01, 0.068 - float(i) * 0.01, 0.014, 0.042, 0.012, 0.0, 0.0, 0.15, fang, BAND_RUNE, 0.90)
		_push_box(st, fx, -0.01, -0.068 + float(i) * 0.01, 0.014, 0.042, 0.012, 0.0, 0.0, 0.15, fang, BAND_RUNE, 0.90)
	_push_fin(st, Vector3(0.02, 0.18, 0.0), Vector3(-0.18, 0.12, 0.0), Vector3(-0.06, 0.30, 0.0), Vector3(-0.22, 0.24, 0.0), 0.018, top, lum, BAND_FINS, 0.35, 0.16, 0.44, 0.26, 0.54)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.12, -0.08, s * 0.135), Vector3(0.02, -0.10, s * 0.135), Vector3(-0.05, -0.16, s * 0.26), Vector3(-0.13, -0.17, s * 0.22), 0.016, top, lum, BAND_FINS, 0.35, 0.08, 0.18, 0.22, 0.32)
	_push_tail_fork(st, -0.36, 0.0, 0.19, 0.19, -0.54, -0.44, 0.018, top, lum, BAND_FINS, 0.35, 0.76, 1.0)
	_push_eyes(st, 0.23, 0.085, 0.098, 0.036, lum, 0.95)
	var jaw := _mk_st()
	_push_box(jaw, 0.09, -0.005, 0.0, 0.16, 0.046, 0.148, 0.0, 0.0, 0.22, top, BAND_SCALES)
	for fx in [0.15, 0.10, 0.05]:
		_push_box(jaw, fx, 0.032, 0.056, 0.016, 0.048, 0.012, 0.0, 0.0, -0.18, fang, BAND_RUNE, 0.95)
		_push_box(jaw, fx, 0.032, -0.056, 0.016, 0.048, 0.012, 0.0, 0.0, -0.18, fang, BAND_RUNE, 0.95)
	_add_part(_parts, jaw, "jaw", Vector3(0.22, -0.08, 0.0), 3.4, 0.30)
	var lant := _mk_st()
	_push_box(lant, 0.11, 0.07, 0.0, 0.22, 0.024, 0.024, 0.0, 0.0, -0.42, top, BAND_IRON)
	_push_box(lant, 0.25, 0.00, 0.0, 0.022, 0.13, 0.022, 0.0, 0.0, -0.10, top, BAND_IRON)
	_push_prism(lant, 0.27, -0.09, 0.0, 0.056, 0.056, 0.034, 0.034, 0.10, 6, 0.0, 0.0, 0.0, lum, BAND_RUNE, 1.0)
	_add_part(_parts, lant, "lantern", Vector3(0.23, 0.18, 0.0), 3.6, 0.28)

static func _b_automato_escamado(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var br := _col(0.84, 0.62, 0.32)
	var top := _col(0.64, 0.46, 0.24)
	var bel := _col(0.46, 0.54, 0.58)
	var cy := _col(0.24, 0.98, 0.94)
	_push_loft(st, [
		{"x": 0.34, "ry": 0.102, "rz": 0.082, "flex": 0.00, "top": br, "side": br, "belly": bel, "band": BAND_BRASS},
		{"x": 0.16, "ry": 0.168, "rz": 0.124, "flex": 0.06, "top": top, "side": br, "belly": bel, "band": BAND_BRASS},
		{"x": -0.04, "ry": 0.164, "rz": 0.122, "flex": 0.20, "top": top, "side": br, "belly": bel, "band": BAND_BRASS},
		{"x": -0.22, "ry": 0.115, "rz": 0.086, "flex": 0.46, "top": top, "side": br, "belly": bel, "band": BAND_IRON},
		{"x": -0.36, "ry": 0.056, "rz": 0.042, "flex": 0.72, "top": bel, "side": bel, "belly": bel, "band": BAND_IRON},
	], 8, false, 0.05, 0.02)
	_push_box(st, 0.34, 0.042, 0.0, 0.09, 0.036, 0.145, 0.0, 0.0, 0.0, cy, BAND_RUNE, 1.0)
	_push_fin(st, Vector3(0.06, 0.16, 0.0), Vector3(-0.15, 0.13, 0.0), Vector3(-0.03, 0.30, 0.0), Vector3(-0.19, 0.24, 0.0), 0.020, br, cy, BAND_BRASS, 0.35, 0.16, 0.42, 0.24, 0.50)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.16, -0.06, s * 0.115), Vector3(0.06, -0.08, s * 0.115), Vector3(-0.02, -0.14, s * 0.25), Vector3(-0.10, -0.15, s * 0.21), 0.018, br, cy, BAND_BRASS, 0.25, 0.08, 0.18, 0.20, 0.28)
	var pist := _mk_st()
	for s in [-1.0, 1.0]:
		_push_box(pist, 0.0, 0.0, s * 0.135, 0.20, 0.048, 0.038, 0.0, 0.0, 0.0, bel, BAND_IRON, 0.0, 0.16)
		_push_box(pist, 0.0, 0.03, s * 0.138, 0.07, 0.035, 0.042, 0.0, 0.0, 0.0, cy, BAND_RUNE, 0.85, 0.16)
	_add_part(_parts, pist, "valve", Vector3(0.02, 0.02, 0.0), 6.2, 0.04, "y")
	var prop := _mk_st()
	_push_prism(prop, 0.0, 0.0, 0.0, 0.042, 0.042, 0.026, 0.026, 0.12, 6, 0.0, 0.0, PI * 0.5, br, BAND_BRASS)
	_push_box(prop, -0.03, 0.0, 0.0, 0.022, 0.34, 0.052, 0.0, 0.0, 0.0, br, BAND_BRASS, 0.15)
	_push_box(prop, -0.03, 0.0, 0.0, 0.022, 0.052, 0.34, 0.0, 0.0, 0.0, cy, BAND_RUNE, 0.65)
	_add_part(_parts, prop, "turbine", Vector3(-0.43, 0.0, 0.0), 6.5, 1.0, "z")

static func _b_leviathan(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var gold := _col(1.0, 0.84, 0.26)
	var top := _col(0.76, 0.50, 0.14)
	var bel := _col(0.98, 0.94, 0.72)
	var sun := _col(1.0, 0.96, 0.58)
	var crim := _col(0.90, 0.30, 0.22)
	_push_loft(st, [
		{"x": 0.44, "ry": 0.072, "rz": 0.058, "flex": 0.00, "top": top, "side": gold, "belly": bel},
		{"x": 0.24, "ry": 0.155, "rz": 0.105, "flex": 0.06, "top": top, "side": gold, "belly": bel},
		{"x": 0.00, "ry": 0.168, "rz": 0.112, "flex": 0.22, "top": top, "side": gold, "belly": bel},
		{"x": -0.22, "ry": 0.128, "rz": 0.084, "flex": 0.48, "top": top, "side": gold, "belly": bel},
		{"x": -0.42, "ry": 0.066, "rz": 0.042, "flex": 0.76, "top": top, "side": gold, "belly": bel},
	], 8, true, 0.09, 0.02)
	var pxs := [0.18, 0.04, -0.10, -0.24]
	for idx in range(pxs.size()):
		var px: float = float(pxs[idx])
		var sc: float = 1.0 - float(idx) * 0.12
		var fl: float = 0.08 + float(idx) * 0.16
		for s in [-1.0, 1.0]:
			_push_box(st, px, 0.015, s * (0.108 * sc), 0.12, 0.095 * sc, 0.022, 0.0, s * 0.06, 0.12, gold, BAND_BRASS, 0.2, fl)
			_push_box(st, px, 0.055, s * (0.098 * sc), 0.10, 0.020, 0.016, 0.0, 0.0, 0.06, sun, BAND_RUNE, 0.92, fl)
	for i in range(7):
		var sx: float = 0.22 - float(i) * 0.085
		var sy: float = 0.155 - absf(float(i) - 2.5) * 0.015
		var h: float = 0.17 if (i % 2 == 0) else 0.13
		_push_prism(st, sx, sy + h * 0.42, 0.0, 0.024, 0.020, 0.004, 0.004, h, 5, 0.0, 0.0, -0.35, sun if (i % 2 == 0) else gold, BAND_BRASS, 0.65 if (i % 2 == 0) else 0.25, 0.08 + float(i) * 0.10)
	_push_fin(st, Vector3(-0.14, -0.12, 0.0), Vector3(-0.32, -0.07, 0.0), Vector3(-0.22, -0.25, 0.0), Vector3(-0.36, -0.19, 0.0), 0.020, gold, crim, BAND_FINS, 0.2, 0.36, 0.64, 0.44, 0.72)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.20, -0.06, s * 0.095), Vector3(0.08, -0.09, s * 0.095), Vector3(-0.02, -0.16, s * 0.28), Vector3(-0.12, -0.17, s * 0.24), 0.018, gold, crim, BAND_FINS, 0.2, 0.08, 0.18, 0.24, 0.36)
	_push_tail_fork(st, -0.42, 0.0, 0.26, 0.26, -0.66, -0.50, 0.022, gold, sun, BAND_RUNE, 0.55, 0.76, 1.0)
	_push_eyes(st, 0.34, 0.044, 0.076, 0.042, sun, 0.85)
	var jaw := _mk_st()
	_push_box(jaw, 0.10, -0.006, 0.0, 0.18, 0.038, 0.092, 0.0, 0.0, 0.05, gold, BAND_BRASS, 0.15)
	for tx in [0.15, 0.10, 0.05]:
		_push_box(jaw, tx, 0.018, 0.035, 0.015, 0.030, 0.012, 0.0, 0.0, 0.0, sun, BAND_RUNE, 0.9)
		_push_box(jaw, tx, 0.018, -0.035, 0.015, 0.030, 0.012, 0.0, 0.0, 0.0, sun, BAND_RUNE, 0.9)
	_add_part(_parts, jaw, "jaw", Vector3(0.32, -0.03, 0.0), 3.8, 0.28)

static func _b_stone_guardian(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var rock := _col(0.46, 0.42, 0.38)
	var dark := _col(0.26, 0.24, 0.24)
	var br := _col(0.84, 0.62, 0.30)
	var turq := _col(0.24, 0.98, 0.90)
	_push_loft(st, [
		{"x": 0.40, "ry": 0.128, "rz": 0.105, "flex": 0.00, "top": rock, "side": dark, "belly": dark, "band": BAND_STONE},
		{"x": 0.20, "ry": 0.195, "rz": 0.148, "flex": 0.05, "top": rock, "side": rock, "belly": dark, "band": BAND_STONE},
		{"x": -0.02, "ry": 0.198, "rz": 0.146, "flex": 0.18, "top": rock, "side": rock, "belly": dark, "band": BAND_STONE},
		{"x": -0.22, "ry": 0.145, "rz": 0.108, "flex": 0.44, "top": rock, "side": dark, "belly": dark, "band": BAND_STONE},
		{"x": -0.40, "ry": 0.078, "rz": 0.056, "flex": 0.74, "top": rock, "side": dark, "belly": dark, "band": BAND_STONE},
	], 6, false, 0.05, 0.02)
	_push_box(st, 0.02, 0.02, 0.0, 0.20, 0.14, 0.24, 0.3, 0.4, 0.2, turq, BAND_RUNE, 1.0, 0.16)
	var rxs := [0.16, 0.03, -0.10, -0.24]
	for idx in range(rxs.size()):
		var rx: float = float(rxs[idx])
		var sc: float = 1.0 - float(idx) * 0.12
		var fl: float = 0.06 + float(idx) * 0.14
		_push_box(st, rx, 0.14 * sc, 0.0, 0.095, 0.13 * sc, 0.23 * sc, 0.0, 0.0, -0.12, rock, BAND_STONE, 0.0, fl)
		_push_box(st, rx, 0.0, 0.0, 0.042, 0.37 * sc, 0.295 * sc, 0.0, 0.0, 0.0, br, BAND_BRASS, 0.12, fl)
	_push_fin(st, Vector3(0.10, 0.19, 0.0), Vector3(-0.18, 0.14, 0.0), Vector3(0.02, 0.35, 0.0), Vector3(-0.22, 0.28, 0.0), 0.032, rock, br, BAND_STONE, 0.1, 0.15, 0.40, 0.22, 0.48)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.18, -0.07, s * 0.14), Vector3(0.04, -0.09, s * 0.14), Vector3(-0.04, -0.16, s * 0.30), Vector3(-0.14, -0.17, s * 0.25), 0.028, rock, br, BAND_STONE, 0.0, 0.06, 0.18, 0.18, 0.28)
	_push_tail_fork(st, -0.40, 0.0, 0.22, 0.22, -0.60, -0.48, 0.030, br, turq, BAND_BRASS, 0.28, 0.74, 1.0)
	for s in [-1.0, 1.0]:
		_push_box(st, 0.33, 0.065, s * 0.112, 0.085, 0.034, 0.026, 0.0, s * 0.15, 0.0, turq, BAND_RUNE, 1.0)
	var jaw := _mk_st()
	_push_box(jaw, 0.11, 0.0, 0.0, 0.18, 0.062, 0.185, 0.0, 0.0, 0.08, br, BAND_STONE)
	_add_part(_parts, jaw, "jaw", Vector3(0.25, -0.08, 0.0), 2.8, 0.24)

static func _b_soberano_sino_afogado(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var ab := _col(0.16, 0.36, 0.62)
	var mid := _col(0.34, 0.66, 0.94)
	var bel := _col(0.68, 0.84, 0.96)
	var br := _col(0.88, 0.68, 0.32)
	var cy := _col(0.34, 0.92, 1.0)
	_push_loft(st, [
		{"x": 0.42, "ry": 0.135, "rz": 0.112, "flex": 0.00, "top": br, "side": br, "belly": ab, "band": BAND_BRASS},
		{"x": 0.22, "ry": 0.210, "rz": 0.152, "flex": 0.06, "top": ab, "side": mid, "belly": bel},
		{"x": -0.02, "ry": 0.205, "rz": 0.148, "flex": 0.22, "top": ab, "side": mid, "belly": bel},
		{"x": -0.24, "ry": 0.145, "rz": 0.102, "flex": 0.48, "top": ab, "side": mid, "belly": bel},
		{"x": -0.44, "ry": 0.075, "rz": 0.052, "flex": 0.76, "top": ab, "side": mid, "belly": bel},
	], 8, true, 0.065, 0.02)
	_push_prism(st, 0.34, 0.06, 0.0, 0.15, 0.14, 0.11, 0.10, 0.22, 8, 0.0, 0.0, -PI * 0.45, br, BAND_BRASS, 0.15, 0.02)
	for s in [-1.0, 1.0]:
		var pxs := [0.14, -0.02, -0.18]
		for idx in range(pxs.size()):
			var px: float = float(pxs[idx])
			var fl: float = 0.10 + float(idx) * 0.16
			_push_box(st, px, 0.02, s * (0.155 - float(idx) * 0.02), 0.12, 0.18 - float(idx) * 0.025, 0.028, 0.0, s * 0.06, 0.0, br if (idx % 2 == 0) else ab, BAND_BRASS, 0.15, fl)
			_push_box(st, px, 0.05, s * (0.165 - float(idx) * 0.02), 0.09, 0.024, 0.014, 0.0, 0.0, 0.0, cy, BAND_RUNE, 0.90, fl)
		_push_fin(st, Vector3(0.18, -0.08, s * 0.14), Vector3(0.04, -0.10, s * 0.14), Vector3(-0.04, -0.18, s * 0.32), Vector3(-0.16, -0.19, s * 0.26), 0.024, br, cy, BAND_BRASS, 0.25, 0.08, 0.18, 0.22, 0.34)
	_push_fin(st, Vector3(0.14, 0.20, 0.0), Vector3(-0.20, 0.14, 0.0), Vector3(-0.02, 0.38, 0.0), Vector3(-0.28, 0.30, 0.0), 0.026, br, cy, BAND_FINS, 0.40, 0.14, 0.46, 0.26, 0.56)
	_push_tail_fork(st, -0.44, 0.0, 0.28, 0.28, -0.68, -0.52, 0.026, br, cy, BAND_RUNE, 0.50, 0.76, 1.0)
	_push_eyes(st, 0.34, 0.062, 0.118, 0.040, cy, 0.95)
	var clap := _mk_st()
	for cz in [-0.055, 0.055]:
		_push_box(clap, 0.0, -0.05, cz, 0.022, 0.11, 0.022, 0.0, 0.0, 0.1, br, BAND_BRASS)
		_push_prism(clap, 0.0, -0.12, cz, 0.040, 0.040, 0.028, 0.028, 0.065, 6, 0.0, 0.0, 0.0, cy, BAND_BRASS, 0.45)
	_add_part(_parts, clap, "clapper", Vector3(0.32, -0.07, 0.0), 4.4, 0.36)

static func _b_leviata_fenda(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var steel := _col(0.34, 0.42, 0.48)
	var dark := _col(0.20, 0.24, 0.28)
	var br := _col(0.84, 0.62, 0.30)
	var cy := _col(0.22, 0.98, 0.96)
	_push_loft(st, [
		{"x": 0.46, "ry": 0.120, "rz": 0.095, "flex": 0.00, "top": steel, "side": dark, "belly": steel, "band": BAND_IRON},
		{"x": 0.24, "ry": 0.195, "rz": 0.148, "flex": 0.06, "top": steel, "side": steel, "belly": dark, "band": BAND_IRON},
		{"x": 0.00, "ry": 0.192, "rz": 0.145, "flex": 0.20, "top": steel, "side": steel, "belly": dark, "band": BAND_IRON},
		{"x": -0.24, "ry": 0.142, "rz": 0.102, "flex": 0.48, "top": steel, "side": dark, "belly": dark, "band": BAND_IRON},
		{"x": -0.46, "ry": 0.074, "rz": 0.052, "flex": 0.76, "top": steel, "side": dark, "belly": dark, "band": BAND_IRON},
	], 8, false, 0.07, 0.02)
	var rxs := [0.24, 0.08, -0.08, -0.24]
	for idx in range(rxs.size()):
		var rx: float = float(rxs[idx])
		var sc: float = 1.0 - float(idx) * 0.12
		var fl: float = 0.06 + float(idx) * 0.15
		_push_box(st, rx, 0.01, 0.0, 0.065, 0.38 * sc, 0.30 * sc, 0.0, 0.0, 0.0, steel, BAND_IRON, 0.0, fl)
		_push_box(st, rx, 0.02, 0.0, 0.085, 0.042, 0.315 * sc, 0.0, 0.0, 0.0, cy, BAND_RUNE, 0.96, fl)
	for s in [-1.0, 1.0]:
		_push_box(st, -0.04, 0.21, s * 0.088, 0.24, 0.095, 0.088, 0.0, 0.0, 0.0, br, BAND_BRASS, 0.1, 0.20)
		_push_fin(st, Vector3(0.20, -0.08, s * 0.135), Vector3(0.06, -0.10, s * 0.135), Vector3(-0.04, -0.18, s * 0.34), Vector3(-0.16, -0.19, s * 0.28), 0.024, steel, cy, BAND_IRON, 0.35, 0.08, 0.18, 0.22, 0.34)
	_push_tail_fork(st, -0.46, 0.0, 0.29, 0.29, -0.70, -0.52, 0.026, steel, cy, BAND_RUNE, 0.55, 0.76, 1.0)
	_push_eyes(st, 0.36, 0.055, 0.102, 0.042, cy, 1.0)
	var turb := _mk_st()
	for s in [-1.0, 1.0]:
		_push_prism(turb, 0.01, 0.0, s * 0.088, 0.055, 0.055, 0.055, 0.055, 0.032, 6, 0.0, 0.0, PI * 0.5, br, BAND_BRASS, 0.3)
		_push_box(turb, -0.01, 0.0, s * 0.088, 0.018, 0.16, 0.032, 0.0, 0.0, 0.0, cy, BAND_RUNE, 0.85)
		_push_box(turb, -0.01, 0.0, s * 0.088, 0.018, 0.032, 0.16, 0.0, 0.0, 0.0, cy, BAND_RUNE, 0.85)
	_add_part(_parts, turb, "turbine", Vector3(-0.18, 0.21, 0.0), 5.5, 1.0, "z")
	var jaw := _mk_st()
	_push_box(jaw, 0.12, -0.003, 0.0, 0.20, 0.052, 0.165, 0.0, 0.0, 0.06, steel, BAND_IRON)
	_push_box(jaw, 0.19, 0.013, 0.0, 0.06, 0.032, 0.145, 0.0, 0.0, 0.0, cy, BAND_RUNE, 0.9)
	_add_part(_parts, jaw, "jaw", Vector3(0.30, -0.065, 0.0), 3.2, 0.26)

static func _b_default(st: SurfaceTool, _parts: Array, sp: Dictionary) -> void:
	var c: Color = sp.get("tint", _col(0.78, 0.84, 0.92))
	var top_c := _col(c.r * 0.72, c.g * 0.78, c.b * 0.92)
	var bel_c := _col(c.r * 0.45 + 0.50, c.g * 0.45 + 0.50, c.b * 0.42 + 0.48)
	var fin_c := _col(c.r * 0.92 + 0.08, c.g * 0.85 + 0.06, c.b * 0.75)
	_push_loft(st, [
		{"x": 0.34, "ry": 0.075, "rz": 0.048, "flex": 0.00, "top": top_c, "side": c, "belly": bel_c},
		{"x": 0.18, "ry": 0.140, "rz": 0.088, "flex": 0.08, "top": top_c, "side": c, "belly": bel_c},
		{"x": 0.00, "ry": 0.155, "rz": 0.095, "flex": 0.24, "top": top_c, "side": c, "belly": bel_c},
		{"x": -0.18, "ry": 0.115, "rz": 0.068, "flex": 0.48, "top": top_c, "side": c, "belly": bel_c},
		{"x": -0.34, "ry": 0.055, "rz": 0.032, "flex": 0.76, "top": top_c, "side": c, "belly": bel_c},
	], 8, true, 0.06, 0.02)
	_push_tail_fork(st, -0.34, 0.0, 0.17, 0.17, -0.52, -0.43, 0.022, c, fin_c, BAND_FINS, 0.0, 0.76, 1.0)
	_push_fin(st, Vector3(0.06, 0.13, 0.0), Vector3(-0.14, 0.09, 0.0), Vector3(-0.02, 0.27, 0.0), Vector3(-0.18, 0.23, 0.0), 0.020, top_c, fin_c, BAND_FINS, 0.0, 0.2, 0.46, 0.26, 0.54)
	for s in [-1.0, 1.0]:
		_push_fin(st, Vector3(0.16, -0.05, s * 0.075), Vector3(0.08, -0.07, s * 0.075), Vector3(0.02, -0.11, s * 0.19), Vector3(-0.04, -0.13, s * 0.17), 0.015, c, fin_c, BAND_FINS, 0.0, 0.08, 0.18, 0.24, 0.34)
	_push_eyes(st, 0.26, 0.045, 0.065, 0.038)

static func _build_species_data(sid: String, sp: Dictionary) -> Dictionary:
	var st := _mk_st()
	var parts: Array = []
	match sid:
		"lambari":
			_b_lambari(st, parts, sp)
		"riscafio":
			_b_riscafio(st, parts, sp)
		"trout":
			_b_trout(st, parts, sp)
		"cascudo_campanario":
			_b_cascudo_campanario(st, parts, sp)
		"tilapia":
			_b_tilapia(st, parts, sp)
		"bass":
			_b_bass(st, parts, sp)
		"rebitado_usina":
			_b_rebitado_usina(st, parts, sp)
		"lascazul":
			_b_lascazul(st, parts, sp)
		"carp":
			_b_carp(st, parts, sp)
		"lucio_vidralume":
			_b_lucio_vidralume(st, parts, sp)
		"catfish":
			_b_catfish(st, parts, sp)
		"raia_veu_cinzento":
			_b_raia_veu_cinzento(st, parts, sp)
		"dorado":
			_b_dorado(st, parts, sp)
		"prisma_caverna":
			_b_prisma_caverna(st, parts, sp)
		"carapaca_valvula":
			_b_carapaca_valvula(st, parts, sp)
		"sand_trout":
			_b_sand_trout(st, parts, sp)
		"coroa_de_ambar":
			_b_coroa_de_ambar(st, parts, sp)
		"rune_eel":
			_b_rune_eel(st, parts, sp)
		"pirarucu":
			_b_pirarucu(st, parts, sp)
		"ether_manta":
			_b_ether_manta(st, parts, sp)
		"bronze_nautilus":
			_b_bronze_nautilus(st, parts, sp)
		"abyss_lantern":
			_b_abyss_lantern(st, parts, sp)
		"automato_escamado":
			_b_automato_escamado(st, parts, sp)
		"leviathan":
			_b_leviathan(st, parts, sp)
		"stone_guardian":
			_b_stone_guardian(st, parts, sp)
		"soberano_sino_afogado":
			_b_soberano_sino_afogado(st, parts, sp)
		"leviata_fenda":
			_b_leviata_fenda(st, parts, sp)
		_:
			_b_default(st, parts, sp)
	var main_mesh: ArrayMesh = st.commit()
	return {"main": main_mesh, "parts": parts, "mouth": st.get_meta("mouth_anchor", Vector3(0.0, -0.01, 0.40))}

static func get_species_bundle(sp: Dictionary) -> Dictionary:
	var sid: String = str(sp.get("id", "_default"))
	if not _mesh_cache.has(sid):
		_mesh_cache[sid] = _build_species_data(sid, sp)
	return _mesh_cache[sid]

static func instantiate_fish_node(sp: Dictionary, fish_shader: Shader, fish_atlas: Texture2D, wc_wash: Texture2D = null) -> Dictionary:
	if str(sp.get("id", "")) == "soberano_sino_afogado":
		return _instantiate_soberano(sp)
	var bundle: Dictionary = get_species_bundle(sp)
	var sc: float = float(sp.get("scale", 1.0)) * 1.15
	var root := Node3D.new()
	root.name = "Fish3D_%s" % str(sp.get("id", "unknown"))
	root.scale = Vector3.ONE * sc

	var mat := ShaderMaterial.new()
	mat.shader = fish_shader
	if fish_atlas != null:
		mat.set_shader_parameter("fish_atlas", fish_atlas)
	if wc_wash != null:
		mat.set_shader_parameter("wash_tex", wc_wash)
		mat.set_shader_parameter("use_wc_wash", true)
	mat.set_shader_parameter("flex_phase", randf() * TAU)
	mat.set_shader_parameter("emissive_boost", 1.85 if str(sp.get("type", "")) in ["ÚNICO", "LENDÁRIO"] else 1.15)

	var main_mi := MeshInstance3D.new()
	main_mi.mesh = bundle["main"] as Mesh
	main_mi.material_override = mat
	main_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(main_mi)

	var part_nodes: Array = []
	for p_raw in bundle["parts"]:
		var p: Dictionary = p_raw
		var p_pivot := Node3D.new()
		p_pivot.position = p["pivot"]
		root.add_child(p_pivot)
		var p_mi := MeshInstance3D.new()
		p_mi.mesh = p["mesh"] as Mesh
		p_mi.material_override = mat
		p_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		p_pivot.add_child(p_mi)
		part_nodes.append({
			"node": p_pivot,
			"kind": str(p["kind"]),
			"speed": float(p["speed"]),
			"amp": float(p["amp"]),
			"axis": str(p["axis"]),
			"phase": float(p["phase"]),
			"base_pos": p["pivot"],
		})

	return {"root": root, "mat": mat, "parts": part_nodes, "mouth": bundle["mouth"]}

static func _instantiate_soberano(sp: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "Fish3D_soberano_sino_afogado"
	root.scale = Vector3.ONE * float(sp.get("scale", 1.0)) * 1.15
	var model := SOBERANO_MODEL.instantiate() as Node3D
	# Normaliza o GLB para o comprimento e a orientação dos peixes do jogo.
	model.scale = Vector3.ONE * 0.61
	model.position = Vector3(0.0, -0.002, -0.095)
	root.add_child(model)
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	var mat := ShaderMaterial.new()
	mat.shader = SOBERANO_SHADER
	mat.set_shader_parameter("flex_phase", randf() * TAU)
	if not meshes.is_empty():
		var mesh := meshes[0] as MeshInstance3D
		var original := mesh.get_active_material(0) as StandardMaterial3D
		if original != null:
			mat.set_shader_parameter("albedo_tex", original.albedo_texture)
			mat.set_shader_parameter("normal_tex", original.normal_texture)
			mat.set_shader_parameter("metal_rough_tex", original.roughness_texture)
			mat.set_shader_parameter("base_color", original.albedo_color)
			mat.set_shader_parameter("uv_scale", Vector2(original.uv1_scale.x, original.uv1_scale.y))
			mat.set_shader_parameter("uv_offset", Vector2(original.uv1_offset.x, original.uv1_offset.y))
			mat.set_shader_parameter("roughness_factor", original.roughness)
			mat.set_shader_parameter("metallic_factor", original.metallic)
			mat.set_shader_parameter("normal_depth", original.normal_scale)
		var bounds := mesh.get_aabb()
		mat.set_shader_parameter("z_min", bounds.position.z)
		mat.set_shader_parameter("z_span", maxf(bounds.size.z, 0.001))
		mesh.material_override = mat
		# A deformação do shader pode ultrapassar a caixa original.
		mesh.extra_cull_margin = bounds.size.z * 0.06
	return {"root": root, "mat": mat, "parts": [], "mouth": Vector3(0.0, -0.012, 0.486)}
